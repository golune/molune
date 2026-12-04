# Philosophy

Molune brings familiar desktop file workflows to a terminal. A keyboard, a
mouse, or both should be enough to navigate files, understand selections, and
make changes. Mouse actions need a keyboard path for people working in a Linux
console, over SSH, or in terminals with limited mouse reporting.

## Defaults and options

Use predictable defaults and keep options discoverable. Build on the existing
configuration, keymap, task and plugin architecture. Optional work should happen
on demand. Turning off a feature should also avoid its workers, subscriptions,
file I/O or asset decoding where practical. Explain precedence when settings
can come from several places.

## File safety

Make the destination and scope apparent before destructive operations. Keep
non-overwriting behavior available and require an explicit choice for destructive
replacement. Preserve errors and incomplete work so users can decide how to
recover. Treat local, removable and remote filesystems according to the
guarantees each can actually provide.

## Development decisions

Consult users before expanding power-user features. Explain the intended
workflow, what it costs or changes, and how it will be maintained. Prefer
small changes that reuse established behavior, and measure memory or latency
under repeatable conditions before claiming performance gains. Include failures
and cancellation in verification. Preserve upstream attribution and use the
[inherited Yazi documentation](https://yazi-rs.github.io/docs/) for relevant
configuration and Lua APIs.

Send design, accessibility, performance, packaging or contribution feedback to
[wizard@cuck.stream](mailto:wizard@cuck.stream). See [SECURITY.md](SECURITY.md)
for private reporting.
