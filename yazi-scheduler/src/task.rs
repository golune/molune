use std::ops::Deref;

use tokio::sync::mpsc;
use yazi_shared::{id::Id, scope::Scope};

use crate::{TaskHandle, TaskIn, TaskProg, file::FileInCopy, hook::HookIn};

#[derive(Debug)]
pub struct Task {
	pub(crate) handle:     TaskHandle,
	scope:                 Scope,
	pub title:             String,
	pub(crate) prog:       TaskProg,
	pub(crate) hook:       Option<HookIn>,
	pub(crate) retry_copy: Option<Box<FileInCopy>>,

	pub logs:           String,
	pub logs_truncated: bool,
	pub(crate) last_log: usize,
	pub logger:         Option<mpsc::UnboundedSender<String>>,
}

impl Deref for Task {
	type Target = TaskHandle;

	fn deref(&self) -> &Self::Target { &self.handle }
}

impl Task {
	pub(super) fn new(id: Id, scope: Scope, title: String, prog: TaskProg) -> Self {
		Self {
			handle: TaskHandle::new(id),
			scope,
			title,
			prog,
			hook: None,
			retry_copy: None,

			logs: Default::default(),
			logs_truncated: false,
			last_log: 0,
			logger: Default::default(),
		}
	}

	pub(crate) fn cancel(&self) {
		self.handle.cancel();
		self.scope.cancel();
	}

	pub(crate) fn log(&mut self, line: String) {
		const RETAIN: usize = 64 * 1024;

		if line.len() >= RETAIN {
			self.logs.clear();
			self.last_log = 0;
			let start = line.ceil_char_boundary(line.len() - RETAIN + 1);
			self.logs.push_str(&line[start..]);
			self.logs_truncated = true;
		} else {
			let excess = (self.logs.len() + line.len() + 1).saturating_sub(RETAIN);
			if excess != 0 {
				let cut = self.logs.ceil_char_boundary(excess.max(RETAIN / 4).min(self.logs.len()));
				self.logs.drain(..cut);
				self.logs_truncated = true;
			}
			self.last_log = self.logs.len();
			self.logs.push_str(&line);
		}
		self.logs.push('\n');

		if let Some(logger) = &self.logger {
			logger.send(line).ok();
		}
	}

	pub(super) fn with_hook(&mut self, hook: impl Into<HookIn>) -> &mut Self {
		let mut hook = hook.into();
		hook.set_id(self.id);

		self.hook = Some(hook);
		self
	}
}
