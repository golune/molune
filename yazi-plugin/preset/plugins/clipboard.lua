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

local image_mimes = { "image/png", "image/jpeg", "image/webp", "image/gif" }

function M.manager_mimes()
	return { "text/uri-list", table.unpack(image_mimes) }
end

function M.receive_image(data)
	for _, mime in ipairs(image_mimes) do
		if data[mime] and #data[mime] > 0 then
			local cwd, scope, bytes = Url(tostring(cx.tab.current.cwd)), rt.scope(), data[mime]
			ya.async(function() M.save_image(cwd, scope, mime, bytes) end)
			return
		end
	end
end

function M.paste_image(cwd, scope)
	for _, mime in ipairs(image_mimes) do
		local output
		if os.getenv("WAYLAND_DISPLAY") then
			output = Command("wl-paste"):arg({ "--no-newline", "--type", mime }):output()
		end
		if (not output or not output.status.success) and os.getenv("DISPLAY") then
			output = Command("xclip"):arg({ "-selection", "clipboard", "-t", mime, "-o" }):output()
		end
		if output and output.status.success and #output.stdout > 0 then
			return M.save_image(cwd, scope, mime, output.stdout)
		end
	end
	ya.notify {
		title = "Paste image",
		content = "No supported image found through wl-paste or xclip. Try the terminal paste shortcut.",
		level = "warn",
		timeout = 4,
	}
end

function M.save_image(cwd, scope, mime, data)
	local name = os.date("Clipboard %Y-%m-%d %H-%M-%S.") .. M.mime_ext(mime)
	local task = ya.task("custom", { pool = "plugin", scope = scope }):name("Paste " .. name):spawn()
	if not task:acquire() then
		return
	end

	local dest, ok, err
	do
		local file <close>, open_err = fs.unique_file(cwd:join(name))
		if not file then
			return task:fail(tostring(open_err))
		end
		dest = file.url
		ok, err = file:write_all(data)
		if ok then
			ok, err = file:flush()
		end
	end

	if ok then
		task:succeed { dest }
	else
		fs.remove_file(dest)
		task:fail(tostring(err))
	end
end

return M
