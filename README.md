# About Molune

Molune is an MIT-licensed fork of Yazi with a two-pane terminal layout. Places are on the left, with a clickable breadcrumb toolbar above the icon grid. Hidden files are visible by default. Run it from this checkout with `cargo run -p yazi-fm --bin molune`. Set `EDITOR=nvim` to open text files in Neovim from standalone Molune.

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
| Shift+C / Shift+X / Shift+P | Copy, cut, or paste. With no pending file copy or cut, Shift+P saves a clipboard image. |
| Ctrl+Shift+V | Paste an image directly when the terminal forwards this shortcut. |
| Shift+D / Delete | Permanently delete or move to Trash. |
| Shift+Z / Shift+Alt+Z | Archive the hovered file or folder, with AES-256 encryption and two password prompts on Shift+Alt+Z. |
| Shift+L | Open the view picker. Click a view or use ↑/↓ and Enter. |
| F2 / Shift+S | Rename or see all shortcuts. |

The explorer follows the terminal palette. Click the view label in the toolbar to change listings, or click Shortcuts in the status bar to open help. The grid fits Nerd Font glyphs to the terminal’s cell size.

The startup splash follows the terminal palette and detects the terminal’s image capabilities. It supports Kitty graphics, Sixel, and iTerm2 graphics where available, with a text treatment for other terminals. Sixel encoding is built in.

ZIP creation and extraction use `7zz` or `7z`. Clipboard paste accepts PNG, JPEG, WebP, and GIF from `wl-paste` on Wayland, `xclip` on X11, or a terminal that sends MIME clipboard data.

Add these settings to your existing `yazi.toml` to customize Places and permanent-delete prompts.

```toml
[mgr]
pinned_folders = ["~", "~/Projects", "~/Downloads"]
confirm_delete = true

[mgr.confirm_delete_in]
"~/Downloads" = false
```

Each override applies to files directly in that folder. For a selection spanning several folders, Molune asks for confirmation if any selected item requires it. Use `ratio = [1, 4, 3]` under `[mgr]` to show the optional preview pane.

Click a file or folder to select it. Double-click to open it. Ctrl-click adds or removes an item from the selection. Grid and list views use the same gestures. Within a tab, Molune remembers each visited folder’s view and focused item while that folder is in history.

## Neovim and LazyVim

