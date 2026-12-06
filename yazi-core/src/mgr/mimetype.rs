use std::sync::{Arc, Weak};

use hashbrown::HashMap;
use parking_lot::Mutex;
use yazi_shared::{pool::Symbol, url::{Url, UrlBufCov, UrlCov, UrlLike}};

const GENERATION_BYTES: usize = 1024 * 1024;
type Mimes = HashMap<UrlBufCov, Symbol<str>>;
type OpenMimes = Mutex<HashMap<UrlBufCov, Option<Symbol<str>>>>;

#[derive(Clone, Debug, Default)]
pub struct MimetypeHold(Arc<OpenMimes>);

impl MimetypeHold {
	pub fn get<'a>(&self, url: impl Into<Url<'a>>) -> Option<Symbol<str>> {
		self.0.lock().get(&UrlCov::new(url)).cloned().flatten()
	}
}

#[derive(Default)]
pub struct Mimetype {
	current: Mimes,
	previous: Mimes,
	bytes: usize,
	epoch: u64,
	opens: Vec<Weak<OpenMimes>>,
}

impl Mimetype {
	pub fn get<'a, 'b>(&'a self, url: impl Into<Url<'b>>) -> Option<&'a str> {
		self.find(UrlCov::new(url)).map(Symbol::as_ref)
	}

	pub fn owned<'a>(&self, url: impl Into<Url<'a>>) -> Option<Symbol<str>> {
		self.find(UrlCov::new(url)).cloned()
	}

	fn find(&self, key: UrlCov<'_>) -> Option<&Symbol<str>> {
		self.current.get(&key).or_else(|| self.previous.get(&key))
	}

	pub fn contains<'a>(&self, url: impl Into<Url<'a>>) -> bool { self.get(url).is_some() }

	pub fn epoch(&self) -> u64 { self.epoch }

	pub fn hold<'a>(&mut self, urls: impl IntoIterator<Item = Url<'a>>) -> MimetypeHold {
		let mimes = urls.into_iter().map(|u| (u.into(), self.owned(u))).collect();
		let hold = Arc::new(Mutex::new(mimes));
		self.opens.retain(|open| open.strong_count() != 0);
		self.opens.push(Arc::downgrade(&hold));
		MimetypeHold(hold)
	}

	pub fn extend(&mut self, iter: impl IntoIterator<Item = (UrlBufCov, Symbol<str>)>) {
		self.opens.retain(|open| open.strong_count() != 0);
		for (url, mime) in iter {
			for open in self.opens.iter().filter_map(Weak::upgrade) {
				if let Some(entry) = open.lock().get_mut(&UrlCov::from(&url)) {
					*entry = Some(mime.clone());
				}
			}

			if let Some(entry) = self.current.get_mut(&url) {
				*entry = mime;
				continue;
			}

			// Estimate the owned key and table storage. MIME strings share the symbol pool.
			let cost = url.loc().encoded_bytes().len() + size_of::<(UrlBufCov, Symbol<str>)>() * 2;
			if cost > GENERATION_BYTES {
				continue;
			}
			if self.bytes + cost > GENERATION_BYTES {
				self.previous = std::mem::take(&mut self.current);
				self.bytes = 0;
				self.epoch = self.epoch.wrapping_add(1);
			}
			self.bytes += cost;
			self.previous.remove(&url);
			self.current.insert(url, mime);
		}
	}
}


// --- Tests
#[cfg(test)]
mod tests {
	use std::path::PathBuf;

	use yazi_shared::pool::InternStr;

	use super::*;

	#[test]
	fn evicts_cold_entries_but_keeps_open_request_results() {
		yazi_shared::init_tests();

		let mut cache = Mimetype::default();
		let held: UrlBufCov = PathBuf::from("/held.txt").into();
		let mut expected = "text/plain".intern();
		let snapshot = cache.hold([Url::from(&held)]);
		assert!(snapshot.get(&held).is_none());

		cache.extend([(held.clone(), expected.clone())]);
		assert_eq!(snapshot.get(&held), Some(expected.clone()));

		for i in 0..9_000 {
			let path = format!("/browse/{i}/{}", "a".repeat(512));
			cache.extend([(PathBuf::from(path).into(), expected.clone())]);
		}
		assert!(cache.epoch() >= 2);
		assert!(!cache.contains(&held));
		assert_eq!(snapshot.get(&held), Some(expected));

		expected = "text/markdown".intern();
		cache.extend([(held.clone(), expected.clone())]);
		assert_eq!(snapshot.get(&held), Some(expected));
		assert_eq!(cache.get(&held), Some("text/markdown"));
	}
}
