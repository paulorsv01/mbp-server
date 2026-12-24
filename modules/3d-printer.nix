{ config, ... }:
let
  secrets = "/etc/mbp-server/kx-bridge";
in {
  # KX-Bridge is private, so Nix needs a read-only token for it: access-tokens = github.com=...
  nix.extraOptions = "!include ${secrets}/nix-access.conf";
  users.groups.printer = {};
  users.users.printer = {
    uid = 1102;
    isSystemUser = true;
    group = "printer";
    home = "/var/lib/3d-printer";
    createHome = true;
  };
  services.kx-bridge = {
    enable = true;
    settings = {
      printer.host = config.mbp.printerHost;
      # The first start imports the print history of the previous bridge from here.
      legacy_data_dir = "/var/lib/3d-printer/data";
    };
    credentials = {
      ui-token = "${secrets}/ui-token";
      mcp-token = "${secrets}/mcp-token";
      client-cert = "${secrets}/client.crt";
      client-key = "${secrets}/client.key";
      github-token = "${secrets}/github-token";
    };
  };
  systemd.services.kx-bridge = {
    unitConfig.ConditionPathExists = builtins.attrValues config.services.kx-bridge.credentials;
    # Only this account can read the previous history.
    serviceConfig = { DynamicUser = false; User = "printer"; Group = "printer"; };
  };
}
