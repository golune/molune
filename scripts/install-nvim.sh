#!/usr/bin/env bash
set -euo pipefail

app=${NVIM_APPNAME:-nvim}
config=${XDG_CONFIG_HOME:-$HOME/.config}/$app
data=${XDG_DATA_HOME:-$HOME/.local/share}/$app
mode=
update=false
for arg in "$@"; do
	case "$arg" in
		--update) update=true ;;
		--lazyvim|--native)
			if [[ -n "$mode" ]]; then
				printf 'Choose only one installation mode.\n' >&2
				exit 2
			fi
			mode=$arg
			;;
		*)
			printf 'Usage: %s [--update] [--lazyvim|--native]\n' "$0" >&2
			exit 2
			;;
	esac
done

native_dest=$data/site/pack/molune/start/molune.nvim
lazy_dest=$data/molune.nvim
if [[ -z "$mode" ]]; then
	if [[ -f "$native_dest/.molune-managed" && -f "$lazy_dest/.molune-managed" ]]; then
		printf 'Both installations exist. Choose --native or --lazyvim.\n' >&2
		exit 2
	elif [[ -f "$native_dest/.molune-managed" ]]; then
		mode=--native
	elif [[ -f "$lazy_dest/.molune-managed" || -f "$config/lua/config/lazy.lua" || -f "$config/lazyvim.json" ]]; then
		mode=--lazyvim
	else
		mode=--native
	fi
fi

case "$mode" in
	--lazyvim)
		dest=$lazy_dest
		spec=$config/lua/plugins/molune.lua
		if [[ -L "$spec" ]] || { [[ -e "$spec" ]] && [[ "$(head -n 1 "$spec")" != '-- Managed by Molune install-nvim.sh' ]]; }; then
			printf 'Refusing to replace %s\n' "$spec" >&2
			exit 1
		fi
		;;
	--native)
		dest=$native_dest
		plenary=$data/site/pack/molune/start/plenary.nvim
		;;
esac

if [[ -L "$dest" ]] || [[ -e "$dest" && ! -f "$dest/.molune-managed" ]]; then
	printf 'Refusing to replace %s\n' "$dest" >&2
	exit 1
fi

if "$update" && [[ ! -f "$dest/.molune-managed" ]]; then
	printf 'No managed Molune adapter found at %s. Run without --update to install.\n' "$dest" >&2
	exit 1
fi

molune_bin=
for dir in "$HOME/.local/bin" /usr/bin "$PWD"; do
	if [[ -f "$dir/molune" && -x "$dir/molune" && -f "$dir/mo" && -x "$dir/mo" ]]; then
		molune_bin=$dir
		break
	fi
done
if [[ -z "$molune_bin" ]]; then
	printf 'No executable molune and mo pair found in %s, /usr/bin, or %s.\n' "$HOME/.local/bin" "$PWD" >&2
	exit 1
fi

mkdir -p -- "$(dirname -- "$dest")"
stage=$(mktemp -d "$(dirname -- "$dest")/.molune-install.XXXXXX")
cleanup() {
	if [[ ! -e "$dest" && -d "$stage/previous" ]]; then
		mv -- "$stage/previous" "$dest" || return
	fi
	rm -rf -- "$stage"
}
trap cleanup EXIT

fetch() {
	local url=$1 commit=$2 tree=$3
	git init -q "$tree"
	git -C "$tree" fetch -q --depth=1 "$url" "$commit"
	git -C "$tree" checkout -q --detach FETCH_HEAD
}

upstream=$stage/upstream
fetch https://github.com/mikavilpas/yazi.nvim.git edb8d0563690b931fb9c3dfdee9d15c6b7a607a7 "$upstream"
plugin=$stage/molune.nvim
mkdir -p "$plugin/bin" "$plugin/lua" "$plugin/plugin"
cp "$upstream/LICENSE" "$plugin/LICENSE"
cp -R "$upstream/lua/yazi" "$plugin/lua/molune"
cp "$upstream/lua/yazi.lua" "$plugin/lua/molune.lua"
cp "$upstream/plugin/yazi.lua" "$plugin/plugin/molune.lua"
python3 - "$plugin" "$molune_bin" <<'PY'
import re
import shlex
import sys
from pathlib import Path

