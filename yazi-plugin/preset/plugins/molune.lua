local M = {}

local function notify(message)
	ya.notify { title = "Molune", content = tostring(message), level = "error", timeout = 5 }
end

local pins = ya.sync(function()
	return Places.urls(), tostring(cx.tab.current.cwd)
end)

local open = ya.sync(function(_, activate)
	local file = cx.tab.current.hovered
	if not file then
		return
	elseif rt.args.chooser_file and os.getenv("YAZI_NVIM_ID") then
		if file.stat.is_dir and #cx.tab.selected == 0 then
			ya.emit("enter", {})
		else
			ya.emit("open", {})
		end
	elseif not activate and not file:is_selected() then
		ya.emit("toggle", { state = "on" })
	elseif rt.args.chooser_file then
		ya.emit("open", {})
	elseif file.stat.is_dir then
		if file:is_selected() then
			ya.emit("toggle", { state = "off" })
		end
		ya.emit("enter", {})
	elseif file.url.spec.is_regular and (file.url.ext or ""):lower() == "zip" then
		return tostring(file.url)
	elseif file.url.spec.is_regular and file.stat.is_file and file.stat.is_exec then
		ya.emit("shell", { "%h", block = true })
	else
		ya.emit("open", { hovered = true })
	end
end)

local paste = ya.sync(function(_, image_only)
	if not image_only and #cx.yanked > 0 then
		ya.emit("paste", {})
	else
		return tostring(cx.tab.current.cwd)
	end
end)

local hovered = ya.sync(function()
	local file = cx.tab.current.hovered
	return file and tostring(file.url)
end)

local context = ya.sync(function()
	local file = cx.tab.current.hovered
	local source = #cx.yanked == 1 and cx.yanked[1]
	return file and tostring(file.url.physical), file and file.name, file and file.stat.is_dir,
		file and file.stat.is_file and not file.stat.is_link, cx.tab.current.cwd.spec.scheme == "trash",
		#cx.tab.selected, #cx.yanked > 0, source and source.stat.is_file and not source.stat.is_link and tostring(source.url.physical), cx.yanked.is_cut
end)

local clear_cut = ya.sync(function(_, path)
	if cx.yanked.is_cut and #cx.yanked == 1 and tostring(cx.yanked[1].url.physical) == path then
		ya.emit("unyank", {})
	end
end)

local function unchanged(url, before)
	local now = fs.lstat(url)
	return now and now.is_file and not now.is_link
		and now.dev == before.dev and now.ino == before.ino and now:hash(true) == before:hash(true)
end


