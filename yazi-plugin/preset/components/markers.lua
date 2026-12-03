Markers = {
	_id = "markers",
}

function Markers:new(chunks, tab)
	local me = setmetatable({ _chunks = chunks, _tab = tab }, { __index = self })
	me:build()
	return me
end

function Markers:build()
	self._children = {}
	if self._tab.pref.linemode ~= "grid" or Current.columns(self._chunks[2]:pad(ui.Pad.x(1))) == 0 then
		self._children[1] = Marker:new(self._chunks[2], self._tab.current)
	end
end

function Markers:reflow() return {} end

function Markers:redraw()
	local elements = {}
	for _, child in ipairs(self._children) do
		ya.iter(ui.redraw(child)):into(elements)
	end
	return elements
end

-- Mouse events
function Markers:click(event, up) end

function Markers:scroll(event, step) end

function Markers:touch(event, step) end
