use std::io::{self, IsTerminal, Read};

use anyhow::{Result, ensure};
use argon2::{Argon2, password_hash::PasswordHasher};
use yazi_macro::outln;
use zeroize::Zeroizing;

pub(crate) struct LockHash;

impl LockHash {
	pub(crate) fn run() -> Result<()> {
		ensure!(!io::stdin().is_terminal(), "Provide the password on stdin through a pipe");
		let mut input = Zeroizing::new(Vec::with_capacity(1026));
		io::stdin().take(1027).read_to_end(&mut input)?;
		let password = input.strip_suffix(b"\n").map_or(&input[..], |p| p.strip_suffix(b"\r").unwrap_or(p));
		ensure!(!password.is_empty() && password.len() <= 1024, "Password must contain 1 to 1024 bytes");
		ensure!(std::str::from_utf8(password)?.chars().all(|c| !c.is_control()),
			"Password must be valid single-line text");

		let hash = Argon2::default().hash_password(password)?;
		outln!("{hash}")?;
		Ok(())
	}
}
