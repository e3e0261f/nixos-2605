{ pkgs, lib, ... }:

let
  username = "rhys";

  discordSettings = pkgs.writeText "discord-settings.json" (builtins.toJSON {
    SKIP_HOST_UPDATE = true;
    openH264Enabled = true;
    BACKGROUND_COLOR = "#121214";
    offloadAdmControls = true;
    DESKTOP_TTI_DNSTCP_WARMUP = true;
    DESKTOP_TTI_SPLASH_USE_WEBP = true;
    DESKTOP_TTI_UPDATE_BACKOFF_MAX_MS = 20000;
    chromiumSwitches = {};
    IS_MINIMIZED = false;
    WINDOW_BOUNDS = {
      width = 1312;
      height = 726;
    };
  });
in
{
  # 1. 全系統安裝 Discord (取代 home.packages)
  # environment.systemPackages = [
  #   pkgs.discord
  # ];

  # 2. 每次 rebuild 時強制覆蓋寫入 ~/.config/discord/settings.json (取代 xdg.configFile + force = true)
  system.activationScripts.setupDiscordRhys = lib.stringAfter [ "users" ] ''
    DISCORD_DIR="/home/${username}/.config/discord"
    mkdir -p "$DISCORD_DIR"
    cp -f --no-preserve=mode "${discordSettings}" "$DISCORD_DIR/settings.json"
    chown -R ${username}:users "$DISCORD_DIR"
  '';
}
