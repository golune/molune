# Molune configuration

Molune uses the Yazi configuration format where the corresponding feature is still present. Defaults in this reference are Molune’s. A setting in an upstream example may have a different default here or may belong to a different version of the parser.

[Main settings](#molunetoml) · [Key bindings](#keymaptoml) · [Themes and icons](#themetoml) · [Virtual filesystems](#vfstoml) · [Lua and packages](#lua-and-packages) · [Environment and launch options](#environment-and-launch-options)

## Files and precedence

| File or directory | Purpose |
| --- | --- |
| `molune.toml` | File manager behavior, previews, openers, task limits, plugin routing and popup settings. |
| `profiles/<name>.toml` | Optional overlay on the main settings. |
| `keymap.toml` | Keyboard bindings by interface layer. |
| `theme.toml` | Styles, icons, flavors and plugin theme values. |
| `vfs.toml` | SFTP connections and Lua-backed filesystem services. |
| `init.lua` | Lua configuration and startup code. |
| `plugins/<name>.yazi/`, `flavors/<name>.yazi/` | User plugins and flavors. The directory suffix is inherited. |
| `package.toml` | Plugin and flavor dependencies managed by `mo pkg`. |

On Unix, the default directory is `$XDG_CONFIG_HOME/molune` or `~/.config/molune`. On Windows it is `%APPDATA%\molune\config`. An absolute `MOLUNE_CONFIG_HOME` replaces the config directory. If `molune.toml` is absent, Molune can read `yazi.toml` in that same directory. You can keep your Yazi installation and its config directory alongside Molune.

Start with an empty file and add the settings you need. The built-in presets supply omitted settings. Restart Molune after editing. If startup reports a configuration error, it offers to continue with the presets. For a one-off profile, put partial main settings in `profiles/tty.toml` and run `MOLUNE_STARTUP_PROFILE=tty molune`. Profile names accept 1–64 ASCII letters, digits, underscores or hyphens. Profiles share the keymap, theme, VFS config, Lua setup and state. A primary list such as `previewers` replaces that list. Use the documented `prepend_*` and `append_*` fields to extend lists with merge support.

## `molune.toml`

### `[mgr]`

| Key | Default | Meaning |
| --- | --- | --- |
| `ratio` | `[1, 4, 0]` | Relative layout weights for Places, current files and preview. Use nonnegative integers with at least one nonzero value. A zero third weight closes the preview. |
| `sort_by` | `"alphabetical"` | `none` preserves listing order, `mtime` sorts by modification time, `btime` by birth time, `extension` by suffix, `alphabetical` by name, `natural` by name with numeric portions compared numerically, `size` by size, `random` shuffles and `custom` uses custom sort keys. |
| `sort_sensitive` | `false` | Compare case when sorting names. |
| `sort_reverse` | `false` | Reverse sort direction. |
| `sort_dir_first` | `true` | Group directories ahead of other entries. |
| `sort_translit` | `false` | Transliterate names for sorting where supported. |
| `sort_fallback` | `"alphabetical"` | Name comparison for fallback ordering. Accepts `alphabetical` and `natural`. |
| `linemode` | `"grid"` | Use `grid` for Icons, `none` or `solo` for a plain list, `details` for combined metadata, or `size`, `btime`, `mtime`, `permissions`, or `owner` for one metadata field. Lua may define more names on `Linemode`. The global name must occupy 1–20 bytes. |
| `show_hidden` | `true` | Include hidden entries in the listing. |
| `show_symlink` | `true` | Show symbolic link targets alongside names where the view has room. |
| `scrolloff` | `5` | Target number of rows around the cursor before scrolling, where room allows. Range 0–255. |
| `mouse_events` | `["click", "scroll", "touch", "drag"]` | Enable button events, wheel scrolling, horizontal touch scrolling, drag events, or raw pointer motion with `move`. Use `[]` to disable mouse reporting. Horizontal/diagonal gestures depend on terminal reports. |
| `focus_follows_mouse` | `true` | Update focused items when the pointer moves over them. |
| `lock_hash` | `""` | Argon2id PHC verifier for the optional interface lock. Generate with `mo lock-hash` and use the resulting string. An empty string disables it. The lock applies to the interface. Use the OS screen lock for system-wide protection. |
| `edit_places` | `true` | Allow interactive editing of Places. Saved edits overlay the configured pins and labels. Set to `false` for a config-only sidebar. |
| `pinned_folders` | Home, Desktop, Documents, Downloads, Music, Pictures, Videos | Ordered array of path or URL strings. Defaults are `"~"` and the corresponding `"~/Name"` paths. Use `[]` to omit the configured pins. |
| `place_labels` | `{}` | Map a pinned path or URL to its displayed label. |
| `recent_places` | `0` | Number of session-only recent local directories to show. Zero disables it. Effective maximum is 50. |
| `splash` | `true` | Show the animated startup screen. `--no-splash` overrides it for one process, including the second split pane. |
| `show_devices` | `true` | Show the removable Devices sidebar. Linux mount actions use UDisks2. |
| `show_network` | `false` | Show saved SFTP connections in the Network sidebar. Define the connections in `vfs.toml`. |
| `history_files` | `20000` | Budget of cached directory entries per tab. Zero evicts completed listings from history. Cursor and view history can outlive an evicted file listing. |
| `search_backend` | `"builtin"` | Backend for the current-directory search on Shift+F. Use `"fzf"` for background fzf ranking with the Molune search UI. |
| `confirm_delete` | `true` | Global confirmation policy for ordinary permanent-delete actions. Explicit confirmation actions such as the context menu still ask. |
| `confirm_delete_in` | `{}` | Map exact parent directories to booleans. Matching directories override the global policy. A multi-directory deletion asks if any target requires it. |
| `folder_rules` | `{}` | Exact-directory overrides for `linemode`, `show_hidden`, `sort_by`, `sort_reverse`, `sort_dir_first`, `sort_sensitive` and `sort_translit`. These rules do not apply recursively. A manually chosen view takes precedence while the directory is in tab history. |

```toml
[mgr]
ratio = [1, 4, 3]
pinned_folders = ["~", "~/Projects", "sftp://work//srv/shared"]
place_labels = { "~/Projects" = "Work" }

[mgr.confirm_delete_in]
"~/Downloads" = false

[mgr.folder_rules."~/Projects"]
linemode = "details"
sort_by = "mtime"
sort_reverse = true
show_hidden = false
```

### `[preview]`

| Key | Default | Meaning |
| --- | --- | --- |
| `wrap` | `"no"` | Text preview wrapping. Use `"yes"` to wrap. |
| `tab_size` | `2` | Display width of tabs in code previews. |
| `max_width` | `600` | Maximum preview image width in pixels. |
| `max_height` | `900` | Maximum preview image height in pixels. |
| `cache_dir` | `""` | Absolute preview-cache path. Empty uses the Molune temporary directory. |
| `image_delay` | `30` | Image preview delay in milliseconds. Accepted range 0–100. |
| `image_filter` | `"triangle"` | Resize filter. Also accepts `nearest`, `catmull-rom`, `gaussian` and `lanczos3`. The built-in resizer falls back to triangle for other values. |
| `image_quality` | `75` | Preview encoding quality where used by the backend, on a scale of 50–90. |
| `ueberzug_scale` | `1` | Scale factor for the Überzug++ overlay. |
| `ueberzug_offset` | `[0, 0, 0, 0]` | Überzug++ geometry adjustments in `[x, y, width, height]` order, with fractional values accepted. |
| `max_source_bytes` | `0` | Maximum regular-file size for preview and preload work. Zero leaves the source size unrestricted by this setting. |
| `disabled_mimes` | `[]` | Exact MIME strings or literal prefixes ending in `*`, such as `"image/*"`. This setting uses prefix matching. |
| `image_workers` | `2` | Concurrent built-in image decode and resize jobs, from 1 to 255. |
| `preload_radius` | `1` | Bound speculative built-in media preloading to nearby entries. Zero uses on-demand previews. Use 255 for page-wide preloading. |

### `[tasks]`

| Key | Default | Meaning |
| --- | --- | --- |
| `file_workers` | `3` | Concurrent file-operation workers. |
| `plugin_workers` | `5` | Concurrent plugin jobs. |
| `fetch_workers` | `5` | Concurrent metadata fetches, including MIME detection. |
| `preload_workers` | `2` | Concurrent preload jobs. |
| `process_workers` | `5` | Concurrent external-process jobs scheduled by the task engine. |
| `image_alloc` | `536870912` | Built-in image decoder allocation limit in bytes, 512 MiB by default. Zero removes this allocation limit. |
| `image_bound` | `[10000, 10000]` | Built-in decoder limits on source width and height in pixels. A zero component removes that dimension’s limit. |
| `suppress_preload` | `false` | Hide internal preload and other non-user jobs from the task list and its count. Jobs can still run. |
| `preload_without_preview` | `false` | Allow background preloading with the preview pane closed. |

Task worker counts accept integers from 1 to 255. These are distinct from the Tokio runtime worker count.

### Rule selectors

Open and plugin routes, plus filetype styles, accept `url` and `mime` patterns. Supply at least one. If both are supplied, both must match. Icon globs use `url` only.

- Patterns are case-insensitive by default. A leading literal `\s` opts into case sensitivity, for example `url = '\s*.PNG'` using a TOML literal string.
- `*` matches non-directory entries and `*/` matches directories in a URL selector. A trailing slash selects directories. Use `*.md` for a filename pattern or `/home/alex/**/*.md` for a path pattern.
- Globs support `?`, character classes like `[a-z]`, brace alternatives like `*.{jpg,png}` and recursive `**` for patterns containing path separators.
- URL selectors can qualify the scheme with `local://`, `remote://`, `*://` or a specific scheme such as `sftp://`. An unqualified pattern can match any scheme.
- `mime = "image/*"` matches image MIME types. Combined alternatives such as `"{audio,video}/*"` are supported.

### `[opener]` and `[open]`

`[opener]` is a map from a name to an ordered array of command variants. Built-in names are `edit`, `play`, `open`, `reveal`, `extract`, `download` and `trash`. The preset supplies their platform-specific shell commands.

| Opener field | Meaning |
| --- | --- |
| `run` | Required nonempty shell command. Use an executable available on `PATH` or give its absolute path. |
| `desc` | Menu label. Defaults to the first word of the command. |
| `for` | Platform filter. Accepted values are `all` (default), `linux`, `macos`, `windows`, `android` and `unix`. |
| `block` | Default `false`. Run with the terminal occupied until the process exits. Use for terminal editors and other interactive tools. |
| `orphan` | Default `false`. Run the process detached from Molune. Use for GUI applications that should outlive it. |

Commands support shell-escaped substitutions. Use them directly without adding shell quotes around the placeholder.

| Placeholder | Expands to |
| --- | --- |
| `%s`, `%S` | Selected targets as content paths or logical URLs respectively. In a normal Open action, the hovered item is the target when no selection is used. |
| `%h`, `%H` | Hovered item as a content path or logical URL in actions that supply hover context. |
| `%d`, `%D` | Parents of the selected targets as content paths or logical URLs. |
| `%y`, `%Y` | Yanked items as content paths or logical URLs in actions that supply yank context. |
| `%s1`, `%S2`, `%d1`, `%y1` | A one-based item from the corresponding list. No index or zero expands to the full list. |
| `%ts`, `%Th` | Apply the next selector in the next or previous tab in actions that supply tab context. |
| `%%` | Literal percent sign. |

`[open]` accepts `rules`, `prepend_rules` and `append_rules`. Each record has a selector and a required `use` naming an opener or an ordered array of opener names. First matching rules determine candidates for each item. Opening a selection uses the openers shared by all targets. Prepend exceptions ahead of broad defaults such as `text/*` or `*`.

```toml
[opener]
markdown = [{ run = 'nvim %s', desc = "Neovim", block = true, for = "unix" }]

[open]
prepend_rules = [{ url = "*.md", use = ["markdown", "reveal"] }]
```

### `[plugin]`

| Base list | Extension lists | Matching behavior |
| --- | --- | --- |
| `fetchers` | `prepend_fetchers`, `append_fetchers` | Fetch metadata. First matching rule per `group` wins. |
| `spotters` | `prepend_spotters`, `append_spotters` | First matching rule handles Inspect. |
| `preloaders` | `prepend_preloaders`, `append_preloaders` | Matching rules prepare preview assets. Continue to another match only if the current rule has `next = true`. |
| `previewers` | `prepend_previewers`, `append_previewers` | First matching rule draws the preview. |

Each record takes a selector and required `run`, a plugin name with optional command-style positional arguments and flags. Fetchers require a string `group`. Fetchers and preloaders accept `prio = "low"`, `"normal"` (default) or `"high"`. Only preloaders accept `next`, defaulting to `false`. Plugin arguments are interpreted by that plugin. Built-in file and directory catch-alls can cover later entries. Use a prepend list for specific overrides. The [main preset](yazi-config/preset/molune-default.toml) includes every bundled route, including the MIME fetchers used for normal filtering and opening.

```toml
[plugin]
prepend_previewers = [{ url = "*.log", run = "code" }]
```

### Dialog positions and text

Popup anchors are `top-left`, `top-center`, `top-right`, `bottom-left`, `bottom-center`, `bottom-right`, `center` and `hovered`. A `*_offset` is `[x, y, width, height]` in terminal cells, with signed offsets and a height of at least 3. The popup is constrained by the visible terminal.

| Section | Keys | Defaults and meaning |
| --- | --- | --- |
| `[input]` | `cursor_blink` | `false`. Enable cursor blinking in input widgets. |
| `[input]` | `cd_title`, `cd_origin`, `cd_offset` | Change directory prompt. `"Change directory:"`, `top-center`, `[0, 2, 80, 3]`. |
| `[input]` | `create_title`, `create_origin`, `create_offset` | Native create prompt. `["Create:", "Create (dir):"]` for file and directory. `top-center`, `[0, 2, 80, 3]`. |
| `[input]` | `rename_title`, `rename_origin`, `rename_offset` | Rename prompt. `"Rename:"`, `hovered`, `[0, 1, 80, 3]`. |
| `[input]` | `filter_title`, `filter_origin`, `filter_offset` | Filter prompt. `"Filter:"`, `top-center`, `[0, 2, 80, 3]`. |
| `[input]` | `find_title`, `find_origin`, `find_offset` | Native find prompts. `["Find next:", "Find previous:"]`, `top-center`, `[0, 2, 80, 3]`. |
| `[input]` | `shell_title`, `shell_origin`, `shell_offset` | Shell prompts. `["Shell:", "Shell (block):"]`, `top-center`, `[0, 2, 80, 3]`. |
| `[confirm]` | `trash_title`, `trash_origin`, `trash_offset` | Trash confirmation. `"Trash {n} selected file{s}?"`, `center`, `[0, 0, 70, 20]`. |
| `[confirm]` | `delete_title`, `delete_origin`, `delete_offset` | Permanent-delete confirmation. `"Permanently delete {n} selected file{s}?"`, `center`, `[0, 0, 70, 20]`. |
| `[confirm]` | `overwrite_title`, `overwrite_body`, `overwrite_origin`, `overwrite_offset` | Native collision confirmation. `"Overwrite file?"`, `"Will overwrite the following file:"`, `center`, `[0, 0, 50, 15]`. |
| `[confirm]` | `quit_title`, `quit_body`, `quit_origin`, `quit_offset` | Confirmation while tasks are unfinished. `"Quit?"`, explanatory text from the preset, `center`, `[0, 0, 50, 15]`. |
| `[pick]` | `open_title`, `open_origin`, `open_offset` | Open With picker. `"Open with:"`, `hovered`, `[0, 1, 50, 7]`. |

In trash and delete titles, `{n}` is the selected count and `{s}` adds a plural suffix as needed. Lua workflows can supply their own wording and geometry. This includes Molune’s context menu, clipboard image naming, archive password entry and current-directory search.

### `[which]`

This section sorts key-sequence hints. `sort_by` accepts `"none"` (default, binding order), `"key"` or `"desc"`. The booleans `sort_sensitive`, `sort_reverse` and `sort_translit` default to `false` and control case, reversed order and transliteration respectively. Colors and layout use the separate `[which]` section in `theme.toml`.

## `keymap.toml`

| Section | Layer |
| --- | --- |
| `[mgr]` | Main file browser |
| `[tasks]` | Task manager and task actions |
| `[spot]` | Inspect panel |
| `[pick]` | Pickers, including context menus |
| `[input]` | Text input and its editing modes |
| `[confirm]` | Confirmation dialogs |
| `[help]` | Shortcut help |
| `[cmp]` | Input completion |

Every layer accepts `keymap` to replace its base list, `prepend_keymap` to take precedence over conflicting bindings, and `append_keymap` for additional bindings. Current conflict detection compares the first two keys of a chord. Review related multi-key chords when overriding their prefix.

Each entry accepts `on` (required key string or array for a sequence), `run` (required action string or ordered array of actions), `desc` (optional label, falls back to the action text) and `for` (optional platform filter, same values as openers). Printable keys can be literal strings such as `"a"` and `"A"`. Use tokens like `"<Enter>"`, `"<Left>"`, `"<F10>"`, `"<C-c>"`, `"<A-Left>"` and `"<S-F10>"` for special keys and modifiers. What arrives depends on the terminal. A prepended entry with `run = "noop"` removes its conflicting inherited binding. For plugin actions use `plugin NAME` followed by the plugin’s arguments. The complete shortcut and action spellings ship in the [keymap preset](yazi-config/preset/keymap-default.toml).

```toml
[mgr]
prepend_keymap = [
  { on = ["g", "m"], run = "plugin molune context", desc = "Context menu" },
  { on = "<F3>", run = "spot", desc = "Inspect" },
]
```

## `theme.toml`

Molune selects a built-in light or dark theme from the terminal’s background. Under `[flavor]`, set `dark` and `light` to installed flavor names, or leave either empty to use the corresponding preset. The effective order is preset, selected flavor’s `flavor.toml`, then your `theme.toml`. A flavor also supplies `flavors/<name>.yazi/tmtheme.xml` for code highlighting. The [dark preset](yazi-config/preset/theme-dark.toml) and [light preset](yazi-config/preset/theme-light.toml) list exact colors, styles, strings and bundled icon entries.

A **style** is an inline table such as `{ fg = "cyan", bg = "#172033", bold = true }`. `fg` and `bg` accept terminal color names, RGB hex strings or indexed color numbers as strings. Use `"reset"` for the terminal default. The boolean modifiers are `bold`, `dim`, `italic`, `underline`, `blink`, `blink_rapid`, `reversed`, `hidden` and `crossed`. A false modifier removes that attribute when applied. An empty style is `{}`.

A **border set** is a table with `as` (alias `"0"`) set to `plain`, `rounded`, `double`, `thick`, `quadrant-inside` or `quadrant-outside`. Optional `tl`, `tc`, `tr`, `cl`, `cr`, `bl`, `bc` and `br` replace top-left, top edge, top-right, left edge, right edge, bottom-left, bottom edge and bottom-right respectively. Each override is a one-cell printable glyph. An empty override keeps the base glyph. Separator and padding pairs use `{ open = "...", close = "..." }`.

### Built-in style sections

Fields in the style column take styles. Other fields take the types indicated.

| Section | Style fields and purpose | Other fields |
| --- | --- | --- |
| `[app]` | `overall` for the app’s base style | |
| `[mgr]` | `cwd` for the location header, `find_keyword` and `find_position` for find highlights and match position, `symlink_target` for link destinations, `marker_copied`, `marker_cut`, `marker_marked` and `marker_selected` for file markers, `count_copied`, `count_cut` and `count_selected` for counts, `border_style` for the pane divider | `marker_symbol` and `border_symbol` are glyphs. `syntect_theme` takes an absolute theme file path or an empty string for the default. An active flavor supplies its own Syntect theme path. |
| `[tabs]` | `active`, `inactive` for active and other tabs | `sep_inner`, `sep_outer` are separator pairs. |
| `[mode]` | `normal_main`, `normal_alt`, `select_main`, `select_alt`, `unset_main`, `unset_alt` for the main and alternate parts of normal, visual select and visual unset badges | |
| `[indicator]` | `parent`, `current`, `preview` for the hover indicator in each pane | `padding` is a glyph pair. |
| `[status]` | `overall` for the base status line, `perm_sep`, `perm_type`, `perm_read`, `perm_write`, `perm_exec` for permissions, `progress_label`, `progress_normal`, `progress_error` for task progress | `sep_left`, `sep_right` are separator pairs. |
| `[which]` | `border`, `mask`, `cand`, `rest`, `desc`, `separator_style` for the frame, mask, candidate key, remaining sequence, action description and separator | `border_set`, `cols` (1–3 columns, default 3), `separator` (string). |
| `[confirm]` | `border`, `title`, `body`, `list`, `btn_yes`, `btn_no` for confirmation borders, text and buttons | `border_set` and `btn_labels` (two strings in Yes, No order). |
| `[spot]` | `border`, `title`, `tbl_col`, `tbl_cell` for the inspector and its table | `border_set`. |
| `[notify]` | `title_info`, `title_warn`, `title_error` for severity labels | `border_set`, `icon_info`, `icon_warn`, `icon_error` (glyphs). |
| `[pick]` | `border`, `active`, `inactive` for picker border and rows | `border_set`. |
| `[input]` | `border`, `title`, `value`, `hint`, `selected` for the input frame, text, hint and selection | `border_set`. |
| `[cmp]` | `border`, `active`, `inactive` for input completion | `border_set`, `icon_file`, `icon_folder`, `icon_command` (glyphs). |
| `[tasks]` | `border`, `title`, `hovered` for the tasks panel | `border_set`. |
| `[help]` | `border`, `chord`, `action`, `hovered` for the shortcut panel, keys, descriptions and highlighted row | `border_set`. |

### File colors, icons and plugin themes

`[filetype].rules` is an ordered replacement list. Each entry takes a [selector](#rule-selectors), style fields and optional `is`. The first match supplies the style. The condition is `none` (default), `hidden`, `link`, `orphan` (broken link), `dummy` (placeholder), `block` (block device), `char` (character device), `fifo` (named pipe), `sock` (socket), `exec` (executable) or `sticky` (sticky bit). Put specific cases before fallback rules.

| `[icon]` base field | Extension fields | Match field |
| --- | --- | --- |
| `globs` | `prepend_globs`, `append_globs` | `url` pattern |
| `dirs` | `prepend_dirs`, `append_dirs` | `name` of a directory |
| `files` | `prepend_files`, `append_files` | `name` of a file |
| `exts` | `prepend_exts`, `append_exts` | `name` of an extension without its leading dot |
| `conds` | `prepend_conds`, `append_conds` | `if` boolean expression |

Every icon record also needs `text`, the glyph or label to display, and accepts style fields. Molune tries globs, then the matching name or extension rules, then conditions. Name rules try the exact key first and an ASCII-lowercase lookup second. Prepend name entries override identical base entries. Append name entries fill gaps. Conditions accept `dir`, `hidden`, `link`, `orphan`, `dummy`, `block`, `char`, `fifo`, `sock`, `exec`, `sticky` and `hovered`. Combine them with `!` (negation), `&` (and), `|` (or) and parentheses. An example is `"dir & !hidden"`. For bundled glyphs, use a Nerd Font.

```toml
[mgr]
cwd = { fg = "cyan", bold = true }

[icon]
prepend_dirs = [{ name = "Projects", text = "📁", fg = "cyan" }]
```

Themes can contain custom top-level sections for Lua plugins. A custom field can be a string, style table, border-set table keyed by `as`, or position table keyed by `at`. Position tables accept `at` (alias `"0"` when parsed as a position), `x`, `y`, `w` and `h`. For example, the bundled `[fd]` and `[rg]` sections each accept `title` and `position` for the recursive search prompts. Both use `{ at = "top-center", y = 2, w = 80, h = 3 }` by default, with titles `"Search via fd:"` and `"Search via rg:"`.

## `vfs.toml`

### SFTP

Use `[sftp.<name>]` for each connection. Molune can open it directly by URL or list it under Network with `[mgr].show_network = true`. For an absolute server path, write two slashes after the connection name.

```toml
[sftp.work]
host = "files.example.org"
user = "alex"
port = 22
# key_file = "/home/alex/.ssh/id_ed25519"
```

For example, `sftp://work//srv/shared` opens `/srv/shared` on the server.

| Field | Default or requirement | Meaning |
| --- | --- | --- |
| `host` | Required | Hostname or IP address. |
| `user` | Required | SSH username. |
| `port` | Required | SSH port, usually `22`. |
| `password` | Omitted | SSH password when using password authentication. TOML stores this value as plaintext. |
| `host_key` | Omitted | Exact server key fingerprint, such as a verified `SHA256:…` value. With no pin, Molune checks OpenSSH `known_hosts`. |
| `key_file` | `""` | Absolute path to a private key. |
| `key_passphrase` | Omitted | Passphrase for the key file. TOML stores this value as plaintext. |
| `cert_file` | `""` | Absolute path to an OpenSSH client certificate used with `key_file`. |
| `no_cert_verify` | `false` | Skip local client certificate checks, including signature and validity dates. Server host-key verification is separate. |
| `identity_agent` | Absolute `SSH_AUTH_SOCK` if available | Absolute agent socket override. An empty value follows the environment default. |

Verify a server’s host key through a trusted channel before saving a pin. An SSH agent lets you keep credentials out of TOML.

### Lua-backed services

Use `[<scheme>.<domain>]` with `kind` and `run`. `run` is the plugin command and may contain arguments. Extra fields are forwarded as service options to the plugin. Valid custom kinds are `mount` for a filesystem provider, `hub` for an aggregated service, `scope` for a virtual namespace and `view` for a virtual view such as search results. Exact domain matches take precedence over the `"*"` catch-all, which is required for a `hub`. The regular filesystem scheme cannot be configured this way. SFTP has its own schema above.

The [VFS preset](yazi-config/preset/vfs-default.toml) registers `fd.default`, `rg.default`, `trash."*"`, `go.boot`, `place.host` and `error.boot`. Custom services layer over the defaults by scheme and domain.

## Lua and packages

Use `init.lua` for executable configuration, such as initializing a plugin with `require("name"):setup({ ... })` or extending a component such as `Linemode`. The name and option table depend on the plugin. Use the plugin’s documentation for its own arguments and review Lua and opener commands before installing configs from others.

`package.toml` holds `[plugin].deps` and `[flavor].deps`. Each dependency record has required `use` (the package identifier accepted by `mo pkg add`) and optional `rev` and `hash` (resolved revision and integrity metadata maintained by the package manager). Use `mo pkg --help` for add, list, install, upgrade and delete commands. Packages use the same config directory as Molune.

The [Nix wrapper](nix/molune.nix) accepts `settings` (TOML data under `molune`, `theme` and `keymap`, with `yazi` as a fallback for `molune`), `plugins` and `flavors` (name-to-path mappings), `initLua` (startup file) and `runtimeDeps` (function transforming the list of optional runtime packages). A generated wrapper can set `MOLUNE_CONFIG_HOME` to its configuration directory in the Nix store. The [Neovim installer](scripts/install-nvim.sh) looks for an executable `molune` and `mo` pair in `~/.local/bin`, then `/usr/bin`, then the current directory. It accepts `--native` or `--lazyvim`, auto-detects when omitted, and honors `NVIM_APPNAME`, `XDG_CONFIG_HOME` and `XDG_DATA_HOME`. The LazyVim spec passes its `opts` to the adapter. The adapter keeps the installed plugin’s inherited setup options. It enables terminal mouse forwarding and gives Molune priority over overlapping editor mappings for F1, Ctrl+O, Ctrl+S, Ctrl+T and Tab. Use `--update` to refresh an installed managed adapter while preserving a customized LazyVim spec. For explorer replacement in a customized LazyVim spec, set `lazy = false` and remove `cmd = "Molune"` to load the adapter at startup.

| Neovim adapter option | Default | Meaning |
| --- | --- | --- |
| `open_for_directories` | `true` | Open local directory buffers in Molune, including those reached through netrw’s `:Explore`. Set `false` to leave directory browsing to netrw. |
| `split_width` | `0.35` | Fraction of the current editor window’s width, greater than zero and less than one. Set `false` to use the inherited floating window. |
| `split_side` | `"right"` | Place the split on the `"right"` or `"left"`. |
| `enable_mouse_support` | `true` | Enable Neovim terminal mouse forwarding while Molune has focus and restore the previous mouse setting on leave. |
| `native_mode` | `false` | Run without the editor file chooser, so Open uses Molune’s actions and openers. `:Molune!` sets this for one launch. |
| `config_home` | Omitted | Absolute Molune config directory override. |

## Environment and launch options

### Runtime environment

| Variable | Effect |
| --- | --- |
| `MOLUNE_CONFIG_HOME` | Absolute config directory override. |
| `MOLUNE_STARTUP_PROFILE` | Name of a `profiles/<name>.toml` overlay. |
| `MOLUNE_PROFILE` | `1` selects the Molune XDG namespace and `0` selects the Yazi XDG namespace. This is independent of named startup profiles. Normally leave it unset. |
| `YAZI_CONFIG_HOME` | Absolute config directory for the Yazi namespace when that namespace is selected. |
| `MOLUNE_PROJECT_ROOT` | Adds a Project place, typically set by the Neovim adapter. |
| `XDG_CONFIG_HOME`, `XDG_CACHE_HOME`, `XDG_STATE_HOME`, `XDG_RUNTIME_DIR` | Unix config, cache, state and runtime roots. Molune appends its own directory. The state directory contains `places.json`; the runtime directory holds local IPC state. An unset runtime root falls back to the system temporary directory. |
| `HOME`, `USERPROFILE`, `TMPDIR` and platform temporary-directory variables | Supply the home and temporary directories through the platform. The default preview cache is under a user-specific Molune temporary directory. |
| `TOKIO_WORKER_THREADS` | Overrides the default of at most two async runtime workers. Use a positive integer. Separate from the `[tasks]` pools. |
| `YAZI_LOG` | Sets diagnostic verbosity using the inherited variable name. Accepted values are `yazi=none`, `yazi=error`, `yazi=warn`, `yazi=info` and `yazi=debug`, case-insensitive. The default is off. |
| `RUST_BACKTRACE` | Rust backtrace setting for applicable errors and panics. |
| `YAZI_FILE_ONE` | Override the `file` executable used for MIME detection and inspection. |
| `YAZI_ZOXIDE_OPTS`, `FZF_DEFAULT_OPTS` | Options used by the inherited zoxide interactive picker. Shift+F clears fzf option overrides for its background ranking call. |
| `SSH_AUTH_SOCK` | Default SFTP SSH agent socket when an absolute path is available. |
| `EDITOR`, `SHELL`, `PATH` | Default Unix edit opener uses `EDITOR` with a `vi` fallback. Shell and executable lookup also follow the inherited environment. |
| `TERM`, `TERM_PROGRAM` | Terminal identification hints for capabilities and graphics. Use values appropriate to your actual terminal. |
| `LINES`, `COLUMNS` | Fallback terminal dimensions on Unix when available. |
| `WAYLAND_DISPLAY`, `DISPLAY`, `XDG_SESSION_TYPE` | Display-session hints used for clipboard helpers and graphics backend selection. |
| `TMUX`, `TMUX_PANE` | tmux session and pane information. Split uses tmux and is exposed in a standalone Molune session. |
| `YAZI_PID`, `YAZI_ID`, `YAZI_LEVEL` | Inherited session context used for instance targeting and tracking nested sessions. A shell launched by Molune carries session context for commands such as `mo status`. |
| `YAZI_NVIM_ID` | Inherited chooser integration signal used by the Neovim adapter. |
| `YA_FORCE_ANSI` | Set to `1` to force ANSI output in companion package-command output where supported. |

Terminal programs also expose detection hints such as `KITTY_WINDOW_ID`, `KONSOLE_VERSION`, `ITERM_SESSION_ID`, `WEZTERM_EXECUTABLE`, `GHOSTTY_RESOURCES_DIR`, `WT_Session`, `WARP_HONOR_PS1`, `REX_BIN_DIR`, `VSCODE_INJECTION` and `TABBY_CONFIG_DIRECTORY`. On Wayland, `NIRI_SOCKET`, `SWAYSOCK`, `HYPRLAND_INSTANCE_SIGNATURE` and `WAYFIRE_SOCKET` help select the overlay backend. Your terminal or desktop normally sets these.

### `molune` command line

| Option | Effect |
| --- | --- |
| `[ENTRIES]...` | Start at the supplied paths or URLs, with up to nine entries. With none, start in the current working directory. |
| `--no-splash` | Skip the splash for this process. |
| `--cwd-file PATH` | Write the final working directory on exit for shell integration. |
| `--chooser-file PATH` | Write the chosen paths when Open fires, for editor and shell integrations. |
| `--client-id ID` | Use the supplied globally unique numeric ID for the instance. |
| `--local-events NAMES` | Send selected local event names to stdout. Separate names with commas. |
| `--remote-events NAMES` | Send selected remote event names to stdout. Separate names with commas. |
| `-V`, `--version`, `-h`, `--help` | Show version information or command help. |

The companion CLI has its own subcommands and flags. Run `mo --help` or `mo <command> --help` for the live interface.

### Build-time choices

The standard release profile uses link-time optimization and strips symbols. The `dev-small` profile keeps debug assertions while using light optimization and stripping symbols. See the [README performance section](README.md#performance) for the build commands and measured results. The `yazi-fm` crate enables `vendored-lua` by default, offers `nvim-compat` to build the compatibility executable named `yazi`, and supports opting into `jemalloc` on supported targets. The default uses the system allocator. `YAZI_NO_GITCL` suppresses Git metadata collection at build time.

## Bundled defaults

- [Main settings and routes](yazi-config/preset/molune-default.toml)
- [Key bindings and action strings](yazi-config/preset/keymap-default.toml)
- [Dark theme and icon definitions](yazi-config/preset/theme-dark.toml)
- [Light theme and icon definitions](yazi-config/preset/theme-light.toml)
- [Virtual filesystem services](yazi-config/preset/vfs-default.toml)

Use these files for exact preset commands, default rule order, color values and glyphs. The source presets describe this version of Molune, including the inherited Yazi configuration it still accepts.
