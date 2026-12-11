## All apps for playing video games (Apps for making games are somewhere else)
{
  config,
  lib,
  pkgs,
  flake,
  osConfig,
  ...
}:
let
  ftlman = flake.inputs.ftlman.packages.${pkgs.stdenv.hostPlatform.system}.default;
  # real-world map generator for BeamNG.drive; only ships as an AppImage
  beamng-earth =
    let
      pname = "beamng-earth";
      version = "1.11.3-beta";
      src = pkgs.fetchurl {
        url = "https://github.com/TecnaGamer/BeamNG.Earth/releases/download/v${version}/BeamNG.Earth-${version}-x86_64.AppImage";
        hash = "sha256-qindHmmjX80J7HMeeT4GjwItOopLhmB3Oe+XSwHkvAI=";
      };
      contents = pkgs.appimageTools.extractType2 { inherit pname version src; };
      # the app copies its bundled mod into BeamNG's mods folder keeping file modes, so
      # running it from the read-only store makes those copies read-only and texture
      # generation fails. run it from a writable per-version copy instead.
      # with no tty the app reopens itself in a terminal ($TERMINAL -e ..., else the first one
      # it finds). ghostty's single-instance mode hands that to the already-running ghostty
      # outside the FHS sandbox, where the server can't find libsqlite3 etc. so force a
      # fresh ghostty process that stays inside the sandbox.
      terminal = pkgs.writeShellScript "beamng-earth-terminal" ''
        exec ghostty --gtk-single-instance=false "$@"
      '';
      launcher = pkgs.writeShellScript "beamng-earth-launcher" ''
        set -eu
        export TERMINAL=${terminal}
        base="''${XDG_DATA_HOME:-$HOME/.local/share}/beamng-earth"
        app="$base/${version}"
        if [ ! -e "$app/.complete" ]; then
          rm -rf "$base" && mkdir -p "$base"
          cp -r ${contents}/usr/lib/BeamNG.Earth "$app.tmp"
          chmod -R u+w "$app.tmp"
          touch "$app.tmp/.complete" && mv "$app.tmp" "$app"
        fi
        # fix up mod copies left read-only by earlier runs
        mods="''${XDG_DATA_HOME:-$HOME/.local/share}/BeamNG/BeamNG.drive/current/mods/unpacked/beamng_earth"
        [ -d "$mods" ] && chmod -R u+w "$mods"
        exec "$app/BeamNG.Earth" "$@"
      '';
    in
    pkgs.buildFHSEnv (
      pkgs.appimageTools.defaultFhsEnvArgs
      // {
        inherit pname version;
        # the bundled python's extension modules (_sqlite3, _ctypes, readline) don't find the
        # copies of their libs bundled in _internal, they want system ones
        targetPkgs =
          p:
          (pkgs.appimageTools.defaultFhsEnvArgs.targetPkgs p)
          ++ (with p; [
            sqlite
            libffi
            readline
            ncurses # libtinfo
          ]);
        runScript = launcher;
        extraInstallCommands = ''
          install -Dm444 ${contents}/io.github.tecnagamer.beamng_earth.desktop $out/share/applications/beamng-earth.desktop
          sed -i 's|^Exec=[^ ]*|Exec=beamng-earth|' $out/share/applications/beamng-earth.desktop
          install -Dm444 ${contents}/beamng-earth.png $out/share/pixmaps/beamng-earth.png
        '';
      }
    );
  # local patchwork checkout; the launcher runs whatever is currently built there
  patchworkDir = "${config.home.homeDirectory}/projects/patchwork";
  # patchwork can't see nix-store javas on its own; hand it the same ones prism gets
  patchworkJavaPaths = lib.concatMapStringsSep ":" (jdk: "${jdk}/bin/java") (
    with pkgs;
    [
      jdk25
      jdk21
      jdk17
      jdk8
    ]
  );
in
{
  options.gaming.enable = lib.mkEnableOption "gaming";

  config = lib.mkIf (osConfig != null && osConfig.gui.enable && config.gaming.enable) {
    home.packages = with pkgs; [
      # steam
      steamWithMillennium
      steam-run
      r2modman
      # ftlman
      lutris
      wineWow64Packages.stable # 32+64-bit (plain `wine` is 32-bit only)
      winetricks
      umu-launcher # run windows games with proton outside steam (`umu-run game.exe`)
      heroic
      protonup-qt
      prismlauncher # minecraft
      vintagestory
      ludusavi # game backups

      olympus # celeste
      beamng-earth # real-world maps for beamng.drive

      qbittorrent
      flake.inputs.risabh-packages.packages.${pkgs.stdenv.hostPlatform.system}.ab-download-manager
    ];

    # patchwork mod manager, run from the local dev build (not packaged by nix)
    xdg.desktopEntries.patchwork = {
      name = "Patchwork";
      comment = "A universal mod manager";
      exec = "env PATCHWORK_JAVA_PATHS=${patchworkJavaPaths} ${patchworkDir}/target/debug/patchwork-gui %u";
      icon = "${patchworkDir}/crates/patchwork-gui/icons/128x128.png";
      categories = [ "Utility" ];
      mimeType = [ "x-scheme-handler/nxm" ];
      settings.StartupWMClass = "patchwork-gui";
    };

    # also for running patchwork from a terminal / cargo run (after re-login)
    home.sessionVariables.PATCHWORK_JAVA_PATHS = patchworkJavaPaths;

    # umu-run uses nix's GE-Proton by default (instead of downloading UMU-Proton).
    # override per run with PROTONPATH=GE-Proton (latest from github) or another proton dir
    home.sessionVariables.PROTONPATH = "${pkgs.proton-ge-bin.steamcompattool}";

    # stop plain wine from writing wine-extension-*.desktop / mime files that hijack
    # xml, rtf, ini etc. (Proton/Lutris already disable this themselves)
    home.sessionVariables.WINEDLLOVERRIDES = "winemenubuilder.exe=d";

    # windows executables run with wine instead of opening in the archive manager
    xdg.mimeApps.defaultApplications =
      lib.genAttrs [
        "application/x-ms-dos-executable"
        "application/x-msdownload"
        "application/vnd.microsoft.portable-executable"
      ] (_: "wine.desktop")
      // {
        # nexus mods "mod manager download" links -> patchwork
        "x-scheme-handler/nxm" = "patchwork.desktop";
      };
  };
}
