Places = { _id = "places", devices = {} }

local icons = {
	Home = "⌂",
	Desktop = "▣",
	Documents = "▤",
	Downloads = "↓",
	Music = "♪",
	Pictures = "▧",
	Videos = "▷",
}

function Places.urls()
	if Places._urls then
		return Places._urls, Places._project
	end
	local urls, seen, overrides = {}, {}, {}
	local edits, err, labels, order
	if rt.mgr.edit_places then
		edits, err, labels, order = rt.mgr.place_edits()
	end
	if err then
		ya.notify { title = "Places", content = ui.printable(err), level = "warn", timeout = 5 }
	end
	for _, entry in ipairs(edits or {}) do
		overrides[entry[1]] = entry[2]
	end

	local project = os.getenv("MOLUNE_PROJECT_ROOT")
	local function add(path)
		if not seen[path] then
			urls[#urls + 1], seen[path] = path, true
		end
	end
	if project and project ~= "" then
		add(project)
	end
	for _, path in ipairs(rt.mgr.pinned_folders) do
		if overrides[path] ~= false then
			add(path)
		end
	end
	for _, entry in ipairs(edits or {}) do
		if entry[2] then
			add(entry[1])
		end
	end
	if order and #order > 0 then
		local sorted, added = {}, {}
		local function append(path)
			if seen[path] and not added[path] then
				sorted[#sorted + 1], added[path] = path, true
			end
		end
		if project then
			append(project)
		end
		for _, path in ipairs(order) do
			append(path)
		end
		for _, path in ipairs(urls) do
			append(path)
		end
		urls = sorted
	end
	Places._labels = rt.mgr.place_labels
	for path, label in pairs(labels or {}) do
		Places._labels[path] = label
	end
	Places._urls, Places._project = urls, project
	return urls, project
end

function Places:new(area, tab)
	local urls, project = self.urls()
	local index = 0
	local cwd = tostring(tab.current.cwd)
	for i, path in ipairs(urls) do
		if path == cwd then
			index = i
			break
		end
	end

	local devices = rt.mgr.show_devices and area.h >= 6
	local network = rt.mgr.show_network and area.h >= 6
	local recent = Places.recent ~= nil and area.h >= 6
	local device_rows = devices and math.min(#Places.devices, math.max(0, (area.h - 6) // 3)) or 0
	local pinned_rows =
		math.max(0, area.h - 2 - device_rows - (devices and 1 or 0) - (network and 1 or 0) - (recent and 1 or 0))
	local offset = math.min(math.max(0, #urls - pinned_rows), math.max(0, index - pinned_rows))
	return setmetatable({
		_area = area,
		_pins = urls,
		_project = project,
		_index = index,
		_offset = offset,
		_pinned_rows = pinned_rows,
		_devices = devices,
		_device_rows = device_rows,
		_network = network,
		_recent = recent,
	}, { __index = self })
end

function Places:reflow() return { self } end

function Places:redraw()
	local area = self._area
	if area.w == 0 or area.h == 0 then
		return {}
	end

	local function line(label) return ui.Line(ui.truncate(label, { max = area.w })) end
	local function heading(label) return line(label):style(th.mgr.cwd):bold(false) end

	local lines = { heading(" Places") }
	for row = 1, self._pinned_rows do
		local i = row + self._offset
		local pinned = self._pins[i]
		if pinned then
			local url = Url(pinned)
			local path = ya.readable_path(pinned)
			local name = Places._labels[pinned]
				or (pinned == self._project and "Project Root" or path == "~" and "Home" or url.name or path)
			local active = i == self._index
			local entry = line((active and " › " or "   ") .. (icons[name] or "◇") .. " " .. ui.printable(name))
			lines[#lines + 1] = active and entry:style(th.indicator.current) or entry
		else
			lines[#lines + 1] = line("")
		end
	end

	if self._devices then
		lines[#lines + 1] = heading(" Devices ›")
		for i = 1, self._device_rows do
			local dev = Places.devices[i]
			lines[#lines + 1] = line((dev.path and "   ● " or "   ○ ") .. ui.printable(dev.name))
		end
	end
	if self._network then
		lines[#lines + 1] = heading(" Network ›")
	end
	if self._recent then
		lines[#lines + 1] = heading(" Recent ›")
	end
	if area.h >= 2 then
		lines[#lines + 1] = line("   󰩹 Trash")
	end
	return { ui.Text(lines):area(area) }
end

function Places:click(event, up)
	if up or not (event.is_left or event.is_right) then
		return
	end

	local row = event.y - self._area.y
	if row == self._area.h - 1 and row > 0 then
		return ya.emit("plugin", { "trash" })
	elseif row == self._area.h - 2 and self._recent then
		return ya.emit("plugin", { "molune", "places" })
	elseif row == self._area.h - 2 - (self._recent and 1 or 0) and self._network then
		return ya.emit("plugin", { "locations", "network" })
	end

	local device = row - self._pinned_rows - 1
	if self._devices and device == 0 then
		return ya.emit("plugin", { "locations", "devices" })
	elseif self._devices and device > 0 and device <= self._device_rows then
		return ya.emit("plugin", {
			"locations",
			{ action = event.is_right and "manage" or "device", source = Places.devices[device].source },
			scope = rt.scope(),
		})
	elseif row < 1 or row > self._pinned_rows then
		return
	end

	local path = self._pins[row + self._offset]
	if not path then
		return
	end

	if event.is_right then
		if rt.mgr.edit_places and path ~= self._project then
			ya.emit(
				"plugin",
				{ "molune", { action = "context-place", x = event.x, y = event.y, path = path }, scope = rt.scope() }
			)
		end
		return
	end

	local url, scope = Url(path), rt.scope()
	ya.async(function()
		local stat, err = fs.stat(url)
		if stat and stat.is_dir then
			ya.emit("cd", { url, raw = true, scope = scope })
		else
			ya.notify { title = "Places", content = tostring(err or url), level = "warn", timeout = 4 }
		end
	end)
end

function Places:scroll(_, step) ya.emit("plugin", { "molune", step < 0 and "pin-prev" or "pin-next" }) end
