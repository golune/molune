use std::collections::BTreeMap;

use anyhow::Result;
use arc_swap::ArcSwap;
use serde::{Deserialize, Deserializer, de};
use yazi_codegen::{DeserializeOver, DeserializeOver2};
use yazi_fs::{SortBy, SortFallback, engine::local, path::{clean_url, expand_url}};
use yazi_shared::url::{UrlBuf, UrlCow, UrlLike};
use yazi_shim::{arc_swap::IntoPointee, cell::SyncCell};

use super::{MgrRatio, MouseEvents};

#[derive(Debug, Deserialize, DeserializeOver, DeserializeOver2)]
pub struct Mgr {
	pub ratio:               SyncCell<MgrRatio>,
	pub edit_places:         bool,
	pub pinned_folders:      Vec<String>,
	pub place_labels:        BTreeMap<String, String>,
	pub recent_places:       u8,
	pub splash:              bool,
	pub show_devices:        bool,
	pub show_network:        bool,
	pub focus_follows_mouse: bool,
	pub lock_hash:           String,
	pub history_files:       usize,
	pub search_backend:      SearchBackend,

	pub confirm_delete:    bool,
	pub confirm_delete_in: BTreeMap<String, bool>,
	pub folder_rules:      BTreeMap<String, FolderRule>,

	// Sorting
	pub sort_by:        SyncCell<SortBy>,
	pub sort_sensitive: SyncCell<bool>,
	pub sort_reverse:   SyncCell<bool>,
	pub sort_dir_first: SyncCell<bool>,
	pub sort_translit:  SyncCell<bool>,
	pub sort_fallback:  SyncCell<SortFallback>,

	// Display
	#[serde(deserialize_with = "deserialize_linemode")]
	pub linemode:     ArcSwap<String>,
	pub show_hidden:  SyncCell<bool>,
	pub show_symlink: SyncCell<bool>,
	pub scrolloff:    SyncCell<u8>,
	pub mouse_events: SyncCell<MouseEvents>,
}

#[derive(Clone, Copy, Debug, Deserialize, serde::Serialize)]
#[serde(rename_all = "kebab-case")]
pub enum SearchBackend {
	Builtin,
	Fzf,
}

#[derive(Debug, Deserialize)]
pub struct FolderRule {
	pub linemode:       Option<String>,
	pub show_hidden:    Option<bool>,
	pub sort_by:        Option<SortBy>,
	pub sort_reverse:   Option<bool>,
	pub sort_dir_first: Option<bool>,
	pub sort_sensitive: Option<bool>,
	pub sort_translit:  Option<bool>,
}

impl Mgr {
	pub fn folder_rule(&self, url: &UrlBuf) -> Option<&FolderRule> {
		self
			.folder_rules
			.iter()
			.find_map(|(path, rule)| Self::folder_url(path).filter(|target| target == url).map(|_| rule))
	}

	pub fn folder_url(path: &str) -> Option<UrlBuf> {
		let url = expand_url(UrlCow::try_from(path).ok()?);
		let url = if url.is_regular() { local::try_absolute(url)? } else { url };
		url.is_absolute().then(|| clean_url(url))
	}
}

fn deserialize_linemode<'de, D>(deserializer: D) -> Result<ArcSwap<String>, D::Error>
where
	D: Deserializer<'de>,
{
	let s = String::deserialize(deserializer)?;
	if s.is_empty() || s.len() > 20 {
		return Err(de::Error::custom("linemode must be between 1 and 20 characters."));
	}

	Ok(s.into_pointee())
}
