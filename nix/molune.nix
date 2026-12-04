{
  lib,
  formats,
  stdenv,
  udisks2,
  wl-clipboard,
  xclip,
  runCommand,
  makeWrapper,

  runtimeDeps ? (ps: ps),

  # deps
  file,
  molune-unwrapped,

  # default optional deps
  jq,
  poppler-utils,
  _7zz,
  libarchive,
  gnutar,
  tmux,
  ffmpeg,
  fd,
  ripgrep,
  resvg,
  fzf,
  zoxide,
  imagemagick,
  chafa,

  settings ? { },
  plugins ? { },
  flavors ? { },
  initLua ? null,
}:
let
  inherit (lib)
    concatStringsSep
    concatMapStringsSep
    optionalString
    makeBinPath
    mapAttrsToList
    ;

  defaultDeps = [
    jq
    poppler-utils
    _7zz
    libarchive
    gnutar
    tmux
    ffmpeg
    fd
    ripgrep
    resvg
    fzf
    zoxide
    imagemagick
    chafa
  ] ++ lib.optionals stdenv.hostPlatform.isLinux [ wl-clipboard xclip udisks2 ];
  runtimePaths = [ file ] ++ (runtimeDeps defaultDeps);

  settingsFormat = formats.toml { };
  configSettings = settings // { molune = settings.molune or settings.yazi or { }; };

  files = [
    "molune"
    "theme"
    "keymap"
  ];

  configHome =
    if (settings == { } && initLua == null && plugins == { } && flavors == { }) then
      null
    else
      runCommand "MOLUNE_CONFIG_HOME" { } ''
        mkdir -p $out
        ${concatMapStringsSep "\n" (
          name:
          optionalString (configSettings ? ${name} && configSettings.${name} != { }) ''
            ln -s ${settingsFormat.generate "${name}.toml" configSettings.${name}} $out/${name}.toml
          ''
        ) files}

        mkdir $out/plugins
        ${optionalString (plugins != { }) ''
          ${concatStringsSep "\n" (
            mapAttrsToList (name: value: "ln -s ${value} $out/plugins/${name}") plugins
          )}
        ''}

        mkdir $out/flavors
        ${optionalString (flavors != { }) ''
          ${concatStringsSep "\n" (
            mapAttrsToList (name: value: "ln -s ${value} $out/flavors/${name}") flavors
          )}
        ''}


        ${optionalString (initLua != null) "ln -s ${initLua} $out/init.lua"}
      '';
in
runCommand molune-unwrapped.name
  {
    inherit (molune-unwrapped) pname version meta;

    nativeBuildInputs = [ makeWrapper ];

    passthru.runtimePaths = runtimePaths;
  }
  ''
    mkdir -p $out/bin
    ln -s ${molune-unwrapped}/share $out/share
    makeWrapper ${molune-unwrapped}/bin/mo $out/bin/mo \
      ${optionalString (configHome != null) "--set MOLUNE_CONFIG_HOME ${configHome}"}
    makeWrapper ${molune-unwrapped}/bin/molune $out/bin/molune \
      --prefix PATH : "${makeBinPath runtimePaths}" \
      ${optionalString (configHome != null) "--set MOLUNE_CONFIG_HOME ${configHome}"}
  ''
