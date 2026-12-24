{ config, lib, ... }:
let
  cfg = config.mbp;
in {
  options.mbp = {
    printerHost = lib.mkOption {
      type = lib.types.str;
      description = "Address of the 3D printer on the LAN.";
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
        allowedTCPPorts = [ 22 7125 ];
      };
    };
  };
}
