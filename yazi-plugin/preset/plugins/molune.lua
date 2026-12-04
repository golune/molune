local M = {}

local function notify(message) ya.notify { title = "Molune", content = tostring(message), level = "error", timeout = 5 } end

local pins = ya.sync(function()
	local urls, project = Places.urls()
	return urls, tostring(cx.tab.current.cwd), project, Places._labels, Places.recent
end)

local function is_archive(name)
	name = (name or ""):lower()
	return name:sub(-4) == ".zip" or name:sub(-7) == ".tar.gz" or name:sub(-4) == ".tgz"
end

local archive_paths = ya.sync(function()
	local paths = {}
	for _, file in ipairs(cx.tab.selected) do
		paths[#paths + 1] = tostring(file.url.physical)
	end
	local file = cx.tab.current.hovered
	if #paths == 0 and file then
		paths[1] = tostring(file.url.physical)
	end
	return paths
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
	elseif file.url.spec.is_regular and is_archive(file.name) then
		return tostring(file.url.physical)
	elseif file.url.spec.is_regular and file.stat.is_file and file.stat.is_exec then
		ya.emit("shell", { "%h", block = true })
	else
		ya.emit("open", { hovered = true })
	end
end)

local clipboard_files = ya.sync(function()
	local paths = {}
	for _, file in ipairs(cx.yanked) do
		paths[#paths + 1] = tostring(file.url.physical)
	end
	return paths, cx.yanked.is_cut, tostring(cx.tab.current.cwd.physical)
end)

local paste_uncontested = ya.sync(function(_, paths, cut, dest)
	if cx.yanked.is_cut ~= cut or #cx.yanked ~= #paths then
		return false
	end
	for i, file in ipairs(cx.yanked) do
		if tostring(file.url.physical) ~= paths[i] then
			return false
		end
	end

	ya.emit("paste", { target = Url(dest), scope = rt.scope() })
	return true
end)

local refresh_places = ya.sync(function()
	Places._urls = nil
	ui.render()
end)

local hovered = ya.sync(function()
	local file = cx.tab.current.hovered
	return file and tostring(file.url)
end)

local context = ya.sync(function()
	local file = cx.tab.current.hovered
	local source = #cx.yanked == 1 and cx.yanked[1]
	return file and tostring(file.url.physical),
		file and file.name,
		file and file.stat.is_dir,
		file and file.stat.is_file and not file.stat.is_link,
		cx.tab.current.cwd.spec.scheme == "trash",
		#cx.tab.selected,
		#cx.yanked > 0,
		source and source.stat.is_file and not source.stat.is_link and tostring(source.url.physical),
		cx.yanked.is_cut
end)

local clear_cut = ya.sync(function(_, path)
	if cx.yanked.is_cut and #cx.yanked == 1 and tostring(cx.yanked[1].url.physical) == path then
		ya.emit("unyank", {})
	end
end)

local function unchanged(url, before)
	local now = fs.lstat(url)
	return now
		and now.is_file
		and not now.is_link
		and now.dev == before.dev
		and now.ino == before.ino
		and now:hash(true) == before:hash(true)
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
	local action = job.args.action or job.args[1]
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
		self:move_to(action == "move-path", job.scope)
	elseif action == "context" or action == "context-folder" or action == "context-place" then
		self:context_menu(job, action)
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
	elseif action == "places" then
		self:places(job)
	elseif action == "pin-next" or action == "pin-prev" then
		self:cycle(job.scope, action == "pin-next" and 1 or -1)
	elseif action == "open" or action == "activate" then
		local url = open(action == "activate")
		if url then
			require("extract"):extract(Url(url), true, true)
		end
	elseif action == "paste" or action == "paste-image" then
		self:paste(job, action == "paste-image")
	elseif action == "zip" or action == "zip-password" then
		self:compress(archive_paths(), job.scope, "zip", action == "zip-password")
	end
end

function M:context_menu(job, kind)
	local path, name, is_dir, is_file, trash, count, yanked, source, cut = context()
	local title, actions
	if kind == "context-place" then
		local pinned = job.args.path
		if not rt.mgr.edit_places or not pinned or pinned == os.getenv("MOLUNE_PROJECT_ROOT") then
			return
		end
		title = ui.printable(Url(pinned).name or pinned)
		actions = self:place_actions(pinned)
	elseif kind == "context-folder" or not name then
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
			actions[#actions + 1] = { "Paste into folder", "paste-folder", path }
		elseif is_file and source and source ~= path and Url(source).spec.is_regular and Url(path).spec.is_regular then
			actions[#actions + 1] = { "Paste and replace file…", "replace" }
		end
		if is_dir and path and rt.mgr.edit_places and Url(path).spec.is_regular then
			local places = pins()
			local pinned = false
			for _, place in ipairs(places) do
				if place == path then
					pinned = true
					break
				end
			end
			if not pinned then
				actions[#actions + 1] = { "Pin to Places", "edit-place", path, "pin" }
			end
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

	if kind ~= "context-place" and not trash then
		local paths = archive_paths()
		if kind ~= "context-folder" and #paths > 0 then
			local decompress, local_files = true, true
			for _, selected in ipairs(paths) do
				local url = Url(selected)
				local_files = local_files and url.spec.is_regular
				decompress = decompress and is_archive(url.name)
			end
			if local_files then
				if decompress then
					actions[#actions + 1] = { "Decompress", "decompress", paths }
				end
				actions[#actions + 1] = { "Compress to .tar.gz", "compress", paths, "tar.gz" }
				actions[#actions + 1] = { "Compress to .zip", "compress", paths, "zip" }
				actions[#actions + 1] = { "Compress to password-protected .zip…", "compress", paths, "zip", true }
			end
		end
		actions[#actions + 1] = { "Create new - File", "create", 1 }
		actions[#actions + 1] = { "Create new - Folder", "create", 2 }
	end

	local labels = {}
	for i, action in ipairs(actions) do
		labels[i] = action[1]
	end
	local pos = { "center", w = 42, h = math.min(#labels + 2, 18) }
	local x, y = tonumber(job.args.x or job.args[2]), tonumber(job.args.y or job.args[3])
	if x and y then
		pos[1], pos.x, pos.y = "top-left", x, y
	end
	local choice = ya.pick { title = title, items = labels, pos = pos, dismiss_on_outside_click = true }
	if choice then
		local action = actions[choice]
		if action[2] == "decompress" then
			for _, path in ipairs(action[3]) do
				require("extract"):extract(Url(path), true, true)
			end
		elseif action[2] == "compress" then
			self:compress(action[3], job.scope, action[4], action[5])
		elseif action[2] == "create" then
			require("directory"):new(job.scope, action[3])
		elseif action[2] == "edit-place" then
			self:edit_place(action[3], action[4], job.scope)
		elseif action[2] == "paste-folder" then
			self:paste(job, false, action[3])
		elseif action[2] == "replace" then
			self:replace_file(source, path, cut, job.scope)
		elseif action[2] == "checksum" then
			self:checksum(path)
		else
			ya.emit(action[2], action[3] or {})
		end
	end
end

function M:place_actions(path)
	local urls, _, project = pins()
	local actions =
		{ { "Unpin from Places", "edit-place", path, "unpin" }, { "Edit label…", "edit-place", path, "label" } }
	for i, url in ipairs(urls) do
		if path == url then
			if i > 1 and urls[i - 1] ~= project then
				actions[#actions + 1] = { "Move up", "edit-place", path, "up" }
			end
			if i < #urls then
				actions[#actions + 1] = { "Move down", "edit-place", path, "down" }
			end
			break
		end
	end
	return actions
end

function M:edit_place(path, action, scope)
	local values
	if action == "pin" then
		local stat, err = fs.stat(Url(path))
		if not stat or not stat.is_dir then
			return notify(err or "This location is no longer a directory.")
		end
	elseif action == "label" then
		local _, _, _, labels = pins()
		local value, event = ya.input {
			title = "Place label (empty to reset)",
			value = labels[path] or "",
			scope = scope,
			pos = { "top-center", y = 2, w = 50 },
		}
		if event ~= 1 then
			return
		end
		values = { value }
	elseif action == "up" or action == "down" then
		local urls, _, project = pins()
		for i, url in ipairs(urls) do
			if url == path then
				local next = i + (action == "up" and -1 or 1)
				if not urls[next] or urls[next] == project then
					return
				end
				urls[i], urls[next] = urls[next], urls[i]
				values, action = urls, "order"
				break
			end
		end
		if not values then
			return
		end
	end
	local ok, err = rt.mgr.edit_place(path, action, values)
	if ok then
		refresh_places()
	else
		notify(err)
	end
end

function M:places(job)
	local urls, cwd, project, labels, recent = pins()
	local items, actions = {}, {}
	local function add(label, path, action)
		items[#items + 1], actions[#actions + 1] = ui.printable(label), { path, action }
	end
	if rt.mgr.edit_places and Url(cwd).spec.is_regular then
		local pinned = false
		for _, url in ipairs(urls) do
			pinned = pinned or url == cwd
		end
		if not pinned then
			add("Pin current folder", cwd, "pin")
		end
	end
	for _, path in ipairs(urls) do
		add(labels[path] or ya.readable_path(path), path)
	end
	for _, path in ipairs(recent or {}) do
		add("Recent · " .. ya.readable_path(path), path, "open")
	end
	if #items == 0 then
		return notify("No Places configured.")
	end

	local index = ya.pick { title = "Places", items = items, pos = { "center", w = 57, h = math.min(#items + 2, 18) } }
	if not index then
		return
	end
	local path, action = table.unpack(actions[index])
	if action == "pin" then
		return self:edit_place(path, action, job.scope)
	elseif not action and path ~= project and rt.mgr.edit_places then
		local options = self:place_actions(path)
		local choices = { "Open" }
		for _, option in ipairs(options) do
			choices[#choices + 1] = option[1]
		end
		index = ya.pick {
			title = ui.printable(labels[path] or ya.readable_path(path)),
			items = choices,
			pos = { "center", w = 45, h = #choices + 2 },
		}
		if not index then
			return
		elseif index > 1 then
			return self:edit_place(path, options[index - 1][4], job.scope)
		end
	end
	ya.emit("cd", { Url(path), raw = true, scope = job.scope })
end

function M:checksum(path)
	local mode =
		ya.pick { title = "Read SHA checksum", items = { "SHA-256", "SHA-512" }, pos = { "center", w = 36, h = 4 } }
	if not mode then
		return
	end

	local bits = mode == 1 and 256 or 512
	local url = Url(path)
	local digest, err = fs.sha(url, bits)
	if not digest then
		return notify(err)
	end

	if
		ya.confirm {
			title = ui.Line("SHA-" .. bits .. " · " .. ui.printable(url.name or path)),
			body = ui.Text(digest .. "\n\nCopy checksum to clipboard?"):wrap(ui.Wrap.YES),
			pos = { "center", w = 70, h = 9 },
		}
	then
		ya.clipboard(digest)
	end
end

function M:replace_file(source, target, cut, scope, reviewed)
	local from, to = Url(source), Url(target)
	local src, dest = reviewed and reviewed.source or fs.lstat(from), reviewed and reviewed.dest or fs.lstat(to)
	if not src or not src.is_file or src.is_link or not dest or not dest.is_file or dest.is_link then
		return notify("Replacement requires two regular local files.")
	elseif src.dev == dest.dev and src.ino ~= 0 and src.ino == dest.ino then
		return notify("The source and destination are the same file.")
	end

	if
		not reviewed
		and not ya.confirm {
			title = ui.Line("Are you sure you want to overwrite this file?"),
			body = ui.Text(ui.printable(target) .. "\n\nReplace it with " .. ui.printable(source)):wrap(ui.Wrap.YES),
			pos = { "center", w = 68, h = 10 },
		}
	then
		return
	end

	if not unchanged(from, src) or not unchanged(to, dest) then
		return notify("The source or destination changed. Review the files and try again.")
	end

	if cut then
		local moved, err = fs.rename(from, to)
		if moved then
			clear_cut(source)
			ya.emit("refresh", {})
			return true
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
	if not task() or task.destination ~= staged then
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
			return false
		end
	end
	ya.emit("refresh", {})
	return true
end

function M:paste(job, image_only, target)
	local paths, cut, cwd = clipboard_files()
	if image_only or #paths == 0 then
		return require("clipboard").paste_image(Url(target or cwd), job.scope)
	end

	local dest = Url(target or cwd)
	if cut then
		for _, path in ipairs(paths) do
			if dest.spec.scheme == "sftp" or Url(path).spec.scheme == "sftp" then
				return notify("Use Copy and Paste for network transfers.")
			end
		end
	end

	local remaining = self:transfer(paths, dest, cut, job.scope, paste_uncontested)
	if cut and remaining and #remaining == 0 then
		local current, still_cut = clipboard_files()
		if still_cut and #current == #paths then
			for i, path in ipairs(paths) do
				if current[i] ~= path then
					return
				end
			end
			ya.emit("unyank", {})
		end
	end
end

function M:transfer(paths, dest, cut, scope, uncontested)
	local plan, seen, conflicts, changed, planned = {}, {}, {}, 0, 0
	for _, path in ipairs(paths) do
		local from = Url(path)
		local to = from.name and dest:join(from.name)
		if not to or (cut and from.parent == dest) then
			plan[#plan + 1] = { path = path }
		else
			local existing, err = fs.lstat(to)
			if not existing and (not err or err.kind ~= "NotFound") then
				notify(err or "Could not check destination.")
				return
			end

			planned = planned + 1
			local duplicate = seen[tostring(to)]
			seen[tostring(to)] = true
			local source
			if existing and not duplicate and from.spec.is_regular and to.spec.is_regular then
				source = fs.lstat(from)
			end
			plan[#plan + 1] =
				{ path = path, from = from, to = to, existing = existing, duplicate = duplicate, source = source }
			if existing or duplicate then
				changed = changed + 1
				if #conflicts < 4 then
					conflicts[#conflicts + 1] = ui.truncate(ui.printable(from.name), { max = 58 })
				end
			end
		end
	end

	if uncontested and changed == 0 and planned == #paths and not scope:cancelled() then
		if not uncontested(paths, cut, tostring(dest)) then
			notify("The clipboard changed. Run Paste again to review the new files.")
		end
		return
	end

	local choice
	if changed > 0 then
		local title = string.format("%d destination conflict(s) · %s", changed, table.concat(conflicts, ", "))
		choice = ya.pick {
			title = ui.printable(title),
			items = { "Skip conflicts", "Keep both", "Replace existing local regular files", "Cancel entire batch" },
			pos = { "center", w = 65, h = 6 },
		}
		if not choice or choice == 4 then
			return
		end
	end

	local remaining, moved = {}, 0
	for _, item in ipairs(plan) do
		local done
		if not scope:cancelled() and item.to and (not item.existing and not item.duplicate or choice == 2) then
			done = ya.task(cut and "move" or "copy", { from = item.from, to = item.to, scope = scope }):spawn()()
		elseif not scope:cancelled() and choice == 3 and item.source then
			done = self:replace_file(item.path, tostring(item.to), cut, scope, { source = item.source, dest = item.existing })
		end
		if done then
			moved = moved + 1
		else
			remaining[#remaining + 1] = item.path
		end
	end

	ya.notify {
		title = (cut and "Move to " or "Copy to ") .. ui.printable(tostring(dest)),
		content = string.format("%d %s · %d not completed", moved, cut and "moved" or "copied", #remaining),
		level = #remaining == 0 and "info" or "warn",
		timeout = 5,
	}
	return remaining
end

function M:move_to(prompt, scope)
	local cwd, paths, staged = begin_move(prompt)
	if not paths then
		return
	end

	local ok, remaining = pcall(self.commit_move, self, cwd, paths, prompt, staged and paths or nil, scope)
	if not ok then
		notify(remaining)
	end
	if ok then
		finish_move(remaining)
	else
		finish_move(staged and paths or nil)
	end
end

function M:commit_move(cwd, paths, prompt, pending, scope)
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
		if
			not ya.confirm {
				title = ui.Line("Move " .. #paths .. " item(s)?"),
				body = ui.Text(body):wrap(ui.Wrap.YES),
				pos = { "center", w = 68, h = 14 },
			}
		then
			return pending
		end
	end

	local remaining = self:transfer(paths, dest, true, scope)
	if remaining then
		return #remaining > 0 and remaining or nil
	end
	return pending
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

function M:compress(paths, scope, format, encrypted)
	if #paths == 0 then
		return
	end
	local source = Url(paths[1])
	local parent = source.parent
	local names = {}
	for _, path in ipairs(paths) do
		local url = Url(path)
		if not url.spec.is_regular or not url.name or url.parent ~= parent then
			return notify("Select local items in the same folder to compress them together.")
		end
		names[#names + 1] = "./" .. url.name
	end

	local secret = encrypted and password(scope)
	if encrypted and not secret then
		return
	end

	local tmp, err = fs.unique_dir(parent:join(".molune-archive"))
	if not tmp then
		return notify(err)
	end

	local archive = tmp:join("archive." .. format)
	local output, wait_err
	if not encrypted then
		local args = format == "tar.gz" and { "-czf", tostring(archive.path) }
			or { "-cf", tostring(archive.path), "--format", "zip" }
		output, wait_err = Command(format == "tar.gz" and "tar" or "bsdtar")
			:cwd(tostring(parent.path))
			:arg(args)
			:arg({ "--", table.unpack(names) })
			:output()
	end
	if (not output or not output.status.success) and format == "zip" then
		if output then
			fs.remove_file(archive)
		end
		local args = { "a", "-tzip", "-spd", "-bso0" }
		if secret then
			args[#args + 1] = "-mem=AES256"
			args[#args + 1] = "-p"
		end
		args[#args + 1] = "--"
		args[#args + 1] = tostring(archive.path)
		for _, name in ipairs(names) do
			args[#args + 1] = name
		end
		local child, err =
			require("archive").spawn_7z(args, secret and Command.PIPED or Command.NULL, tostring(parent.path))
		if not child then
			fs.remove_dir_all(tmp)
			return notify("Install 7-Zip (7zz or 7z) for ZIP compression: " .. tostring(err))
		end
		if secret then
			local sent = child:write_all(secret .. "\n" .. secret .. "\n")
			if not sent or not child:flush() then
				child:start_kill()
			end
			ya.drop(child:take_stdin())
		end
		output, wait_err = child:wait_with_output()
	end
	if not output or not output.status.success then
		fs.remove_dir_all(tmp)
		return notify(wait_err or (output and output.stderr) or "Could not create the archive.")
	end

	local dest
	do
		local file <close>, reserve_err =
			fs.unique_file(parent:join((#paths == 1 and source.name or parent.name or "Archive") .. "." .. format))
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
