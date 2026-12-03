use serde::Serialize;
use yazi_shared::id::Id;

use crate::{Progress, Task, TaskProg};

#[derive(Debug, PartialEq, Eq, Serialize)]
pub struct TaskSnap {
	pub id:     Id,
	pub title:  String,
	pub error:  Option<String>,
	pub failed: bool,
	pub prog:   TaskProg,
}

impl From<&Task> for TaskSnap {
	fn from(task: &Task) -> Self {
		let failed = task.status().is_failed() || task.prog.failed();
		let error = if failed {
			let last = task.logs[task.last_log..].trim();
			Some(last[..last.floor_char_boundary(last.len().min(320))].trim_end().into())
		} else {
			None
		};

		Self { id: task.id, title: task.title.clone(), error, failed, prog: task.prog }
	}
}
