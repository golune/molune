use std::{mem, time::{Duration, Instant}};

use anyhow::{Result, ensure};
use argon2::{Argon2, Params, password_hash::{PasswordVerifier, phc::PasswordHash}};
use ratatui_core::text::Line;
use tokio::sync::oneshot;
use yazi_actor::act;
use yazi_adapter::ADAPTOR;
use yazi_config::YAZI;
use yazi_core::{Ctx, notify::{MessageLevel, MessageOpt}};
use yazi_macro::{render, writef};
use yazi_proxy::NotifyProxy;
use yazi_shared::{Layer, Source, event::Event};
use yazi_term::event::{Event as TermEvent, KeyCode, KeyEvent};
use yazi_tty::{TTY, sequence::SetTitle};
use zeroize::{Zeroize, Zeroizing};

use super::{App, SyncGuard};

#[derive(Default)]
pub(crate) struct Lock {
	password:          Zeroizing<String>,
	verify:            Option<oneshot::Receiver<bool>>,
	retry_after:       Option<Instant>,
	message:           &'static str,
	dirty:             bool,
}

impl Lock {
	fn validate(hash: &str) -> Result<()> {
		ensure!(hash.len() <= 256, "The Argon2id verifier is too long");
		let parsed = PasswordHash::new(hash)?;
		ensure!(parsed.algorithm.as_str() == "argon2id" && parsed.version == Some(19),
			"Use an Argon2id v19 verifier from mo lock-hash");
		let params = Params::try_from(&parsed)?;
		ensure!((19 * 1024..=256 * 1024).contains(&params.m_cost())
			&& (2..=8).contains(&params.t_cost()) && params.p_cost() <= 8,
			"Argon2id parameters are outside Molune's supported limits");
		ensure!(parsed.salt.is_some() && parsed.hash.is_some_and(|hash| hash.len() >= 16),
			"The verifier needs a salt and a digest of at least 16 bytes");
		Ok(())
	}

	pub(crate) fn event(&mut self, event: Event) -> Option<Event> {
		match event {
			Event::Term(TermEvent::Key(key)) => self.key(key),
			Event::Term(TermEvent::Paste(mut value)) => value.zeroize(),
			Event::Term(TermEvent::Resize(_)) => {
				self.dirty = true;
				render!();
			}
			Event::Call(ref action) if action.source == Source::Relay
				&& !matches!(action.name.as_ref(), "accept_payload" | "resume" | "title") =>
			{
				return Some(event);
			}
			Event::Call(ref action) => {
				if let Some(tx) = action.replier() {
					tx.reply_if_unclaimed(Err(anyhow::anyhow!("Molune is locked")));
				}
			}
			_ => {}
		}
		None
	}

	fn key(&mut self, key: KeyEvent) {
		if self.verify.is_some() || self.retry_after.is_some_and(|retry| retry > Instant::now()) {
			return;
		}

		let before = (self.password.is_empty(), self.message);
		match key.code {
			KeyCode::Enter if !self.password.is_empty() => {
				let password = mem::replace(&mut self.password, Zeroizing::new(String::with_capacity(1024)));
				let (tx, rx) = oneshot::channel();
				self.verify = Some(rx);
				self.message = "Checking password…";
				tokio::task::spawn_blocking(move || {
					let verified = Argon2::default()
						.verify_password(password.as_bytes(), YAZI.mgr.lock_hash.as_str())
						.is_ok();
					_ = tx.send(verified);
				});
			}
			KeyCode::Escape => {
				self.password.zeroize();
				self.message = "";
			}
			KeyCode::Backspace => {
				self.password.pop();
				self.message = "";
			}
			_ => {
				let mut buf = Zeroizing::new([0; 4]);
				let Some(text) = key.text(&mut buf) else { return };
				if text.chars().any(char::is_control) || self.password.len() + text.len() > 1024 {
					return;
				}
				self.password.push_str(text);
				self.message = "";
			}
		}
		if before != (self.password.is_empty(), self.message) {
			self.dirty = true;
			render!();
		}
	}
}

impl App {
	pub(crate) fn activate_lock(&mut self) -> Result<()> {
		if YAZI.mgr.lock_hash.is_empty() || self.core.locked || self.core.term.is_none()
			|| self.core.layer() != Layer::Mgr
		{
			return Ok(());
		}
		if let Err(err) = Lock::validate(&YAZI.mgr.lock_hash) {
			NotifyProxy::push(MessageOpt {
				title: "Invalid lock configuration".into(),
				content: err.to_string(),
				level: MessageLevel::Error,
				timeout: Duration::from_secs(6),
			});
			return Ok(());
		}

		self.core.active_mut().preview_mut().reset();
		ADAPTOR.image_hide()?;
		writef!(TTY.writer(), "{}", SetTitle("Molune · Locked"))?;
		self.lock.password = Zeroizing::new(String::with_capacity(1024));
		self.core.locked = true;
		self.lock.dirty = true;
		render!();
		Ok(())
	}

	pub(super) fn render_lock(&mut self) -> Result<bool> {
		if let Some(rx) = &mut self.lock.verify {
			match rx.try_recv() {
				Ok(true) => {
					self.lock = Lock::default();
					self.core.locked = false;
					self.need_render = 3;
					let cx = &mut Ctx::active(&mut self.core);
					act!(app:reflow, cx, crate::Root::reflow as fn(_) -> _)?;
					act!(app:title, cx)?;
					act!(mgr:peek, cx, true)?;
					yazi_tui::Raterm::mouse_motion(YAZI.mgr.focus_follows_mouse)?;
					return Ok(false);
				}
				Ok(false) | Err(oneshot::error::TryRecvError::Closed) => {
					self.lock.verify = None;
					self.lock.retry_after = Some(Instant::now() + Duration::from_secs(1));
					self.lock.message = "Unlock failed. Try again.";
					self.lock.dirty = true;
				}
				Err(oneshot::error::TryRecvError::Empty) => {
					self.next_render = Some(Duration::from_millis(100));
				}
			}
		}

		if !mem::take(&mut self.lock.dirty) {
			return Ok(true);
		}

		if let Some(term) = &mut self.core.term {
			let guard = SyncGuard::enter();
			term.draw_transient(|frame| {
				let area = frame.area();
				let lines = [
					"Molune locked",
					if self.lock.password.is_empty() { "Enter password" } else { "Password entered" },
					self.lock.message,
				];
				for (i, text) in lines.into_iter().enumerate().take(area.height as usize) {
					let y = area.y + area.height.saturating_sub(3) / 2 + i as u16;
					frame.render_widget(Line::raw(text).centered(), ratatui_core::layout::Rect { y, height: 1, ..area });
				}
			})?;
			guard.finish(None);
		}
		Ok(true)
	}
}
