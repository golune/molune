Current = {
	_id = "current",
}

function Current.columns(area) return area.h >= 3 and area.w >= 10 and math.max(1, area.w // 16) or 0 end

function Current:new(area, tab)
	return setmetatable({
		_area = area,
		_tab = tab,
		_folder = tab.current,
		_columns = tab.pref.linemode == "grid" and Current.columns(area) or 0,
	}, { __index = self })
end

function Current:empty()
	local s
	if self._folder.files.filter then
		s = "No filter results"
	else
		local done, err = self._folder.stage()
		s = not done and "Loading..." or not err and "No items" or string.format("Error: %s", err)
	end

	local elements = { ui.Text(s):area(self._area):align(ui.Align.CENTER):wrap(ui.Wrap.YES) }
	self:draw_marquee(elements)
	Dnd.append(self._area, elements)
	return elements
end

function Current:reflow() return { self } end

function Current:grid_page()
	local limit = self._area.h // 3 * self._columns
	return self._folder.cursor // limit * limit, limit
end

function Current:grid()
	local area, columns = self._area, self._columns
	local files = self._folder.files
	local count = #files
	if count == 0 then
		return self:empty()
	end

	local start, limit = self:grid_page()
	local width, x, y = area.w // columns, area.x, area.y
	local max, elements = width - 2, {}
	local hover_style = th.indicator.current
	local marker_symbol = th.mgr.marker_symbol
	for i = 0, math.min(limit, count - start) - 1 do
		local file = files[start + i + 1]
		local tile = ui.Rect { x = x + i % columns * width, y = y + i // columns * 3, w = width, h = 2 }
		local hovered = file.is_hovered
		local mark = Marker:style(file)
		local name = ui.truncate(ui.printable(file.name), { max = max })
		local icon = th.icon:match(file, { hovered = hovered })
		local glyph = icon and icon.text or (file.stat.is_dir and "󰉋" or "󰈙")
		local label = ui.truncate(glyph, { max = max })
		if icon and not hovered then
			label = ui.Span(label):style(icon.style)
		end

		if hovered then
			elements[#elements + 1] = ui.Fill(tile):style(hover_style)
		end
		elements[#elements + 1] = ui.Text { label, name }:area(tile):align(ui.Align.CENTER)
		if mark then
			elements[#elements + 1] = ui.Bar(ui.Edge.LEFT):area(tile):style(mark):symbol(marker_symbol)
		end
	end
	self:draw_marquee(elements)
	Dnd.append(area, elements)
	return elements
end

function Current:redraw()
	if self._columns > 0 then
		return self:grid()
	end
	local files = self._folder.window
	if #files == 0 then
		return self:empty()
	end

	local left, right = {}, {}
	for _, f in ipairs(files) do
		local entity = Entity:new(f)
		left[#left + 1], right[#right + 1] = entity:redraw(), Linemode:new(f):redraw()

		local max = math.max(0, self._area.w - right[#right]:width())
		left[#left]:truncate { max = max, ellipsis = entity:ellipsis(max) }
	end

	local elements = { ui.Text(left):area(self._area), ui.Text(right):area(self._area):align(ui.Align.RIGHT) }
	self:draw_marquee(elements)
	Dnd.append(self._area, elements)
	return elements
end

local function intersects(a, b) return a.x < b.right and b.x < a.right and a.y < b.bottom and b.y < a.bottom end

function Current:marquee()
	local drag = Current._marquee
	if
		drag
		and drag.tab == tostring(self._tab.id)
		and drag.cwd == tostring(self._folder.cwd)
		and drag.columns == self._columns
		and tostring(cx.layer) == "mgr"
	then
		return drag
	end
end

function Current.cancel_marquee()
	local drag = Current._marquee
	Current._marquee = nil
	return drag ~= nil and drag.area ~= nil
end

function Current:draw_marquee(elements)
	local drag = self:marquee()
	local area = drag and drag.area
	if not area then
		return
	end

	if drag.tint then
		elements[#elements + 1] = ui.Fill(area):style(ui.Style():bg(drag.tint))
	end
	local border = ui.Style():reverse()
	elements[#elements + 1] = ui.Fill(area { h = 1 }):style(border)
	elements[#elements + 1] = ui.Fill(area { y = area.bottom - 1, h = 1 }):style(border)
	elements[#elements + 1] = ui.Fill(area { w = 1 }):style(border)
	elements[#elements + 1] = ui.Fill(area { x = area.right - 1, w = 1 }):style(border)
end

function Current:update_marquee(drag, event)
	local area = self._area
	if area.w == 0 or area.h == 0 then
		return
	end
	local x = math.max(area.x, math.min(area.right - 1, event.x))
	local y = math.max(area.y, math.min(area.bottom - 1, event.y))
	if x == drag.last_x and y == drag.last_y then
		return
	elseif not drag.area and x == drag.x and y == drag.y then
		return
	end

	drag.last_x, drag.last_y = x, y
	drag.area = ui.Rect {
		x = math.min(x, drag.x),
		y = math.min(y, drag.y),
		w = math.abs(x - drag.x) + 1,
		h = math.abs(y - drag.y) + 1,
	}
	ui.render()
end

function Current:finish_marquee(event)
	local drag = self:marquee()
	if drag and drag.area then
		self:update_marquee(drag, event)
	end
	if Current.cancel_marquee() then
		ui.render()
	end
	if not drag or not drag.area then
		return
	end

	local area, columns, hit = self._area, self._columns, drag.area
	local files = { state = "on", scope = rt.scope() }
	if columns > 0 then
		local start, limit = self:grid_page()
		local width = area.w // columns
		for i = 0, math.min(limit, #self._folder.files - start) - 1 do
			local tile = ui.Rect { x = area.x + i % columns * width, y = area.y + i // columns * 3, w = width, h = 2 }
			if intersects(hit, tile) then
				files[#files + 1] = self._folder.files[start + i + 1]
			end
		end
	else
		for i = hit.y - area.y + 1, math.min(#self._folder.window, hit.bottom - area.y) do
			files[#files + 1] = self._folder.window[i]
		end
	end

	Entity._click = nil
	if not drag.ctrl then
		ya.emit("escape", { select = true, scope = rt.scope() })
	end
	if #files > 0 then
		ya.emit("toggle_all", files)
	end
end

-- Mouse events
function Current:click(event, up)
	if up or event.is_middle then
		return
	elseif event.is_back then
		return ya.emit("back", {})
	elseif event.is_forward then
		return ya.emit("forward", {})
	end

	local row = event.y - self._area.y
	local file
	if self._columns > 0 then
		local start, limit = self:grid_page()
		local column = (event.x - self._area.x) // (self._area.w // self._columns)
		local index = row // 3 * self._columns + column
		if column < self._columns and index < limit and row % 3 < 2 then
			file = self._folder.files[start + index + 1]
		end
	else
		file = self._folder.window[row + 1]
	end
	local activated = file and Entity:new(file):click(event, up)
	if event.is_left and not activated and rt.mgr.mouse_drag then
		Current._marquee = {
			x = event.x,
			y = event.y,
			tab = tostring(self._tab.id),
			cwd = tostring(self._folder.cwd),
			columns = self._columns,
			ctrl = event.modifiers.ctrl,
		}
	elseif not file and event.is_right then
		ya.emit("plugin", { "molune", string.format("context-folder %d %d", event.x, event.y) })
	end
end

function Current:scroll(event, step) ya.emit("arrow", { step * math.max(1, self._columns) }) end

function Current:touch(event, step) ya.emit("arrow", { step }) end

function Current:drag(event)
	if event.type ~= "legacy" then
		return Dnd.drag(event)
	end
	local drag = event.is_left and self:marquee()
	if drag then
		if not drag.area then
			drag.tint = rt.term.selection_tint()
			Entity._click = nil
		end
		self:update_marquee(drag, event)
	end
end

function Current:drop(event)
	if Dnd.drop(event, self._area) then
		ui.render()
	end
end
