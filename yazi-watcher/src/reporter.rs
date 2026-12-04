use std::sync::{Arc, OnceLock};

use tokio::{runtime::Handle, sync::mpsc};
use yazi_shared::url::{Url, UrlBuf, UrlCow, UrlLike};

use crate::{WATCHED, local::LINKED, r#virtual::{Virtual, VirtualReport}};

#[derive(Clone)]
pub(crate) struct Reporter {
	pub(super) local_tx: mpsc::UnboundedSender<UrlBuf>,
	runtime:             Handle,
	virtual_tx:          Arc<OnceLock<mpsc::UnboundedSender<VirtualReport>>>,
}

impl Reporter {
	pub(super) fn new(local_tx: mpsc::UnboundedSender<UrlBuf>) -> Self {
		Self { local_tx, runtime: Handle::current(), virtual_tx: Default::default() }
	}

	fn send_virtual(&self, report: VirtualReport) {
		self
			.virtual_tx
			.get_or_init(|| {
				let _entry = self.runtime.enter();
				Virtual::serve()
			})
			.send(report)
			.ok();
	}

	pub(crate) fn report<'a, I>(&self, urls: I)
	where
		I: IntoIterator,
		I::Item: Into<UrlCow<'a>>,
	{
		for url in urls.into_iter().map(Into::into) {
			if url.is_regular() {
				self.report_local(url);
			} else {
				self.report_virtual(url);
			}
		}
	}

	fn report_local(&self, url: UrlCow) {
		let Some((trail, _)) = url.pair() else { return };

		// Match `Linked::sync`'s lock order to avoid deadlocks.
		let watched = WATCHED.read();

		// FIXME: LINKED should return Url instead of Path
		let linked = LINKED.read();
		let linked = linked.from_dir(trail).map(Url::regular);

		for trail in [trail].into_iter().chain(linked) {
			if watched.contains_url(trail) {
				self.local_tx.send(url.to_owned()).ok();
				self.local_tx.send(trail.to_owned()).ok();
			}

			if url.urn().ext().is_some_and(|e| e == "yazitmp") {
				continue;
			}

			// Virtual caches
			let Some(dir) = watched.find_by_cache(trail.loc()) else { continue };
			let Some(key) = url.name() else { continue };
			self.send_virtual(VirtualReport::Cache(dir, key.to_owned()));
		}
	}

	fn report_virtual(&self, url: UrlCow) {
		let Some((trail, _)) = url.pair() else { return };
		if !WATCHED.read().contains_url(trail) {
			return;
		}

		self.send_virtual(VirtualReport::Url(trail.to_owned()));
		self.send_virtual(VirtualReport::Url(url.into_owned()));
	}
}
