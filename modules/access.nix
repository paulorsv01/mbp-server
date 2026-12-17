{ config, lib, ... }:
let
  cfg = config.mpb;
in {
  options.mpb = {
    printerImage = lib.mkOption {
      type = lib.types.str;
      description = "OCI image for the 3D printer, pinned by digest.";
    };
    botName = lib.mkOption {
      type = lib.types.strMatching "[a-z][a-z0-9_-]*";
      description = "Deployment directory and service name expected by the Discord bot.";
    };
    admin = lib.mkOption {
      type = lib.types.str;
      description = "Local administrator account.";
    };
    lanInterface = lib.mkOption {
      type = lib.types.str;
      description = "Private interface for SSH and slicer connections.";
    };
  };
  config = {
    users.users.${cfg.admin} = {
      isNormalUser = true;
      extraGroups = [ "wheel" ];
    };
    services.tailscale = {
      enable = true;
      extraSetFlags = [ "--ssh" ];
    };
    services.openssh = {
      enable = true;
      openFirewall = false;
      settings = {
        AllowUsers = [ cfg.admin ];
        PermitRootLogin = "no";
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
      };
    };
    networking.firewall.interfaces = {
      tailscale0.allowedTCPPorts = [ 22 ];
      ${cfg.lanInterface} = {
        allowedTCPPorts = [ 22 ];
        allowedTCPPortRanges = [ { from = 7125; to = 7130; } ];
      };
    };
  };
}
