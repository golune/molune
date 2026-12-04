use anyhow::Result;
use yazi_core::Ctx;
use yazi_macro::succ;
use yazi_parser::VoidForm;
use yazi_scheduler::NotifyProxy;
use yazi_shared::data::Data;

use crate::Actor;

pub struct UndoRename;

#[cfg(target_os = "linux")]
static JOURNAL: std::sync::Mutex<std::collections::VecDeque<yazi_fs::RenameUndo>> =
	std::sync::Mutex::new(std::collections::VecDeque::new());

impl UndoRename {
	#[cfg(target_os = "linux")]
	pub(super) fn record(entry: yazi_fs::RenameUndo) {
		let mut journal = JOURNAL.lock().unwrap();
		if journal.len() == 32 {
			journal.pop_front();
		}
		journal.push_back(entry);
	}
}

impl Actor for UndoRename {
	type Form = VoidForm;

	const NAME: &str = "undo_rename";

	fn act(_: &mut Ctx, _: Self::Form) -> Result<Data> {
		#[cfg(target_os = "linux")]
		tokio::spawn(async {
			let _permit = yazi_watcher::WATCHER.acquire().await.unwrap();
			match tokio::task::spawn_blocking(|| {
				let mut journal = JOURNAL.lock().unwrap();
				let Some(entry) = journal.back() else {
					return Ok(None);
				};

				entry.restore()?;
				Ok::<_, std::io::Error>(journal.pop_back())
			})
			.await
			{
				Ok(Ok(Some(entry))) => {
					yazi_proxy::MgrProxy::reveal(yazi_shared::url::UrlBuf::from(entry.original()));
				}
				Ok(Ok(None)) => {
					NotifyProxy::push_warn("Undo rename", "There are no eligible renames in this session.")
				}
				Ok(Err(e)) => NotifyProxy::push_warn("Undo rename", e.to_string()),
				Err(e) => NotifyProxy::push_warn("Undo rename", e.to_string()),
			}
		});
		#[cfg(not(target_os = "linux"))]
		NotifyProxy::push_warn("Undo rename", "Rename undo is available on Linux.");
		succ!()
	}
}
