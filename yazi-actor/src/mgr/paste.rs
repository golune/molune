use std::time::Duration;

use anyhow::Result;
use yazi_core::{Ctx, notify::{MessageLevel, MessageOpt}};
use yazi_macro::succ;
use yazi_parser::mgr::PasteForm;
use yazi_shared::{data::Data, url::UrlLike};

use crate::{Actor, act};

pub struct Paste;

impl Actor for Paste {
	type Form = PasteForm;

	const NAME: &str = "paste";

	fn act(cx: &mut Ctx, form: Self::Form) -> Result<Data> {
		let mgr = &mut cx.core.mgr;
		let tab = &mgr.tabs[cx.tab];

		let dest = form.target.as_ref().unwrap_or_else(|| tab.cwd());
		if mgr.yanked.cut {
			if dest.auth().kind.is_sftp() || mgr.yanked.urls().any(|url| url.auth().kind.is_sftp()) {
				return act!(notify:push, cx, MessageOpt {
					title: "Network transfer".into(),
					content: "Use Copy and Paste for SFTP transfers.".into(),
					level: MessageLevel::Warn,
					timeout: Duration::from_secs(5),
				});
			}

			cx.core.tasks.file_move(&mgr.yanked, dest, form.force);

			mgr.tabs.iter_mut().for_each(|t| _ = t.selected.remove_many(mgr.yanked.urls()));
			act!(mgr:unyank, cx)
		} else {
			succ!(cx.core.tasks.file_copy(&mgr.yanked, dest, form.follow, form.force));
		}
	}
}
