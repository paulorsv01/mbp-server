{ config, lib, pkgs, ... }:
let
  ciUid = config.users.users.runner-ci.uid;
  socket = "/run/user/${toString ciUid}/docker.sock";
  hook = pkgs.writeShellScript "ci-cleanup.sh" (builtins.readFile ./ci-cleanup.sh);
  runner = name: user: {
    enable = true;
    inherit user;
    group = user;
    name = "${config.networking.hostName}-${name}";
    tokenFile = "/etc/mbp-server/${name}.token";
    tokenType = "registration";
    # The upstream module empties the workspace on every service start.
    workDir = "/var/cache/runner-${name}";
    extraPackages = with pkgs; [
      curl findutils gawk gnugrep gnused jq unzip xz which procps diffutils
    ];
    extraEnvironment = {
      inherit (config.environment.sessionVariables) NIX_LD NIX_LD_LIBRARY_PATH;
    };
    serviceOverrides = {
      PrivateUsers = false;
      UMask = "0027";
    };
  };
in {
  users.groups.runner-ci = {};
  users.users.runner-ci = {
    isSystemUser = true;
    uid = 1101;
    group = "runner-ci";
    home = "/var/lib/runner-ci";
    createHome = true;
    autoSubUidGidRange = true;
    linger = true;
  };
  virtualisation.docker.rootless = {
    enable = true;
    daemon.settings = {
      log-driver = "local";
      log-opts = { max-size = "10m"; max-file = "3"; };
    };
  };
  systemd.user.services.docker.unitConfig.ConditionUser = lib.mkForce "runner-ci";
  systemd.tmpfiles.rules = [
    "d /var/cache/runner-ci 0700 runner-ci runner-ci -"
    "d /var/cache/runner-bot 0700 discord-bot discord-bot -"
  ];
  systemd.services.github-runner-ci = {
    # ProtectHome=true also hides /run/user, including the rootless socket.
    serviceConfig = {
      # Actions reads /proc/1/cgroup before starting service containers.
      ProtectProc = "default";
      # Chromium renderer children clear their capabilities with capset.
      # Cancel only that deny rule; the empty capability bounding set stays in force.
      SystemCallFilter = lib.mkAfter [ "capset" ];
      ProtectHome = "tmpfs";
      BindReadOnlyPaths = [ "/run/user/${toString ciUid}" ];
    };
    unitConfig.ConditionPathExists = "/etc/mbp-server/ci.token";
    after = [ "user@${toString ciUid}.service" ];
    wants = [ "user@${toString ciUid}.service" ];
  };
  systemd.services.github-runner-bot.unitConfig.ConditionPathExists = "/etc/mbp-server/bot.token";

  services.github-runners = {
    ci = lib.mkMerge [
      (runner "ci" "runner-ci")
      {
        extraPackages = with pkgs; [ docker gh openssl python3 postgresql_18 zstd ];
        extraEnvironment = {
          CI_DOCKER_SOCKET = socket;
          DOCKER_HOST = "unix://${socket}";
          ACTIONS_RUNNER_HOOK_JOB_STARTED = hook;
          FONTCONFIG_FILE = "/etc/fonts/fonts.conf";
        };
      }
    ];
    bot = runner "bot" "discord-bot";
  };
}
