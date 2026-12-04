use anyhow::Result;
use mlua::{Function, Table};
use ratatui_core::layout::{Margin, Position};
use yazi_actor::act;
use yazi_config::{LAYOUT, YAZI, mgr::MouseEvents};
use yazi_core::Ctx;
use yazi_macro::{emit, render, warn};
use yazi_plugin::LUA;
use yazi_shared::{Layer, event::{ActionCow, Event}};
use yazi_term::event::{ClipboardEvent, DndEvent, Event as TermEvent, KeyEvent, MouseButton, MouseEvent, MouseEventKind};

use crate::{Executor, Router, app::App};

pub(super) struct Dispatcher<'a> {
	app: &'a mut App,
}

impl<'a> Dispatcher<'a> {
	pub(super) fn new(app: &'a mut App) -> Self { Self { app } }

	pub(super) fn dispatch(&mut self, event: Event) {
		let event = if self.app.core.locked {
			match self.app.lock.event(event) {
				Some(event) => event,
				None => return,
			}
		} else {
			event
		};
		let result = match event {
			Event::Call(action) => Ok(self.dispatch_call(action)),
			Event::Seq(actions) => Ok(self.dispatch_seq(actions)),
			Event::Term(TermEvent::Key(key)) => self.dispatch_key(key),
			Event::Term(TermEvent::Mouse(mouse)) => self.dispatch_mouse(mouse),
			Event::Term(TermEvent::Resize(_)) => self.dispatch_resize(),
			Event::Term(TermEvent::FocusIn) => self.dispatch_focus(false),
			Event::Term(TermEvent::FocusOut) => self.dispatch_focus(true),
			Event::Term(TermEvent::Paste(str)) => self.dispatch_paste(str),
			Event::Term(TermEvent::Dnd(dnd)) => self.dispatch_dnd(dnd),
			Event::Term(TermEvent::Clipboard(clip)) => self.dispatch_clipboard(clip),
			Event::Term(TermEvent::Report(report)) => self.dispatch_report(report),
		};

		if let Err(e) = &result {
			warn!("Event dispatch error: {e:?}");
		}
	}

	fn dispatch_call(&mut self, action: ActionCow) {
		let tx = action.replier().cloned();
		let result = Executor::new(self.app).execute(action);

		if let Err(e) = &result {
			warn!("Call dispatch error: {e:?}");
		}
		if let Some(tx) = tx {
			tx.reply_if_unclaimed(result);
		}
	}

	pub(super) fn dispatch_seq(&mut self, mut actions: Vec<ActionCow>) {
		if let Some(last) = actions.pop() {
			self.dispatch_call(last);
		}
		if !actions.is_empty() {
			emit!(Seq(actions));
		}
	}

	fn cancel_marquee() -> Result<bool> {
		if !YAZI.mgr.mouse_events.get().contains(MouseEvents::CLICK | MouseEvents::DRAG) {
			return Ok(false);
		}

		let current: Table = LUA.globals().raw_get("Current")?;
		let cancel: Function = current.raw_get("cancel_marquee")?;
		let canceled = cancel.call::<bool>(())?;
		render!(canceled);
		Ok(canceled)
	}

	fn dispatch_key(&mut self, key: KeyEvent) -> Result<()> {
		if Self::cancel_marquee()? && key.code == yazi_term::event::KeyCode::Escape {
			return Ok(());
		}
		Router::new(self.app).route(key)?;
		Ok(())
	}

	fn dispatch_mouse(&mut self, mouse: MouseEvent) -> Result<()> {
		if self.app.core.layer() == Layer::Pick {
			let (x, y) = mouse.coordinates();
			let cx = &mut Ctx::active(&mut self.app.core);
			let area = cx.mgr.area(cx.pick.position);
			let position = Position { x, y };

			match mouse.kind {
				MouseEventKind::Moved | MouseEventKind::Down(MouseButton::Left)
					if area.inner(Margin::new(1, 1)).contains(position) =>
				{
					let row = usize::from(y - area.y - 1);
					let index = cx.pick.window().nth(row).map(|(index, _)| index);
					if let Some(index) = index {
						if cx.pick.cursor != index {
							cx.pick.cursor = index;
							render!();
						}
						if mouse.kind == MouseEventKind::Down(MouseButton::Left) {
							act!(pick:close, cx, true)?;
						}
					}
				}
				MouseEventKind::Down(MouseButton::Left)
					if cx.pick.dismiss_on_outside_click && !area.contains(position) =>
				{
					act!(pick:close, cx)?;
				}
				MouseEventKind::ScrollUp if area.contains(position) => {
					act!(pick:arrow, cx, -1isize)?;
				}
				MouseEventKind::ScrollDown if area.contains(position) => {
					act!(pick:arrow, cx, 1isize)?;
				}
				_ => {}
			}
			return Ok(());
		}

		if self.app.core.layer() == Layer::Confirm {
			let (x, y) = mouse.coordinates();
			let cx = &mut Ctx::active(&mut self.app.core);
			let area = cx.mgr.area(cx.confirm.position);
			let button = crate::confirm::Buttons::hit(area, Position { x, y });

			match mouse.kind {
				MouseEventKind::Moved if cx.confirm.hovered != button => {
					cx.confirm.hovered = button;
					render!();
				}
				MouseEventKind::Down(MouseButton::Left) => {
					if let Some(yes) = button {
						act!(confirm:close, cx, yes)?;
					}
				}
				_ => {}
			}
			return Ok(());
		}

		let layer = self.app.core.layer();
		let cx = &mut Ctx::active(&mut self.app.core);
		if mouse.kind != MouseEventKind::Moved {
			return act!(app:mouse, cx, mouse).map(drop);
		}
		if layer != Layer::Mgr || !YAZI.mgr.focus_follows_mouse || cx.tab().mode.visual().is_some() {
			return Ok(());
		}

		let (x, y) = mouse.coordinates();
		let folder = cx.current();
		let Some(index) = LAYOUT.get().file_at(x, y, folder.offset, folder.cursor) else {
			return Ok(());
		};
		if index >= folder.entries.len() || index == folder.cursor {
			return Ok(());
		}

		let step = index as isize - folder.cursor as isize;
		act!(mgr:arrow, cx, step).map(drop)
	}

	fn dispatch_resize(&mut self) -> Result<()> {
		Self::cancel_marquee()?;
		let cx = &mut Ctx::active(&mut self.app.core);
		act!(app:resize, cx, crate::Root::reflow as fn(_) -> _).map(drop)
	}

	fn dispatch_focus(&mut self, lost: bool) -> Result<()> {
		if lost {
			Self::cancel_marquee()?;
		}
		let cx = &mut Ctx::active(&mut self.app.core);
		act!(app:focus, cx, lost).map(drop)
	}

	fn dispatch_paste(&mut self, str: String) -> Result<()> {
		if let Some(mut guard) = self.app.core.input.lock_mut() {
			guard.feed(str.into())?;
		}
		Ok(())
	}

	fn dispatch_dnd(&mut self, dnd: DndEvent) -> Result<()> {
		let cx = &mut Ctx::active(&mut self.app.core);
		act!(app:dnd, cx, dnd).map(drop)
	}

	fn dispatch_clipboard(&mut self, clip: ClipboardEvent) -> Result<()> {
		let cx = &mut Ctx::active(&mut self.app.core);
		act!(app:clipboard, cx, clip).map(drop)
	}

	fn dispatch_report(&mut self, report: yazi_term::event::Report) -> Result<()> {
		let cx = &mut Ctx::active(&mut self.app.core);
		act!(app:report, cx, report).map(drop)
	}
}
