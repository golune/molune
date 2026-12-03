use ratatui_core::layout::Rect;

#[derive(Clone, Copy, Default, Eq, PartialEq)]
pub struct Layout {
	pub current:  Rect,
	pub columns:  u16,
	pub preview:  Rect,
	pub progress: Rect,
}

impl Layout {
	pub(crate) const fn default() -> Self {
		Self { current: Rect::ZERO, columns: 0, preview: Rect::ZERO, progress: Rect::ZERO }
	}

	pub fn list_offset(self, offset: usize, cursor: usize) -> usize {
		offset.max(cursor.saturating_add(1).saturating_sub(self.folder_limit()))
	}

	pub const fn folder_limit(self) -> usize {
		if self.columns == 0 {
			self.current.height as usize
		} else {
			self.current.height as usize / 3 * self.columns as usize
		}
	}
}
