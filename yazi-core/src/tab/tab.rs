use std::borrow::Cow;

use ratatui_core::layout::Rect;
use yazi_binding::position::{Origin, Position};
use yazi_config::{LAYOUT, YAZI};
use yazi_fs::file::File;
use yazi_shared::{id::{Id, Ids}, scope::{Scope, ScopeLike}, url::{UrlBuf, UrlLike}};
use yazi_term::TERM;

use super::{Backstack, Finder, Folder, History, Mode, Preference, Preview, PreviewMut};
use crate::{spot::{Spot, SpotMut}, tab::Selected};

pub struct Tab {
	pub id:      Id,
	pub scope:   Scope,
	pub mode:    Mode,
	pub pref:    Preference,
	pub current: Folder,
	pub parent:  Option<Folder>,

	folder_rule_base: Option<Preference>,

	pub backstack: Backstack,
	pub history:   History,
	pub selected:  Selected,

	pub spot:    Spot,
	pub preview: Preview,
	pub finder:  Option<Finder>,
}

impl Default for Tab {
	fn default() -> Self {
		static IDS: Ids = Ids::new();

		let id = IDS.next();
		let scope = Scope::new(id);

		Self {
			id,
			mode: Default::default(),
			pref: Default::default(),
			current: Default::default(),
			parent: Default::default(),

			folder_rule_base: Default::default(),

			backstack: Default::default(),
			history: Default::default(),
			selected: Default::default(),

			spot: Spot::new(&scope),
			preview: Preview::new(&scope),
			finder: Default::default(),

			scope,
		}
	}
}

impl Tab {
	pub fn base_preference(&self) -> Preference {
		let Some(base) = &self.folder_rule_base else { return self.pref.clone() };
		let mut pref = self.pref.clone();
		let rule = YAZI.mgr.folder_rule(&self.current.url).expect("active folder rule");
		if rule.show_hidden.is_some() {
			pref.show_hidden = base.show_hidden;
		}
		if rule.sort_by.is_some() {
			pref.sort_by = base.sort_by;
		}
		if rule.sort_reverse.is_some() {
			pref.sort_reverse = base.sort_reverse;
		}
		if rule.sort_dir_first.is_some() {
			pref.sort_dir_first = base.sort_dir_first;
		}
		if rule.sort_sensitive.is_some() {
			pref.sort_sensitive = base.sort_sensitive;
		}
		if rule.sort_translit.is_some() {
			pref.sort_translit = base.sort_translit;
		}
		pref
	}

	pub fn apply_folder_rule(&mut self) {
		let rule = YAZI.mgr.folder_rule(&self.current.url);
		self.pref.linemode = self
			.current
			.linemode
			.clone()
			.or_else(|| rule.and_then(|r| r.linemode.as_ref()).map(|mode| mode.clone().into()))
			.unwrap_or_else(|| YAZI.mgr.linemode.load_full());

		let Some(rule) = rule else { return };
		self.folder_rule_base = Some(self.pref.clone());
		self.pref.show_hidden = rule.show_hidden.unwrap_or(self.pref.show_hidden);
		self.pref.sort_by = rule.sort_by.unwrap_or(self.pref.sort_by);
		self.pref.sort_reverse = rule.sort_reverse.unwrap_or(self.pref.sort_reverse);
		self.pref.sort_dir_first = rule.sort_dir_first.unwrap_or(self.pref.sort_dir_first);
		self.pref.sort_sensitive = rule.sort_sensitive.unwrap_or(self.pref.sort_sensitive);
		self.pref.sort_translit = rule.sort_translit.unwrap_or(self.pref.sort_translit);
	}

	pub fn leave_folder_rule(&mut self) {
		if self.folder_rule_base.is_some() {
			self.pref = self.base_preference();
			self.folder_rule_base = None;
		}
	}

	pub fn shutdown(&mut self) {
		self.scope.cancel();
		self.preview_mut().reset();
	}
}

impl Tab {
	// --- Current
	#[inline]
	pub fn cwd(&self) -> &UrlBuf { &self.current.url }

	pub fn name(&self) -> Cow<'_, str> {
		let url = &self.current;
		if !self.pref.name.is_empty() {
			Cow::Borrowed(&self.pref.name)
		} else if let Some(s) = url.name() {
			s.to_string_lossy()
		} else {
			url.loc().to_string_lossy()
		}
	}

	#[inline]
	pub fn hovered(&self) -> Option<&File> { self.current.hovered() }

	#[inline]
	pub fn hovered_url(&self) -> Option<&UrlBuf> { self.current.hovered_url() }

	fn hovered_rect(&self) -> Option<Rect> {
		self.hovered()?;
		let layout = LAYOUT.get();
		let mut rect = layout.current;
		if layout.columns > 0 && layout.folder_limit() > 0 {
			let index = self.current.cursor % layout.folder_limit();
			let columns = layout.columns as usize;
			rect.width /= layout.columns;
			rect.x += (index % columns) as u16 * rect.width;
			rect.y += (index / columns) as u16 * 3 + 1;
		} else {
			let y = self
				.current
				.cursor
				.saturating_sub(layout.list_offset(self.current.offset, self.current.cursor));
			rect.y = rect.y.saturating_sub(1) + y as u16;
		}
		rect.height = 1;
		Some(rect)
	}

	pub(crate) fn hovered_rect_based(&self, pos: Position) -> Rect {
		let area = TERM.dimension().area();
		if let Some(r) = self.hovered_rect() {
			pos.sticky(r, area)
		} else {
			Position::new(Origin::TopCenter, pos.offset).rect(area)
		}
	}

	pub fn selected_or_hovered_files(&self) -> impl Iterator<Item = &File> {
		self.selected.files().chain(self.hovered().filter(|_| self.selected.is_empty()))
	}

	pub fn selected_or_hovered_urls(&self) -> impl Iterator<Item = &UrlBuf> {
		self.selected_or_hovered_files().map(|f| &f.url)
	}

	// --- History
	#[inline]
	pub fn hovered_folder(&self) -> Option<&Folder> {
		self.hovered().filter(|&h| h.is_dir()).and_then(|h| self.history.get(&h.url))
	}

	#[inline]
	pub fn hovered_folder_mut(&mut self) -> Option<&mut Folder> {
		self.current.hovered_mut().filter(|h| h.is_dir()).and_then(|h| self.history.get_mut(&h.url))
	}

	// --- Spot
	#[inline]
	pub fn spot_mut(&mut self) -> SpotMut<'_> { self.into() }

	// --- Preview
	#[inline]
	pub fn preview_mut(&mut self) -> PreviewMut<'_> { self.into() }
}

impl ScopeLike for Tab {
	fn scope(&self) -> &Scope { &self.scope }
}
