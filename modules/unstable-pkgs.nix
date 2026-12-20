# 完整文件内容：/etc/nixos/modules/unstable-pkgs.nix
{ config, pkgs, lib, ... }:

let
  # 1. 在这里直接写你想追新的 nixos-unstable 软件名（一行一个）
  trackPackages = [
    "quickshell"
    "helix"
  ];

  snapshotUrl = "https://mirrors.cernet.edu.cn/nix-channels/nixos-unstable/nixexprs.tar.xz";
  shaFilePath = "/etc/nixos/modules/unstable-snapshot-sha.nix";
  shaFile = builtins.toPath shaFilePath;
  fallbackSha = "1vs06f1y06np3sa22mxzv3cylns83mh6vsspvj4754jdi378xhnf";

  snapshotSha =
    if builtins.pathExists shaFile
    then lib.strings.trim (builtins.readFile shaFile)
    else fallbackSha;

  unstable = import (builtins.fetchTarball {
    url = snapshotUrl;
    sha256 = snapshotSha;
  }) {
    config.allowUnfree = true;
  };
in
{
  # 可选接口：允许你在其他模块里只写软件名追加
  options.unstablePkgs.extraPackages = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = "需要从 nixos-unstable 追新的额外软件名列表";
  };

  config = {
    # 供 hyprland.nix、quickshell.nix 等模块复用同一份快照源
    _module.args.unstablePkgs = unstable;

    # 自动把本文件 trackPackages 和其他模块追加的 extraPackages 去重后装进系统
    environment.systemPackages = map
      (name: unstable.${name})
      (lib.unique (trackPackages ++ config.unstablePkgs.extraPackages));

    # 定时检查并更新快照 sha256（仅做 dry-build 预检，不自动切桌面代际）
    systemd.services.nixos-unstable-snapshot-check = {
      description = "Check and stage new nixos-unstable snapshot sha256 for desktop packages";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];

      path = with pkgs; [
        nix
        coreutils
        gnugrep
        util-linux
      ];

      serviceConfig = {
        Type = "oneshot";
      };

      script = ''
        set -euo pipefail

        export PATH="/run/current-system/sw/bin:$PATH"

        exec 9>/run/lock/nixos-unstable-snapshot-check.lock
        flock -n 9 || exit 0

        NEW_SHA="$(nix-prefetch-url --unpack --type sha256 "${snapshotUrl}" | tail -n1 | tr -d '[:space:]')"
        if [ -z "''${NEW_SHA}" ]; then
          echo "Failed to compute sha256 for ${snapshotUrl}" >&2
          exit 1
        fi

        OLD_SHA=""
        if [ -f "${shaFilePath}" ]; then
          OLD_SHA="$(tr -d '[:space:]' < "${shaFilePath}")"
        fi

        if [ "''${NEW_SHA}" = "''${OLD_SHA}" ]; then
          echo "No change in nixos-unstable snapshot (''${OLD_SHA})."
          exit 0
        fi

        TMP_FILE="$(mktemp "${shaFilePath}.XXXXXX")"
        printf '%s\n' "''${NEW_SHA}" > "''${TMP_FILE}"
        chmod 0644 "''${TMP_FILE}"
        mv -f "''${TMP_FILE}" "${shaFilePath}"

        echo "Updated ${shaFilePath}: ''${OLD_SHA:-none} -> ''${NEW_SHA}"

        if nixos-rebuild dry-build; then
          echo "dry-build succeeded. Run 'sudo nixos-rebuild test' or 'switch' when ready."
        else
          echo "dry-build failed after updating snapshot; inspect before switching." >&2
          exit 1
        fi
      '';
    };

    systemd.timers.nixos-unstable-snapshot-check = {
      description = "Periodically check for newer nixos-unstable snapshot";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "weekly";
        RandomizedDelaySec = "30m";
        Persistent = true;
      };
    };
  };
}
