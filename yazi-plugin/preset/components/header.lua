Header = {
	-- TODO: remove these two constants
	LEFT = 0,
	RIGHT = 1,

	_id = "header",
	_inc = 1000,
	_left = {
		{ "cwd", id = 1, order = 1000 },
	},
	_right = {
		{ "count", id = 1, order = 1000 },
		{ "flags", id = 3, order = 1500 },
		{ "view", id = 2, order = 2000 },
		{ "split", id = 5, order = 2500 },
		{ "create", id = 4, order = 3000 },
	},
}

function Header:new(area, tab)
	return setmetatable({
		_area = area,
		_tab = tab,
		_current = tab.current,
	}, { __index = self })
end

function Header:crumbs(width)
	local crumbs, used = {}, 0
	local url = self._current.cwd
	while url and width > 0 do
		local name = ui.printable(url.name or tostring(url))
		local remaining = width - used - (#crumbs > 0 and 3 or 0)
		if remaining <= 0 or (#crumbs > 0 and ui.width(name) > remaining) then
			break
		end
		name = ui.truncate(name, { max = remaining, rtl = true })
		table.insert(crumbs, 1, { name = name, path = tostring(url) })
		used = used + ui.width(name) + (#crumbs > 1 and 3 or 0)
		url = url.parent
	end
	return crumbs
end

function Header:cwd()
	local max = self._area.w - self._right_width
	if max <= 0 then
		return ""
	end
	if max < 14 then
		return ui.Span(ui.truncate(ui.printable(tostring(self._current.cwd)), { max = max, rtl = true })):style(th.mgr.cwd)
	end

	local line = { ui.Span(" ‹  ›  ↑  "):style(th.mgr.cwd) }
	local crumbs = self:crumbs(max - 10)
	for i, crumb in ipairs(crumbs) do
		if i > 1 then
			line[#line + 1] = " › "
		end
		local span = ui.Span(crumb.name):style(th.mgr.cwd)
		line[#line + 1] = i == #crumbs and span:bold(false) or span
	end
	return ui.Line(line)
end

function Header:flags()
	local cwd = self._current.cwd
	local data = cwd.spec.is_view and cwd.spec.data
	local filter = self._current.files.filter
	local finder = self._tab.finder

	local t = {}
	if type(data) == "table" then
		t[#t + 1] = string.format("search: %s", data[1])
	end
	if filter then
		t[#t + 1] = string.format("filter: %s", filter)
	end
	if finder then
		t[#t + 1] = string.format("find: %s", finder)
	end
	return #t == 0 and "" or " (" .. table.concat(t, ", ") .. ")"
end

function Header:view()
	if self._area.w < 32 then
		return ""
	end
	local mode = self._tab.pref.linemode
	local label = ({
		grid = "Icons",
		none = "Compact",
		details = "Details",
		size = "Size",
		mtime = "Modified",
		permissions = "Permissions",
	})[mode]
	return ui.Span(" " .. (label or "View") .. " ▾ "):style(th.mgr.cwd)
end

local split_available = os.getenv("TMUX_PANE") ~= nil

function Header:split() return split_available and not rt.args.chooser_file and self._area.w >= 35 and " Split " or "" end

function Header:create() return ui.Span(" (+) "):style(th.mgr.cwd) end

function Header:count()
	local selected = #self._tab.selected
	local yanked = selected > 0 and 0 or #cx.yanked

	local span
	if selected > 0 then
		span = ui.Span(" " .. selected .. " "):style(th.mgr.count_selected)
	elseif yanked <= 0 then
		return ""
	elseif cx.yanked.is_cut then
		span = ui.Span(" " .. yanked .. " "):style(th.mgr.count_cut)
	else
		span = ui.Span(" " .. yanked .. " "):style(th.mgr.count_copied)
	end

	return ui.Line { span, " " }
end

function Header:reflow() return { self } end

function Header:redraw()
	local right = self:children_redraw(self.RIGHT)
	self._right_width = right:width()

	local left = self:children_redraw(self.LEFT)

	local row = self._area { h = math.min(1, self._area.h) }
	local elements = { ui.Line(left):area(row), ui.Line(right):area(row):align(ui.Align.RIGHT) }
	if self._area.h > 1 and row.w > 0 then
		elements[#elements + 1] = ui.Line(string.rep("─", row.w)):style(th.mgr.border_style):area(row { y = row.y + 1 })
	end
	return elements
end

-- Mouse events
function Header:click(event, up)
	if up or not event.is_left or event.y ~= self._area.y then
		return
	end
	local x = event.x - self._area.x
	local width = self._area.w
	for i = #self._right, 1, -1 do
		local action = self._right[i][1]
		local span = (type(action) == "string" and self[action] or action)(self)
		local left = width - ui.width(span)
		if x >= left and x < width then
			if action == "create" then
				return ya.emit("plugin", { "molune", "new" })
			elseif action == "split" then
				return ya.emit("plugin", { "split" })
			elseif action == "view" then
				return ya.emit("plugin", { "molune", "view" })
			end
			return
		end
		width = left
	end

	if width < 14 then
		return
	elseif x < 3 then
		return ya.emit("back", {})
	elseif x < 6 then
		return ya.emit("forward", {})
	elseif x < 10 then
		return ya.emit("leave", {})
	end

	local edge = 10
	for _, crumb in ipairs(self:crumbs(width - 10)) do
		local right = edge + ui.width(crumb.name)
		if x >= edge and x < right then
			return ya.emit("cd", { Url(crumb.path), raw = true })
		end
		edge = right + 3
	end
end

function Header:scroll(event, step) end

function Header:touch(event, step) end

-- Children
function Header:children_add(fn, order, side)
	self._inc = self._inc + 1
	local children = side == self.RIGHT and self._right or self._left

	children[#children + 1] = { fn, id = self._inc, order = order }
	table.sort(children, function(a, b) return a.order < b.order end)

	return self._inc
end

function Header:children_remove(id, side)
	local children = side == self.RIGHT and self._right or self._left
	for i, child in ipairs(children) do
		if child.id == id then
			table.remove(children, i)
			break
		end
	end
end

function Header:children_redraw(side)
	local lines = {}
	for _, c in ipairs(side == self.RIGHT and self._right or self._left) do
		lines[#lines + 1] = (type(c[1]) == "string" and self[c[1]] or c[1])(self)
	end
	return ui.Line(lines)
end
