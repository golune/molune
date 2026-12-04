local M = {}

local cwd = ya.sync(function() return tostring(cx.tab.current.cwd) end)

local entries = ya.sync(function(_, directory)
	if tostring(cx.tab.current.cwd) ~= directory then
		return
	end

	local rows = {}
	for _, file in ipairs(cx.tab.current.files) do
		rows[#rows + 1] = { name = file.name, url = tostring(file.url), dir = file.stat.is_dir }
	end
	return rows
end)

local function notify(title, content, level) ya.notify { title = title, content = content, level = level, timeout = 4 } end

function M:new(scope, kind)
	local directory = cwd()
	kind = kind or ya.pick { title = "Create new", items = { "File", "Folder" }, pos = { "center", w = 32, h = 4 } }
	if not kind then
		return
	end

	local folder = kind == 2
	local title = folder and "New folder name" or "New filename"
	local name, event = ya.input { title = title, pos = { "center", w = 50 } }
	if event ~= 1 then
		return
	elseif name == "" or name == "." or name == ".." or name:find("[/\\%z]") or fs.safename(name) ~= name then
		return notify(title, "Enter a single file or folder name.", "warn")
	end

	if cwd() == directory then
		ya.emit("create", { name, dir = folder, exclusive = true, scope = scope })
	end
end

local function literal(rows, query)
	local first, rest = {}, {}
	query = query:lower()
	for _, row in ipairs(rows) do
		local pos = row.name:lower():find(query, 1, true)
		if pos then
			local out = pos == 1 and first or rest
			out[#out + 1] = row
		end
	end
	table.move(rest, 1, #rest, #first + 1, first)
	return first
end

local function fuzzy(rows, query)
	local records = {}
	for i, row in ipairs(rows) do
		records[i] = i .. "\t" .. row.name .. "\0"
	end

	local child, err = Command("fzf")
		:env("FZF_DEFAULT_OPTS", "")
		:env("FZF_DEFAULT_OPTS_FILE", "")
		:arg({ "--sync", "--read0", "--print0", "--delimiter=\t", "--nth=2..", "--filter=" .. query })
		:stdin(Command.PIPED)
		:stdout(Command.PIPED)
		:stderr(Command.PIPED)
		:spawn()
	if not child then
		return nil, err
	end

	local written, write_err = child:write_all(table.concat(records))
	if written then
		written, write_err = child:flush()
	end
	local output, wait_err = child:wait_with_output()
	if not output then
		return nil, wait_err
	elseif not written then
		return nil, write_err
	elseif output.status.code == 1 then
		return {}
	elseif not output.status.success then
		return nil, output.stderr
	end

	local matches = {}
	for id in output.stdout:gmatch("(%d+)\t[^%z]*%z") do
		matches[#matches + 1] = rows[tonumber(id)]
	end
	return matches
end

function M:find(scope, backend)
	local directory = cwd()
	local query, event = ya.input { title = "Find in this folder", pos = { "center", w = 54 } }
	if event ~= 1 or query == "" then
		return
	end

	local rows = entries(directory)
	if not rows then
		return
	end

	local matches, err
	if backend == "fzf" and #rows > 0 then
		matches, err = fuzzy(rows, query)
		if not matches then
			notify("fzf unavailable", "Using built-in search. " .. tostring(err), "warn")
		end
	end
	matches = matches or literal(rows, query)
	if #matches == 0 then
		return notify("Find in this folder", "No matching names.", "info")
	end

	local labels = {}
	for i, row in ipairs(matches) do
		labels[i] = ui.printable(row.name .. (row.dir and "/" or ""))
	end
	local index = ya.pick {
		title = "Matches · " .. #labels,
		items = labels,
		pos = { "center", w = 60, h = math.min(#labels + 2, 16) },
	}
	if index and cwd() == directory then
		ya.emit("reveal", { Url(matches[index].url), raw = true, ["no-dummy"] = true, scope = scope })
	end
end

function M:entry(job)
	if job.args[1] == "new" then
		self:new(job.scope)
	else
		self:find(job.scope, job.args[2] or rt.mgr.search_backend)
	end
end

return M