root = Path(sys.argv[1])
installed_bin = Path(sys.argv[2])
for name in ("molune", "mo"):
    launcher = root / "bin" / name
    profile = "MOLUNE_PROFILE=1 " if name == "mo" else ""
    tmux = "unset TMUX_PANE\n" if name == "molune" else ""
    launcher.write_text(f'#!/bin/sh\n{tmux}{profile}exec {shlex.quote(str(installed_bin / name))} "$@"\n')
    launcher.chmod(0o755)

for path in root.rglob('*.lua'):
    source = path.read_text()
    source = re.sub(r'(["\'])yazi(?=[.\'"])', r'\1molune', source)
    source = source.replace('Yazi', 'Molune').replace('`yazi`', '`molune`')
    source = source.replace('No running Molune instance found', 'No running Yazi instance found')
    path.write_text(source)

def edit(relative, old, new):
    path = root / relative
    source = path.read_text()
    if old not in source:
        raise RuntimeError(f'Pinned upstream source changed: {relative}')
    path.write_text(source.replace(old, new, 1))

executables = 'require("molune.executables")'
for relative, old, new in [
    ('utils.lua', 'executable("molune")', f'executable({executables}.molune)'),
    ('utils.lua', 'executable("ya")', f'executable({executables}.mo)'),
    ('health.lua', 'executable("molune")', f'executable({executables}.molune)'),
    ('health.lua', 'executable("ya")', f'executable({executables}.mo)'),
    ('health.lua', 'system("yazi --version")', f'system({{ {executables}.molune, "--version" }})'),
    ('health.lua', 'system("ya --version")', f'system({{ {executables}.mo, "--version" }})'),
    ('process/ya_process.lua', '{ "molune" }', f'{{ {executables}.molune }}'),
    ('process/event_source/ya_sub.lua', '    "ya",', f'    {executables}.mo,'),
    ('process/yazi_process_api.lua', '{ "ya", "emit-to"', f'{{ {executables}.mo, "emit-to"'),
    ('config.lua', 'open_for_directories = false', 'open_for_directories = true'),
    ('config.lua', 'enable_mouse_support = false,', """enable_mouse_support = true,
    split_width = 0.35,
    split_side = "right",
    native_mode = false,"""),
    ('config.lua', 'show_help = "<f1>"', 'show_help = false'),
    ('config.lua', 'open_file_in_tab = "<c-t>"', 'open_file_in_tab = false'),
    ('config.lua', 'grep_in_directory = "<c-s>"', 'grep_in_directory = false'),
    ('config.lua', 'open_and_pick_window = "<c-o>"', 'open_and_pick_window = false'),
    ('commands.lua', 'require("molune").yazi()',
     'require("molune").molune(opts.bang and { native_mode = true, keymaps = false } or nil)'),
    ('process/ya_process.lua',
     '  table.insert(command_words, "--chooser-file")\n  table.insert(command_words, self.config.chosen_file_path)',
     '  if not self.config.native_mode then\n    table.insert(command_words, "--chooser-file")\n'
     '    table.insert(command_words, self.config.chosen_file_path)\n  end'),
    ('process/yazi_process.lua', 'YAZI_CONFIG_HOME = config.config_home,', 'MOLUNE_CONFIG_HOME = config.config_home,'),
    ('config.lua', 'cycle_open_buffers = "<tab>"', 'cycle_open_buffers = false'),
    ('config.lua', r'change_working_directory = "<c-\\>"', 'change_working_directory = false'),
    ('process/yazi_process.lua', '    NVIM_CWD = vim.uv.cwd(),', '''
    NVIM_CWD = vim.uv.cwd(),
    MOLUNE_PROFILE = "1",
    MOLUNE_PROJECT_ROOT = vim.fs.root(paths[1].filename, { ".git" }) or vim.uv.cwd(),
    PATH = require("molune.executables").bin .. ":" .. vim.env.PATH,'''.lstrip('\n')),
]:
    edit('lua/molune/' + relative, old, new)
