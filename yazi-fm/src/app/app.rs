use std::{sync::atomic::Ordering, time::{Duration, Instant}};

use anyhow::Result;
use tokio::{select, time::sleep};
use yazi_actor::act;
use yazi_boot::BOOT;
use yazi_config::YAZI;
use yazi_core::{Core, Ctx};
use yazi_macro::{render, succ};
use yazi_shared::{Layer, data::Data, event::{Event, EventRx, NEED_RENDER}};
use yazi_term::event::{Event as TermEvent, MouseEvent, MouseEventKind};
use yazi_tui::Raterm;

use crate::Dispatcher;

const MAX_EVENTS_PER_BATCH: usize = 64;

pub(crate) struct App {
	pub(crate) core: Core,
	pub(crate) lock: super::Lock,

	pub(super) need_render: u8,
	pub(crate) last_render: Instant,
	pub(super) next_render: Option<Duration>,
}

impl App {
	fn make(term: Raterm) -> Self {
		Self {
			core: Core::make(term),
			lock: Default::default(),

			need_render: 0,
			last_render: Instant::now(),
			next_render: None,
		}
	}

	pub(crate) async fn serve(mut rx: EventRx) -> Result<()> {
		let mut app = Self::make(Raterm::start()?);
		app.bootstrap()?;
		let pending = if YAZI.mgr.splash && !BOOT.no_splash && BOOT.chooser_file.is_none() {
			app.splash(&mut rx).await?
		} else {
			Vec::new()
		};

		for event in pending {
			app.dispatch(event)?;
		}

		loop {
			if let Some(t) = app.next_render.take() {
				select! {
					_ = sleep(t) => {
						app.render()?;
					}
					r = app.drain(&mut rx) => if !r? {
						break;
					}
				}
			} else if !app.drain(&mut rx).await? {
				break;
			}
		}
		Ok(())
	}

	fn bootstrap(&mut self) -> Result<Data> {
		let cx = &mut Ctx::active(&mut self.core);
		act!(app:bootstrap, cx)?;
		act!(app:reflow, cx, crate::Root::reflow as fn(_) -> _)?;
		succ!(render!())
	}

	async fn drain(&mut self, rx: &mut EventRx) -> Result<bool> {
		let Some(mut event) = rx.recv().await else {
			return Ok(false);
		};

		let moved = |event: &Event| {
			matches!(event, Event::Term(TermEvent::Mouse(MouseEvent { kind: MouseEventKind::Moved, .. })))
		};
		for _ in 1..MAX_EVENTS_PER_BATCH {
			let Ok(next) = rx.try_recv() else { break };
			if !moved(&event) || !moved(&next) {
				self.dispatch(event)?;
			}
			event = next;
		}
		self.dispatch(event)?;

		Ok(true)
	}

	fn dispatch(&mut self, event: Event) -> Result<()> {
		Dispatcher::new(self).dispatch(event);

		self.need_render = NEED_RENDER.load(Ordering::Relaxed);
		if self.need_render == 0 {
			return Ok(());
		}

		if self.core.term.is_some() {
			let layer = self.core.layer();
			Raterm::mouse_motion(!self.core.locked && (matches!(layer, Layer::Pick | Layer::Confirm)
				|| (layer == Layer::Mgr && YAZI.mgr.focus_follows_mouse)))?;
		}
		self.next_render = Duration::from_millis(10).checked_sub(self.last_render.elapsed());
		if self.next_render.is_none() {
			self.render()?;
		}

		Ok(())
	}
}
