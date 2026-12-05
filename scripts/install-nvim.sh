#!/usr/bin/env bash
set -euo pipefail

app=${NVIM_APPNAME:-nvim}
config=${XDG_CONFIG_HOME:-$HOME/.config}/$app
data=${XDG_DATA_HOME:-$HOME/.local/share}/$app
mode=${1:-}
if [[ -z "$mode" ]]; then
	if [[ -f "$config/lua/config/lazy.lua" || -f "$config/lazyvim.json" ]]; then
		mode=--lazyvim
	else
		mode=--native
	fi
fi

case "$mode" in
	--lazyvim)
		dest=$data/molune.nvim
		spec=$config/lua/plugins/molune.lua
		if [[ -L "$spec" ]] || { [[ -e "$spec" ]] && [[ "$(head -n 1 "$spec")" != '-- Managed by Molune install-nvim.sh' ]]; }; then
			printf 'Refusing to replace %s\n' "$spec" >&2
			exit 1
		fi
		;;
	--native)
		dest=$data/site/pack/molune/start/molune.nvim
		plenary=$data/site/pack/molune/start/plenary.nvim
		;;
	*)
		printf 'Usage: %s [--lazyvim|--native]\n' "$0" >&2
		exit 2
		;;
esac

if [[ -L "$dest" ]] || [[ -e "$dest" && ! -f "$dest/.molune-managed" ]]; then
	printf 'Refusing to replace %s\n' "$dest" >&2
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
    launcher.write_text(f'#!/bin/sh\n{profile}exec {shlex.quote(str(installed_bin / name))} "$@"\n')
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
    ('config.lua', 'enable_mouse_support = false', 'enable_mouse_support = true'),
    ('config.lua', 'cycle_open_buffers = "<tab>"', 'cycle_open_buffers = false'),
    ('process/yazi_process.lua', '    NVIM_CWD = vim.uv.cwd(),', '''
    NVIM_CWD = vim.uv.cwd(),
    MOLUNE_PROFILE = "1",
    MOLUNE_PROJECT_ROOT = vim.fs.root(paths[1].filename, { ".git" }) or vim.uv.cwd(),
    PATH = require("molune.executables").bin .. ":" .. vim.env.PATH,'''.lstrip('\n')),
]:
    edit('lua/molune/' + relative, old, new)
edit('lua/molune.lua', 'function M.yazi(', 'function M.molune(')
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
(root / 'UPSTREAM').write_text('mikavilpas/yazi.nvim\nedb8d0563690b931fb9c3dfdee9d15c6b7a607a7\n')
(root / '.molune-managed').touch()
PY

if [[ "$mode" == --native && ! -d "$plenary" ]]; then
	fetch https://github.com/nvim-lua/plenary.nvim.git 74b06c6c75e4eeb3108ec01852001636d85a932b "$stage/plenary.nvim"
	mv -- "$stage/plenary.nvim" "$plenary"
fi
if [[ -d "$dest" ]]; then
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
with tempfile.NamedTemporaryFile(mode="w", dir=target.parent, delete=False) as staged:
    staged.write('''-- Managed by Molune install-nvim.sh
return {
  {
    name = "molune.nvim",
    dir = %s,
    cmd = "Molune",
    dependencies = { "nvim-lua/plenary.nvim" },
    keys = {
      { "<leader>fm", "<cmd>Molune<cr>", desc = "Molune at current file" },
    },
    opts = {},
  },
}
''' % json.dumps(dest, ensure_ascii=False))
Path(staged.name).replace(target)
PY
fi

printf 'Installed Molune in %s\nRestart Neovim and run :Molune.\n' "$dest"
