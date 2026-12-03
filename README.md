# About Molune

Molune is an MIT-licensed fork of Yazi with a two-pane terminal layout. Places are on the left, with a clickable breadcrumb toolbar above the icon grid. Hidden files are visible by default. The `mo` companion handles plugins, shell completion, and commands sent to running Molune sessions.

## Previews

![First preview.](molune-preview1.png)
![Second preview.](molune-preview2.png)

## Installation

**From source.** Install Rust 1.99 or later, Git, and your platform’s C toolchain. Build both commands from this checkout.

```sh
cargo install --locked --path yazi-fm --bin molune
cargo install --locked --path yazi-cli --bin mo
```

Ensure `~/.cargo/bin` is on your `PATH`. To run directly from the checkout, use `cargo run --locked -p yazi-fm --bin molune`.

**Arch Linux and derivatives.** From the checkout, run `makepkg -si` as your regular user. The included PKGBUILD builds the `molune` branch and installs both commands, shell completions, and a desktop entry.

**Nix.** Run `nix run github:golune/molune/molune` or install both commands with `nix profile install github:golune/molune/molune`. The flake exposes the wrapped `molune` and `molune-unwrapped` packages.

Install `wl-clipboard` on Wayland or `xclip` on X11 for desktop clipboard images, and install 7-Zip for archives. A Nerd Font supplies file and folder icons. Set `EDITOR=nvim` to open text files in Neovim when running standalone.

## Everyday controls

## Previews

![First preview.](molune-preview1.png)
![Second preview.](molune-preview2.png)

# Molune

| Shortcut | Action |
| --- | --- |
| Tab / Shift+Tab | Cycle through pinned folders. Click a Place to jump to it. |
| W / ↑ | Move up. Go to the parent folder at the first grid item. |
| S / ↓ | Move down. |
| A / ← | Move to the previous grid item. Go to the parent folder at the first item or in list views. |
| Backspace | Go to the parent folder in any view. |
| Esc | Cancel a staged move, dismiss the active mode, or go to the parent folder. |
| D / → | Move to the next grid item or enter the hovered folder in list views. |
| Enter | Select the focused item. Press Enter on it again to open it, extract a ZIP, or run an executable. |
| Shift+M | Stage the selection or focused item. Navigate to the destination and press Shift+M again. |
| Shift+Alt+M | Enter a destination path, then review the items and destination before confirming. |
| Shift+C / Shift+X / Shift+P | Copy, cut, or paste. With no pending file copy or cut, Shift+P prompts for an image filename. |
| Ctrl+Shift+V | Paste an image directly when the terminal forwards this shortcut. |
| Shift+D / Delete | Permanently delete / move to Trash. |
| Right-click / Shift+F10 | Open context actions. Right-click blank space for folder actions and image paste. |
| `g t` / Ctrl+Shift+Z | Open Trash / restore the selected or focused entries when in Trash. |
| Shift+Z / Shift+Alt+Z | Archive the hovered file or folder, with AES-256 encryption and two password prompts on Shift+Alt+Z. |
| Shift+L | Open the view picker. Click a view or use ↑/↓ and Enter. |
| F2 / F6 / Shift+S | Rename, pick a sort order, or see all shortcuts. |

The explorer follows the terminal palette. Click the view label in the toolbar to change listings, or click Shortcuts in the status bar to open help. The grid fits Nerd Font glyphs to the terminal’s cell size.

The startup splash follows the terminal palette and detects the terminal’s image capabilities. It supports Kitty graphics, Sixel, and iTerm2 graphics where available, with a text treatment for other terminals. Sixel encoding is built in.

ZIP creation and extraction use `7zz` or `7z`. Clipboard paste accepts PNG, JPEG, WebP, GIF, BMP, and TIFF from `wl-paste` on Wayland, `xclip` on X11, or a terminal that sends MIME clipboard data. The filename prompt selects the name before the extension. Type to replace it and press Enter to save. Existing files are protected from being overwritten.

## Configuration

On Linux and macOS, put these settings in `~/.config/molune/yazi.toml` (or `$XDG_CONFIG_HOME/molune/yazi.toml`). `YAZI_CONFIG_HOME` still takes an explicit config directory. To carry over existing preferences, copy the files you want from your Yazi config directory.

```toml
[mgr]
pinned_folders = ["~", "~/Projects", "~/Downloads"]
confirm_delete = true
splash = true

[mgr.confirm_delete_in]
"~/Downloads" = false

[mgr.folder_rules."~/Projects"]
linemode = "details"
sort_by = "mtime"
sort_reverse = true
show_hidden = false
```

Folder rules apply to the configured directory itself. A view chosen with Shift+L takes precedence while that folder remains in tab history. Delete overrides apply to files directly in that folder. For a selection spanning several folders, Molune asks for confirmation if any selected item requires it. Use `ratio = [1, 4, 3]` under `[mgr]` to show the optional preview pane or `splash = false` to open directly to your files. Molune skips previews and preloads while the preview pane is closed. Set `preload_without_preview = true` under `[tasks]` to keep background preloader plugins active with the pane closed.

Click a file or folder to select it. Double-click to open it. Ctrl-click adds or removes an item from the selection. Grid and list views use the same gestures. Within a tab, Molune remembers each visited folder’s view and focused item while that folder is in history.

## Neovim and LazyVim

Run the user-local installer from the checkout. It builds Molune and installs a namespaced adapter based on [yazi.nvim](https://github.com/mikavilpas/yazi.nvim), with its license and upstream revision bundled alongside the plugin.

```sh
./scripts/install-nvim.sh
```

The installer detects a typical LazyVim setup. Use `--lazyvim` to install a [lazy.nvim plugin spec](https://www.lazyvim.org/configuration/plugins) or `--native` to use Neovim’s built-in package loader. Both modes install per user and honor `NVIM_APPNAME` and the XDG config and data paths.

Run `:Molune` to start at the current file or `:Molune cwd` to start in Neovim’s working directory. The LazyVim spec also maps `<leader>fm`. The first entry under Places is the file’s nearest Git root or Neovim’s working directory when there is no Git root.

Inside Neovim, Enter descends into a focused directory or returns the focused file to the editor. Use Space to select several items and Enter to return the selection. The adapter uses its own Lua namespace, command, config directory, and file event socket, so the upstream Yazi plugin can run alongside it. The editor uses the same Molune configuration directory as the standalone app. Use `:checkhealth molune` after opening it once.

## Yazi and licensing

Molune is built on [Yazi](https://github.com/sxyazi/yazi) and preserves its Lua plugin API and configuration file names. Yazi’s documentation covers [configuration](https://yazi-rs.github.io/docs/configuration/overview) and [preview dependencies](https://yazi-rs.github.io/docs/image-preview/).

Molune and Yazi are available under the [MIT license](LICENSE). See [LICENSE-ICONS](LICENSE-ICONS) for icon assets.
