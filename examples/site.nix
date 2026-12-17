{
  mpb.botName = "example";
  mpb.printerImage = "example.invalid/3d-printer:example";
  mpb.admin = "operator";
  mpb.lanInterface = "wlan0";
  networking.hostName = "mpb-server";
  time.timeZone = "America/Sao_Paulo";
  services.github-runners = {
    ci = {
      url = "https://github.com/example/application";
      extraLabels = [ "application" ];
    };
    bot = {
      url = "https://github.com/example/bot";
      extraLabels = [ "discord-bot" ];
    };
  };
}
