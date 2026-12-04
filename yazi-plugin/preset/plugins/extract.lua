local function fail(s, ...) error(string.format(s, ...)) end

local M = {}

function M.supported(name)
	name = (name or ""):lower()
	return name:sub(-4) == ".zip" or name:sub(-7) == ".tar.gz" or name:sub(-4) == ".tgz"
end

function M:new(from, to, noisy)
	if not from then
		fail("No URL provided")
	elseif not to then
		fail("Failed to determine target directory for '%s'", from)
	end

	return setmetatable({
		from = from,
		to = to,
		noisy = noisy,
		shared = self.shared or { tmps = {} },
	}, { __index = M })
end

function M:setup()
	ps.sub_remote("extract", function(args)
		for i, arg in ipairs(args) do
			ya.async(function() self:extract(Url(arg), #args == 1, i == 1) end)
		end
	end)
end

function M:extract(from, noisy, track)
	local me = self:new(from, from.parent, noisy)
	local task = me:task(track)

	local ok, dest = pcall(me.run, me)
	local cleaned, err = me:cleanup()
	if not cleaned then
		task:progress { failed = 1 }
		task:fail(tostring(err))
	elseif not ok then
		task:progress { failed = 1 }
		task:fail(tostring(dest))
	elseif dest then
		task:progress { succeeded = 1 }
		task:succeed { dest }
	else
		task:cancel()
	end
end

function M:task(track)
	local in_ = {
		pool = "plugin",
		scope = rt.scope():child(),
		track = track,
		progress = true,
	}

	self.shared.task = ya.task("custom", in_):name("Extract " .. tostring(self.from)):spawn()
	self.shared.task:progress { total = 1 }
	return self.shared.task
end

function M:run()
	if not self.shared.task:acquire() then
		return
	end

	local branch, tmp = ya.select(self.shared.task, function() return self:unpack() end)
	if branch == 2 and tmp then
		return self:place(tmp)
	end
end

function M:unpack()
	local pwd = ""
	while true do
		local tmp, retry = self:try_unpack(pwd)
		if not retry then
			return tmp
		elseif not self.noisy then
			fail("'%s' is password-protected, please extract it individually and enter the password", self.from)
		end

		local value, event = ya.input {
			pos = { "top-center", y = 2, w = 50 },
			title = string.format('Password for "%s":', self.from.name),
			obscure = true,
		}
		if event == 1 then
			pwd = value
		else
			return
		end
	end
end

function M:try_unpack(pwd)
	local tmp = fs.unique_dir(self.to:join(self.tmp_name(self.from)))
	if not tmp then
		fail("Failed to determine temporary directory for '%s'", self.from)
	end
	self.shared.tmps[#self.shared.tmps + 1] = tmp

	local backend_error
	if self.from.spec.is_regular and M.supported(self.from.name) and pwd == "" then
		-- Supply a throwaway passphrase so bsdtar never reads the terminal.
		local output = Command("bsdtar")
			:arg({
				"-xf",
				tostring(self.from.path),
				"-C",
				tostring(tmp.path),
				"--no-same-owner",
				"--no-same-permissions",
				"--passphrase",
				tmp.name,
			})
			:stdin(Command.NULL)
			:output()
		if output and output.status.success then
			return tmp
		elseif output then
			backend_error = output.stderr
			if fs.remove_dir_all(tmp) then
				if not fs.create_dir(tmp) then
					fail("Could not reset the extraction directory")
				end
			else
				fail("Could not clear the extraction directory")
			end
		end
	end

	local archive = require("archive")
	local args = {
		"x",
		"-aou",
		"-sccUTF-8",
		"-bso0",
		"-bsp1",
		"-o" .. tostring(tmp),
		tostring(self.from),
	}
	if pwd == "" then
		table.insert(args, 2, "-p")
	end
	local child, err = archive.spawn_7z(args, pwd ~= "" and Command.PIPED or Command.NULL)
	if not child then
		if backend_error and backend_error:lower():find("passphrase", 1, true) then
			fail("Install 7-Zip (7zz or 7z) to open encrypted ZIP archives")
		end
		fail("Extraction needs bsdtar or 7-Zip: %s", backend_error or err)
	end
	self.shared.child = child
	if pwd ~= "" then
		local sent, send_err = child:write_all(pwd .. "\n")
		if not sent or not child:flush() then
			fail("Could not send the archive password: %s", send_err or "pipe closed")
		end
		ya.drop(child:take_stdin())
	end
	self.shared.task:progress { workload = 100 }

	local stderr, tail, last, encrypted = "", "", 0, false
	while true do
		local chunk, event, err = child:read(4096)
		if not chunk then
			fail("Failed to read 7zip output for '%s': %s", self.from, err)
		elseif event == 2 then
			break
		elseif event == 1 then
			stderr = stderr .. chunk
			encrypted = encrypted or archive.is_encrypted(stderr) ~= nil
			stderr = stderr:sub(-8192)
		else
			local cur
			cur, tail = self.parse_progress(tail .. chunk)
			if cur > last then
				self.shared.task:progress { processed = cur - last }
				last = cur
			end
		end
	end

	local status, err = child:wait()
	if not status then
		fail("Failed to wait for 7zip while extracting '%s': %s", self.from, err)
	end
	self.shared.child = nil
	self.shared.task:progress { processed = 100 - last }

	if status.code == 2 and encrypted then
		local removed, remove_err = fs.remove_dir_all(tmp)
		if not removed then
			fail("Could not clear the extraction directory: %s", remove_err)
		end
		self.shared.tmps[#self.shared.tmps] = nil
		return nil, true
	elseif status.code ~= 0 then
		fail("7zip exited with code %s while extracting '%s':\n%s", status.code, self.from, stderr)
	end

	return tmp
end

function M:place(tmp)
	local only, stat = self:single(tmp)
	local is_file = only and not stat.is_dir

	if is_file and require("archive").is_tar(only.url) then
		return self:new(only.url, self.to):run()
	end

	local dest = self.to:join(only and only.name or self.trim_ext(self.from.name))
	if is_file then
		dest = (fs.unique_file(dest) or {}).url
	else
		dest = fs.unique_dir(dest)
	end
	if not dest then
		fail("Failed to determine target for '%s'", self.from)
	end

	local src = only and only.url or tmp
	local renamed = fs.rename(src, dest)
	if renamed then
		return renamed
	elseif is_file then
		fs.remove_file(dest)
	else
		fs.remove_dir(dest)
	end
	fail('Failed to move "%s" to "%s"', src, dest)
end

function M:single(tmp)
	local outs, err = ya.iter(fs.read_dir(tmp)):try():take(2):into()
	if not outs then
		fail("Failed to read extraction directory '%s': %s", tmp, err)
	elseif #outs == 0 then
		fail("No files extracted from '%s'", self.from)
	end

	local only = #outs == 1 and outs[1]
	if not only then
		return
	end

	local stat, err = only:lstat()
	if not stat then
		fail("Failed to read metadata for '%s': %s", only.url, err)
	end
	return only, stat
end

function M:cleanup()
	local child = self.shared.child
	if child then
		child:start_kill()
		local status, err = child:wait()
		if not status then
			return false, err
		end
	end

	for _, tmp in ipairs(self.shared.tmps) do
		fs.remove_dir_all(tmp)
	end
	return true
end

function M.tmp_name(url) return ".tmp_" .. ya.hash(string.format("extract//%s//%.10f", url, ya.time().unix)) end

function M.trim_ext(name)
	-- stylua: ignore
	local exts = { ["7z"] = true, apk = true, bz2 = true, bzip2 = true, cbr = true, cbz = true, exe = true, gz = true, gzip = true, iso = true, jar = true, rar = true, tar = true, tgz = true, xz = true, zip = true, zst = true }

	while true do
		local s = name:gsub("%.([a-zA-Z0-9]+)$", function(s) return exts[s:lower()] and "" end)
		if s == name or s == "" then
			return name
		end
		name = s
	end
end

function M.parse_progress(chunk)
	local percent = 0
	for s in chunk:gmatch("[^\r\n\b]+") do
		percent = tonumber(s:match("^%s*(%d+)%%")) or percent
	end
	return math.min(100, percent), chunk:match("[^\r\n\b]*$")
end

return M
