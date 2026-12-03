local M = {}

function M.mime_ext(mime)
	return ({ [""] = "txt", ["image/jpeg"] = "jpg", ["image/svg+xml"] = "svg", ["text/plain"] = "txt" })[mime]
		or mime:match("/([%w]+)$")
		or "bin"
end

function M.read_unsolicited(mime, event)
	rt.tty:queue("ReadClipboard", {
		mimes = type(mime) == "table" and mime or { mime },
		pw = event.pw,
		name = "Paste event",
		primary = event.primary,
	})
	rt.tty:flush()
end

function M.copy_uri_list(list)
	cx.tasks.behavior:reset()
	for line in list:gmatch("[^\r\n]+") do
		if line:sub(1, 7) ~= "file://" then
			goto continue
		end

		local from = Url(ya.percent_decode(line:sub(8)))
		if from.name then
			local to = cx.tab.current.cwd:join(from.name)
			ya.async(function() ya.task("copy", { from = from, to = to }):spawn() end)
		end

		::continue::
	end
end

local image_mimes = { "image/png", "image/jpeg", "image/webp", "image/gif", "image/bmp", "image/tiff" }

function M.manager_mimes()
	return { "text/uri-list", table.unpack(image_mimes) }
end

function M.receive_image(data)
	for _, mime in ipairs(image_mimes) do
		if data[mime] and #data[mime] > 0 then
			local cwd, scope, bytes = Url(tostring(cx.tab.current.cwd)), rt.scope(), data[mime]
			ya.async(function() M.save_image(cwd, scope, mime, bytes, true) end)
			return
		end
	end
end

function M.paste_image(cwd, scope)
	local providers = {}
	if os.getenv("WAYLAND_DISPLAY") then
		providers[#providers + 1] = { "wl-paste", { "--list-types" }, { "--no-newline", "--type" } }
	end
	if os.getenv("DISPLAY") then
		providers[#providers + 1] = { "xclip", { "-selection", "clipboard", "-o", "-t", "TARGETS" },
			{ "-selection", "clipboard", "-o", "-t" } }
	end

	for _, provider in ipairs(providers) do
		local listed = Command(provider[1]):arg(provider[2]):output()
		if listed and listed.status.success then
			local offered = {}
			for mime in listed.stdout:gmatch("[^%s]+") do
				offered[mime] = true
			end
			for _, mime in ipairs(image_mimes) do
				if offered[mime] then
					local args = { table.unpack(provider[3]) }
					args[#args + 1] = mime
					local output = Command(provider[1]):arg(args):output()
					local bytes = output and output.status.success and output.stdout
					if bytes and #bytes > 0 then
						return M.save_image(cwd, scope, mime, bytes, true)
					end
				end
			end
		end
	end

	ya.notify {
		title = "Paste image",
		content = "No supported image found on the desktop clipboard. Terminal paste can also supply an image.",
		level = "warn",
		timeout = 4,
	}
end

local function image_error(err)
	ya.notify { title = "Could not save image", content = tostring(err), level = "error", timeout = 5 }
end

function M.save_image(cwd, scope, mime, data, prompt)
	local ext = M.mime_ext(mime)
	local name = os.date("Clipboard %Y-%m-%d %H-%M-%S.") .. ext
	if prompt then
		local event
		name, event = ya.input {
			title = "Filename for clipboard image",
			value = "Pasted image." .. ext,
			cursor = #"Pasted image",
			select = true,
			pos = { "center", w = 54 },
		}
		if event ~= 1 then
			return
		elseif name == "" or name == "." or name == ".." or name:find("[/\\%z]") or fs.safename(name) ~= name then
			ya.notify { title = "Paste image", content = "Enter a filename without directory separators.",
				level = "warn", timeout = 4 }
			return
		end
		if not name:match("%.[^.]+$") then
			name = name .. "." .. ext
		end
	end
	local target = cwd:join(name)
	local existing
	if prompt then
		local info, err = fs.lstat(target)
		if info then
			if not info.is_file or info.is_link then
				return image_error("Only an existing regular file can be overwritten.")
			end
			if not ya.confirm {
				title = ui.Line("Are you sure you want to overwrite this file?"),
				body = ui.Text(ui.printable(tostring(target))):wrap(ui.Wrap.YES),
				pos = { "center", w = 68, h = 7 },
			} then
				return
			end
			existing = info
		elseif err and err.kind ~= "NotFound" then
			return image_error(err)
		end
	end

	local task = ya.task("custom", { pool = "plugin", scope = scope }):name("Paste " .. name):spawn()
	if not task:acquire() then
		return
	end

	local stage
	if existing then
		local err
		stage, err = fs.unique_dir(cwd:join(".molune-image"))
		if not stage then
			image_error(err)
			return task:fail(tostring(err))
		end
	end

	local dest, ok, err
	do
		local create = prompt and fs.create_file_new or fs.unique_file
		local file <close>, open_err = create(stage and stage:join("image") or target)
		if file then
			dest = file.url
			ok, err = file:write_all(data)
			if ok then
				ok, err = file:flush()
			end
		else
			err = open_err
		end
	end

	if ok and stage then
		local current = fs.lstat(target)
		if current and current.is_file and not current.is_link and current.ino == existing.ino
			and current.dev == existing.dev and current:hash(true) == existing:hash(true)
		then
			local replaced
			replaced, err = fs.rename(dest, target)
			ok = replaced ~= nil
			if ok then
				dest = replaced
			end
		else
			ok, err = false, "The destination changed. Review the file and try again."
		end
	end
	if stage then
		fs.remove_dir_all(stage)
	elseif not ok and dest then
		fs.remove_file(dest)
	end

	if not ok then
		if prompt then
			image_error(err)
		end
		return task:fail(tostring(err))
	end

	if prompt then
		ya.notify { title = "Image saved", content = ui.printable(tostring(dest)), level = "info", timeout = 4 }
	end
	task:succeed { dest }
end

return M
