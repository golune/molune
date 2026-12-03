use std::time::Duration;

use anyhow::Result;
use yazi_config::{YAZI, mgr::Mgr, popup::ConfirmCfg};
use yazi_core::{Ctx, notify::{MessageLevel, MessageOpt}};
use yazi_fs::files::Files;
use yazi_macro::succ;
use yazi_parser::mgr::{RemoveDoForm, RemoveForm};
use yazi_proxy::{MgrProxy, NotifyProxy};
use yazi_shared::{data::Data, url::UrlLike};
use yazi_vfs::engine;

use crate::{Actor, act, confirm};

pub struct Remove;

impl Actor for Remove {
	type Form = RemoveForm;

	const NAME: &str = "remove";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		act!(mgr:escape_visual, cx)?;

		let targets: Files = if form.hovered {
			cx.hovered().cloned().into_iter().collect()
		} else {
			cx.tab().selected_or_hovered_files().cloned().collect()
		};

		if targets.is_empty() {
			succ!();
		} else if !form.confirm && (form.force || form.permanently && !Self::needs_confirmation(&targets)) {
			return act!(mgr:remove_do, cx, RemoveDoForm { permanently: form.permanently, targets: targets.into() });
		}

		let confirm = confirm!(
			cx,
			if form.permanently { ConfirmCfg::delete(&targets) } else { ConfirmCfg::trash(&targets) }
		)?;

		tokio::spawn(async move {
			if !confirm.future().await {
				return;
			}

			for target in &targets {
				let issue = match engine::file(&target.url).await {
					Ok(current) if target.hits(&current)
						&& target.lstat().dev == current.lstat().dev
						&& target.lstat().ino == current.lstat().ino => continue,
					Ok(_) => "The item changed while the prompt was open".into(),
					Err(err) => err.to_string(),
				};
				NotifyProxy::push(MessageOpt {
					title: "Removal canceled".into(),
					content: format!("{}: {issue}", target.url.display()),
					level: MessageLevel::Error,
					timeout: Duration::from_secs(5),
				});
				return;
			}

			MgrProxy::remove_do(form.permanently, targets);
		});
		succ!();
	}
}

impl Remove {
	fn needs_confirmation(targets: &Files) -> bool {
		let mgr = &YAZI.mgr;
		let overrides: Vec<_> = mgr
			.confirm_delete_in
			.iter()
			.filter_map(|(path, &confirm)| Some((Mgr::folder_url(path)?, confirm)))
			.collect();

		targets.iter().any(|target| {
			target
				.url
				.physical()
				.parent()
				.and_then(|parent| {
					overrides.iter().find_map(|(url, confirm)| (parent == *url).then_some(*confirm))
				})
				.unwrap_or(mgr.confirm_delete)
		})
	}
}
