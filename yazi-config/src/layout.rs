use ratatui_core::layout::{Position, Rect};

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

	pub fn file_at(self, x: u16, y: u16, offset: usize, cursor: usize) -> Option<usize> {
		if !self.current.contains(Position { x, y }) {
			return None;
		}

		let row = usize::from(y - self.current.y);
		if self.columns == 0 {
			return Some(self.list_offset(offset, cursor) + row);
		}

		let columns = usize::from(self.columns);
		let width = usize::from(self.current.width) / columns;
		let limit = self.folder_limit();
		if width == 0 || limit == 0 || row % 3 == 2 || row / 3 >= limit / columns {
			return None;
		}

		let col = usize::from(x - self.current.x) / width;
		(col < columns).then(|| cursor / limit * limit + row / 3 * columns + col)
	}

	pub const fn folder_limit(self) -> usize {
		if self.columns == 0 {
			self.current.height as usize
		} else {
			self.current.height as usize / 3 * self.columns as usize
		}
	}
}