local begin_move = ya.sync(function(state, prompt)
	if state.moving then
		return
	end

	local cwd = tostring(cx.tab.current.cwd.physical)
	if state.pending then
		state.moving = true
		return cwd, state.pending, true
	end

	local paths = {}
	for _, file in ipairs(cx.tab.selected) do
		paths[#paths + 1] = tostring(file.url.physical)
	end
	local file = cx.tab.current.hovered
	if #paths == 0 and file then
		paths[1] = tostring(file.url.physical)
	end
	if #paths == 0 then
		return
	end

	if prompt then
		state.moving = true
		return cwd, paths, false
	end
	state.pending = paths
	ui.render()
end)

local finish_move = ya.sync(function(state, pending)
	state.pending, state.moving = pending, nil
	ui.render()
end)

function M:move_hint()
	return self.pending and string.format(" Move %d · Shift+M here · Esc cancels ", #self.pending) or ""
end

function M:entry(job)
	local action = job.args[1]
	if action == "move" then
		local direction = job.args[2]
		local columns = cx.tab.pref.linemode == "grid" and Current.columns(ui.area("current")) or 0
		local first = cx.tab.current.cursor == 0
		if direction == "left" and columns == 0 then
			ya.emit("leave", {})
		elseif columns > 0 and first and (direction == "up" or direction == "left") then
			ya.emit("leave", {})
		elseif direction == "up" or direction == "down" then
			ya.emit("arrow", { math.max(columns, 1) * (direction == "up" and -1 or 1) })
		elseif direction == "left" then
			ya.emit("arrow", { -1 })
		elseif columns > 0 then
			ya.emit("arrow", { 1 })
		else
			ya.emit("enter", {})
		end
	elseif action == "escape" then
		if self.pending and not self.moving then
			self.pending = nil
			ui.render()
		else
			ya.emit("escape", { parent = true })
		end
	elseif action == "move-to" or action == "move-path" then
		self:move_to(action == "move-path")
	elseif action == "context" or action == "context-folder" then
		self:context_menu(job, action == "context-folder")
	elseif action == "checksum" then
		local path = hovered()
		if path then
			self:checksum(path)
		end
	elseif action == "new" or action == "find" then
		require("directory"):entry(job)
	elseif action == "view" then
		local modes = { "grid", "none", "details", "size", "mtime", "permissions" }
		local choice = ya.pick {
			title = "Listing view",
			items = { "Icon grid", "Compact", "Details · size and modified", "Size", "Modified", "Permissions" },
			pos = { "center", w = 42, h = 8 },
		}
		if choice then
			ya.emit("linemode", { modes[choice], scope = job.scope })
		end
	elseif action == "sort" then
		local choices = {
			{ "Name · A–Z", "alphabetical", false },
			{ "Name · Z–A", "alphabetical", true },
			{ "Name · natural numbers", "natural", false },
			{ "Modified · newest first", "mtime", true },
			{ "Modified · oldest first", "mtime", false },
			{ "Size · largest first", "size", true },
			{ "File extension", "extension", false },
		}
		local labels = {}
		for i, choice in ipairs(choices) do
			labels[i] = choice[1]
		end
		local choice = ya.pick { title = "Sort files", items = labels, pos = { "center", w = 42, h = #labels + 2 } }
		if choice then
			ya.emit("sort", { choices[choice][2], reverse = choices[choice][3], scope = job.scope })
		end
	elseif action == "pin-next" or action == "pin-prev" then
		self:cycle(job.scope, action == "pin-next" and 1 or -1)
	elseif action == "open" or action == "activate" then
		local url = open(action == "activate")
		if url then
			require("extract"):extract(Url(url), true, true)
		end
	elseif action == "paste" or action == "paste-image" then
		local cwd = paste(action == "paste-image")
		if cwd then
			require("clipboard").paste_image(Url(cwd), job.scope)
		end
	elseif action == "zip" or action == "zip-password" then
		self:zip(job.scope, action == "zip-password")
	end
end

function M:context_menu(job, folder)
	local path, name, is_dir, is_file, trash, count, yanked, source, cut = context()
	local title, actions
	if folder or not name then
		title = "Current folder"
		actions = { { "Paste into this folder", "plugin", { "molune", "paste" } } }
	elseif trash then
		title = ui.printable(name)
		actions = {
			{ "Restore to original location", "plugin", { "trash", "restore" } },
			{ "Inspect", "spot" },
			{ "Delete permanently…", "remove", { permanently = true, confirm = true } },
		}
	else
		title = count > 1 and string.format("%d selected items", count) or ui.printable(name)
		actions = {
			{ "Open", "plugin", { "molune", "activate" } },
			{ "Copy", "yank" },
			{ "Cut", "yank", { cut = true } },
		}
		if is_dir and yanked then
			actions[#actions + 1] = { "Paste into folder", "paste", { target = Url(path) } }
		elseif is_file and source and source ~= path and Url(source).spec.is_regular and Url(path).spec.is_regular then
			actions[#actions + 1] = { "Paste and replace file…", "replace" }
		end
		if is_file then
			actions[#actions + 1] = { "Read SHA checksum…", "checksum" }
		end
		actions[#actions + 1] = { "Rename", "rename", { cursor = "before_ext" } }
		actions[#actions + 1] = { "Copy path", "copy", { "path" } }
		actions[#actions + 1] = { "Inspect", "spot" }
		actions[#actions + 1] = { "Move to Trash…", "remove", { confirm = true } }
		actions[#actions + 1] = { "Delete permanently…", "remove", { permanently = true, confirm = true } }
	end

	local labels = {}
	for i, action in ipairs(actions) do
		labels[i] = action[1]
	end
	local pos = { "center", w = 42, h = #labels + 2 }
	local x, y = tonumber(job.args[2]), tonumber(job.args[3])
	if x and y then
		pos[1], pos.x, pos.y = "top-left", x, y
	end
	local choice = ya.pick { title = title, items = labels, pos = pos, dismiss_on_outside_click = true }
	if choice then
		local action = actions[choice]
		if action[2] == "replace" then
			self:replace_file(source, path, cut, job.scope)
		elseif action[2] == "checksum" then
			self:checksum(path)
		else
			ya.emit(action[2], action[3] or {})
		end
	end
end

function M:checksum(path)
	local mode = ya.pick { title = "Read SHA checksum", items = { "SHA-256", "SHA-512" },
		pos = { "center", w = 36, h = 4 } }
	if not mode then
		return
	end

	local bits = mode == 1 and 256 or 512
	local url = Url(path)
	local digest, err = fs.sha(url, bits)
	if not digest then
		return notify(err)
	end

	if ya.confirm {
		title = ui.Line("SHA-" .. bits .. " · " .. ui.printable(url.name or path)),
		body = ui.Text(digest .. "\n\nCopy checksum to clipboard?"):wrap(ui.Wrap.YES),
		pos = { "center", w = 70, h = 9 },
	} then
		ya.clipboard(digest)
	end
end

function M:replace_file(source, target, cut, scope)
	local from, to = Url(source), Url(target)
	local src, dest = fs.lstat(from), fs.lstat(to)
	if not src or not src.is_file or src.is_link or not dest or not dest.is_file or dest.is_link then
		return notify("Replacement requires two regular local files.")
	elseif src.dev == dest.dev and src.ino ~= 0 and src.ino == dest.ino then
		return notify("The source and destination are the same file.")
	end

	if not ya.confirm {
		title = ui.Line("Are you sure you want to overwrite this file?"),
		body = ui.Text(ui.printable(target) .. "\n\nReplace it with " .. ui.printable(source)):wrap(ui.Wrap.YES),
		pos = { "center", w = 68, h = 10 },
	} then
		return
	end

	if not unchanged(from, src) or not unchanged(to, dest) then
		return notify("The source or destination changed. Review the files and try again.")
	end

	if cut then
		local moved, err = fs.rename(from, to)
		if moved then
			clear_cut(source)
			return ya.emit("refresh", {})
		elseif err.kind ~= "CrossesDevices" then
			return notify(err)
		end
	end

	local staging, err = fs.unique_dir(to.parent:join(".molune-replace"))
	if not staging then
		return notify(err)
	end

	local staged = staging:join("content")
	local task = ya.task("copy", { from = ya.clone(from), to = ya.clone(staged), scope = scope }):spawn()
	if not task() then
		fs.remove_dir_all(staging)
		return notify("Copy failed. The original file was preserved.")
	elseif not unchanged(from, src) or not unchanged(to, dest) then
		fs.remove_dir_all(staging)
		return notify("A file changed during the copy. The destination was preserved.")
	end

	local moved, replace_err = fs.rename(staged, to)
	fs.remove_dir_all(staging)
	if not moved then
		return notify(replace_err)
	elseif cut then
		local removed, remove_err
		if unchanged(from, src) then
			removed, remove_err = fs.remove_file(from)
		end
		if removed then
			clear_cut(source)
		else
			notify(remove_err or "The destination was replaced, but the source was kept because it changed.")
		end
	end
	ya.emit("refresh", {})
end

function M:move_to(prompt)
	local cwd, paths, staged = begin_move(prompt)
	if not paths then
		return
	end

	local ok, remaining = pcall(self.commit_move, self, cwd, paths, prompt, staged and paths or nil)
	if not ok then
		notify(remaining)
	end
	if ok then
		finish_move(remaining)
	else
		finish_move(staged and paths or nil)
	end
end

function M:commit_move(cwd, paths, prompt, pending)
	local dest = Url(cwd)
	if prompt then
		local value, event = ya.input { title = "Move to folder", pos = { "top-center", y = 2, w = 56 } }
		if event ~= 1 or value == "" then
			return pending
		end
		dest = fs.expand_url(value)
		if dest.spec.is_regular and not dest.is_absolute then
			dest = Url(cwd):join(dest.path)
		end
	end
	dest = fs.clean_url(dest)
	if dest.spec.scheme == "sftp" then
		notify("Use Copy and Paste for network transfers.")
		return pending
	end
	for _, path in ipairs(paths) do
		if Url(path).spec.scheme == "sftp" then
			notify("Use Copy and Paste for network transfers.")
			return pending
		end
	end

	local stat, err = fs.stat(dest)
	if not stat or not stat.is_dir then
		notify(err or "The destination must be a folder.")
		return pending
	end

	if prompt then
		local names = {}
		for i = 1, math.min(#paths, 5) do
			names[i] = ui.printable(Url(paths[i]).name or paths[i])
		end
		if #paths > #names then
			names[#names + 1] = string.format("and %d more", #paths - #names)
		end
		local body = "Destination: " .. ui.printable(tostring(dest)) .. "\n\n" .. table.concat(names, "\n")
		if not ya.confirm {
			title = ui.Line("Move " .. #paths .. " item(s)?"),
			body = ui.Text(body):wrap(ui.Wrap.YES),
			pos = { "center", w = 68, h = 14 },
		} then
			return pending
		end
	end

	local remaining, moved = {}, 0
	for _, path in ipairs(paths) do
		local from = Url(path)
		if from.parent ~= dest and from.name and ya.task("move", { from = from, to = dest:join(from.name) }):spawn()() then
			moved = moved + 1
		else
			remaining[#remaining + 1] = path
		end
	end
	ya.notify {
		title = "Move to " .. ui.printable(tostring(dest)),
		content = string.format("%d moved · %d not moved", moved, #remaining),
		level = #remaining == 0 and "info" or "warn",
		timeout = 5,
	}
	return #remaining > 0 and remaining or nil
end

function M:cycle(scope, step)
	local urls, cwd = pins()
	local start = step > 0 and 0 or 1
	for i, url in ipairs(urls) do
		if url == cwd then
			start = i
			break
		end
	end

	for i = 1, #urls do
		local url = Url(urls[(start + i * step - 1) % #urls + 1])
		local stat = fs.stat(url)
		if stat and stat.is_dir then
			return ya.emit("cd", { url, raw = true, scope = scope })
		end
	end
end

local function password(scope)
	local function prompt(title)
		return ya.input { title = title, pos = { "top-center", y = 2, w = 50 }, obscure = true, scope = scope }
	end

	local first, event = prompt("ZIP password")
	if event ~= 1 then
		return
	elseif first == "" or first:find("[%z\r\n]") then
		return notify("Enter a nonempty, single-line password.")
	end

	local second, confirmed = prompt("Confirm ZIP password")
	if confirmed ~= 1 then
		return
	elseif first ~= second then
		return notify("Passwords do not match.")
	end
	return first
end

function M:zip(scope, encrypted)
	local path = hovered()
	if not path then
		return
	end

	local source = Url(path)
	if not source.spec.is_regular then
		return notify("ZIP creation requires a local file or folder.")
	end

	local secret = encrypted and password(scope)
	if encrypted and not secret then
		return
	end

	local parent = source.parent
	local tmp, err = fs.unique_dir(parent:join(".molune-zip"))
	if not tmp then
		return notify(err)
	end

	local archive = tmp:join("archive.zip")
	local args = { "a", "-tzip", "-spd", "-bso0" }
	if secret then
		args[#args + 1] = "-mem=AES256"
		args[#args + 1] = "-p"
	end
	args[#args + 1] = "--"
	args[#args + 1] = tostring(archive.path)
	args[#args + 1] = tostring(source.path)

	local child, spawn_err = require("archive").spawn_7z(args, secret and Command.PIPED or Command.NULL)
	if not child then
		fs.remove_dir_all(tmp)
		return notify("Could not start 7zz or 7z: " .. tostring(spawn_err))
	end

	local sent, send_err = true, nil
	if secret then
		sent, send_err = child:write_all(secret .. "\n" .. secret .. "\n")
		if sent then
			sent, send_err = child:flush()
		end
		if not sent then
			child:start_kill()
		end
	end

	local output, wait_err = child:wait_with_output()
	if not sent or not output or not output.status.success then
		fs.remove_dir_all(tmp)
		return notify(send_err or wait_err or "7-Zip could not create the archive.")
	end

	local dest
	do
		local file <close>, reserve_err = fs.unique_file(parent:join(source.name .. ".zip"))
		if not file then
			fs.remove_dir_all(tmp)
			return notify(reserve_err)
		end
		dest = file.url
	end

	local moved, move_err = fs.rename(archive, dest)
	if not moved then
		fs.remove_file(dest)
		notify(move_err)
	end
	fs.remove_dir_all(tmp)
end

return M
