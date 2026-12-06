Root = {
	_id = "root",
	_dragging = nil,
	_dropping = nil,
}

function Root:new(area)
	local me = setmetatable({ _area = area }, { __index = self })
	me:layout()
	me:build()
	return me
end

function Root:layout()
	self._chunks = ui.Layout()
		:direction(ui.Layout.VERTICAL)
		:constraints({
			ui.Constraint.Length(self._area.h >= 8 and 2 or 1),
			ui.Constraint.Length(Tabs.height()),
			ui.Constraint.Fill(1),
			ui.Constraint.Length(1),
		})
		:split(self._area)
end

function Root:build()
	self._children = {
		Backdrop:new(self._area),
		Header:new(self._chunks[1], cx.active),
		Tabs:new(self._chunks[2]),
		Tab:new(self._chunks[3], cx.active),
		Status:new(self._chunks[4], cx.active),
		Modal:new(self._area),
	}
end

function Root:reflow()
	local components = { self }
	for _, child in ipairs(self._children) do
		ya.iter(child:reflow()):into(components)
	end
	return components
end

function Root:redraw()
	local elements = self._base or {}
	for _, child in ipairs(self._children) do
		ya.iter(ui.redraw(child)):into(elements)
	end
	return elements
end

-- Mouse events
function Root:click(event, up)
	local dragging = Root._dragging
	if up and event.is_left and dragging and dragging._id == "current" then
		Root._dragging = nil
		return Current:new(ui.area("current"), cx.active):finish_marquee(event)
	end
	local c = ya.child_at(ui.Rect { x = event.x, y = event.y }, self:reflow())
	Root._dragging = not up and c or nil
	if not up and Current.cancel_marquee() then
		ui.render()
	end

	if tostring(cx.layer) == "mgr" then
		return c and c.click and c:click(event, up)
	end
end

function Root:scroll(event, step)
	if Current.cancel_marquee() then
		ui.render()
	end
	if tostring(cx.layer) ~= "mgr" then
		return
	end
	local c = ya.child_at(ui.Rect { x = event.x, y = event.y }, self:reflow())
	return c and c.scroll and c:scroll(event, step)
end

function Root:touch(event, step)
	if Current.cancel_marquee() then
		ui.render()
	end
	if tostring(cx.layer) ~= "mgr" then
		return
	end
	local c = ya.child_at(ui.Rect { x = event.x, y = event.y }, self:reflow())
	return c and c.touch and c:touch(event, step)
end

function Root:move(event) end

function Root:drag(event)
	if event.type ~= "offer" and event.type ~= "legacy" then
		return Dnd.drag(event)
	elseif tostring(cx.layer) ~= "mgr" then
		return
	end

	local c = Root._dragging
	if c and c._id == "current" and event.type == "legacy" then
		return Current:new(ui.area("current"), cx.active):drag(event)
	end
	return c and c.drag and c:drag(event)
end

function Root:drop(event)
	if event.mimes and #event.mimes > 0 then
		Dnd._mimes = event.mimes
	end

	local d = Root._dropping
	local c = event.x and ya.child_at(ui.Rect { x = event.x, y = event.y }, self:reflow()) or d
	if d and d.drop and d._id ~= c._id then
		d:drop { type = "leave" }
	end

	Root._dropping = c
	if tostring(cx.layer) == "mgr" then
		return c and c.drop and c:drop(event)
	end
end

function Root:clipboard(event)
	local clipboard = require("clipboard")
	local layer = tostring(cx.layer)
	if event.type ~= "read" then
		return
	elseif event.data["."] then
		local mimes = layer == "input" and "text/plain" or clipboard.manager_mimes()
		return clipboard.read_unsolicited(mimes, event)
	end

	local data = event.data
	local text, uri = data["text/plain"], data["text/uri-list"]
	if layer == "input" and text then
		ya.emit("input:feed", { text })
	elseif uri then
		clipboard.copy_uri_list(uri)
	elseif layer == "mgr" then
		clipboard.receive_image(data)
	end
end
