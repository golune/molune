use anyhow::Result;
use yazi_config::THEME;
use yazi_core::Ctx;
use yazi_emulator::{EMULATOR, Mux};
use yazi_macro::{log_if_err, succ};
use yazi_proxy::AppProxy;
use yazi_shared::data::Data;
use yazi_term::event::Report as TermReport;

use super::Theme;
use crate::Actor;

pub struct Report;

impl Actor for Report {
	type Form = TermReport;

	const NAME: &str = "report";

	fn act(cx: &mut Ctx, report: Self::Form) -> Result<Data> {
		if cx.term.is_none() {
			succ!();
		}

		let old_light = EMULATOR.light();
		EMULATOR.apply(&report);

		let light = EMULATOR.light();
		if light != old_light {
			let rebuild =
				old_light.is_some() || light == Some(true) || !THEME.flavor.dark.load().is_empty();
			log_if_err!(Theme::apply(cx, rebuild));
		}

		if !report.is_da_1() {
			succ!();
		} else if EMULATOR.needs_passthrough() {
			succ!(Self::reprobe());
		}

		EMULATOR.probe.complete();
		if light.is_none() {
			log_if_err!(Theme::apply(cx, !THEME.flavor.dark.load().is_empty()));
		}

		succ!();
	}
}

impl Report {
	fn reprobe() {
		EMULATOR.probe.defer();

		let id = EMULATOR.probe.id.get();
		tokio::spawn(async move {
			Mux::tmux_setup().await;
			AppProxy::passthrough(id);
		});
	}
}
