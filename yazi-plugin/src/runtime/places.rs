use std::{fs::File, io::{self, ErrorKind, Read, Write}, path::Path};

use mlua::{Function, IntoLuaMulti, Lua, LuaString, Value};
use serde::{Deserialize, Serialize};
use tempfile::NamedTempFile;
use yazi_config::YAZI;
use yazi_fs::{Xdg, create_owned_dir_blocking};

const LIMIT: usize = 4 * 1024 * 1024;

#[derive(Default, Deserialize, Serialize)]
#[serde(default)]
struct Edits {
	pins:   Vec<(Vec<u8>, bool)>,
	labels: Vec<(Vec<u8>, Vec<u8>)>,
	order:  Vec<Vec<u8>>,
}

fn read(path: &Path) -> io::Result<Edits> {
	let file = match File::open(path) {
		Ok(file) => file,
		Err(e) if e.kind() == ErrorKind::NotFound => return Ok(Edits::default()),
		Err(e) => return Err(e),
	};
	let mut bytes = Vec::new();
	file.take((LIMIT + 1) as u64).read_to_end(&mut bytes)?;
	check_size(bytes.len())?;
	Ok(serde_json::from_slice(&bytes)?)
}

fn check_size(len: usize) -> io::Result<()> {
	if len > LIMIT { Err(io::Error::other("Places edits exceed the 4 MiB limit")) } else { Ok(()) }
}

fn save(edit: impl FnOnce(&mut Edits)) -> io::Result<()> {
	let dir = Xdg::state_dir();
	create_owned_dir_blocking(dir)?;
	let lock = File::options()
		.read(true)
		.write(true)
		.create(true)
		.truncate(false)
		.open(dir.join("places.lock"))?;
	lock.lock()?;

	let edits_path = dir.join("places.json");
	let mut edits = read(&edits_path)?;
	edit(&mut edits);

	let bytes = serde_json::to_vec(&edits)?;
	check_size(bytes.len())?;

	let mut temp = NamedTempFile::new_in(dir)?;
	temp.write_all(&bytes)?;
	temp.flush()?;
	temp.as_file().sync_all()?;
	temp.persist(edits_path)?;
	Ok(())
}

pub(super) fn place_edits(lua: &Lua) -> mlua::Result<Function> {
	lua.create_function(|lua, ()| {
		let entries = if YAZI.mgr.edit_places {
			match read(&Xdg::state_dir().join("places.json")) {
				Ok(entries) => entries,
				Err(e) => return (Value::Nil, e.to_string()).into_lua_multi(lua),
			}
		} else {
			Edits::default()
		};
		let edits = lua.create_table_with_capacity(entries.pins.len(), 0)?;
		for (index, (path, pin)) in entries.pins.into_iter().enumerate() {
			let entry = lua.create_table_with_capacity(2, 0)?;
			entry.raw_set(1, lua.create_string(path)?)?;
			entry.raw_set(2, pin)?;
			edits.raw_set(index + 1, entry)?;
		}
		let labels = lua.create_table_with_capacity(0, entries.labels.len())?;
		for (key, label) in entries.labels {
			labels.raw_set(lua.create_string(key)?, lua.create_string(label)?)?;
		}
		let order = lua.create_table_with_capacity(entries.order.len(), 0)?;
		for (index, path) in entries.order.into_iter().enumerate() {
			order.raw_set(index + 1, lua.create_string(path)?)?;
		}
		(edits, Value::Nil, labels, order).into_lua_multi(lua)
	})
}

pub(super) fn edit_place(lua: &Lua) -> mlua::Result<Function> {
	lua.create_async_function(
		|lua, (path, action, value): (LuaString, LuaString, Value)| async move {
			if !YAZI.mgr.edit_places {
				return (false, "Places editing is disabled").into_lua_multi(&lua);
			}
			let bytes = |s: LuaString| s.as_bytes().to_vec();
			let path = bytes(path);
			let Some(action) = action.to_str().ok() else {
				return (false, "Invalid Places action").into_lua_multi(&lua);
			};
			let action = match &*action {
				"pin" => "pin",
				"unpin" => "unpin",
				"label" => "label",
				"order" => "order",
				_ => return (false, "Invalid Places action").into_lua_multi(&lua),
			};
			let order = if let Value::Table(order) = value {
				order.sequence_values().map(|s| s.map(bytes)).collect::<mlua::Result<Vec<_>>>()?
			} else {
				Vec::new()
			};

			match tokio::task::spawn_blocking(move || {
				save(|edits| match action {
					"pin" | "unpin" => {
						let pin = action == "pin";
						if let Some((_, value)) = edits.pins.iter_mut().find(|(entry, _)| *entry == path) {
							*value = pin;
						} else {
							edits.pins.push((path, pin));
						}
					}
					"label" => {
						edits.labels.retain(|(entry, _)| *entry != path);
						if let Some(label) = order.into_iter().next().filter(|label| !label.is_empty()) {
							edits.labels.push((path, label));
						}
					}
					"order" => edits.order = order,
					_ => {}
				})
			})
			.await
			{
				Ok(Ok(())) => true.into_lua_multi(&lua),
				Ok(Err(e)) => (false, e.to_string()).into_lua_multi(&lua),
				Err(e) => (false, e.to_string()).into_lua_multi(&lua),
			}
		},
	)
}
