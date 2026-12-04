# Contributing to Molune

Molune is an MIT-licensed fork of [Yazi](https://github.com/sxyazi/yazi).
The Rust workspace retains its inherited `yazi-*` crate names. The user-facing
executables are `molune` and `mo`.

## Development

Use the Rust toolchain specified in [Cargo.toml](Cargo.toml). From the repository
root, run the manager and check the affected crates in the development profile.

```sh
cargo run --locked -p yazi-fm --bin molune
cargo check --locked -p yazi-fm -p yazi-cli
cargo test --locked -p yazi-core -p yazi-actor -p yazi-plugin
cargo build --locked -p yazi-fm -p yazi-cli --bin molune --bin mo
python3 scripts/test-molune-dev.py  # Linux
```

Follow the conventions in [AGENTS.md](AGENTS.md) and the repository's Rust and Lua
formatter configuration. Record the terminal and input mode when testing a UI
change. Exercise destructive operations against disposable files and include
collision, cancellation, and failure cases. Use
[scripts/benchmark-dev.py](scripts/benchmark-dev.py) for comparable Linux
development-build measurements.

## Reports and proposals

Describe the workflow, include a minimal reproducer where possible, and give the
Molune version, OS, terminal, and relevant configuration. Remove private paths,
keys, and hostnames from logs and `mo env` output before sharing. Contact
[the maintainer](mailto:wizard@cuck.stream) for accessibility, packaging,
documentation, and feature proposals. Use the private reporting instructions
in [SECURITY.md](SECURITY.md) for vulnerabilities.

Discuss changes that broaden configuration or alter the default workflow early.
Use [PHILOSOPHY.md](PHILOSOPHY.md) to explain the benefit, trade-offs, and
maintenance cost. Keep changes to inherited APIs compatible where practical,
and credit upstream fixes and assets in the relevant files and commits.

## Release automation

GitHub Actions checks pull requests and pushes targeting `molune` and `main`.
Release tags produce Molune artifacts. The Nix workflow builds the flake and
uses Cachix when `CACHIX_CACHE_NAME` and its token are configured. Snap Store
upload and promotion require `PUBLISH_SNAP=true` and the store credentials.
