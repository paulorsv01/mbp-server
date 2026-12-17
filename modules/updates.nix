{ config, pkgs, ... }:
{
  systemd.timers.server-update = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "5min";
      OnUnitInactiveSec = "5min";
      AccuracySec = "10s";
    };
  };

  systemd.services.server-update = {
    description = "Apply signed server configurations after successful checks";
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    restartIfChanged = false;
    unitConfig.ConditionPathExists = [
      "/etc/nixos/allowed_signers"
      "/etc/nixos/flake.lock"
    ];
    path = [ pkgs.git pkgs.openssh pkgs.curl pkgs.jq config.nix.package pkgs.nixos-rebuild ];
    serviceConfig = {
      Type = "oneshot";
      WorkingDirectory = "/etc/nixos";
      StateDirectory = "server-update";
      StateDirectoryMode = "0700";
      TimeoutStartSec = "45min";
    };
    script = builtins.readFile ./update.sh;
  };
}
