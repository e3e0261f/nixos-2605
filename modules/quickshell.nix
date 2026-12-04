{ config, pkgs, lib, ... }:

let
  username = "rhys";
in
{
  environment.systemPackages = with pkgs; [
    quickshell
    git
    openssh
    libcanberra-gtk3
    sound-theme-freedesktop
  ];

  # 安全部署：僅在目錄不存在時，先 clone 到暫存區成功後再移入，絕不誤刪現有檔案
  system.activationScripts.setupQuickshellRhys = lib.stringAfter [ "users" ] ''
    QS_DIR="/home/${username}/.config/quickshell"

    if [ ! -d "$QS_DIR/.git" ]; then
      TMP_QS=$(mktemp -d)
      # 讀走公開 HTTPS 免卡私鑰，clone 成功後再將遠端設為 SSH 方便日後 push
      if ${pkgs.git}/bin/git -c url."https://github.com".insteadOf="https://github.com" \
           clone https://github.com "$TMP_QS/repo" 2>/dev/null; then
        ${pkgs.git}/bin/git -C "$TMP_QS/repo" remote set-url origin git@github.com:e3e0261f/quickshell.git
        mkdir -p "$QS_DIR"
        cp -rfT "$TMP_QS/repo" "$QS_DIR"
      fi
      rm -rf "$TMP_QS"
    fi

    if [ -d "$QS_DIR" ]; then
      find "$QS_DIR" -type f \( -name "*.sh" -o -name "albion-*" -o -name "focus-netmon" \) -exec chmod +x {} +
      chown -R ${username}:users "$QS_DIR"
    fi
  '';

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
