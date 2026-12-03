Places = { _id = "places" }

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
	local urls = { table.unpack(rt.mgr.pinned_folders) }
	local project = os.getenv("MOLUNE_PROJECT_ROOT")
	if project and project ~= "" then
		for i, path in ipairs(urls) do
			if path == project then
				table.remove(urls, i)
				break
			end
		end
		table.insert(urls, 1, project)
	end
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

	local pinned_rows = math.max(0, area.h - 2)
	local offset = math.max(0, index - pinned_rows)
	return setmetatable({ _area = area, _urls = urls, _project = project, _index = index, _offset = offset }, { __index = self })
end

function Places:reflow() return { self } end

function Places:redraw()
	local area = self._area
	if area.w == 0 or area.h == 0 then
		return {}
	end

	local lines = { ui.Line(ui.Span(" Places"):style(th.mgr.cwd):bold(false)) }
	for row = 1, area.h - 2 do
		local i = row + self._offset
		local pinned = self._urls[i]
		if not pinned then
			break
		end

		local url = Url(pinned)
		local path = ya.readable_path(pinned)
		local name = pinned == self._project and "Project Root" or path == "~" and "Home" or url.name or path
		local active = i == self._index
		local label = (active and " › " or "   ") .. (icons[name] or "◇") .. " " .. ui.printable(name)
		local line = ui.Line(ui.truncate(label, { max = area.w }))
		lines[#lines + 1] = active and line:style(th.indicator.current) or line
	end
	local elements = { ui.Text(lines):area(area) }
	if area.h >= 2 then
		local trash = ui.Line(ui.truncate("   󰩹 Trash", { max = area.w }))
		elements[#elements + 1] = trash:area(area { y = area.y + area.h - 1, h = 1 })
	end
	return elements
end

function Places:click(event, up)
	if up or not event.is_left or event.y == self._area.y then
		return
	end

	if event.y == self._area.y + self._area.h - 1 then
		return ya.emit("plugin", { "trash" })
	end

	local path = self._urls[event.y - self._area.y + self._offset]
	if not path then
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

function Places:scroll(_, step)
	ya.emit("plugin", { "molune", step < 0 and "pin-prev" or "pin-next" })
end
