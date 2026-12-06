<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/molune-splash.png">
  <img src="docs/logo-light.png" alt="Molune" width="420">
</picture>

# Molune

**Terminal-native. Graphically intuitive. Intentionally self-ricing.**

A lightweight file manager combining Yazi-inspired workflows with the familiarity of Dolphin.

Your terminal. Your colours. Your aesthetic.

[![Release](https://img.shields.io/github/v/release/golune/molune?style=flat-square&color=8C5862)](https://github.com/golune/molune/releases/latest)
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

<details>
<summary>Molune preview & ram usage</summary>
  
[Watch the demonstration](https://files.catbox.moe/a6wtp4.mp4)

</details>

## A different approach to file management

Molune bridges terminal-first and desktop-first file management. Navigate with your keyboard, your mouse, or both. Its icon grid, clickable breadcrumbs and Places sidebar provide a familiar layout without imposing a separate colour scheme on your desktop.

Built upon [Yazi](https://github.com/sxyazi/yazi), Molune is an MIT-licensed fork with a distinct interface and workflow. Hidden files are visible by default.

## Features

| Interface | File operations |
| --- | --- |
| Icon grid, list and detailed views | Copy, cut, paste, staged moves and conflict review |
| Clickable breadcrumbs and editable Places | Trash and restoration |
| Mouse, keyboard and trackpad navigation with drag selection | Clipboard image saving |
| Terminal palette inheritance and a two-pane tmux view | TAR.GZ and ZIP compression and extraction, including password-protected ZIPs |
| Configurable shortcuts, folder rules and startup profiles | SHA-256 and SHA-512 checksums |
| Optional animated splash and preview limits | Background tasks and retryable copies |

**Beyond local files:** removable volumes through UDisks2, saved SFTP connections with host-key verification, Neovim and LazyVim integration, Lua plugins and an optional Argon2id-backed interface lock.

| Command | Purpose |
| --- | --- |
| `molune` | Browse, preview, organize and transfer files. |
| `mo` | Manage plugins, inspect the environment, report status and send commands to running Molune instances. |

## Performance

Molune defaults to at most two Tokio runtime workers. Set `TOKIO_WORKER_THREADS` before launch to choose another count. The optional `dev-small` Cargo profile retains debug assertions and uses light optimization and symbol stripping. Use the ordinary development profile when you need debugger symbols.

| Linux workload | Previous debug build peak RSS | Current debug peak RSS | Current `dev-small` peak RSS |
| --- | ---: | ---: | ---: |
| 170 text files | 92.2 MiB | 81.8 MiB | 48.5 MiB |
| 12,000 text files | 97.5 MiB | 86.0 MiB | 52.4 MiB |
| 24 PNGs with Sixel previews | 148.4 MiB | 132.9 MiB | 84.6 MiB |

These are medians of two runs per binary on the same Linux machine, using the same presets, benchmark fixtures, and filesystem for the executables. The plain debug baseline predates the worker cap. The smaller profile met 70 MiB in both text listings. Sixel photo previews peaked above that target. On disk, the profile reduced `molune` from 261.7 to 55.6 MiB and `mo` from 206.9 to 42.6 MiB, compared with the current plain debug build.

```sh
cargo build --locked --profile dev-small --bin molune --bin mo
python3 scripts/benchmark-dev.py target/dev-small/molune
```

Molune uses the system allocator by default, bounded cached directory listings and task logs, and activity-driven progress updates. Bundled plugins, preview workers and fallback watchers load when needed. The preview pane starts closed. When opened, it preloads nearby media by default so a photo folder can be browsed without decoding every visible image in the background.

| Linux development workload | Peak RSS, before → after | Settled RSS, before → after | p95 key to next frame, before → after |
| --- | ---: | ---: | ---: |
| 170 text files | 82.8 → 82.4 MiB | 82.8 → 82.4 MiB | 51.8 → 50.6 ms |
| 12,000 text files | 87.0 → 87.3 MiB | 87.0 → 87.3 MiB | 52.6 → 51.9 ms |
| 24 PNGs, 1920×1080, Sixel previews | 162.7 → 144.6 MiB | 162.7 → 144.6 MiB | 30.5 → 29.3 ms |

The earlier preview and cache measurements above are medians of three runs against the `135c47a0` development baseline and the updated build on the same Linux machine. RSS comes from `/proc`. The 118×40 simulated terminal sent 20 navigation keys per run with the splash disabled. The frame measurement ends at the first synchronized frame after each key. It does not measure Sixel decode or display completion. The photo workload used about 11% less peak RSS. The text workloads were within about 0.4 MiB of the baseline.

Run [the development benchmark](scripts/benchmark-dev.py) with the path to a debug binary. Use separate source checkouts and Cargo target directories when comparing revisions because debug binaries load presets from their source checkout. These results describe development builds and cannot be compared directly with release RSS.

## Installation

Precompiled binaries are available from the [latest release](https://github.com/golune/molune/releases/latest). Review the release notes and installation script before running them.

### Source

Install Rust 1.99 or newer, Git, and a C toolchain. From the checkout, install both executables.

```sh
git clone --branch molune https://github.com/golune/molune.git
cd molune
cargo build --locked --release --bin molune --bin mo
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

### Nushell completions

Import the completion modules from the checkout or release archive. They use the installed `molune` and `mo` executables to generate candidates.

```nu
use /path/to/completions/molune.nu
use /path/to/completions/mo.nu
```

### Optional tools

| Tool | Enables |
| --- | --- |
| Nerd Font | File and folder icons in the terminal. |
| `wl-clipboard` or `xclip` | Desktop clipboard images on Wayland or X11, respectively. |
| `tar` | TAR.GZ creation. |
| `bsdtar` (libarchive) | Plain ZIP creation and extraction, and TAR.GZ extraction. |
| 7-Zip (`7zz` or `7z`) | Password-protected ZIP creation and extraction, plus a fallback for plain ZIP and TAR.GZ extraction. |
| `tmux` | Two-pane Split view inside a tmux session. |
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
| **g p** | Open or edit Places. |
| **WASD / arrows** | Move through the grid. Left or Up at the first grid item opens its parent. |
| **Backspace / Esc** | Backspace goes to the parent. Esc first dismisses the active mode or staged move. |
| **Enter** | Select the focused item. Press again to open it, extract a ZIP or TAR.GZ, or run an executable. |
| **Shift+C / Shift+X / Shift+P** | Copy, cut, and paste. With no pending file copy or cut, Shift+P checks for a clipboard image. |
| **Shift+M / Shift+Alt+M** | Stage and confirm a local move, or enter and review a destination path. |
| **Shift+N / (+)** | Choose File or Folder, then enter the new item’s name. |
| **Shift+F** | Find a file or folder by name in the current directory. |
| **g U** | Undo the last eligible single-file rename on Linux in this session. |
| **F2 / F6 / Shift+L** | Rename, select a sort order, or change the listing view. |
| **Delete / Shift+D** | Move to Trash or permanently delete, respectively. |
| **Shift+Z / Shift+Alt+Z** | Create a ZIP or enter and confirm a password for AES-256 encryption. |
| **Right-click / Shift+F10 / `g m`** | Open context actions. Right-click blank space for paste and creation in the current folder. |
| **Split / `g v`** | Toggle a second Molune pane in a standalone tmux window. |
| **Alt+Left / Alt+Right** | Switch focus to the other Molune pane when split. |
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

Drag with the left button in the file pane to select a rectangle of visible items. Hold **Ctrl** to add the rectangle to the current selection. **Esc** cancels an active drag. Molune blends the overlay with the reported terminal background and uses a reverse-video outline when that color is unavailable. This requires click and drag reports from the terminal. **Enter** remains available for keyboard selection.

Right-click a folder to **Pin to Places**. Right-click its sidebar entry to unpin, label, or reorder it. Use **g p** to open and edit Places from the keyboard. Set `recent_places` to enable a session-only list of recent local directories.

### Create and find files

Click **(+)** in the top-right toolbar or press **Shift+N**. Choose **File** or **Folder** with WASD, the arrow keys, or the mouse, then enter a name such as `notes.txt` or `Drafts`. Existing items are preserved.

Press **Shift+F**, enter part of a name, then choose a match with the arrow keys or mouse. Enter focuses the match in the file list. The search covers the entries shown in the current directory and respects the hidden-files setting and any active filter. Use `g s` for recursive filename search. The separate `/` find command still uses `n` and `g N` to jump to its next or previous match.

The built-in search matches literal text and puts prefix matches first. To rank fuzzy matches, install `fzf` and set `search_backend = "fzf"` under `[mgr]`. Molune runs fzf in the background and shows its results in the same picker, best matches first. If fzf cannot run, Molune falls back to the built-in search.

Press **Esc** to cancel a filename or search prompt immediately. While a prompt is open, ordinary text goes to that prompt. It never falls through to the file manager’s shortcuts.

### Clipboard images

Copy an image, navigate to the destination folder, then press **Shift+P**. The filename popup selects the part before the extension so you can type a name immediately. Press Enter to save or Ctrl+C to cancel. If the name already exists, Molune asks for confirmation before replacing it. Choosing **No** keeps the existing file.

If you have files queued for paste, use **Ctrl+Shift+V** when the terminal forwards it, or press **Shift+Y** to clear the queued files before pressing **Shift+P**. PNG, JPEG, WebP, GIF, BMP, and TIFF are supported through desktop clipboard helpers or terminal MIME paste.

### Context menus and checksums

Right-click a file or folder for actions such as Copy, Cut, Rename, and Inspect. Both **Move to Trash…** and **Delete permanently…** always ask for confirmation from this menu. Right-click empty space to paste or create a file or folder in the current directory, or right-click a folder and choose **Paste into folder** to paste without opening it. Both use unique names when an item already exists.

With one regular local file copied or cut, right-click another regular local file and choose **Paste and replace file…**. Compare both paths, sizes, and modification times, then confirm with **Yes** or **No**. The copy is staged before replacing the destination. Hover to highlight a menu option, and click to choose it.

Choose **Read SHA checksum…** from a file’s context menu, or press `c h` on the focused file. Molune reads the file in chunks to calculate SHA-256 or SHA-512. The result can be copied to the clipboard.

### Archives

Select files or folders in the same local directory and open the context menu. Choose **Compress to .tar.gz**, **Compress to .zip**, or **Compress to password-protected .zip…**. Encrypted ZIP creation asks for the password twice and uses AES-256. For ZIP, TAR.GZ, or TGZ files, choose **Decompress**, or press Enter twice on the focused archive. Molune asks for the password when needed. Extracted contents and new archives are given unique destination names when a name is already taken.

### Split view

Inside a standalone tmux window, click **Split** or press `g v` to open a second Molune process in the same folder. It skips the splash and navigates independently. Switch focus with Alt+Left or Alt+Right. Toggle Split again to zoom the active pane while preserving both sessions. Split manages at most two panes per window.

### Moves and Trash

When a normal paste or staged move finds destination conflicts, review the batch and choose **Skip conflicts**, **Keep both**, **Replace existing local regular files**, or **Cancel entire batch**. Keep Both uses the file engine’s non-overwriting destination reservation. Explicit replacement is limited to compatible local regular files and checks source and destination identity before committing. Directory and symlink conflicts can be skipped or kept under another name.


Press **Shift+M**, navigate to the destination, and press **Shift+M** again. **Shift+Alt+M** opens a path prompt and displays the proposed destination before confirming. For SFTP, use Copy and Paste, then inspect the copied file before removing its original.

Open **Trash** from Places to restore files to their original location. Right-click an entry and choose **Restore to original location**, or use **Ctrl+Shift+Z**. Permanent deletion has a separate shortcut and configurable confirmation.

### Devices

The **Devices** section shows removable volumes where the platform supplies partition information. Open a mounted volume by clicking its name. On Linux with UDisks2, click an unmounted volume to mount it and open its mount point, or right-click a mounted volume to unmount it. Use the **Devices** heading when the sidebar is too short to show every volume. The system manages mount permissions and reports busy volumes. Molune yields the terminal while UDisks2 runs so the system can request authorization.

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

Drag-and-drop can also stream files through a terminal that supports the drag-and-drop protocol, including when Molune is running over SSH. Copy and Paste remain available from the keyboard.

Molune can use your SSH agent. It checks a configured host-key fingerprint or your OpenSSH `known_hosts` file. Verify the host key through a trusted channel before saving it. Open Network, choose the connection, and use the same copy/paste and task UI as for local files. A remote directory such as `sftp://workbench//srv/shared` can also be added to `pinned_folders`. SFTP is the first supported network workflow in Places. SMB discovery and a peer-to-peer sharing service are outside the current feature set.

</details>

<details>
<summary><b>Configuration and optional session lock</b></summary>

## Configuration
See the [complete configuration reference](CONFIG.md) for every setting, including inherited Yazi options.

Molune reads `molune.toml` from `$XDG_CONFIG_HOME/molune` (usually `~/.config/molune`) on Unix and from `%APPDATA%\molune\config` on Windows. Set `MOLUNE_CONFIG_HOME` to an absolute path to use a different directory. Keep `keymap.toml`, `theme.toml`, `vfs.toml`, and `init.lua` there as well.

If your Molune directory already contains `yazi.toml`, rename it to `molune.toml` when convenient. Molune still reads the old filename in its own config directory when `molune.toml` is absent. If you previously used `YAZI_CONFIG_HOME` to point Molune elsewhere, set `MOLUNE_CONFIG_HOME` instead. Your upstream Yazi config directory stays separate.

```toml
[mgr]
pinned_folders = ["~", "~/Projects", "~/Downloads"]
edit_places = true
place_labels = { "~/Projects" = "Work" }
recent_places = 0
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
sort_dir_first = true
show_hidden = false

[preview]
max_source_bytes = 0
disabled_mimes = []
image_workers = 2
preload_radius = 1

[tasks]
preload_without_preview = false
```

- Places starts with `pinned_folders` in configuration order. Interactive edits take precedence and are stored under the Molune state directory. Set `edit_places = false` to use only configuration. `recent_places` defaults to zero and is capped at 50.
- Folder rules apply to the named directory. They support `sort_dir_first`, `sort_sensitive` and `sort_translit` in addition to the settings shown. A manually selected view takes precedence while that folder is in tab history.
- For a permanent delete spanning multiple folders, Molune asks for confirmation if any selected item requires it.
- `history_files` controls the number of file entries to keep in cached directory listings per tab. Molune can remember the cursor and view for a folder while reloading its listing on the next visit.
- With the preview pane closed, Molune skips preview work. Enable `preload_without_preview` if a plugin needs background preloading with the pane closed.
- `max_source_bytes` limits file size for previews and preloads. Zero uses the inherited behavior. `disabled_mimes` accepts exact MIME types and patterns such as `image/*`. `image_workers` limits simultaneous built-in image decode and resize work. `preload_radius` limits speculative built-in media preloads to nearby entries when a page is loaded. Set it to zero for on-demand previews or 255 for page-wide preloading. The inherited `[tasks].image_alloc` and `image_bound` settings still govern per-image decoding.
- The animated splash supports Kitty graphics, Sixel, and iTerm2 graphics where available, with a text fallback. Set `splash = false` to go straight to your files.

To launch with different settings, create a partial file under `profiles/` in your Molune config directory. For example, put `[mgr]` and `splash = false` in `profiles/tty.toml` and run `MOLUNE_STARTUP_PROFILE=tty molune`. Named profiles layer over `molune.toml` and share its keymap, theme, VFS settings, and Places state.

From a shell with the current instance’s `YAZI_PID` set, run `mo status` to get JSON with schema version, current directory, selection, and active and failed task counts. The status command is read-only and uses the existing local DDS connection.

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

The installer looks for an executable `molune` and `mo` pair in `~/.local/bin`, then `/usr/bin`, then the current directory. The script installs a user-local adapter that launches those executables in place. It is based on [yazi.nvim](https://github.com/mikavilpas/yazi.nvim) and detects a typical LazyVim setup. Pass `--lazyvim` to generate a lazy.nvim spec or `--native` to use Neovim’s built-in package loader. Both modes honor `NVIM_APPNAME` and the XDG config and data paths.

- `:Molune` opens a mouse-enabled right split at 35% of the current editor window’s width. Use `:Molune!` for standalone file actions inside the split, including executing files and opening them with Molune’s configured openers. Press Ctrl+\, then Ctrl+N to leave terminal input mode and use Neovim’s window commands. Image rendering depends on the embedded terminal, and Molune’s own tmux Split action is available in standalone sessions.
- Molune takes over local directory browsing by default. Use `nvim .`, `:edit /path/to/dir`, or `:Explore`. Set `open_for_directories = false` in the adapter options to keep netrw. For a customized LazyVim spec, use `lazy = false` and remove the `cmd = "Molune"` trigger so the adapter loads at startup.
- Use `:Molune` at the current file, `:Molune cwd` at Neovim’s working directory, or **`<leader>fm`** with the generated LazyVim spec.
- **Project Root** in Places points to the nearest Git root or Neovim’s working directory.
- Inside Neovim, **Enter** opens a folder or returns a file. Select several files with **Space** and use **Enter** to return the selection.
- Run `./scripts/install-nvim.sh --update` to refresh the managed adapter and keep your customized LazyVim spec. Restart Neovim after updating.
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
| Performance | System allocator by default, bounded media preloading and cached listings, and progress updates driven by task activity. |

## About the project and contact

I started Molune to bridge terminal-first and desktop-first file management. Yazi provides the foundation, and Molune keeps the folder layout and mouse workflows I’m used to in desktop file managers. I developed the changes with ChatGPT’s help. The project is built for users who want that specific combination.

Email [wizard@cuck.stream](mailto:wizard@cuck.stream) about reproducible bugs, performance measurements, security reports, accessibility, documentation, packaging, feature ideas, or contributing. For bug reports, include your OS, terminal, Molune version, and steps to reproduce. See [Security](SECURITY.md) for private reporting and the maintainer’s OpenPGP key. See [Philosophy](PHILOSOPHY.md) for design principles and [Later](LATER.md) for deferred work.

## License

Molune and Yazi are available under the [MIT license](LICENSE). See [LICENSE-ICONS](LICENSE-ICONS) for icon asset licensing.
