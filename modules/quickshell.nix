{ config, pkgs, lib, ... }:

let
  username = "rhys";
  qsDir = "/home/${username}/.config/quickshell";
  fullPath = "/home/${username}/.cargo/bin:/run/current-system/sw/bin:/etc/profiles/per-user/${username}/bin:/home/${username}/.nix-profile/bin:/home/${username}/.local/bin:/usr/local/bin:/usr/bin:/bin";
in
{
  environment.systemPackages = with pkgs; [
    quickshell
    git
    openssh
    gnupg # 供 Cyber-NOte (a) 插件加解密使用
    libcanberra-gtk3
    sound-theme-freedesktop
  ];

  # 安全部署：僅在目錄不存在時 clone；同時確保所有插件與腳本具執行權限
  system.activationScripts.setupQuickshellRhys = lib.stringAfter [ "users" ] ''
    export PATH="${pkgs.git}/bin:${pkgs.openssh}/bin:${pkgs.coreutils}/bin:${pkgs.findutils}/bin:$PATH"
    export SSL_CERT_FILE="${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt"

    QS_DIR="${qsDir}"
    if [ ! -d "$QS_DIR/.git" ]; then
      TMP_QS=$(mktemp -d)
      if git clone https://github.com/e3e0261f/quickshell-AI-WEB.git "$TMP_QS/repo"; then
        git -C "$TMP_QS/repo" remote set-url origin git@github.com:e3e0261f/quickshell-AI-WEB.git
        mkdir -p "$(dirname "$QS_DIR")"
        rm -rf "$QS_DIR"
        mv "$TMP_QS/repo" "$QS_DIR"
      else
        echo "Warning: Failed to clone quickshell-AI-WEB repository." >&2
      fi
      rm -rf "$TMP_QS"
    fi

    if [ -d "$QS_DIR" ]; then
      find "$QS_DIR" -maxdepth 1 -type f \( \
        -name "*.sh" -o -name "albion-*" -o -name "focus-netmon" \
        -o -name "a" -o -name "vault-guardian" -o -name "net-guardian" \
        -o -name "m7w-controller" -o -name "discord-bot-rhys" \
      \) -exec chmod +x {} +
      chown -R ${username}:users "$QS_DIR"
    fi
  '';

  systemd.user.services.quickshell = {
    description = "Quickshell 1px Ambient HUD";
    # 移除 partOf，避免显示器休眠/重连或会话目标抖动时被连带发送 SIGTERM 停止
    after = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];
    environment.PATH = lib.mkForce fullPath;
    serviceConfig = {
      ExecStart = "${qsDir}/launch-single.sh";
      # 改为 always：配合 launch-single.sh 的单实例锁，任何原因退出（含 SIGTERM）都会在 2 秒后安全拉起
      Restart = "always";
      RestartSec = 2;
      # 防止短时间内异常崩溃导致触发 systemd 默认的重启次数限制
      StartLimitIntervalSec = 0;
    };
  };

  systemd.user.services.vault-guardian = {
    description = "Vault Guardian Resident Watchdog (Cyber-NOte & Quickshell)";
    # 改为在图形会话就绪后启动，确保能继承 WAYLAND_DISPLAY 环境变量以正常守护 Quickshell
    after = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];
    unitConfig = {
      ConditionPathExists = "${qsDir}/vault-guardian";
    };
    environment.PATH = lib.mkForce fullPath;
    serviceConfig = {
      ExecStart = "${qsDir}/vault-guardian --daemon";
      Restart = "always";
      RestartSec = 3;
    };
  };
}
