{
  rustPlatform,
  version ? "git",
  rev ? "unknown",
  date ? "19700101",
  lib,
  stdenv,

  installShellFiles,

  pkg-config,
  oniguruma,
  imagemagick,
}:
let
  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../.cargo
      ../assets
      ../Cargo.toml
      ../Cargo.lock
      (lib.fileset.fromSource (lib.sources.sourceByRegex ../. [ "^yazi-.*" ]))
    ];
  };
in
rustPlatform.buildRustPackage {
  pname = "molune";
  inherit version src;

  cargoLock = {
    lockFile = "${src}/Cargo.lock";
    allowBuiltinFetchGit = true;
  };

  env = {
    VERGEN_GIT_SHA = rev;
    VERGEN_BUILD_DATE = builtins.concatStringsSep "-" (builtins.match "(.{4})(.{2})(.{2}).*" date);
    CARGO_NET_OFFLINE = "true";
    RUSTONIG_SYSTEM_LIBONIG = "1";
  };

  nativeBuildInputs = [
    installShellFiles
    pkg-config
    imagemagick
  ];

  buildInputs = [
    oniguruma
  ];

  buildPhase = ''
    runHook preBuild
    cargo xtask build --target ${stdenv.hostPlatform.rust.rustcTarget}
    runHook postBuild
  '';

  postInstall = ''
    installShellCompletion --cmd molune \
      --bash ./assets/completions/molune.bash \
      --fish ./assets/completions/molune.fish \
      --zsh  ./assets/completions/_molune

    installShellCompletion --cmd mo \
      --bash ./assets/completions/mo.bash \
      --fish ./assets/completions/mo.fish \
      --zsh  ./assets/completions/_mo

    # Resize logo
    for RES in 16 24 32 48 64 128 256; do
      mkdir -p $out/share/icons/hicolor/"$RES"x"$RES"/apps
      magick assets/molune.png -resize "$RES"x"$RES" -background none -gravity center \
        -extent "$RES"x"$RES" $out/share/icons/hicolor/"$RES"x"$RES"/apps/molune.png
    done

    mkdir -p $out/share/applications
    install -m644 assets/molune.desktop $out/share/applications/
  '';

  meta = {
    description = "Molune terminal file manager";
    homepage = "https://github.com/golune/molune";
    license = lib.licenses.mit;
    mainProgram = "molune";
  };
}
