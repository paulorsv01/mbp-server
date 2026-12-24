{ pkgs, lib, ... }:
{
  imports = [
    ./access.nix ./3d-printer.nix ./cloudflared.nix ./github-runners.nix ./discord-bot.nix ./updates.nix
  ];

  boot.kernelPackages = lib.mkDefault pkgs.linuxPackages_6_18;
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };
  nix.settings.auto-optimise-store = true;
  services.journald.settings.Journal.SystemMaxUse = "512M";
  environment.systemPackages = [ pkgs.git pkgs.sqlite ];
  # Binaries fetched by setup-node, Playwright and the audio downloader use glibc.
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      libopus glib nss nspr dbus at-spi2-core cups libdrm
      libxkbcommon libx11 libxcomposite libxdamage libxext libxfixes
      libxrandr libxcb libgbm pango cairo alsa-lib expat fontconfig
    ];
  };
  fonts.fontconfig.enable = true;
}
