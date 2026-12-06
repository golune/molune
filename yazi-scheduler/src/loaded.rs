#[derive(Clone, Copy, Debug, Default)]
pub struct Loaded {
	flags: u32,
	mime_epoch: u64,
}

impl Loaded {
	pub fn mark_missing_mime(&mut self, idx: u8, rev: u16, epoch: u64) -> bool {
		if self.mime_epoch != epoch {
			self.clear(idx, rev);
			self.mime_epoch = epoch;
		}
		self.mark(idx, rev)
	}

	pub fn mark(&mut self, idx: u8, rev: u16) -> bool {
		debug_assert!(idx < 16);

		let (idx, rev) = (1u32 << idx, rev as u32);
		if self.flags >> 16 != rev {
			self.flags = rev << 16;
		} else if self.flags & idx != 0 {
			return false;
		}

		self.flags |= idx;
		true
	}

	pub(crate) fn clear(&mut self, idx: u8, rev: u16) {
		debug_assert!(idx < 16);

		if self.flags >> 16 == rev as u32 {
			self.flags &= !(1u32 << idx);
		}
	}
}


// --- Tests
#[cfg(test)]
mod tests {
	use super::*;

	#[test]
	fn eviction_only_reopens_the_missing_mime_fetch() {
		let mut loaded = Loaded::default();
		assert!(loaded.mark_missing_mime(0, 1, 0));
		assert!(loaded.mark(1, 1));
		assert!(!loaded.mark_missing_mime(0, 1, 0));
		assert!(loaded.mark_missing_mime(0, 1, 1));
		assert!(!loaded.mark_missing_mime(0, 1, 1));
		assert!(!loaded.mark(1, 1));
	}
}
