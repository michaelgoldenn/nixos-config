{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.vr.enable = lib.mkEnableOption "vr";

  config = lib.mkIf config.vr.enable {
    environment.defaultPackages = [
      pkgs.bs-manager
    ];

    # Steam Link over USB-C: the Quest exposes a CDC-NCM network adapter but runs no DHCP
    # server, so NetworkManager's default DHCP profile fails and the link never gets an IP.
    # Give it a stable name (otherwise it depends on the USB port), put the PC on the
    # headset's fixed /30 subnet, and trust it in the firewall since it's just a cable.
    systemd.network.links."10-quest-usb" = {
      matchConfig.Property = "ID_VENDOR_ID=2833"; # Oculus / Meta
      linkConfig.Name = "quest0";
    };
    networking.networkmanager.ensureProfiles.profiles.quest-usb = {
      connection = {
        id = "Quest USB";
        type = "ethernet";
        interface-name = "quest0";
        autoconnect-priority = 10;
      };
      # the headset sits at 10.86.13.37/30 and broadcasts discovery to .39, expecting the PC at .38
      ipv4 = {
        method = "manual";
        address1 = "10.86.13.38/30";
      };
      ipv6.method = "link-local";
    };
    networking.firewall.trustedInterfaces = [ "quest0" ];

    # Steam Link / Remote Play LAN discovery + streaming (what programs.steam.remotePlay.openFirewall
    # would open, but Steam is installed via home-manager here). Without these the headset only
    # sees the PC through Steam's cloud and refuses: "Streaming VR is only supported on the local network".
    networking.firewall = {
      allowedTCPPorts = [ 27036 27037 ];
      allowedUDPPortRanges = [
        {
          from = 27031;
          to = 27036;
        }
        # SteamVR's vrlink driver: the actual VR video/tracking stream (vrserver.txt shows it binding 10400)
        {
          from = 10400;
          to = 10401;
        }
      ];
    };

    services.wivrn = {
      enable = true;
      openFirewall = true;
      # defaultRuntime = true;
      autoStart = true;

      # Define the package using the specific PR
      package =
        let
          # 1. Fetch the specific version of nixpkgs
          prPkgs =
            import
              (builtins.fetchTarball {
                # URL to the archive of the specific commit
                url = "https://github.com/NixOS/nixpkgs/archive/7d24905cd37a24ad9e811e068c0ca0e9ea23edbb.tar.gz";
                sha256 = "1vbq1h0lxwkij5a9h447rcy3jl0z2jw8kh1dgfbwp99bksky9sdg";
              })
              {
                # Ensure the new pkgs set uses your system's architecture and config
                system = pkgs.stdenv.hostPlatform.system;
                config.allowUnfree = true;
              };
        in
        # 2. Use the package from the fetched pkgs, applying your override
        prPkgs.wivrn.override { cudaSupport = true; };
    };
  };
}
