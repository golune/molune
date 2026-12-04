# Deferred file-operation work

## Bounded undo journal

Revisit once the core scheduler can report durable, per-item operation outcomes
and the exact destination it committed. Start with local renames, completed
moves and moves to Trash. Record just the metadata needed to validate and
reverse an operation. Bound retention, allow history to be cleared, and account
for private paths. Refuse reversal when the destination, original parent or
file identity has changed. Permanent deletion has no undo.

## Resumable transfers

Revisit once local and SFTP operations can share a staged-transfer lifecycle with
explicit cancellation and recovery outcomes. Start by making incomplete transfers
discoverable without exposing them at the final destination. Resume only after
validating source identity, destination service and partial-file ownership.
Cover disconnects, remounts, stale state, insufficient disk space and a changed
source. Define how partial files are cleaned up before enabling persistence by
default.