edit('lua/molune.lua', 'function M.yazi(', 'function M.molune(')
edit('lua/molune.lua', 'if config.keymaps ~= false then', 'if not config.native_mode and config.keymaps ~= false then')
edit('lua/molune.lua', 'local yazi_augroup = vim.api.nvim_create_augroup("molune", { clear = true })',
     'local yazi_augroup = vim.api.nvim_create_augroup("MoluneExplorer", { clear = true })')
edit('lua/molune.lua', '  if M.config.open_for_directories == true then\n'
     '    Log:debug("Hijacking netrw to open yazi for directories")\n'
     '    require("molune.hijack_netrw").hijack_netrw(yazi_augroup)\n  end',
     '  require("molune.hijack_netrw").setup(yazi_augroup)')


edit('lua/molune/window.lua', '  if self.config.hooks.before_opening_window ~= nil then', """
  if self.config.split_width ~= false then
    local width = self.config.split_width
    local side = self.config.split_side
    assert(type(width) == "number" and width > 0 and width < 1, "split_width must be between 0 and 1")
    assert(side == "left" or side == "right", "split_side must be left or right")
    opts = {
      win = 0,
      split = side,
      width = math.max(1, math.floor(vim.api.nvim_win_get_width(0) * width)),
      style = "minimal",
    }
  end

  if self.config.hooks.before_opening_window ~= nil then""".lstrip("\n"))
edit('lua/molune/window.lua', '      local dims = get_window_dimensions(self.config)',
     '      if opts.split ~= nil then return end\n      local dims = get_window_dimensions(self.config)')

window = root / "lua/molune/window.lua"
source = window.read_text().replace("add_hacky_mouse_support", "enable_terminal_mouse")
start = source.index("--- Compatibility with tmux and neovim mouse support")
window.write_text(source[:start] + """-- Neovim forwards mouse events to terminal jobs that request them.
function MoluneFloatingWindow:enable_terminal_mouse(buffer)
  local saved
  local function enable()
    if saved == nil then
      saved = vim.o.mouse
    end
    if not vim.o.mouse:find("a", 1, true) then
      vim.o.mouse = "a"
    end
  end
  local function restore()
    if saved ~= nil then
      vim.o.mouse = saved
      saved = nil
    end
  end
  vim.api.nvim_create_autocmd({ "TermEnter", "WinEnter" }, { buffer = buffer, callback = enable })
  vim.api.nvim_create_autocmd({ "TermLeave", "WinLeave", "BufWipeout" }, { buffer = buffer, callback = restore })
  self.cleanup = restore
end

return M
""")

for path in root.rglob('*.lua'):
    source = path.read_text()
    updated = re.sub(r'\.yazi(?=\()', '.molune', source)
    updated = updated.replace('`ya`', '`mo`').replace('parse_version("ya",', 'parse_version("mo",')
    if source != updated:
        path.write_text(updated)

