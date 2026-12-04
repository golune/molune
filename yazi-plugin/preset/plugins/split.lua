local M = {}

local begin = ya.sync(function(state)
	if state.busy then
		return
	end
	state.busy = true
	return tostring(cx.tab.current.cwd.physical)
end)

local finish = ya.sync(function(state) state.busy = nil end)

local function tmux(args)
	local output, err = Command("tmux"):arg(args):output()
	if not output or not output.status.success then
		return nil, output and output.stderr or err
	end
	return output.stdout:gsub("%s+$", "")
end

local function pane_info(pane)
	local value, err = tmux {
		"display-message",
		"-p",
		"-t",
		pane,
		"#{window_id} #{window_panes} #{window_zoomed_flag} #{@molune_peer}",
	}
	if not value then
		return nil, err
	end
	local window, count, zoom, peer = value:match("^(%S+) (%d+) (%d) ?(.*)$")
	if not window then
		return nil, "Could not identify the tmux window."
	end
	return { window = window, count = tonumber(count), zoom = zoom == "1", peer = peer }
end

function M:run(pane, cwd, direction)
	local state, err = pane_info(pane)
	if not state then
		return nil, err
	end
	local other = state.peer:match("^%%%d+$") and pane_info(state.peer)
	if other and other.window == state.window and other.peer == pane then
		if direction then
			return tmux { "select-pane", "-Z", "-t", state.peer }
		end
		-- Zoom hides the second pane without interrupting work running in it.
		return tmux { "resize-pane", "-Z", "-t", pane }
	elseif direction then
		ya.emit(direction == "left" and "back" or "forward", {})
		return true
	elseif state.count ~= 1 then
		return nil, "Split needs a tmux window with one pane."
	end

	local executable = rt.args.executable
	local url = Url(cwd)
	if not executable or not url.spec.is_regular then
		return nil, "Open a local directory before splitting."
	end
	local peer, split_err = tmux {
		"split-window",
		"-h",
		"-P",
		"-F",
		"#{pane_id}",
		"-t",
		pane,
		"-c",
		tostring(url.path),
		tostring(executable),
		"--no-splash",
		"--",
		tostring(url.path),
	}
	if not peer then
		return nil, split_err
	end
	local _, first_err = tmux { "set-option", "-p", "-t", pane, "@molune_peer", peer }
	local _, second_err = tmux { "set-option", "-p", "-t", peer, "@molune_peer", pane }
	return not (first_err or second_err), first_err or second_err
end

function M:entry(job)
	local direction = job.args[1]
	local pane = os.getenv("TMUX_PANE")
	if not pane or not pane:match("^%%%d+$") or rt.args.chooser_file then
		if direction then
			return ya.emit(direction == "left" and "back" or "forward", {})
		end
		return ya.notify {
			title = "Split",
			content = "Open standalone Molune inside tmux to split the window.",
			level = "warn",
		}
	end

	local cwd = begin()
	if not cwd then
		return
	end
	local ok, done, err = pcall(self.run, self, pane, cwd, direction)
	finish()
	if not ok or not done then
		ya.notify { title = "Split", content = ui.printable(tostring(ok and err or done)), level = "warn" }
	end
end

return M
