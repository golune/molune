os.setlocale("")

require("dds"):setup()
require("extract"):setup()
if rt.mgr.show_devices then
	require("locations"):setup()
end
if ya.target_os() == "windows" then
	require("place"):setup()
end
require("trash"):setup()

local recent_limit = rt.mgr.recent_places
if recent_limit > 0 then
	Places.recent = {}
	ps.sub("cd", function(body)
		if not body.url.spec.is_regular then
			return
		end
		local path = tostring(body.url)
		for i, item in ipairs(Places.recent) do
			if item == path then
				table.remove(Places.recent, i)
				break
			end
		end
		table.insert(Places.recent, 1, path)
		Places.recent[recent_limit + 1] = nil
	end)
end
