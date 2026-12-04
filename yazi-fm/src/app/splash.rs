use std::{io::Write, time::Duration};

use anyhow::Result;
use ratatui_core::{buffer::CellDiffOption, layout::Rect, style::{Color, Stylize}, text::{Line, Span}};
use tokio::time::{self, MissedTickBehavior};
use yazi_adapter::ADAPTOR;
use yazi_emulator::EMULATOR;
use yazi_shared::event::{Event, EventRx};
use yazi_term::event::Event as TermEvent;

use super::SyncGuard;
use crate::{Dispatcher, app::App};

impl App {
	pub(super) async fn splash(&mut self, rx: &mut EventRx) -> Result<Vec<Event>> {
		let mut pending = Vec::new();
		let mut ticker = time::interval(Duration::from_millis(40));
		ticker.set_missed_tick_behavior(MissedTickBehavior::Delay);
		let mut logo_area = Rect::default();

		for frame in 0..38 {
			ticker.tick().await;
			while let Ok(event) = rx.try_recv() {
				if matches!(&event, Event::Term(TermEvent::Report(_))) {
					Dispatcher::new(self).dispatch(event);
				} else {
					pending.push(event);
				}
			}

			let term = self.core.term.as_mut().expect("terminal started");
			let mut image = Rect::default();
			let sync = SyncGuard::enter();
			term.draw_transient(|screen| {
				let area = screen.area();
				if area.is_empty() {
					return;
				}

				let center = area.y + area.height / 2;
				if area.width >= 24 && area.height >= 13 {
					image = Rect::new(area.x + (area.width - 12) / 2, center - 5, 12, 6);
				}
				let title = if area.width >= 11 { "M O L U N E" } else { "Molune" };
				let width = title.len() as u16;
				if width <= area.width {
					let x = area.x + (area.width - width) / 2;
					let y = center + (area.height > 4) as u16;
					screen
						.render_widget(Line::from(title).bold().fg(Color::Reset), Rect::new(x, y, width, 1));

					// The image protocol can change terminal cells outside Ratatui's diff.
					for x in x..x + width {
						screen.buffer_mut()[(x, y)].set_diff_option(CellDiffOption::AlwaysUpdate);
					}
				}

				if area.height >= 7 {
					let width = area.width.min(44);
					let head = i32::from(width + 14) * frame / 37;
					let trail = (0..width).map(|x| {
						let distance = head - i32::from(x);
						let (glyph, color) = match distance {
							0..=1 => ("━", Color::LightCyan),
							2..=5 => ("━", Color::Cyan),
							6..=9 => ("╸", Color::Blue),
							10..=14 => ("┄", Color::DarkGray),
							_ => (" ", Color::Reset),
						};
						Span::raw(glyph).fg(color)
					});
					let swoosh = Rect::new(area.x + (area.width - width) / 2, center + 3, width, 1);
					screen.render_widget(Line::from_iter(trail), swoosh);
				}
			})?;
			sync.finish(None);

			if image != logo_area && ADAPTOR.shown_area().is_some() {
				ADAPTOR.image_hide()?;
				logo_area = Rect::default();
			}
			if !image.is_empty() && image != logo_area && EMULATOR.probe.pending().is_none() {
				logo_area = image;
				if ADAPTOR.supports_splash()
					&& let Ok(mut logo) = tempfile::NamedTempFile::with_suffix(".png")
				{
					if logo.write_all(include_bytes!("../../../assets/molune-splash.png")).is_ok() {
						_ = ADAPTOR.splash_show(logo.path(), image).await;
					}
				}
			}
		}

		ADAPTOR.image_hide()?;
		Ok(pending)
	}
}
