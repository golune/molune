use std::time::Duration;

use anyhow::Result;
use yazi_core::{Ctx, notify::MessageOpt};
use yazi_macro::{render, succ};
use yazi_parser::VoidForm;
use yazi_shared::data::Data;

use crate::{Actor, act};

pub struct Retry;

impl Actor for Retry {
	type Form = VoidForm;

	const NAME: &str = "retry";

	fn act(cx: &mut Ctx, _: Self::Form) -> Result<Data> {
		let tasks = &mut cx.tasks;
		let Some(id) = tasks.snaps.get(tasks.cursor).map(|snap| snap.id) else { succ!() };

		if !tasks.scheduler.retry_copy(id) {
			return act!(notify:push, cx, MessageOpt {
				title: "Retry unavailable".into(),
				content: "Retry is available for a single failed file copy.".into(),
				level: Default::default(),
				timeout: Duration::from_secs(4),
			});
		}

		tasks.snaps = tasks.paginate();
		act!(tasks:arrow, cx)?;
		succ!(render!());
	}
}
