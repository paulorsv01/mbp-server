{ pkgs, ... }:
{
  # Workers VPC reaches the printer bridge through this outbound-only, remotely managed tunnel.
  # Routing lives in the VPC service, so the tunnel needs no ingress rules or public hostnames.
  systemd.services.cloudflared = {
    description = "Cloudflare Tunnel for Workers VPC";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    unitConfig.ConditionPathExists = "/etc/mbp-server/cloudflared.token";
    serviceConfig = {
      # systemd reads the root-only token and hands the dynamic user a private copy.
      LoadCredential = "token:/etc/mbp-server/cloudflared.token";
      ExecStart = "${pkgs.cloudflared}/bin/cloudflared tunnel --no-autoupdate run --token-file %d/token";
      DynamicUser = true;
      Restart = "on-failure";
      RestartSec = "10s";
      CapabilityBoundingSet = "";
      LockPersonality = true;
      MemoryDenyWriteExecute = true;
      PrivateDevices = true;
      ProtectClock = true;
      ProtectControlGroups = true;
      ProtectHome = true;
      ProtectHostname = true;
      ProtectKernelLogs = true;
      ProtectKernelModules = true;
      ProtectKernelTunables = true;
      ProtectProc = "invisible";
      RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_NETLINK" "AF_UNIX" ];
      RestrictNamespaces = true;
      RestrictRealtime = true;
      SystemCallArchitectures = "native";
      SystemCallFilter = [ "@system-service" "~@privileged" ];
      UMask = "0077";
    };
  };
}
