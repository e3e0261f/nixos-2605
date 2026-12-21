{ pkgs, ... }:

let
  chimeAwk = pkgs.writeText "gen-chime.awk" ''
    function p16(v) {
      v = int(v)
      if (v < 0) v += 65536
      printf "%c%c", v % 256, int(v / 256) % 256
    }
    function p32(v) {
      p16(v % 65536)
      p16(int(v / 65536) % 65536)
    }
    function warm_note(t, f, tau, atk,    env, tone) {
      if (t < 0) return 0
      env = exp(-t / tau)
      if (t < atk) env *= 0.5 * (1 - cos(PI * t / atk))
      tone = sin(2 * PI * f * t) + 0.14 * exp(-t / 0.09) * sin(4 * PI * f * t)
      return env * tone
    }
    BEGIN {
      PI = atan2(0, -1)
      sr = 48000
      n = int(sr * 1.15)
      data_bytes = n * 2
      fade_len = int(sr * 0.06)

      printf "RIFF"
      p32(36 + data_bytes)
      printf "WAVEfmt "
      p32(16); p16(1); p16(1); p32(sr); p32(sr * 2); p16(2); p16(16)
      printf "data"
      p32(data_bytes)

      for (i = 0; i < n; i++) {
        t = i / sr
        s = 0.42 * (0.72 * warm_note(t, 293.66, 0.24, 0.022) + warm_note(t - 0.10, 440.0, 0.36, 0.024))
        if (i >= n - fade_len) s *= (n - i) / fade_len
        if (s > 1) s = 1
        if (s < -1) s = -1
        p16(s * 32767)
      }
    }
  '';

  successChime = pkgs.runCommand "nix-success-chime.wav" { } ''
    LC_ALL=C ${pkgs.gawk}/bin/awk -b -f ${chimeAwk} > "$out"
  '';

  notifyHelper = ''
    send_notify() {
      local urgency="$1"
      local title="$2"
      local body="$3"
      local icon="$4"
      DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u)/bus" \
        ${pkgs.libnotify}/bin/notify-send -u "$urgency" -i "$icon" "$title" "$body" 2>/dev/null || true
    }

    play_success_sound() {
      local custom_sound="/etc/nixos/success.wav"
      local sound_file="${successChime}"
      if [ -f "$custom_sound" ]; then
        sound_file="$custom_sound"
      fi
      (
        XDG_RUNTIME_DIR="/run/user/$(id -u)" \
          ${pkgs.pipewire}/bin/pw-play --volume=0.55 "$sound_file" >/dev/null 2>&1 || true
      ) &
    }
  '';

  # 自動分析 git diff 並產生 <= 10 字元代號（保留 - 符號）寫入 /etc/nixos/tag.nix
  generateTagHelper = ''
    generate_build_tag() {
      BUILD_TAG="Update"
      if [ -d /etc/nixos/.git ]; then
        ${pkgs.git}/bin/git add -A 2>/dev/null || true
        
        CHANGED_FILES=$(${pkgs.git}/bin/git diff --cached --name-only | grep -v '^tag\.nix$' | xargs -n 1 basename 2>/dev/null | sed 's/\.nix$//' | tr -cd 'a-zA-Z0-9-\n')
        
        if [ -z "$CHANGED_FILES" ]; then
          BUILD_TAG="NoChange"
        else
          FILE_COUNT=$(echo "$CHANGED_FILES" | wc -l)
          if [ "$FILE_COUNT" -eq 1 ]; then
            BUILD_TAG=$(echo "$CHANGED_FILES" | ${pkgs.gawk}/bin/awk '{print toupper(substr($0,1,1)) tolower(substr($0,2,9))}')
          else
            BUILD_TAG=$(echo "$CHANGED_FILES" | head -n 2 | ${pkgs.gawk}/bin/awk '{print toupper(substr($0,1,1)) tolower(substr($0,2,3))}' | paste -sd '-' - | cut -c 1-10)
          fi
          BUILD_TAG=$(echo "$BUILD_TAG" | sed 's/-$//')
          [ -z "$BUILD_TAG" ] && BUILD_TAG="Update"
        fi
      fi

      echo "🏷️ 本次編譯抽象代號: $BUILD_TAG"
      echo "[ \"$BUILD_TAG\" ]" > /etc/nixos/tag.nix
      if [ -d /etc/nixos/.git ]; then
        ${pkgs.git}/bin/git add /etc/nixos/tag.nix 2>/dev/null || true
      fi
    }
  '';

  # 新增：編譯前秒級提取未編譯的 Hyprland 新配置並進行預檢
    # 新增：編譯前秒級提取未編譯的 Hyprland 新配置並進行預檢
  checkHyprlandHelper = ''
    verify_hyprland_before_build() {
      echo "🔍 [前置檢查] 正在提取並驗證最新的 Hyprland 配置..."
      local tmp_conf="/tmp/hyprland-precheck-$USER.conf"
      local tmp_lua="/tmp/hyprland-precheck-$USER.lua"
      rm -f "$tmp_conf" "$tmp_lua"

      # 1. 優先尋找 /etc/nixos 內的 hyprland.lua 或原生 hyprland.conf
      local raw_lua
      local raw_conf
      raw_lua=$(find /etc/nixos -maxdepth 4 -name "hyprland.lua" 2>/dev/null | head -n 1)
      raw_conf=$(find /etc/nixos -maxdepth 4 -name "hyprland.conf" 2>/dev/null | head -n 1)

      local target_file=""

      if [ -n "$raw_lua" ]; then
        cp "$raw_lua" "$tmp_lua"
        target_file="$tmp_lua"
      elif [ -n "$raw_conf" ]; then
        cp "$raw_conf" "$tmp_conf"
        target_file="$tmp_conf"
      # 2. 標準非 Flake 模式（透過 <nixpkgs/nixos> 求值 Home Manager 生成的文本）
      elif [ -f /etc/nixos/configuration.nix ]; then
        local eval_err
        # 先檢查是否生成了 hypr/hyprland.lua
        if eval_err=$(${pkgs.nix}/bin/nix-instantiate --eval --raw \
          -E "(import <nixpkgs/nixos> {}).config.home-manager.users.\"$USER\".xdg.configFile.\"hypr/hyprland.lua\".text" \
          > "$tmp_lua" 2>/dev/null) && [ -s "$tmp_lua" ]; then
          target_file="$tmp_lua"
        # 否則嘗試提取傳統 hypr/hyprland.conf
        elif ! eval_err=$(${pkgs.nix}/bin/nix-instantiate --eval --raw \
          -E "(import <nixpkgs/nixos> {}).config.home-manager.users.\"$USER\".xdg.configFile.\"hypr/hyprland.conf\".text" \
          > "$tmp_conf" 2>&1); then
          if [ -f "$HOME/.config/home-manager/home.nix" ]; then
            if ! eval_err=$(${pkgs.nix}/bin/nix-instantiate --eval --raw \
              -E "(import <home-manager/modules> { configuration = import $HOME/.config/home-manager/home.nix; pkgs = import <nixpkgs> {}; }).config.xdg.configFile.\"hypr/hyprland.conf\".text" \
              > "$tmp_conf" 2>&1); then
              echo "❌ Nix 配置語法或求值錯誤（尚未開始編譯）："
              echo "----------------------------------------"
              echo "$eval_err"
              echo "----------------------------------------"
              rm -f "$tmp_conf" "$tmp_lua"
              send_notify "critical" "🛑 Nix 配置有誤" "求值失敗，已阻止編譯！" "dialog-error"
              exit 1
            fi
          fi
        fi
        [ -s "$tmp_conf" ] && target_file="$tmp_conf"
      fi

      # 3. 驗證配置
      if [ -n "$target_file" ] && [ -s "$target_file" ] && command -v Hyprland >/dev/null 2>&1; then
        # 如果提取的是傳統 .conf，但目前 Hyprland 預設強制使用 Lua 引擎，則先測試並處理相容性
        local check_out
        if ! check_out=$(XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/tmp}" Hyprland --verify-config -c "$target_file" 2>&1); then
          # 若報錯是因為 Lua 解析器讀取了傳統 .conf 檔（不含 lua 副檔名），給出提示並自動放行
          if [[ "$target_file" == *.conf ]] && echo "$check_out" | grep -q "Config::Lua::CConfigManager"; then
            echo "ℹ️ 偵測到新版 Hyprland Lua 解析器，跳過對傳統 .conf 語法的預檢。"
          else
            echo "❌ 攔截成功！剛修改的 Hyprland 配置存在語法或載入錯誤（尚未開始編譯）："
            echo "----------------------------------------"
            echo "$check_out"
            echo "----------------------------------------"
            rm -f "$tmp_conf" "$tmp_lua"
            send_notify "critical" "🛑 Hyprland 配置有誤" "已阻止編譯！請先修復配置文件中的錯誤。" "dialog-error"
            read -p "⚠️ 是否忽略錯誤並強行繼續編譯？ [y/N] " emergency
            if [[ ! "$emergency" =~ ^[Yy]$ ]]; then
              exit 1
            fi
          fi
        else
          echo "✅ 新版 Hyprland 配置預檢通過！"
        fi
      else
        echo "⚠️ 未提取到 Hyprland 配置文本，跳過預檢。"
      fi

      rm -f "$tmp_conf" "$tmp_lua"
      echo "----------------------------------------"
    }
  '';



