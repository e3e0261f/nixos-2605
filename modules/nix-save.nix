{ pkgs, ... }:

{
  # 1. 限制开机引导菜单最多只显示最近 20 个版本
  boot.loader.systemd-boot.configurationLimit = 20;

  # 2. 每周自动保留最新 20 个历史记录，删除多余的并释放空间
  systemd.services.nix-keep-20-generations = {
    description = "Keep only the last 20 NixOS generations";
    serviceConfig.Type = "oneshot";
    script = ''
      ${pkgs.nix}/bin/nix-env --delete-generations +20 --profile /nix/var/nix/profiles/system
      ${pkgs.nix}/bin/nix-collect-garbage
      /run/current-system/bin/switch-to-configuration boot
    '';
  };

  systemd.timers.nix-keep-20-generations = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "weekly";
      Persistent = true;
    };
  };

  environment.systemPackages = [
    pkgs.git

    # --- 1. nix-test: 自動掃描 Flake / Home Manager ---
    (pkgs.writeShellScriptBin "nix-test" ''
      #!/usr/bin/env bash

      if [ "$1" = "--rollback" ] || [ "$1" = "-r" ]; then
          echo "⏪ 正在熱回滾測試狀態，恢復至健康世代..."
          if sudo /nix/var/nix/profiles/system/bin/switch-to-configuration test; then
              echo "✅ 已成功還原！所有臨時測試變更已撤銷。"
              systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP 2>/dev/null
              exit 0
          else
              echo "❌ 熱回滾失敗！建議直接重開機 (sudo reboot)。"
              exit 1
          fi
      fi

      OFFLINE_FLAGS=""
      CUSTOM_PROXY=""

      for ((i=1; i<=$#; i++)); do
          arg="''${!i}"
          if [[ "$arg" == "-p" || "$arg" == "--proxy" ]]; then
              next_i=$((i+1))
              port="''${!next_i}"
              if [[ -n "$port" && "$port" =~ ^[0-9]+$ ]]; then
                  CUSTOM_PROXY="http://127.0.0.1:$port"
              fi
          fi
      done

      PROXY_URL="''${CUSTOM_PROXY:-$http_proxy}"

      if [[ "$*" =~ "--offline" ]] || [[ "$*" =~ "-o" ]]; then
          echo "✈️ 已開啟離線/無網路編譯模式 (禁用 substitute)"
          OFFLINE_FLAGS="--offline --option substitute false"
      else
          if [ -n "$PROXY_URL" ]; then
              echo "🌐 代理模式已生效: $PROXY_URL"
          else
              echo "🌿 直連模式 (如需代理可使用 nix-test -p 7890)"
          fi
      fi
      echo "----------------------------------------"

      if [ -f ~/.config/hypr/hyprland.lua ] || [ -f ~/.config/hypr/hyprland.conf ]; then
          echo "🔍 正在進行 Hyprland 配置安全檢查..."
          if ! Hyprland --verify-config >/dev/null 2>&1; then
              echo "❌ 警告：Hyprland 配置文件存在語法或加載錯誤！"
              read -p "⚠️ 是否忽略錯誤並強行繼續測試構建？ [y/N] " emergency
              if [[ ! "$emergency" =~ ^[Yy]$ ]]; then
                  exit 1
              fi
          else
              echo "✅ Hyprland 配置文件檢查通過。"
          fi
      fi

      cd /etc/nixos
      if [ -d /etc/nixos/.git ]; then
          ${pkgs.git}/bin/git add -A 2>/dev/null || true
      fi

      # ⭐️ 自動掃描 Flake 與 Home Manager
      HOST=$(hostname)
      BUILD_TARGET=""
      HAS_STANDALONE_HM=false

      if [ -f /etc/nixos/flake.nix ]; then
          echo "❄️ 偵測到 flake.nix，自動啟用 Flake 模式 (.#$HOST)"
          BUILD_TARGET="--flake .#$HOST"
          if grep -q "homeConfigurations" /etc/nixos/flake.nix && command -v home-manager >/dev/null 2>&1; then
              HAS_STANDALONE_HM=true
          fi
      else
          echo "📦 未偵測到 flake.nix，使用標準 NixOS 模式"
          if [ -f "$HOME/.config/home-manager/home.nix" ] && command -v home-manager >/dev/null 2>&1; then
              HAS_STANDALONE_HM=true
          fi
      fi

      echo "🧪 正在執行安全測試 (nixos-rebuild test $BUILD_TARGET)..."
      if sudo http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" nixos-rebuild test $BUILD_TARGET $OFFLINE_FLAGS; then
          echo "✅ NixOS 測試成功！目前效果已臨時生效。"
          if [ "$HAS_STANDALONE_HM" = true ]; then
              echo "🏠 偵測到獨立 Home Manager，正在同步測試用戶配置..."
              if [ -f /etc/nixos/flake.nix ]; then
                  http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" home-manager switch --flake "/etc/nixos#$USER@$HOST" $OFFLINE_FLAGS || \
                  http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" home-manager switch --flake "/etc/nixos#$USER" $OFFLINE_FLAGS || true
              else
                  http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" home-manager switch $OFFLINE_FLAGS || true
              fi
          fi
          systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP 2>/dev/null
      else
          echo "❌ 測試失敗，請檢查報錯。"
          exit 1
      fi
    '')

    # --- 2. nix-save: 自動掃描 Flake / Home Manager / GitHub 倉庫 ---
    (pkgs.writeShellScriptBin "nix-save" ''
            #!/usr/bin/env bash

            if [ "$1" = "--list" ] || [ "$1" = "-l" ]; then
                echo "📜 當前系統歷史世代清單："
                echo "----------------------------------------"
                sudo nix-env --list-generations -p /nix/var/nix/profiles/system
                exit 0
            fi

            if [ "$1" = "--rollback" ] || [ "$1" = "-r" ]; then
                TARGET_GEN="$2"
                
                if [[ -n "$TARGET_GEN" && "$TARGET_GEN" =~ ^[0-9]+$ ]]; then
                    read -p "⚠️ 確定要將系統回滾至第 $TARGET_GEN 世代嗎？ [y/N] " confirm_rb
                    if [[ ! "$confirm_rb" =~ ^[Yy]$ ]]; then
                        echo "📦 已取消回滾操作。"
                        exit 0
                    fi

                    echo "⏪ 正在精準回滾至第 $TARGET_GEN 世代..."
                    if sudo nix-env --profile /nix/var/nix/profiles/system --switch-generation "$TARGET_GEN" && \
                       sudo /nix/var/nix/profiles/system/bin/switch-to-configuration switch; then
                        echo "✅ 成功回滾並切換至第 $TARGET_GEN 世代！"
                    else
                        echo "❌ 回滾至第 $TARGET_GEN 世代失敗，請使用 'nix-save -l' 檢查該世代是否存在！"
                        exit 1
                    fi
                else
                    read -p "⚠️ 未指定號碼，確定要回滾至上一個世代 (Generation N-1) 嗎？ [y/N] " confirm_rb
                    if [[ ! "$confirm_rb" =~ ^[Yy]$ ]]; then
                        echo "📦 已取消回滾操作。"
                        exit 0
                    fi

                    echo "⏪ 正在回滾至上一個世代 (Generation N-1)..."
                    if sudo nixos-rebuild switch --rollback; then
                        echo "✅ 成功回滾至上一代！"
                    else
                        echo "❌ 回滾失敗！"
                        exit 1
                    fi
                fi

                systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP 2>/dev/null
                exit 0
            fi

            OFFLINE_MODE=false
            OFFLINE_FLAGS=""
            CUSTOM_PROXY=""

            for ((i=1; i<=$#; i++)); do
                arg="''${!i}"
                if [[ "$arg" == "-p" || "$arg" == "--proxy" ]]; then
                    next_i=$((i+1))
                    port="''${!next_i}"
                    if [[ -n "$port" && "$port" =~ ^[0-9]+$ ]]; then
                        CUSTOM_PROXY="http://127.0.0.1:$port"
                    fi
                fi
            done

            PROXY_URL="''${CUSTOM_PROXY:-$http_proxy}"

            if [[ "$*" =~ "--offline" ]] || [[ "$*" =~ "-o" ]]; then
                echo "✈️ 已開啟離線/無網路編譯模式 (禁用 substitute)"
                OFFLINE_MODE=true
                OFFLINE_FLAGS="--offline --option substitute false"
            else
                if [ -n "$PROXY_URL" ]; then
                    echo "🌐 代理模式已生效: $PROXY_URL"
                else
                    echo "🌿 直連模式 (如需代理可使用 nix-save -p 7890)"
                fi
            fi
            echo "----------------------------------------"

            if [ -f ~/.config/hypr/hyprland.lua ] || [ -f ~/.config/hypr/hyprland.conf ]; then
                echo "🔍 正在進行 Hyprland 配置安全檢查..."
                if ! Hyprland --verify-config >/dev/null 2>&1; then
                    echo "❌ 警告：Hyprland 配置文件存在語法錯誤！"
                    read -p "⚠️ 是否強行繼續構建以覆蓋修復？ [y/N] " emergency
                    [[ ! "$emergency" =~ ^[Yy]$ ]] && exit 1
                else
                    echo "✅ Hyprland 配置文件檢查通過。"
                fi
            fi

            cd /etc/nixos

            # ⭐️ 自動掃描 Git / GitHub 倉庫狀態
            GIT_REMOTE=""
            GIT_URL=""
            GIT_BRANCH=""
            if [ -d /etc/nixos/.git ]; then
                ${pkgs.git}/bin/git add -A 2>/dev/null || true
                GIT_REMOTE=$(${pkgs.git}/bin/git remote 2>/dev/null | head -n 1)
                if [ -n "$GIT_REMOTE" ]; then
                    GIT_URL=$(${pkgs.git}/bin/git remote get-url "$GIT_REMOTE" 2>/dev/null || true)
                    GIT_BRANCH=$(${pkgs.git}/bin/git symbolic-ref --short HEAD 2>/dev/null || echo "main")
                    echo "🐙 偵測到 GitHub 倉庫: $GIT_URL ($GIT_REMOTE/$GIT_BRANCH)"
                else
                    echo "📁 偵測到本地 Git 倉庫（尚未綁定遠端 GitHub URL）"
                fi
            else
                echo "📁 未偵測到 Git 倉庫，僅執行本地系統構建"
            fi

            # ⭐️ 自動掃描 Flake 與 Home Manager
            HOST=$(hostname)
            BUILD_TARGET=""
            HAS_STANDALONE_HM=false

            if [ -f /etc/nixos/flake.nix ]; then
                echo "❄️ 偵測到 flake.nix，自動啟用 Flake 模式 (.#$HOST)"
                BUILD_TARGET="--flake .#$HOST"
                if grep -q "homeConfigurations" /etc/nixos/flake.nix && command -v home-manager >/dev/null 2>&1; then
                    HAS_STANDALONE_HM=true
                fi
            else
                echo "📦 未偵測到 flake.nix，使用標準 NixOS 模式"
                if [ -f "$HOME/.config/home-manager/home.nix" ] && command -v home-manager >/dev/null 2>&1; then
                    HAS_STANDALONE_HM=true
                fi
            fi

            echo "正在執行正式構建 (nixos-rebuild switch $BUILD_TARGET)..."
            if sudo http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" nixos-rebuild switch $BUILD_TARGET $OFFLINE_FLAGS; then
              echo "✅ NixOS 構建並生成新世代成功！"

              if [ "$HAS_STANDALONE_HM" = true ]; then
                  echo "🏠 偵測到獨立 Home Manager，正在同步套用用戶配置..."
                  if [ -f /etc/nixos/flake.nix ]; then
                      http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" home-manager switch --flake "/etc/nixos#$USER@$HOST" $OFFLINE_FLAGS || \
                      http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" home-manager switch --flake "/etc/nixos#$USER" $OFFLINE_FLAGS || true
                  else
                      http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" home-manager switch $OFFLINE_FLAGS || true
                  fi
              fi
              
              systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP 2>/dev/null

      if [ -z "$GIT_URL" ]; then
      exit 0
      fi
      if [ "$OFFLINE_MODE" = true ]; then
      echo "✈️ 當前為離線模式，已跳過 GitHub 同步。"
      exit 0
      fi
      read -p "🚀 是否同步至 GitHub ($GIT_REMOTE/$GIT_BRANCH)? [Y/n] " confirm
      confirm=''${confirm:-Y}
      if [[ "$confirm" =~ ^[Yy]$ ]]; then
      current_date=$(date "+%Y-%m-%d %H:%M:%S")
      if ! ${pkgs.git}/bin/git diff --cached --quiet; then
      ${pkgs.git}/bin/git commit -m "Save config: $current_date"
      else
      echo "ℹ️ 沒有新的檔案變更需要 Commit。"
      fi
      echo "正在上傳至 $GIT_REMOTE ($GIT_BRANCH)..."
      if http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" ${pkgs.git}/bin/git push -u "$GIT_REMOTE" "$GIT_BRANCH"; then
      echo "🎉 全部完成！已同步至 GitHub。"
      else
      echo "❌ Git 推送失敗！嘗試手動執行 'git push' 查看原因。"
      exit 1
      fi
      else
      echo "📦 已取消同步。設定檔僅保存在本地。"
      fi
      else
      echo "❌ 構建失敗，取消後續動作。"
      exit 1
      fi
    '')
    # --- 3. nix-load: 自動掃描 GitHub 倉庫 + Flake/HM 還原 ---
    (pkgs.writeShellScriptBin "nix-load" ''
      #!/usr/bin/env bash
      set -e
      cd /etc/nixos
      if [ ! -d /etc/nixos/.git ]; then
      echo "❌ /etc/nixos 不是 Git 倉庫，無法從 GitHub 還原！"
      exit 1
      fi
      GIT_REMOTE=$(${pkgs.git}/bin/git remote 2>/dev/null | head -n 1)
      if [ -z "$GIT_REMOTE" ]; then
      echo "❌ 未偵測到遠端 GitHub 倉庫設定 (git remote 為空)！"
      exit 1
      fi
      GIT_URL=$(${pkgs.git}/bin/git remote get-url "$GIT_REMOTE")
      GIT_BRANCH=$(${pkgs.git}/bin/git symbolic-ref --short HEAD 2>/dev/null || echo "main")
      echo "🐙 偵測到 GitHub 倉庫: $GIT_URL ($GIT_REMOTE/$GIT_BRANCH)"
      TIMESTAMP=$(date "+%Y%m%d_%H%M%S")
      BACKUP_DIR="/etc/nixos/old/backup_$TIMESTAMP"
      mkdir -p "$BACKUP_DIR"
      echo "📦 正在備份目前配置至 $BACKUP_DIR ..."
      find . -maxdepth 1 ! -name "." ! -name ".git" ! -name "old" ! -name "README.md" -exec mv {} "$BACKUP_DIR/" ;
      echo "🔄 正在與遠端倉庫同步 ($GIT_REMOTE/$GIT_BRANCH)..."
      ${pkgs.git}/bin/git fetch "$GIT_REMOTE" "$GIT_BRANCH"
      ${pkgs.git}/bin/git reset --hard "$GIT_REMOTE/$GIT_BRANCH"
      HOST=$(hostname)
      BUILD_TARGET=""
      if [ -f /etc/nixos/flake.nix ]; then
      echo "❄️ 偵測到 flake.nix，使用 Flake 模式 (.#$HOST)"
      BUILD_TARGET="--flake .#$HOST"
      else
      echo "📦 未偵測到 flake.nix，使用標準 NixOS 模式"
      fi
      echo "🚀 同步完成！準備執行系統構建..."
      if sudo nixos-rebuild switch $BUILD_TARGET; then
      if [ -f /etc/nixos/flake.nix ] && grep -q "homeConfigurations" /etc/nixos/flake.nix && command -v home-manager >/dev/null 2>&1; then
      home-manager switch --flake "/etc/nixos#$USER@$HOST" || home-manager switch --flake "/etc/nixos#$USER" || true
      elif [ -f "$HOME/.config/home-manager/home.nix" ] && command -v home-manager >/dev/null 2>&1; then
      home-manager switch || true
      fi
      systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP 2>/dev/null
      echo "✨ 系統已成功恢復為遠端最新版本。"
      else
      echo "❌ 構建失敗，備份保存在 $BACKUP_DIR。"
      exit 1
      fi
    '')
    # --- 4. trans-gui ---
    (pkgs.writeScriptBin "trans-gui" ''
      #!${pkgs.bash}/bin/bash
      grim -g "$(${pkgs.slurp}/bin/slurp)" /tmp/sel.png
      tesseract /tmp/sel.png /tmp/out -l eng 2>/dev/null
      result=$(${pkgs.crow-translate}/bin/crow -e bing -t zh-CN -b -f /tmp/out.txt 2>/dev/null)
      echo "$result" | ${pkgs.wl-clipboard}/bin/wl-copy
      echo "$result" | ${pkgs.yad}/bin/yad --text-info 
      --title="翻譯結果" 
      --width=600 
      --height=350 
      --fontname="Noto Sans CJK TC 18" 
      --wrap 
      --button="關閉":0
    '')
  ];
}
