use yazi_config::{LAYOUT, YAZI, plugin::{FetcherMatcher, MAX_FETCHERS}};
use yazi_fs::{Entries, FsHash64, SortBy, file::{File, FileSig}, files::Files};
use yazi_scheduler::{Loaded, fetch::FetchInFetch, preload::PreloadInPreload};

use super::Tasks;
use crate::{mgr::Mimetype, tab::Tab};

impl Tasks {
	pub fn fetch_paged(&self, tab: &Tab, paged: &[File], mimetype: &Mimetype) {
		let fetchers = YAZI.plugin.fetchers.load_full();
		let mut loaded = self.scheduler.fetch.loaded.lock();
		let mut tasks: [(Files, Vec<_>); MAX_FETCHERS as usize] = Default::default();

		for f in paged {
			let hash = FileSig(f).hash_u64();
			let mime = mimetype.get(&f.url);
			for g in FetcherMatcher::new(&fetchers, f, mime.unwrap_or_default()) {
				let entry = loaded.get_or_insert_mut(hash, Loaded::default);
				let scheduled = if mime.is_none() && g.is_mime() {
					entry.mark_missing_mime(g.idx, g.rev, mimetype.epoch())
				} else {
					entry.mark(g.idx, g.rev)
				};
				if scheduled {
					let (targets, hashes) = &mut tasks[g.idx as usize];
					targets.push(f.clone());
					hashes.push(hash);
				}
			}
		}

		drop(loaded);

		for (i, (targets, hashes)) in tasks.into_iter().enumerate() {
			if !targets.is_empty() {
				self.scheduler.fetch_paged(FetchInFetch::hashed(&fetchers[i], targets, hashes).scoped(tab));
			}
		}
	}

	pub fn preload_paged(&self, tab: &Tab, paged: &[File], mimetype: &Mimetype) {
		if LAYOUT.get().preview.is_empty() && !YAZI.tasks.preload_without_preview {
			return;
		}

		let radius = YAZI.preview.preload_radius;
		let cursor = tab.current.cursor;
		let entries = &tab.current.entries;
		let near = cursor.saturating_sub(radius.into())
			..cursor.saturating_add(radius.into()).saturating_add(1).min(entries.len());

		let mut loaded = None;
		for f in paged {
			let mime = mimetype.get(&f.url).unwrap_or_default();
			if !YAZI.preview.allows(f, mime) {
				continue;
			}
			let mut hash = None;
			for p in YAZI.plugin.preloaders.matches(f, mime) {
				if radius != u8::MAX
					&& matches!(p.name.as_str(), "image" | "magick" | "svg" | "video" | "pdf" | "font")
					&& !near.clone().any(|i| i != cursor && entries[i].url == f.url)
				{
					continue;
				}
				let hash = *hash.get_or_insert_with(|| FileSig(f).hash_u64());
				let loaded = loaded.get_or_insert_with(|| self.scheduler.preload.loaded.lock());
				if loaded.get_or_insert_mut(hash, Loaded::default).mark(p.idx, p.rev) {
					self.scheduler.preload_paged(PreloadInPreload::new(p, f, hash, mime).scoped(tab));
				}
			}
		}
	}

	pub fn prework_sorted(&self, targets: &Entries) {
		if targets.sorter().by != SortBy::Size {
			return;
		}

		let targets: Vec<_> = {
			let loading = self.scheduler.size.sizing.read();
			targets
				.iter()
				.filter(|f| {
					let key = f.key();
					f.is_dir()
						&& !key.is_empty()
						&& !targets.sizes.contains_key(&key)
						&& !loading.contains(&f.url)
				})
				.map(|f| &f.url)
				.collect()
		};
		if targets.is_empty() {
			return;
		}

		let mut loading = self.scheduler.size.sizing.write();
		for &target in &targets {
			loading.insert(target.clone());
		}

		self.scheduler.prework_size(targets);
	}
}
