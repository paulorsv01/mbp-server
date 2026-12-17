{ config, pkgs, ... }:
let
  name = config.mbp.botName;
  tools = with pkgs; [
    cargo rustc gcc cmake gnumake pkg-config git rsync bash coreutils binutils
    gawk gnused gnugrep findutils
  ];
  buildEnv = {
    LIBOPUS_LIB_DIR = "${pkgs.libopus}/lib";
    PKG_CONFIG_PATH = "${pkgs.libopus.dev}/lib/pkgconfig:${pkgs.openssl.dev}/lib/pkgconfig";
    CARGO_BUILD_JOBS = "2";
    CARGO_INCREMENTAL = "0";
  };
in {
  users.groups.discord-bot = {};
  users.users.discord-bot = {
    isSystemUser = true;
    group = "discord-bot";
    home = "/var/lib/${name}";
    createHome = true;
  };
  systemd.tmpfiles.rules = [
    "d /opt/${name} 0750 discord-bot discord-bot -"
    "d /var/lib/${name} 0700 discord-bot discord-bot -"
  ];

  # The existing deployment builds in place and signals the bot as the same UID.
  services.github-runners.bot = {
    extraPackages = tools ++ [ pkgs.systemd ];
    extraEnvironment = buildEnv;
    serviceOverrides.ReadWritePaths = [ "/opt/${name}" ];
  };

  systemd.services.discord-bot = {
    aliases = [ "${name}.service" ];
    description = "Discord bot";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    unitConfig.ConditionPathExists = [
      "/etc/mbp-server/${name}.env"
      "/opt/${name}/Cargo.lock"
    ];
    path = tools ++ [ pkgs.ffmpeg pkgs.python3 pkgs.curl pkgs.unzip ];
    environment = buildEnv // {
      inherit (config.environment.sessionVariables) NIX_LD NIX_LD_LIBRARY_PATH;
      HOME = "/var/lib/${name}";
    };
    preStart = ''
      if ! test -x target/release/${name}_bot; then
        make build
      fi
    '';
    serviceConfig = {
      User = "discord-bot";
      Group = "discord-bot";
      WorkingDirectory = "/opt/${name}";
      EnvironmentFile = "/etc/mbp-server/${name}.env";
      ExecStart = "/opt/${name}/target/release/${name}_bot";
      KillSignal = "SIGINT";
      TimeoutStartSec = "60min";
      TimeoutStopSec = "30s";
      Restart = "always";
      RestartSec = "10s";
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      ReadWritePaths = [ "/opt/${name}" "/var/lib/${name}" ];
      UMask = "0027";
    };
  };
}
