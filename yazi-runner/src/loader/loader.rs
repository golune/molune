use std::{borrow::Cow, sync::Arc};

use anyhow::{Context, Result, bail, ensure};
use hashbrown::HashMap;
use mlua::{ExternalError, Lua, Table, chunk::ChunkMode};
use parking_lot::RwLock;
use yazi_fs::{Xdg, engine::local::Local};
use yazi_macro::plugin_preset as preset;
use yazi_shim::{CompactString, bytes::BytesExt, cell::RoCell, log::LOG_LEVEL};

use super::Chunk;

pub static LOADER: RoCell<Loader> = RoCell::new();

#[derive(Default)]
pub struct Loader {
	cache: RwLock<HashMap<CompactString, Arc<Chunk>>>,
}

impl Loader {
	pub fn cached(&self, name: &str) -> Option<Arc<Chunk>> {
		let name = name.strip_suffix(".main").unwrap_or(name);
		if let Some(chunk) = self.cache.read().get(name) {
			return Some(Arc::clone(chunk));
		}

		let chunk = Arc::new(Self::preset(name)?);
		Some(Arc::clone(self.cache.write().entry(name.into()).or_insert(chunk)))
	}

	fn preset(name: &str) -> Option<Chunk> {
		Some(match name {
			"archive" => preset!("plugins/archive").into(),
			"clipboard" => preset!("plugins/clipboard").into(),
			"code" => preset!("plugins/code").into(),
			"dds" => preset!("plugins/dds").into(),
			"directory" => preset!("plugins/directory").into(),
			"dnd" => preset!("plugins/dnd").into(),
			"empty" => preset!("plugins/empty").into(),
			"error" => preset!("plugins/error").into(),
			"extract" => preset!("plugins/extract").into(),
			"fd" => preset!("plugins/fd").into(),
			"file" => preset!("plugins/file").into(),
			"folder" => preset!("plugins/folder").into(),
			"font" => preset!("plugins/font").into(),
			"fzf" => preset!("plugins/fzf").into(),
			"go" => preset!("plugins/go").into(),
			"image" => preset!("plugins/image").into(),
			"init" => preset!("plugins/init").into(),
			"json" => preset!("plugins/json").into(),
			"locations" => preset!("plugins/locations").into(),
			"magick" => preset!("plugins/magick").into(),
			"mime" => preset!("plugins/mime").into(),
			"mime.dir" => preset!("plugins/mime-dir").into(),
			"mime.local" => preset!("plugins/mime-local").into(),
			"mime.remote" => preset!("plugins/mime-remote").into(),
			"mime.trash" => preset!("plugins/mime-trash").into(),
			"molune" => preset!("plugins/molune").into(),
			"split" => preset!("plugins/split").into(),
			"overwrite" => preset!("plugins/overwrite").into(),
			"multi" => preset!("plugins/multi").into(),
			"noop" => preset!("plugins/noop").into(),
			"pdf" => preset!("plugins/pdf").into(),
			"place" => preset!("plugins/place").into(),
			"rg" => preset!("plugins/rg").into(),
			"search" => preset!("plugins/search").into(),
			"session" => preset!("plugins/session").into(),
			"svg" => preset!("plugins/svg").into(),
			"trash" => preset!("plugins/trash").into(),
			"vfs" => preset!("plugins/vfs").into(),
			"video" => preset!("plugins/video").into(),
			"zoxide" => preset!("plugins/zoxide").into(),
			"app" | "backdrop" | "current" | "entity" | "header" | "linemode" | "marker" | "markers"
			| "modal" | "parent" | "preview" | "progress" | "rail" | "rails" | "root" | "status"
			| "tab" | "tabs" | "tasks" | "tip" | "history" | "inline" | "none" | "null" | "sftp"
			| "undo" => [][..].into(),
			_ => return None,
		})
	}
}

