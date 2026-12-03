use std::{env, io::ErrorKind, path::PathBuf, sync::{LazyLock, OnceLock}};

use yazi_shim::Uzers;

static PROFILE: OnceLock<&str> = OnceLock::new();

pub struct Xdg;

impl Xdg {
	pub fn init_profile(default: &'static str) {
		PROFILE.set(default).expect("The XDG profile must be initialized once");
	}

	fn profile() -> &'static str {
		match env::var_os("MOLUNE_PROFILE").as_deref() {
			Some(v) if v == "1" => "molune",
			Some(v) if v == "0" => "yazi",
			_ => PROFILE.get().copied().unwrap_or("yazi"),
		}
	}

	pub(super) fn load() {
		Self::config_dir();
		Self::asset_dir();
		Self::state_dir();
		Self::runtime_dir();
		Self::temp_dir();
	}

	pub fn config_dir() -> &'static PathBuf {
		static DIR: LazyLock<PathBuf> = LazyLock::new(Xdg::load_config_dir);
		&DIR
	}

	pub fn settings_path() -> PathBuf {
		let dir = Self::config_dir();
		let legacy = dir.join("yazi.toml");
		if Self::profile() != "molune" {
			return legacy;
		}

		let primary = dir.join("molune.toml");
		if primary.symlink_metadata().is_err_and(|e| e.kind() == ErrorKind::NotFound)
			&& legacy.symlink_metadata().is_ok()
		{
			legacy
		} else {
			primary
		}
	}

	fn load_config_dir() -> PathBuf {
		let override_var = if Self::profile() == "molune" { "MOLUNE_CONFIG_HOME" } else { "YAZI_CONFIG_HOME" };
		if let Some(p) = env::var_os(override_var).map(PathBuf::from)
			&& p.is_absolute()
		{
			return p;
		}

		#[cfg(windows)]
		{
			dirs::config_dir().map(|p| p.join(Self::profile()).join("config")).expect("Failed to get config directory")
		}
		#[cfg(unix)]
		{
			env::var_os("XDG_CONFIG_HOME")
				.map(PathBuf::from)
				.filter(|p| p.is_absolute())
				.map(|p| p.join(Self::profile()))
				.or_else(|| dirs::home_dir().map(|h| h.join(".config").join(Self::profile())))
				.expect("Failed to get config directory")
		}
	}

	pub fn asset_dir() -> &'static PathBuf {
		static DIR: LazyLock<PathBuf> = LazyLock::new(Xdg::load_asset_dir);
		&DIR
	}

	fn load_asset_dir() -> PathBuf {
		#[cfg(windows)]
		{
			dirs::cache_dir().map(|p| p.join(Self::profile())).expect("Failed to get asset directory")
		}
		#[cfg(unix)]
		{
			env::var_os("XDG_CACHE_HOME")
				.map(PathBuf::from)
				.filter(|p| p.is_absolute())
				.map(|p| p.join(Self::profile()))
				.or_else(|| dirs::home_dir().map(|h| h.join(".cache").join(Self::profile())))
				.expect("Failed to get asset directory")
		}
	}

	pub fn state_dir() -> &'static PathBuf {
		static DIR: LazyLock<PathBuf> = LazyLock::new(Xdg::load_state_dir);
		&DIR
	}

	fn load_state_dir() -> PathBuf {
		#[cfg(windows)]
		{
			dirs::data_dir().map(|p| p.join(Self::profile()).join("state")).expect("Failed to get state directory")
		}
		#[cfg(unix)]
		{
			env::var_os("XDG_STATE_HOME")
				.map(PathBuf::from)
				.filter(|p| p.is_absolute())
				.map(|p| p.join(Self::profile()))
				.or_else(|| dirs::home_dir().map(|h| h.join(".local/state").join(Self::profile())))
				.expect("Failed to get state directory")
		}
	}

	pub fn runtime_dir() -> &'static PathBuf {
		static DIR: LazyLock<PathBuf> = LazyLock::new(Xdg::load_runtime_dir);
		&DIR
	}

	fn load_runtime_dir() -> PathBuf {
		let mut p = env::var_os("XDG_RUNTIME_DIR")
			.map(PathBuf::from)
			.filter(|p| p.is_absolute())
			.unwrap_or_else(env::temp_dir);

		p.push(format!("{}+{}", Self::profile(), Uzers::uid_or_zero()));
		p
	}

	pub fn temp_dir() -> &'static PathBuf {
		static DIR: LazyLock<PathBuf> = LazyLock::new(Xdg::load_temp_dir);
		&DIR
	}

	fn load_temp_dir() -> PathBuf {
		let mut p = env::temp_dir();
		assert!(p.is_absolute(), "Temporary directory path is not absolute");

		p.push(format!("{}-{}", Self::profile(), Uzers::uid_or_zero()));
		p
	}
}
