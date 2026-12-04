{ config, pkgs, lib, ... }:

let
  username = "rhys";

  # Fetch your Quickshell repository from GitHub
  quickshellConfig = pkgs.fetchFromGitHub {
    owner = "e3e0261f";
    repo = "quickshell";
    # Replace with a specific commit hash when you push updates to force Nix to re-fetch
    rev = "main";
    # Run `nix-save` once; Nix will show the exact sha256 to paste here (or use nix-prefetch-github)
    hash = "sha256-CMeohDVBWjdhn2+8XEz5xirKF6DNf1NyjIljagHhZzM=";
  };
in
{
  # 1. Install Quickshell and audio/notification dependencies system-wide
  environment.systemPackages = with pkgs; [
    quickshell
    libcanberra-gtk3
    sound-theme-freedesktop
  ];

  # 2. Deploy your GitHub repo to /home/rhys/.config/quickshell on rebuild
  system.activationScripts.setupQuickshellRhys = lib.stringAfter [ "users" ] ''
    QS_DIR="/home/${username}/.config/quickshell"
    MARKER="$QS_DIR/.qs-src"

    mkdir -p "$QS_DIR"

    if [ ! -f "$MARKER" ] || [ "$(cat "$MARKER")" != "${quickshellConfig}" ]; then
      rm -rf "$QS_DIR"/*
      cp -rfL --no-preserve=mode "${quickshellConfig}/"* "$QS_DIR/"
      # Restore executable permissions on shell scripts and binaries
      find "$QS_DIR" -type f \( -name "*.sh" -o -name "albion-*" -o -name "focus-netmon" \) -exec chmod +x {} +
      printf '%s' "${quickshellConfig}" > "$MARKER"
    fi

    chown -R ${username}:users "$QS_DIR"
  '';

  # 3. Systemd user service for Quickshell
  systemd.user.services.quickshell = {
    description = "Quickshell 1px Ambient HUD";
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];

    serviceConfig = {
      ExecStart = "${pkgs.quickshell}/bin/quickshell";
      Restart = "on-failure";
      RestartSec = 2;
    };
  };
}
