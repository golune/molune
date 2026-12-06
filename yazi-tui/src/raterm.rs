use std::{io, ops::Deref};

use anyhow::Result;
use ratatui_core::{buffer::Buffer, layout::Rect, terminal::{Frame, Terminal}};
use tokio::task::JoinHandle;
use yazi_config::YAZI;
use yazi_emulator::EMULATOR;
use yazi_macro::{emit, relay, writef};
use yazi_shim::cell::SyncCell;
use yazi_term::{TERM, event::{Event, KeyEventKind, MouseEventKind}, stream::EventStream};
use yazi_tty::{TTY, TtyWriter, sequence::{DisableBracketedPaste, DisableClipboard, DisableColorSchemeUpdates, DisableDrag, DisableDrop, DisableFocusChange, DisableMouseCapture, EnableBracketedPaste, EnableClipboard, EnableColorSchemeUpdates, EnableDrag, EnableDrop, EnableFocusChange, EnableMouseCapture, EnterAlternateScreen, If, LeaveAlternateScreen, PopKeyboardFlags, PushKeyboardFlags, RestoreCursorStyle, SetTitle, ShowCursor}};

use crate::{RatermBackend, RatermOption, RatermState};

pub static STATE: SyncCell<RatermState> = SyncCell::new(RatermState::default());

pub struct Raterm {
	inner:       Terminal<RatermBackend<TtyWriter<'static>>>,
	_stream:     EventStream,
	forwarder:   JoinHandle<()>,
	last_area:   Option<Rect>,
	last_buffer: Buffer,
}

impl Deref for Raterm {
	type Target = Terminal<RatermBackend<TtyWriter<'static>>>;

	fn deref(&self) -> &Self::Target { &self.inner }
}

impl Drop for Raterm {
	fn drop(&mut self) {
		self.forwarder.abort();
		Self::stop();
	}
}

impl Raterm {
	pub fn start() -> Result<Self> {
		EMULATOR.start()?;

		let opt = RatermOption::default();
		STATE.set(RatermState::new(&opt));

		let mut stream = EventStream::from(&*TERM);
		writef!(
			TTY.writer(),
			"{EnterAlternateScreen}{EnableBracketedPaste}{EnableClipboard}{EnableFocusChange}{EnableColorSchemeUpdates}{}{}{}{}",
			PushKeyboardFlags::DISAMBIGUATE_ESCAPE_CODES
				| PushKeyboardFlags::REPORT_ALTERNATE_KEYS
				| PushKeyboardFlags::REPORT_ALL_KEYS_AS_ESCAPE_CODES
				| PushKeyboardFlags::REPORT_ASSOCIATED_TEXT,
			EnableDrag,
			EnableDrop(&["text/uri-list"]),
			If(opt.mouse, EnableMouseCapture),
		)?;

		let mut inner = Terminal::new(RatermBackend::new(TTY.writer()))?;
		inner.hide_cursor()?;
		inner.clear()?;
		inner.flush()?;

		Ok(Self {
			inner,
			forwarder: Self::spawn(&mut stream),
			_stream: stream,
			last_area: Default::default(),
			last_buffer: Default::default(),
		})
	}

	pub fn stop() {
		let state = STATE.get();
		if !state.started {
			return EMULATOR.stop();
		}

		Self::mouse_motion(false).ok();
		_ = writef!(
			TTY.writer(),
			"{}{PopKeyboardFlags}{DisableDrop}{DisableDrag}{}{}{DisableColorSchemeUpdates}{DisableFocusChange}{DisableClipboard}{DisableBracketedPaste}{ShowCursor}{LeaveAlternateScreen}",
			If(state.mouse, DisableMouseCapture),
			RestoreCursorStyle { blink: EMULATOR.cursor_blink.get(), shape: EMULATOR.cursor_shape.get() },
			If(state.title, SetTitle("")),
		);

		STATE.set(RatermState::default());
		EMULATOR.stop();
	}

	fn spawn(stream: &mut EventStream) -> JoinHandle<()> {
		let mut rx = stream.take().unwrap();
		tokio::spawn(async move {
			loop {
				match rx.recv().await {
					Some(Ok(event)) => match event {
						Event::Key(key) if key.kind == KeyEventKind::Release => continue,
						Event::Mouse(mouse)
							if !YAZI.mgr.mouse_events.get().intersects(mouse.kind.into())
								&& !(mouse.kind == MouseEventKind::Moved && STATE.get().motion) =>
						{
							continue;
						}
						_ => yazi_shared::event::Event::Term(event).emit(),
					},
					Some(Err(_)) => {
						emit!(Call(relay!(app:quit)));
						break;
					}
					None => break,
				}
			}
		})
	}

	pub fn mouse_motion(enabled: bool) -> io::Result<()> {
		let mut state = STATE.get();
		if !state.mouse || state.motion == enabled {
			return Ok(());
		}

		// All-motion and button-motion are mutually exclusive in terminals.
		if enabled {
			writef!(TTY.writer(), "\x1b[?1003h")?;
		} else {
			writef!(TTY.writer(), "\x1b[?1003l\x1b[?1002h")?;
		}
		state.motion = enabled;
		STATE.set(state);
		Ok(())
	}

	pub fn draw_transient(&mut self, f: impl FnOnce(&mut Frame)) -> io::Result<()> {
		self.last_area = None;
		self.last_buffer = Buffer::default();
		self.inner.draw(f).map(drop)
	}

	pub fn draw(&mut self, keep_base: bool, f: impl FnOnce(&mut Frame)) -> io::Result<()> {
		let last = self.inner.draw(f)?;

		if keep_base {
			self.last_area = Some(last.area);
			self.last_buffer.area = last.buffer.area;
			self.last_buffer.content.clone_from(&last.buffer.content);
		} else if self.last_area.take().is_some() {
			self.last_buffer = Buffer::default();
		}
		Ok(())
	}

	pub fn draw_partial(&mut self, f: impl FnOnce(&mut Frame)) -> io::Result<()> {
		self.inner.draw(|frame| {
			let buffer = frame.buffer_mut();
			if buffer.area == self.last_buffer.area {
				buffer.content.clone_from(&self.last_buffer.content);
			} else {
				let overlap = buffer.area.intersection(self.last_buffer.area);
				for y in overlap.top()..overlap.bottom() {
					for x in overlap.left()..overlap.right() {
						buffer[(x, y)].clone_from(&self.last_buffer[(x, y)]);
					}
				}
			}

			f(frame);
		})?;
		Ok(())
	}

	pub fn can_partial(&mut self) -> bool {
		self.last_area.is_some_and(|area| {
			self.inner.autoresize().is_ok() && area == self.inner.get_frame().area()
		})
	}
}
