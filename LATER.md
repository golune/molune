# Deferred file-operation work

## Bounded undo journal

Linux now has a bounded, session-only undo for eligible single-file renames.
It checks the file and parent identity and uses an atomic no-overwrite rename.
Moves, moves to Trash, and persistent history still need durable per-item
operation outcomes. Successful scheduler copies and moves now expose the
resolved destination as a starting point. Record just the metadata needed to validate and
reverse an operation. Bound retention, allow history to be cleared, and account
for private paths. Refuse reversal when the destination, original parent or
file identity has changed. Permanent deletion has no undo.

## Resumable transfers

The scheduler now exposes the resolved destination after a successful copy or
move, and replacement checks that result against its staging path. Resume
still needs a shared local and SFTP staging lifecycle with explicit
cancellation and recovery outcomes. Start by making incomplete transfers
discoverable without exposing them at the final destination. Resume only after
validating source identity, destination service and partial-file ownership.
Cover disconnects, remounts, stale state, insufficient disk space and a changed
source. Define how partial files are cleaned up before enabling persistence by
default.
