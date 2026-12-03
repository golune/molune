use std::{sync::Arc, time::Duration};

use tokio::{task::JoinHandle, time::sleep};
use yazi_scheduler::{Scheduler, TaskSnap, TaskSummary};
use yazi_term::TERM;

use super::{TASKS_BORDER, TASKS_PADDING, TASKS_PERCENT};
use crate::AppProxy;

pub struct Tasks {
	pub scheduler: Arc<Scheduler>,
	handle:        JoinHandle<()>,

	pub visible: bool,
	pub cursor:  usize,
	pub snaps:   Vec<TaskSnap>,
	pub summary: TaskSummary,
}

impl Tasks {
	pub(crate) fn serve() -> Self {
		let scheduler = Scheduler::serve();
		let ongoing = scheduler.ongoing.clone();
		let changed = scheduler.progress_changed.clone();

		let handle = tokio::spawn(async move {
			loop {
				changed.notified().await;
				sleep(Duration::from_millis(100)).await;
				AppProxy::update_progress(TaskSummary::from(&*ongoing.lock()));
			}
		});

		Self {
			scheduler: Arc::new(scheduler),
			handle,

			visible: false,
			cursor: 0,
			snaps: Default::default(),
			summary: Default::default(),
		}
	}

	pub fn shutdown(&self) {
		self.scheduler.shutdown();
		self.handle.abort();
	}

	pub fn limit() -> usize {
		((TERM.dimension().rows * TASKS_PERCENT / 100).saturating_sub(TASKS_BORDER + TASKS_PADDING)
			as usize)
			/ 3
	}

	pub fn paginate(&self) -> Vec<TaskSnap> {
		self.scheduler.ongoing.lock().values().take(Self::limit()).map(Into::into).collect()
	}
}
