{ config, ... }:
let
  secrets = "/etc/mbp-server/kx-bridge";
in {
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
    settings.printer.host = config.mbp.printerHost;
    settings.update.deploy_repository = "paulorsv01/mbp-server";
    credentials = {
      ui-token = "${secrets}/ui-token";
      mcp-token = "${secrets}/mcp-token";
      client-cert = "${secrets}/client.crt";
      client-key = "${secrets}/client.key";
    };
  };
  systemd.services.kx-bridge = {
    unitConfig.ConditionPathExists = builtins.attrValues config.services.kx-bridge.credentials;
    serviceConfig = { DynamicUser = false; User = "printer"; Group = "printer"; };
  };
}