impl Loader {
	pub async fn ensure<F, T>(&self, name: &str, f: F) -> Result<T>
	where
		F: FnOnce(&Chunk) -> T,
	{
		let (full, plugin, entry) = Self::explode_name_parts(name)?;
		if let Some(c) = self.cached(full) {
			return Self::compatible_or_error(full, &c).map(|_| f(&c));
		}

		let p = Xdg::config_dir().join(format!("plugins/{plugin}.yazi/{entry}.lua"));
		let chunk = Local::regular(&p)
			.read()
			.await
			.with_context(|| format!("Failed to load plugin from {p:?}"))?
			.into();

		let result = Self::compatible_or_error(full, &chunk);
		let inspect = f(&chunk);

		self.cache.write().entry(full.into()).or_insert_with(|| Arc::new(chunk));
		result.map(|_| inspect)
	}

	pub(crate) async fn load(&self, lua: &Lua, name: &str) -> mlua::Result<Table> {
		let (name, ..) = Self::explode_name_parts(name)?;

		let loaded: Table = lua.globals().raw_get::<Table>("package")?.raw_get("loaded")?;
		if let Ok(t) = loaded.raw_get(name) {
			return Ok(t);
		}

		let t = self.load_new(lua, name).await?;
		t.raw_set("_id", lua.create_string(name)?)?;

		loaded.raw_set(name, t.clone())?;
		Ok(t)
	}

	async fn load_new(&self, lua: &Lua, name: &str) -> mlua::Result<Table> {
		let Some(chunk) = self.cached(name) else {
			return Err(format!("Plugin `{name}` not found").into_lua_err());
		};
		let f = lua.load(&*chunk).set_name(name).into_function()?;

		if chunk.mode != ChunkMode::Binary {
			let bytes = Cow::Owned(f.dump(LOG_LEVEL.get().is_none()));
			if let Some(cached) = self.cache.write().get_mut(name)
				&& Arc::ptr_eq(cached, &chunk)
			{
				*cached = Arc::new(Chunk {
					mode: ChunkMode::Binary,
					bytes,
					since: chunk.since.clone(),
					sync_peek: chunk.sync_peek,
					sync_entry: chunk.sync_entry,
				});
			}
		}
		f.call_async(()).await
	}

	pub fn load_chunk(&self, lua: &Lua, name: &str, chunk: &Chunk) -> mlua::Result<Table> {
		let (name, ..) = Self::explode_name_parts(name)?;

		let loaded: Table = lua.globals().raw_get::<Table>("package")?.raw_get("loaded")?;
		if let Ok(t) = loaded.raw_get(name) {
			return Ok(t);
		}

		let t: Table = lua.load(chunk).set_name(name).call(())?;
		t.raw_set("_id", lua.create_string(name)?)?;

		loaded.raw_set(name, t.clone())?;
		Ok(t)
	}

	pub fn try_load(&self, lua: &Lua, name: &str) -> mlua::Result<Table> {
		let (name, ..) = Self::explode_name_parts(name)?;
		lua.globals().raw_get::<Table>("package")?.raw_get::<Table>("loaded")?.raw_get(name)
	}

	pub fn compatible_or_error(name: &str, chunk: &Chunk) -> Result<()> {
		if chunk.compatible() {
			return Ok(());
		}

		bail!(
			"Plugin `{name}` requires at least Yazi {}, but your current version is Yazi {}.",
			chunk.since,
			yazi_version::version_long()
		);
	}

	fn explode_name_parts(name: &str) -> anyhow::Result<(&str, &str, &str)> {
		let name = name.strip_suffix(".main").unwrap_or(name);
		let (plugin, entry) =
			if let Some((a, b)) = name.split_once(".") { (a, b) } else { (name, "main") };

		ensure!(plugin.as_bytes().kebab_cased(), "Plugin name `{plugin}` must be in kebab-case");
		ensure!(entry.as_bytes().kebab_cased(), "Entry name `{entry}` must be in kebab-case");
		Ok((name, plugin, entry))
	}
}
