{
  mkShell,
  molune,
  toolchain,
  cspell,
  molune-unwrapped,
}:

mkShell {
  packages = molune.passthru.runtimePaths ++ [
    (toolchain.override {
      extensions = [
        "rust-src"
        "rustfmt"
        "rust-analyzer"
        "clippy"
      ];
    })
    cspell
  ];

  inputsFrom = [ molune-unwrapped ];

  env.RUST_BACKTRACE = "1";
}
