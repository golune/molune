use std::{fs::{File, Metadata}, io, os::unix::fs::MetadataExt, path::{Path, PathBuf}};

use rustix::fs::{AtFlags, FileType, RenameFlags, Stat, renameat_with, statat};

type Fingerprint = (u64, u64, i64, i64, u64);

pub struct RenameUndo {
	original: PathBuf,
	current:  PathBuf,
	parent:   (u64, u64),
	file:     Option<Fingerprint>,
}

impl RenameUndo {
	pub async fn rename(original: &Path, current: &Path) -> io::Result<Option<Self>> {
		let (original, current) = (original.to_owned(), current.to_owned());
		tokio::task::spawn_blocking(move || {
			let Some(parent) = original.parent().filter(|p| Some(*p) == current.parent()) else {
				return Ok(None);
			};
			let (Some(from), Some(to)) = (original.file_name(), current.file_name()) else {
				return Ok(None);
			};
			let Ok(dir) = File::open(parent) else {
				return Ok(None);
			};
			let Ok(before) = statat(&dir, from, AtFlags::SYMLINK_NOFOLLOW) else {
				return Ok(None);
			};
			if !FileType::from_raw_mode(before.st_mode).is_file() {
				return Ok(None);
			}

			let parent = Self::identity(&dir.metadata()?);
			match renameat_with(&dir, from, &dir, to, RenameFlags::NOREPLACE) {
				Ok(()) => {}
				Err(e)
					if matches!(
						e,
						rustix::io::Errno::NOSYS | rustix::io::Errno::INVAL | rustix::io::Errno::NOTSUP
					) =>
				{
					return Ok(None);
				}
				Err(e) => return Err(e.into()),
			}

			// The rename already succeeded even if the entry vanished before inspection.
			let file = statat(&dir, to, AtFlags::SYMLINK_NOFOLLOW)
				.ok()
				.filter(|m| m.st_dev == before.st_dev && m.st_ino == before.st_ino && m.st_ino != 0)
				.map(Self::fingerprint);
			Ok(Some(Self { original, current, parent, file }))
		})
		.await?
	}

	pub fn recordable(&self) -> bool { self.file.is_some() }

	pub fn restore(&self) -> io::Result<()> {
		let dir = File::open(self.original.parent().expect("recorded parent"))?;
		let from = self.current.file_name().expect("recorded current name");
		let to = self.original.file_name().expect("recorded original name");
		if Self::identity(&dir.metadata()?) != self.parent {
			return Err(io::Error::other("The original parent directory changed"));
		}

		let stat = statat(&dir, from, AtFlags::SYMLINK_NOFOLLOW)?;
		if self.file != Some(Self::fingerprint(stat)) {
			return Err(io::Error::other("The renamed file changed"));
		}

		Ok(renameat_with(&dir, from, &dir, to, RenameFlags::NOREPLACE)?)
	}

	pub fn original(&self) -> &Path { &self.original }

	fn identity(m: &Metadata) -> (u64, u64) { (m.dev(), m.ino()) }

	fn fingerprint(stat: Stat) -> Fingerprint {
		(
			stat.st_dev as u64,
			stat.st_ino as u64,
			stat.st_ctime as i64,
			stat.st_ctime_nsec as i64,
			stat.st_size as u64,
		)
	}
}
