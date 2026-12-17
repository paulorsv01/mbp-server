{ config, ... }:
{
  users.groups.printer = {};
  users.users.printer = {
    uid = 1102;
    isSystemUser = true;
    group = "printer";
    home = "/var/lib/3d-printer";
    createHome = true;
    linger = true;
    autoSubUidGidRange = true;
  };
  virtualisation.oci-containers = {
    backend = "podman";
    containers."3d-printer" = {
      podman.user = "printer";
      image = config.mpb.printerImage;
      volumes = [
        "/var/lib/3d-printer/config:/app/config"
        "/var/lib/3d-printer/data:/app/data"
        "/var/lib/3d-printer/.env:/app/.env:ro"
      ];
      ports = [ "7125-7130:7125-7130/tcp" ];
    };
  };
  systemd.services.podman-3d-printer.unitConfig.ConditionPathExists = [
    "/var/lib/3d-printer/.env"
    "/var/lib/3d-printer/config/config.ini"
    "/var/lib/3d-printer/data"
  ];
}
