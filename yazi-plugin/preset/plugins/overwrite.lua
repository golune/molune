local M = {}

local function metadata(label, path, size, modified)
	local amount = size and string.format("%s (%d bytes)", ya.readable_size(size), size) or "Unknown size"
	local date = modified and os.date("%Y-%m-%d %H:%M:%S", math.floor(modified.unix)) or "Unknown"
	return string.format("%s  %s\n  %s · Modified %s", label, ui.printable(path), amount, date)
end

function M.review(source, target, incoming, existing)
	local size
	if incoming.len == existing.len then
		size = "same size"
	elseif incoming.len > existing.len then
		size = "larger"
	else
		size = "smaller"
	end
	local modified
	if incoming.mtime and existing.mtime then
		local from, to = incoming.mtime.unix, existing.mtime.unix
		modified = from == to and "same modification time" or from > to and "newer" or "older"
	end
	local comparison = "Incoming file: " .. size .. (modified and (" · " .. modified) or "")
	return ya.confirm {
		title = ui.Line("Are you sure you want to overwrite this file?"),
		body = ui.Text(table.concat({
			metadata("Existing", target, existing.len, existing.mtime),
			metadata("Replace with", source, incoming.len, incoming.mtime),
			comparison,
		}, "\n\n")):wrap(ui.Wrap.YES),
		pos = { "center", w = 72, h = 15 },
	}
end

return M
