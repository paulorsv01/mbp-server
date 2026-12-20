{ config, lib, ... }:
let
  cfg = config.services.agent-meter;
in {
  options.services.agent-meter = {
    enable = lib.mkEnableOption "Agent Meter personal usage dashboard";
    executable = lib.mkOption {
      type = lib.types.str;
      default = "/opt/agent-meter/ameter";
      description = "Absolute path to the static Agent Meter executable.";
    };
    owner = lib.mkOption {
      type = lib.types.strMatching ".+";
      description = "Tailscale account allowed to read and submit usage through Serve.";
    };
  };

  config = lib.mkIf cfg.enable {
    users.groups.agent-meter = {};
    users.users.agent-meter = {
      isSystemUser = true;
      group = "agent-meter";
      home = "/var/lib/agent-meter";
    };
    systemd.services.agent-meter = {
      description = "Agent Meter personal usage dashboard";
      wantedBy = [ "multi-user.target" ];
      environment = {
        AGENT_METER_OWNER = cfg.owner;
        XDG_STATE_HOME = "/var/lib/agent-meter";
        HOME = "/var/lib/agent-meter";
      };
      serviceConfig = {
        ExecStart = "${cfg.executable} serve --addr 127.0.0.1:8318";
        User = "agent-meter";
        StateDirectory = "agent-meter";
        StateDirectoryMode = "0700";
        UMask = "0077";
        Restart = "on-failure";
        RestartSec = 3;
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectHome = true;
        ProtectSystem = "strict";
      };
    };
  };
}