Run the user-local installer from the checkout. It builds Molune and installs a namespaced adapter based on [yazi.nvim](https://github.com/mikavilpas/yazi.nvim), with its license and upstream revision bundled alongside the plugin.

```sh
./scripts/install-nvim.sh
```

The installer detects a typical LazyVim setup. Use `--lazyvim` to install a [lazy.nvim plugin spec](https://www.lazyvim.org/configuration/plugins) or `--native` to use Neovim’s built-in package loader. Both modes install per user and honor `NVIM_APPNAME` and the XDG config and data paths.

Run `:Molune` to start at the current file or `:Molune cwd` to start in Neovim’s working directory. The LazyVim spec also maps `<leader>fm`. The first entry under Places is the file’s nearest Git root or Neovim’s working directory when there is no Git root.

Inside Neovim, Enter descends into a focused directory or returns the focused file to the editor. Use Space to select several items and Enter to return the selection. The adapter uses its own Lua namespace, command, config directory, and file event socket, so the upstream Yazi plugin can run alongside it. The editor profile reads `molune/yazi.toml` under your XDG config directory. Use `:checkhealth molune` after opening it once.

<div align="center">
	<sup>Special thanks to:</sup><br>

| <a href="https://go.warp.dev/yazi" target="_blank"><img alt="Warp sponsorship" width=350 src="https://github.com/warpdotdev/brand-assets/blob/main/Github/Sponsor/Warp-Github-LG-02.png"><br><b>Warp, built for coding with multiple AI agents</b><br><sup>Available for macOS, Linux and Windows</sup></a> |
| ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |

</div>

## Yazi - ⚡️ Blazing Fast Terminal File Manager

Yazi (means "duck") is a terminal file manager written in Rust, based on non-blocking async I/O. It aims to provide an efficient, user-friendly, and customizable file management experience.

💡 A new article explaining its internal workings: [Why is Yazi Fast?](https://yazi-rs.github.io/blog/why-is-yazi-fast)

- 🚀 **Full Asynchronous Support**: All I/O operations are asynchronous, CPU tasks are spread across multiple threads, making the most of available resources.
- 💪 **Powerful Async Task Scheduling and Management**: Provides real-time progress updates, task cancellation, and internal task priority assignment.
- 🖼️ **Built-in Support for Multiple Image Protocols**: Also integrated with Überzug++ and Chafa, covering almost all terminals.
- 🌟 **Built-in Code Highlighting and Image Decoding**: Combined with the pre-loading mechanism, greatly accelerates image and normal file loading.
- 🔌 **Concurrent Plugin System**: UI plugins (rewriting most of the UI), functional plugins, custom previewer/preloader/spotter/fetcher; Just some pieces of Lua.
- ☁️ **Virtual Filesystem**: Remote file management, custom VFS provider, custom search engines.
- 📡 **Data Distribution Service**: Built on a client-server architecture (no additional server process required), integrated with a Lua-based publish-subscribe model, achieving cross-instance communication and state persistence.
- 📦 **Package Manager**: Install plugins and themes with one command, keeping them up-to-date, or pin them to a specific version.
- 🧰 Integration with ripgrep, fd, fzf, zoxide, [Rclone](https://github.com/yazi-rs/plugins/tree/main/rclone.yazi)
- 💫 Vim-like input/pick/confirm/which/notify component, auto-completion for cd paths
- 🏷️ Multi-Tab Support, Cross-directory selection, Scrollable Preview (for videos, PDFs, archives, code, directories, etc.)
- 🔄 Bulk Rename/Create, Archive Extraction, [Compress Files](https://github.com/yazi-rs/plugins/tree/main/compress.yazi), Visual Mode, File Chooser, [Git Integration](https://github.com/yazi-rs/plugins/tree/main/git.yazi), [Mount Manager](https://github.com/yazi-rs/plugins/tree/main/mount.yazi)
- 🎨 Theme System, Mouse Support, [Drag and Drop](https://yazi-rs.github.io/docs/dnd), Trash Bin, Custom Layouts, CSI u, OSC 52, CSI 2031
- ... and more!

https://github.com/sxyazi/yazi/assets/17523360/92ff23fa-0cd5-4f04-b387-894c12265cc7

## Project status

Public beta, can be used as a daily driver.

Yazi is currently in heavy development, expect breaking changes.

## Documentation

- Usage: https://yazi-rs.github.io/docs/installation
- Features: https://yazi-rs.github.io/features

## Discussion

- Discord Server (English mainly): https://discord.gg/qfADduSdJu
- Telegram Group (Chinese mainly): https://t.me/yazi_rs

## Image Preview

| Platform                                                                     | Protocol                               | Support                                |
| ---------------------------------------------------------------------------- | -------------------------------------- | -------------------------------------- |
| [kitty](https://github.com/kovidgoyal/kitty) (>= 0.28.0)                     | [Kitty unicode placeholders][kgp]      | ✅ Built-in                            |
| [iTerm2](https://iterm2.com)                                                 | [Inline images protocol][iip]          | ✅ Built-in                            |
| [WezTerm](https://github.com/wez/wezterm)                                    | [Inline images protocol][iip]          | ✅ Built-in                            |
| [Konsole](https://invent.kde.org/utilities/konsole)                          | [Kitty old protocol][kgp-old]          | ✅ Built-in                            |
| [foot](https://codeberg.org/dnkl/foot)                                       | [Sixel graphics format][sixel]         | ✅ Built-in                            |
| [Ghostty](https://github.com/ghostty-org/ghostty)                            | [Kitty unicode placeholders][kgp]      | ✅ Built-in                            |
| [Windows Terminal](https://github.com/microsoft/terminal) (>= v1.22.10352.0) | [Sixel graphics format][sixel]         | ✅ Built-in                            |
| [st-graphics](https://github.com/sergei-grechanik/st-graphics)               | [Kitty unicode placeholders][kgp]      | ✅ Built-in                            |
| [Warp](https://www.warp.dev) (macOS/Linux only)                              | [Inline images protocol][iip]          | ✅ Built-in                            |
| [Tabby](https://github.com/Eugeny/tabby)                                     | [Inline images protocol][iip]          | ✅ Built-in                            |
| [VSCode](https://github.com/microsoft/vscode)                                | [Inline images protocol][iip]          | ✅ Built-in                            |
| [Rio](https://github.com/raphamorim/rio) (>= 0.3.9)                          | [Kitty unicode placeholders][kgp]      | ✅ Built-in                            |
| [Black Box](https://gitlab.gnome.org/raggesilver/blackbox)                   | [Sixel graphics format][sixel]         | ✅ Built-in                            |
| [Bobcat](https://github.com/ismail-yilmaz/Bobcat)                            | [Inline images protocol][iip]          | ✅ Built-in                            |
| X11 / Wayland                                                                | Window system protocol                 | ☑️ [Überzug++][ueberzug] required      |
| Fallback                                                                     | [ASCII art (Unicode block)][ascii-art] | ☑️ [Chafa][chafa] required (>= 1.16.0) |

See https://yazi-rs.github.io/docs/image-preview for details.

<!-- Protocols -->

[kgp]: https://sw.kovidgoyal.net/kitty/graphics-protocol/#unicode-placeholders
[kgp-old]: https://github.com/sxyazi/yazi/blob/main/yazi-adapter/src/drivers/kgp_old.rs
[iip]: https://iterm2.com/documentation-images.html
[sixel]: https://www.vt100.net/docs/vt3xx-gp/chapter14.html
[ascii-art]: https://en.wikipedia.org/wiki/ASCII_art

<!-- Dependencies -->

[ueberzug]: https://github.com/jstkdng/ueberzugpp
[chafa]: https://hpjansson.org/chafa/

## Special Thanks

<img alt="RustRover logo" align="right" width="200" src="https://resources.jetbrains.com/storage/products/company/brand/logos/RustRover.svg">

Thanks to RustRover team for providing open-source licenses to support the maintenance of Yazi.

Active code contributors can contact @sxyazi to get a license (if any are still available).

## License

Yazi is MIT-licensed. For more information check the [LICENSE](LICENSE) file.
