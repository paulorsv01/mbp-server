{
  mbp.botName = "example";
  mbp.printerHost = "192.0.2.10";
  mbp.admin = "operator";
  mbp.lanInterface = "wlan0";
  networking.hostName = "mbp-server";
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