(root / 'lua/molune/executables.lua').write_text('''
local source = debug.getinfo(1, "S").source:sub(2)
local bin = vim.fs.joinpath(vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(source))), "bin")
return { bin = bin, molune = vim.fs.joinpath(bin, "molune"), mo = vim.fs.joinpath(bin, "mo") }
'''.lstrip())
(root / "lua/molune/hijack_netrw.lua").write_text("""
local M = {}

local function directory()
  local name = vim.api.nvim_buf_get_name(0)
  if name:find("://", 1, true) then return end
  if vim.bo.filetype == "netrw" then name = vim.b.netrw_curdir or name end
  if vim.fn.isdirectory(name) == 1 then return vim.fn.fnamemodify(name, ":p") end
end

local function adopt_directory()
  local path = directory()
  if not path or vim.g.SessionLoad == 1 then return end
  local win, buf = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
  vim.schedule(function()
    local molune = require("molune")
    if not molune.config.open_for_directories or vim.g.SessionLoad == 1
      or vim.api.nvim_get_current_win() ~= win or vim.api.nvim_get_current_buf() ~= buf
      or directory() ~= path or vim.bo[buf].modified then
      return
    end

    local alternate = vim.fn.bufnr("#")
    if alternate < 1 or alternate == buf or not vim.api.nvim_buf_is_loaded(alternate)
      or vim.bo[alternate].buftype ~= "" or vim.bo[alternate].filetype == "netrw"
      or vim.fn.isdirectory(vim.api.nvim_buf_get_name(alternate)) == 1 then
      alternate = vim.api.nvim_create_buf(true, false)
    end
    vim.api.nvim_win_set_buf(win, alternate)
    if #vim.fn.win_findbuf(buf) == 0 then
      pcall(vim.api.nvim_buf_delete, buf, {})
    end
    molune.molune(nil, path)
  end)
end

function M.setup(group)
  if not require("molune").config.open_for_directories then return end
  vim.api.nvim_create_autocmd({ "BufEnter", "VimEnter" }, {
    group = group,
    callback = adopt_directory,
    desc = "Open local directories in Molune",
  })
  adopt_directory()
end

return M
""".lstrip())
plugin_file = root / "plugin/molune.lua"
plugin_file.write_text(plugin_file.read_text() + """
-- Wait for editor configuration and package dependencies to load.
vim.schedule(function()
  local molune = require("molune")
  if not molune.configured then molune.setup() end
end)
""")
edit("lua/molune.lua", "function M.setup(opts)", "function M.setup(opts)\n  M.configured = true")

(root / 'UPSTREAM').write_text('mikavilpas/yazi.nvim\nedb8d0563690b931fb9c3dfdee9d15c6b7a607a7\n')
(root / '.molune-managed').touch()
PY

if [[ "$mode" == --native && ! -d "$plenary" ]]; then
	fetch https://github.com/nvim-lua/plenary.nvim.git 74b06c6c75e4eeb3108ec01852001636d85a932b "$stage/plenary.nvim"
	mv -- "$stage/plenary.nvim" "$plenary"
fi
action=Installed
if [[ -d "$dest" ]]; then
	action=Updated
	mv -- "$dest" "$stage/previous"
fi
mv -- "$plugin" "$dest"

if [[ "$mode" == --lazyvim ]]; then
	mkdir -p -- "$(dirname -- "$spec")"
	python3 - "$dest" "$spec" <<'PY'
import json
import sys
import tempfile
from pathlib import Path
dest, spec = sys.argv[1:]
target = Path(spec)
spec = '''-- Managed by Molune install-nvim.sh
return {
  {
    name = "molune.nvim",
    dir = %s,
    lazy = false,
    dependencies = { "nvim-lua/plenary.nvim" },
    keys = {
      { "<leader>fm", "<cmd>Molune<cr>", desc = "Molune at current file" },
    },
    opts = {},
  },
}
''' % json.dumps(dest, ensure_ascii=False)
if target.exists():
    previous = target.read_text()
    if previous != spec.replace('    lazy = false,', '    cmd = "Molune",', 1):
        if previous != spec and 'cmd = "Molune"' in previous:
            print(f'For explorer startup, replace cmd = "Molune" with lazy = false in {target}.')
        sys.exit(0)

with tempfile.NamedTemporaryFile(mode="w", dir=target.parent, delete=False) as staged:
    staged.write(spec)
Path(staged.name).replace(target)
PY
fi

printf '%s Molune in %s\nRestart Neovim and run :Molune.\n' "$action" "$dest"
