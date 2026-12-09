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
      wine
      winetricks
      heroic
      protonup-qt
      prismlauncher # minecraft
      vintagestory
      ludusavi # game backups

      olympus # celeste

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
