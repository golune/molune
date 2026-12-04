local M = {}

local function notify(title, content, level)
	ya.notify { title = title, content = ui.printable(content), level = level or "info", timeout = 5 }
end

local function devices(fresh)
	local partitions, err = fs.partitions(fresh)
	if not partitions then
		return nil, err
	end

	local rows = {}
	for _, part in ipairs(partitions) do
		if (part.external or part.removable) and (part.dst or not part.has_partitions) then
			local label = part.label and part.label ~= "" and part.label or part.src
			rows[#rows + 1] = { name = label, source = part.src, path = part.dst }
		end
	end
	return rows
end

local update = ya.sync(function(_, rows)
	local cwd = cx.tab.current.cwd
	if cwd.spec.is_regular then
		local mounted = {}
		for _, dev in ipairs(rows) do
			if dev.path then
				mounted[dev.path] = true
			end
		end
		for _, dev in ipairs(Places.devices) do
			if dev.path and not mounted[dev.path] and cwd:strip_prefix(Url(dev.path)) then
				ya.emit("cd", { fs.expand_url("~"), scope = rt.scope() })
				notify("Device disconnected", "Returned to Home.", "warn")
				break
			end
		end
	end
	Places.devices = rows
	ui.render()
end)

function M:setup()
	if not rt.mgr.show_devices then
		return
	end

	local function refresh()
		ya.async(function()
			local rows = devices()
			if rows then
				update(rows)
			end
		end)
	end

	ps.sub("mount", refresh)
	refresh()
end

local function open(path, scope)
	local url = Url(path)
	local info, err = fs.stat(url)
	if info and info.is_dir then
		ya.emit("cd", { url, raw = true, scope = scope })
	else
		notify("Cannot open location", tostring(err or path), "error")
	end
end

local function pick(title, labels)
	return ya.pick { title = title, items = labels, pos = { "center", w = 56, h = math.min(#labels + 2, 16) } }
end

local function device_action(dev, action, scope)
	if action == "open" and dev.path then
		return open(dev.path, scope)
	elseif ya.target_os() ~= "linux" then
		return notify("Devices", "Use the system to mount or unmount this volume.", "warn")
	end

	local mounting = action ~= "unmount"
	local command = mounting and "mount" or "unmount"
	local permit = ui.hide()
	local output, err =
		Command("udisksctl"):arg({ command, "--block-device", dev.source }):stdin(Command.INHERIT):output()
	permit:drop()

	if not output then
		return notify("Devices", "Mount and unmount require UDisks2: " .. tostring(err), "error")
	elseif not output.status.success then
		local message = output.stderr:gsub("%s+$", "")
		return notify("Devices", message ~= "" and message or ("Could not " .. command .. " " .. dev.name), "error")
	end

	local rows, scan_err = devices(true)
	if rows then
		update(rows)
	end
	if not mounting then
		return notify("Device unmounted", dev.name)
	end
	for _, row in ipairs(rows or {}) do
		if row.source == dev.source and row.path then
			return open(row.path, scope)
		end
	end
	notify("Device mounted", tostring(scan_err or "The mount point is not visible in this session."), "warn")
end

function M:entry(job)
	local action = job.args.action or job.args[1]
	if action == "network" then
		if not rt.mgr.show_network then
			return notify("Network", "Set show_network = true under [mgr] to show saved locations.")
		end

		local names = {}
		for name in pairs(vf.sftp or {}) do
			if name ~= "*" then
				names[#names + 1] = name
			end
		end
		if #names == 0 then
			return notify("Network", "Add an SFTP connection to vfs.toml to get started.")
		end

		table.sort(names)
		local labels = {}
		for i, name in ipairs(names) do
			labels[i] = ui.printable(name)
		end
		local index = pick("Network · SFTP", labels)
		if index then
			open("sftp://" .. ya.percent_encode(names[index], { "query" }) .. "//", job.scope)
		end
	elseif rt.mgr.show_devices then
		local rows, err = devices(true)
		if not rows then
			return notify("Devices", tostring(err), "error")
		elseif #rows == 0 then
			return notify("Devices", "No removable volumes detected.")
		end

		if action == "devices" then
			local labels = {}
			for i, dev in ipairs(rows) do
				labels[i] = ui.printable(dev.name .. (dev.path and " · mounted" or " · unmounted"))
			end
			local index = pick("Devices", labels)
			if index then
				device_action(rows[index], "open", job.scope)
			end
		elseif action == "device" or action == "manage" then
			local source = job.args.source or job.args[2]
			if not source then
				return notify("Devices", "No device was specified.", "warn")
			end
			for _, dev in ipairs(rows) do
				if dev.source == source then
					local selected = action ~= "manage" and 1
						or pick(ui.printable(dev.name), dev.path and { "Open", "Unmount" } or { "Mount and open" })
					if selected then
						device_action(dev, selected == 1 and "open" or "unmount", job.scope)
					end
					return
				end
			end
			notify("Devices", "The volume was disconnected.", "warn")
		end
	end
end

return M
