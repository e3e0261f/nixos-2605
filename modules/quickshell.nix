# 完整文件内容：/etc/nixos/modules/quickshell.nix
{ config, pkgs, lib, unstablePkgs ? null, ... }:

let
  username = "rhys";
  repoUrlSsh = "git@github.com:e3e0261f/quickshell-AI-WEB.git";
  srcDir = "/home/${username}/src/quickshell-AI-WEB";
  qsConfigDir = "/home/${username}/.config/quickshell";

  # 优先使用 unstable-pkgs.nix 注入的快照源；若未注入则回退到稳定版 pkgs
  qsSource = if unstablePkgs != null then unstablePkgs else pkgs;
  quickshellPkg = qsSource.quickshell;
in
{
  # 1. Quickshell 走快照源，编译/运行依赖保留稳定版 pkgs
  environment.systemPackages = [
    quickshellPkg
  ] ++ (with pkgs; [
    git
    openssh
    cargo
    rustc
    pkg-config
    nodejs
    libcanberra-gtk3
    sound-theme-freedesktop
  ]);

  # 2. 仅确保目标目录归属正确（不在激活阶段做私有仓库克隆，避免 root 鉴权阻塞）
  system.activationScripts.prepareQuickshellDirs = lib.stringAfter [ "users" ] ''
    mkdir -p "/home/${username}/src" "${qsConfigDir}"
    chown -R ${username}:users "/home/${username}/src" "${qsConfigDir}"
  '';

  # 3. 自动化拉取私有仓库并执行 deploy.sh（首次部署/手动触发更新）
  systemd.user.services.quickshell-deploy = {
    description = "Clone quickshell-AI-WEB and run deploy.sh";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];

    serviceConfig = {
      Type = "oneshot";
      ExecStart = pkgs.writeShellScript "quickshell-deploy" ''
        set -euo pipefail

        export PATH="${lib.makeBinPath [
          pkgs.git
          pkgs.openssh
          pkgs.cargo
          pkgs.rustc
          pkgs.pkg-config
          pkgs.nodejs
          pkgs.coreutils
          pkgs.bash
          quickshellPkg
        ]}:$PATH"

        if [ ! -d "${srcDir}/.git" ]; then
          git clone "${repoUrlSsh}" "${srcDir}"
        fi

        cd "${srcDir}"
        if [ -f "./deploy.sh" ]; then
          chmod +x ./deploy.sh
          ./deploy.sh
        else
          echo "deploy.sh not found in ${srcDir}" >&2
          exit 1
        fi
      '';
    };
  };

  # 4. Quickshell 主界面守护进程（在 deploy.sh 完成复制后再启动）
  systemd.user.services.quickshell = {
    description = "Quickshell 1px Ambient HUD";
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" "quickshell-deploy.service" ];
    wantedBy = [ "graphical-session.target" ];

    serviceConfig = {
      ExecStart = "${quickshellPkg}/bin/quickshell";
      Restart = "on-failure";
      RestartSec = 2;
    };
  };
}
