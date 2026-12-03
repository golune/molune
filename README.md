<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/molune-splash.png">
  <img src="docs/logo-light.png" alt="Molune" width="420">
</picture>

# Molune

**Terminal-native. Graphically intuitive. Intentionally self-ricing.**

A lightweight file manager combining Yazi-inspired workflows with the familiarity of Dolphin.

Your terminal. Your colours. Your aesthetic.

[![Release](https://img.shields.io/github/v/release/golune/molune?sort=semver&style=flat-square&color=8C5862)](https://github.com/golune/molune/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-8C5862?style=flat-square)](LICENSE)
![Rust](https://img.shields.io/badge/language-Rust-8C5862?style=flat-square)
![Beta](https://img.shields.io/badge/status-beta-8C5862?style=flat-square)

[Features](#features) · [Installation](#installation) · [Performance](#performance) · [Documentation](#documentation)

</div>

![Molune file manager](molune-preview2.png)

<details>
<summary>Splash screen preview</summary>

![Molune splash screen](molune-preview1.png)

</details>

## A different approach to file management

Molune bridges terminal-first and desktop-first file management. Navigate with your keyboard, your mouse, or both. Its icon grid, clickable breadcrumbs and Places sidebar provide a familiar layout without imposing a separate colour scheme on your desktop.

Built upon [Yazi](https://github.com/sxyazi/yazi), Molune is an MIT-licensed fork with a distinct interface and workflow. Hidden files are visible by default.

## Features

| Interface | File operations |
| --- | --- |
| Icon grid, list and detailed views | Copy, cut, paste and staged moves |
| Clickable breadcrumbs and pinned folders | Trash and restoration |
| Mouse, keyboard and trackpad navigation | Clipboard image saving |
| Terminal palette inheritance | AES-256 encrypted ZIP archives |
| Configurable shortcuts and folder rules | SHA-256 and SHA-512 checksums |
| Animated splash and optional previews | Background tasks and retryable copies |

**Beyond local files:** removable volumes through UDisks2, saved SFTP connections with host-key verification, Neovim and LazyVim integration, Lua plugins and an optional Argon2id-backed interface lock.

| Command | Purpose |
| --- | --- |
| `molune` | Browse, preview, organize and transfer files. |
| `mo` | Manage plugins, inspect the environment and send commands to running Molune instances. |

## Performance

**Polish and performance are not mutually exclusive.**

Molune uses the system allocator by default, bounded cached directory listings and task logs, and activity-driven progress updates. Preview work is skipped when the preview pane is closed unless explicitly enabled.

| Debug-build measurement | Settled RSS |
| --- | ---: |
| Effectively uncapped history | ~103 MiB |
| Default history limit | ~93 MiB |
| Further optimization | ~84 MiB |

The original debug comparison covered 13 directories containing 65,000 files. The later optimized measurement is reported separately; identical test conditions have not been established here.

For comparisons, record the build profile, terminal size and image protocol, directory contents and preview settings. Compare debug and release measurements separately.

## Installation

Precompiled binaries are available from the [latest release](https://github.com/golune/molune/releases/latest). Review the release notes and installation script before running them.

### Source

Install Rust 1.99 or newer, Git, and a C toolchain. From the checkout, install both executables.

```sh
git clone --branch molune https://github.com/golune/molune.git
cd molune
cargo build --locked --release -p yazi-fm -p yazi-cli --bin molune --bin mo
mkdir -p "$HOME/.local/bin"
install -m 755 target/release/molune target/release/mo "$HOME/.local/bin/"
```

Add `~/.local/bin` to your `PATH`. To try the release build before installing it, run `./target/release/molune` from the checkout.

### Arch Linux and derivatives

Run `makepkg -si` from the checkout as your regular user. The [PKGBUILD](PKGBUILD) installs both commands, shell completions, and a desktop entry.

### Nix

```sh
nix run github:golune/molune/molune
nix profile install github:golune/molune/molune
```

The flake exposes a wrapped `molune` package with optional runtime tools and a smaller `molune-unwrapped` package for custom setups.

### Optional tools

| Tool | Enables |
| --- | --- |
| Nerd Font | File and folder icons in the terminal. |
| `wl-clipboard` or `xclip` | Desktop clipboard images on Wayland or X11, respectively. |
| 7-Zip (`7zz` or `7z`) | ZIP creation and extraction, including encrypted archives. |
| UDisks2 | Mount and unmount actions for removable volumes on Linux. |
| `fzf` | Optional fuzzy ranking for Shift+F, plus interactive fuzzy navigation. |
| `fd`, `ripgrep`, `zoxide` | Recursive filename search, content search, and recent folders. |
| FFmpeg, Poppler, ImageMagick | Additional preview formats. |

## Documentation

<details>
<summary><b>Everyday use and shortcuts</b></summary>

## Everyday use

| Shortcut | Action |
| --- | --- |
| **Tab / Shift+Tab** | Cycle through pinned folders. |
| **WASD / arrows** | Move through the grid. Left or Up at the first grid item opens its parent. |
| **Backspace / Esc** | Backspace goes to the parent. Esc first dismisses the active mode or staged move. |
| **Enter** | Select the focused item. Press again to open it, extract a ZIP, or run an executable. |
| **Shift+C / Shift+X / Shift+P** | Copy, cut, and paste. With no pending file copy or cut, Shift+P checks for a clipboard image. |
| **Shift+M / Shift+Alt+M** | Stage and confirm a local move, or enter and review a destination path. |
| **Shift+N / (+)** | Choose File or Folder, then enter the new item’s name. |
| **Shift+F** | Find a file or folder by name in the current directory. |
| **F2 / F6 / Shift+L** | Rename, select a sort order, or change the listing view. |
| **Delete / Shift+D** | Move to Trash or permanently delete, respectively. |
| **Shift+Z / Shift+Alt+Z** | Create a ZIP or enter and confirm a password for AES-256 encryption. |
| **Right-click / Shift+F10** | Open context actions. Right-click blank space to paste into the current folder. |
| **`c h`** | Read the focused file’s SHA-256 or SHA-512 checksum. |
| **Ctrl+Shift+V** | Paste a clipboard image directly when the terminal forwards this shortcut. |
| **`g t` / Ctrl+Shift+Z** | Open Trash or restore items from Trash, respectively. |
| **Shift+S / F1** | Open searchable shortcuts. |
| **F12** | Lock the current Molune session when a password verifier is configured. |
| **Ctrl+J** | Open Tasks. Enter inspects a task and **x** cancels it or dismisses its failure. |
| **`g u` / `g n`** | Open Devices or Network. |

Single-click selects, Ctrl-click adds or removes a selection, and double-click opens. Click the view label in the toolbar to change listings. Click the status bar’s task indicator to see active jobs or inspect failures. Failed jobs remain available in Tasks and are excluded from the active count. In Tasks, press **r** to retry a single failed file copy. If the destination already exists, the retry follows normal copy naming and preserves that file.

### Mouse and trackpad

Focus follows the pointer over files and folders by default. This moves focus while leaving the selection intact. Set `focus_follows_mouse = false` under `[mgr]` to turn it off. Hover still highlights menu and confirmation options.

In the file pane, vertical scrolling moves by rows and horizontal scrolling moves by items. Diagonal gestures use both axes when the terminal sends them as mouse-wheel events. The Places sidebar keeps its vertical scrolling behavior.

### Create and find files

Click **(+)** in the top-right toolbar or press **Shift+N**. Choose **File** or **Folder** with WASD, the arrow keys, or the mouse, then enter a name such as `notes.txt` or `Drafts`. Existing items are preserved.

Press **Shift+F**, enter part of a name, then choose a match with the arrow keys or mouse. Enter focuses the match in the file list. The search covers the entries shown in the current directory and respects the hidden-files setting and any active filter. Use `g s` for recursive filename search. The separate `/` find command still uses `n` and `g N` to jump to its next or previous match.

The built-in search matches literal text and puts prefix matches first. To rank fuzzy matches, install `fzf` and set `search_backend = "fzf"` under `[mgr]`. Molune runs fzf in the background and shows its results in the same picker, best matches first. If fzf cannot run, Molune falls back to the built-in search.

Press **Esc** to cancel a filename or search prompt immediately. While a prompt is open, ordinary text goes to that prompt. It never falls through to the file manager’s shortcuts.

### Clipboard images

Copy an image, navigate to the destination folder, then press **Shift+P**. The filename popup selects the part before the extension so you can type a name immediately. Press Enter to save or Ctrl+C to cancel. If the name already exists, Molune asks for confirmation before replacing it. Choosing **No** keeps the existing file.

If you have files queued for paste, use **Ctrl+Shift+V** when the terminal forwards it, or press **Shift+Y** to clear the queued files before pressing **Shift+P**. PNG, JPEG, WebP, GIF, BMP, and TIFF are supported through desktop clipboard helpers or terminal MIME paste.

### Context menus and checksums

Right-click a file or folder for actions such as Copy, Cut, Rename, and Inspect. Both **Move to Trash…** and **Delete permanently…** always ask for confirmation from this menu. Right-click empty space to paste into the current directory, or right-click a folder and choose **Paste into folder** to paste without opening it. Both use unique names when an item already exists.

With one regular local file copied or cut, right-click another regular local file and choose **Paste and replace file…**. Review both paths and confirm with **Yes** or **No**. The copy is staged before replacing the destination. Hover to highlight a menu option, and click to choose it.

Choose **Read SHA checksum…** from a file’s context menu, or press `c h` on the focused file. Molune reads the file in chunks to calculate SHA-256 or SHA-512. The result can be copied to the clipboard.

### Moves and Trash

Press **Shift+M**, navigate to the destination, and press **Shift+M** again. **Shift+Alt+M** opens a path prompt and displays the proposed destination before confirming. For SFTP, use Copy and Paste, then inspect the copied file before removing its original.

Open **Trash** from Places to restore files to their original location. Right-click an entry and choose **Restore to original location**, or use **Ctrl+Shift+Z**. Permanent deletion has a separate shortcut and configurable confirmation.

### Devices

The **Devices** section shows removable volumes where the platform supplies partition information. Open a mounted volume by clicking its name. On Linux with UDisks2, click an unmounted volume to mount it, or right-click a mounted volume to unmount it. Use the **Devices** heading when the sidebar is too short to show every volume. The system manages mount permissions and reports busy volumes.

### Network

Enable **Network** under `[mgr]` in `molune.toml` and add a named entry to `vfs.toml` in the same config directory.

```toml
# molune.toml
[mgr]
show_network = true
```

```toml
# vfs.toml
[sftp.workbench]
host = "files.example.org"
port = 22
user = "alex"
# key_file = "/home/alex/.ssh/id_ed25519"
# host_key = "SHA256:the-verified-server-key-fingerprint"
```

Molune can use your SSH agent. It checks a configured host-key fingerprint or your OpenSSH `known_hosts` file. Verify the host key through a trusted channel before saving it. Open Network, choose the connection, and use the same copy/paste and task UI as for local files. A remote directory such as `sftp://workbench//srv/shared` can also be added to `pinned_folders`. SFTP is the first supported network workflow in Places. SMB discovery and a peer-to-peer sharing service are outside the current feature set.

</details>

<details>
<summary><b>Configuration and optional session lock</b></summary>

## Configuration

Molune reads `molune.toml` from `$XDG_CONFIG_HOME/molune` (usually `~/.config/molune`) on Unix and from `%APPDATA%\molune\config` on Windows. Set `MOLUNE_CONFIG_HOME` to an absolute path to use a different directory. Keep `keymap.toml`, `theme.toml`, `vfs.toml`, and `init.lua` there as well.

If your Molune directory already contains `yazi.toml`, rename it to `molune.toml` when convenient. Molune still reads the old filename in its own config directory when `molune.toml` is absent. If you previously used `YAZI_CONFIG_HOME` to point Molune elsewhere, set `MOLUNE_CONFIG_HOME` instead. Your upstream Yazi config directory stays separate.

```toml
[mgr]
pinned_folders = ["~", "~/Projects", "~/Downloads"]
confirm_delete = true
splash = true
show_devices = true
focus_follows_mouse = true
show_network = false
history_files = 20000
search_backend = "builtin"
# ratio = [1, 4, 3] # Enable the optional preview pane.

[mgr.confirm_delete_in]
"~/Downloads" = false

[mgr.folder_rules."~/Projects"]
linemode = "details"
sort_by = "mtime"
sort_reverse = true
show_hidden = false

[tasks]
preload_without_preview = false
```

- Folder rules apply to the named directory. A manually selected view takes precedence while that folder is in tab history.
- For a permanent delete spanning multiple folders, Molune asks for confirmation if any selected item requires it.
- `history_files` controls the number of file entries to keep in cached directory listings per tab. Molune can remember the cursor and view for a folder while reloading its listing on the next visit.
- With the preview pane closed, Molune skips preview work. Enable `preload_without_preview` if a plugin needs background preloading with the pane closed.
- The animated splash supports Kitty graphics, Sixel, and iTerm2 graphics where available, with a text fallback. Set `splash = false` to go straight to your files.

Use [Yazi’s configuration documentation](https://yazi-rs.github.io/docs/configuration/overview) for inherited settings and plugin APIs. Use `mo --help` for commands specific to Molune’s companion executable.

### Optional session lock

Molune ships with the lock disabled. Generate a verifier using Bash without placing the password in shell history or command-line arguments.

```bash
read -rs -p 'Molune lock password: ' password
printf '\n' >&2
printf '%s' "$password" | mo lock-hash
unset password
```

Copy the generated Argon2id verifier to `molune.toml` and restart Molune.

```toml
[mgr]
lock_hash = '$argon2id$v=19$m=19456,t=2,p=1$…'
```

Press **F12** from the file pane to lock the session. Type the password and press **Enter** to unlock. **Esc** clears the unlock input. File jobs already in progress can continue. Use an empty `lock_hash` to disable the shortcut.

The lock protects the Molune interface during casual access. Use your operating-system screen lock for system-wide protection. Files, other terminals, and existing terminal scrollback remain accessible outside Molune.

</details>

<details>
<summary><b>Neovim and LazyVim integration</b></summary>

## Neovim and LazyVim

Run the installer from the checkout.

```sh
./scripts/install-nvim.sh
```

It builds the release binaries and installs a user-local adapter based on [yazi.nvim](https://github.com/mikavilpas/yazi.nvim) and detects a typical LazyVim setup. Pass `--lazyvim` to generate a lazy.nvim spec or `--native` to use Neovim’s built-in package loader. Both modes honor `NVIM_APPNAME` and the XDG config and data paths.

- Use `:Molune` at the current file, `:Molune cwd` at Neovim’s working directory, or **`<leader>fm`** with the generated LazyVim spec.
- **Project Root** in Places points to the nearest Git root or Neovim’s working directory.
- Inside Neovim, **Enter** opens a folder or returns a file. Select several files with **Space** and use **Enter** to return the selection.
- Run `:checkhealth molune` to check the installation. The adapter and upstream `:Yazi` can coexist. Set `EDITOR=nvim` to open text files from the standalone app.

</details>

## Project status

**Beta.** Molune is intended for daily local file management and editor workflows. Device handling and SFTP in Places are newer features and benefit from testing on different desktops, filesystems, and servers.

| Area | Current scope |
| --- | --- |
| Local workflows | Grid and list views, folder rules, staging and confirming moves, Trash, clipboard images, and archives. |
| Editor integration | User-local Neovim and LazyVim installation with a separate Lua namespace and runtime. |
| Devices | Removable-volume listing where supported by the platform, with UDisks2 actions on Linux. |
| Network | Saved SFTP connections and explicit copies with host-key verification. |
| Packaging | Source installation, Arch recipe, Nix flake, and release packaging assets. |
| Performance | System allocator by default, a small splash asset, bounded cached listings and task logs, and progress updates driven by task activity. |

## About the project and contact

I started Molune to bridge terminal-first and desktop-first file management. Yazi provides the foundation, and Molune keeps the folder layout and mouse workflows I’m used to in desktop file managers. I developed the changes with ChatGPT’s help. The project is built for users who want that specific combination.

Email [wizard@cuck.stream](mailto:wizard@cuck.stream) about reproducible bugs, performance measurements, security reports, accessibility, documentation, packaging, feature ideas, or contributing. For bug reports, include your OS, terminal, Molune version, and steps to reproduce. For security reports, please email me privately.

## License

Molune and Yazi are available under the [MIT license](LICENSE). See [LICENSE-ICONS](LICENSE-ICONS) for icon asset licensing.