in
{
  # 1. 限制開機引導選單最多只顯示最近 20 個版本
  boot.loader.systemd-boot.configurationLimit = 20;

  # 2. 每週自動保留最新 20 個歷史紀錄，刪除多餘的並釋放空間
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
    pkgs.libnotify

    # --- 1. nix-test ---
    (pkgs.writeShellScriptBin "nix-test" ''
      #!/usr/bin/env bash
      ${notifyHelper}
      ${generateTagHelper}
      ${checkHyprlandHelper}

      if [ "$1" = "--rollback" ] || [ "$1" = "-r" ]; then
          echo "⏪ 正在熱回滾測試狀態，恢復至健康世代..."
          if sudo /nix/var/nix/profiles/system/bin/switch-to-configuration test; then
              echo "✅ 已成功還原！所有臨時測試變更已撤銷。"
              systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP 2>/dev/null
              send_notify "normal" "⏪ NixOS 熱回滾完成" "已撤銷臨時測試變更，恢復健康狀態。" "system-reboot"
              exit 0
          else
              echo "❌ 熱回滾失敗！建議直接重開機 (sudo reboot)。"
              send_notify "critical" "❌ NixOS 熱回滾失敗" "請檢查終端機報錯或手動重開機。" "dialog-error"
              exit 1
          fi
      fi

      # 【最優先執行】尚未開始任何編譯前，先檢查新配置
      verify_hyprland_before_build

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

      cd /etc/nixos
      generate_build_tag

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

      START_TIME=$SECONDS
      echo "🧪 正在執行安全測試 (nixos-rebuild test $BUILD_TARGET)..."
      if sudo http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" nixos-rebuild test $BUILD_TARGET $OFFLINE_FLAGS; then
          ELAPSED=$((SECONDS - START_TIME))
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
          play_success_sound
          send_notify "normal" "✅ nix-test 完成 [$BUILD_TAG]" "系統測試環境已臨時生效（耗時 ''${ELAPSED} 秒）。" "emblem-default"
      else
          ELAPSED=$((SECONDS - START_TIME))
          echo "❌ 測試失敗，請檢查報錯。"
          send_notify "critical" "❌ nix-test 失敗 [$BUILD_TAG]" "編譯過程中發生錯誤（耗時 ''${ELAPSED} 秒），請查看終端機。" "dialog-error"
          exit 1
      fi
    '')

    # --- 2. nix-save (支援 -y / --yes 自動上傳) ---
    (pkgs.writeShellScriptBin "nix-save" ''
            #!/usr/bin/env bash
            ${notifyHelper}
            ${generateTagHelper}
      ${checkHyprlandHelper}
      if [ "$1" = "--list" ] || [ "$1" = "-l" ]; then
      echo "📜 當前系統歷史世代清單："
      echo "----------------------------------------"
      nixos-rebuild list-generations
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
      if sudo nix-env --profile /nix/var/nix/profiles/system --switch-generation "$TARGET_GEN" && 
      sudo /nix/var/nix/profiles/system/bin/switch-to-configuration switch; then
      echo "✅ 成功回滾並切換至第 $TARGET_GEN 世代！"
      send_notify "normal" "⏪ 系統回滾成功" "已切換至第 $TARGET_GEN 世代。" "emblem-default"
      else
      echo "❌ 回滾至第 $TARGET_GEN 世代失敗，請使用 'nix-save -l' 檢查該世代是否存在！"
      send_notify "critical" "❌ 系統回滾失敗" "無法切換至第 $TARGET_GEN 世代。" "dialog-error"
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
      send_notify "normal" "⏪ 系統回滾成功" "已恢復至上一個系統世代。" "emblem-default"
      else
      echo "❌ 回滾失敗！"
      send_notify "critical" "❌ 系統回滾失敗" "無法回滾至上一代，請查看終端機。" "dialog-error"
      exit 1
      fi
      fi
      systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP 2>/dev/null
      exit 0
      fi
      # 【最優先執行】尚未開始任何編譯前，先檢查新配置
      verify_hyprland_before_build
      OFFLINE_MODE=false
      OFFLINE_FLAGS=""
      CUSTOM_PROXY=""
      AUTO_YES=true
      for ((i=1; i<=$#; i++)); do
      arg="''${!i}"
      if [[ "$arg" == "-p" || "$arg" == "--proxy" ]]; then
      next_i=$((i+1))
      port="''${!next_i}"
      if [[ -n "$port" && "$port" =~ ^[0-9]+$ ]]; then
      CUSTOM_PROXY="http://127.0.0.1:$port"
      fi
      elif [[ "$arg" == "-y" || "$arg" == "--yes" ]]; then
      AUTO_YES=true
      elif [[ "$arg" == "-n" || "$arg" == "--no-push" ]]; then
      AUTO_YES=false
      fi
      done
      PROXY_URL="''${CUSTOM_PROXY:-$http_proxy}"
      if [[ "$" =~ "--offline" ]] || [[ "$" =~ "-o" ]]; then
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
      [ "$AUTO_YES" = true ] && echo "⚡ 自動同步模式已啟用 (-y)：編譯成功後將直接推送至 GitHub"
      echo "----------------------------------------"
      cd /etc/nixos
      generate_build_tag
      GIT_REMOTE=""
      GIT_URL=""
      GIT_BRANCH=""
      if [ -d /etc/nixos/.git ]; then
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
      START_TIME=$SECONDS
      echo "正在執行正式構建 (nixos-rebuild switch $BUILD_TARGET)..."
      if sudo http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" nixos-rebuild switch $BUILD_TARGET $OFFLINE_FLAGS; then
      ELAPSED=$((SECONDS - START_TIME))
      echo "✅ NixOS 構建並生成新世代成功！[代號: $BUILD_TAG]"
      if [ "$HAS_STANDALONE_HM" = true ]; then
      echo "🏠 偵測到獨立 Home Manager，正在同步套用用戶配置..."
      if [ -f /etc/nixos/flake.nix ]; then
      http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" home-manager switch --flake "/etc/nixos#$USER@$HOST" $OFFLINE_FLAGS || 
      http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" home-manager switch --flake "/etc/nixos#$USER" $OFFLINE_FLAGS || true
      else
      http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" home-manager switch $OFFLINE_FLAGS || true
      fi
      fi
      systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP 2>/dev/null
      play_success_sound
      if [ -z "$GIT_URL" ]; then
      send_notify "normal" "✅ nix-save 完成 [$BUILD_TAG]" "新世代已成功啟動（耗時 ''${ELAPSED} 秒）。" "emblem-default"
      exit 0
      fi
      if [ "$OFFLINE_MODE" = true ]; then
      echo "✈️ 當前為離線模式，已跳過 GitHub 同步。"
      send_notify "normal" "✅ nix-save 離線完成 [$BUILD_TAG]" "新世代已啟動（耗時 ''${ELAPSED} 秒），已跳過遠端同步。" "emblem-default"
      exit 0
      fi
      if [ "$AUTO_YES" = true ]; then
      confirm="Y"
      else
      send_notify "normal" "✅ nix-save 完成 [$BUILD_TAG]" "新世代已啟動（耗時 ''${ELAPSED} 秒），請確認是否推送 GitHub。" "emblem-default"
      read -p "🚀 是否同步至 GitHub ($GIT_REMOTE/$GIT_BRANCH)? [Y/n] " confirm
      confirm=''${confirm:-Y}
      fi
      if [[ "$confirm" =~ ^[Yy]$ ]]; then
      if [ -z "$(${pkgs.git}/bin/git config user.name)" ]; then
      ${pkgs.git}/bin/git config user.name "Rhys"
      ${pkgs.git}/bin/git config user.email "e3e0261f@pm.me"
      fi
      current_date=$(date "+%Y-%m-%d %H:%M:%S")
      if ! ${pkgs.git}/bin/git diff --cached --quiet; then
      ${pkgs.git}/bin/git commit -m "[$BUILD_TAG] Save config: $current_date"
      else
      echo "ℹ️ 沒有新的檔案變更需要 Commit。"
      fi
      echo "正在上傳至 $GIT_REMOTE ($GIT_BRANCH)..."
      if http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" ${pkgs.git}/bin/git push -u "$GIT_REMOTE" "$GIT_BRANCH"; then
      echo "🎉 全部完成！已同步至 GitHub。"
      send_notify "normal" "🎉 編譯並同步完成 [$BUILD_TAG]" "新世代已啟動並推送至 $GIT_REMOTE/$GIT_BRANCH（耗時 ''${ELAPSED} 秒）。" "emblem-default"
      else
      echo "❌ Git 推送失敗！嘗試手動執行 'git push' 查看原因。"
      send_notify "critical" "❌ GitHub 推送失敗" "系統已編譯完成，但 git push 發生錯誤。" "dialog-error"
      exit 1
      fi
      else
      echo "📦 已取消同步。設定檔僅保存在本地。"
      fi
      else
      ELAPSED=$((SECONDS - START_TIME))
      echo "❌ 構建失敗，取消後續動作。"
      send_notify "critical" "❌ nix-save 編譯失敗 [$BUILD_TAG]" "編譯過程中發生錯誤（耗時 ''${ELAPSED} 秒），已取消後續操作。" "dialog-error"
      exit 1
      fi
    '')
    # --- 3. nix-load ---
    (pkgs.writeShellScriptBin "nix-load" ''
      #!/usr/bin/env bash
      set -e
      ${notifyHelper}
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
      START_TIME=$SECONDS
      echo "🚀 同步完成！準備執行系統構建..."
      if sudo nixos-rebuild switch $BUILD_TARGET; then
      ELAPSED=$((SECONDS - START_TIME))
      if [ -f /etc/nixos/flake.nix ] && grep -q "homeConfigurations" /etc/nixos/flake.nix && command -v home-manager >/dev/null 2>&1; then
      home-manager switch --flake "/etc/nixos#$USER@$HOST" || home-manager switch --flake "/etc/nixos#$USER" || true
      elif [ -f "$HOME/.config/home-manager/home.nix" ] && command -v home-manager >/dev/null 2>&1; then
      home-manager switch || true
      fi
      systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP 2>/dev/null
      echo "✨ 系統已成功恢復為遠端最新版本。"
      play_success_sound
      send_notify "normal" "✨ nix-load 還原完成" "系統已同步遠端最新配置並重建成功（耗時 ''${ELAPSED} 秒）。" "emblem-default"
      else
      echo "❌ 構建失敗，備份保存在 $BACKUP_DIR。"
      send_notify "critical" "❌ nix-load 構建失敗" "已將舊配置備份至 $BACKUP_DIR。" "dialog-error"
      exit 1
      fi
    '')
  ];
}
