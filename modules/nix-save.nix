# /etc/nixos/modules/nix-save.nix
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
      p16(int(v / 65536) % 256)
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

  # 🌟 每次編譯成功後自動清理舊世代，僅保留最新 20 個版本
  cleanupHelper = ''
    cleanup_old_generations() {
      echo "  [Clean]  Pruning old generations (keeping latest 20)..."
      sudo ${pkgs.nix}/bin/nix-env --delete-generations +20 --profile /nix/var/nix/profiles/system >/dev/null 2>&1 || true
      sudo /run/current-system/bin/switch-to-configuration boot >/dev/null 2>&1 || true
    }
  '';

  generateTagHelper = ''
    generate_build_tag() {
      BUILD_TAG="Update"
      if [ -d /etc/nixos/.git ]; then
        ${pkgs.git}/bin/git add -A 2>/dev/null || true

        CHANGED_FILES=$(${pkgs.git}/bin/git diff --cached --name-only | grep -Ev '^(modules/)?tag\.nix$' | xargs -n 1 basename 2>/dev/null | sed 's/\.nix$//' | tr -cd 'a-zA-Z0-9._\n-')

        if [ -z "$CHANGED_FILES" ]; then
          BUILD_TAG="NoChange"
        else
          FILE_COUNT=$(echo "$CHANGED_FILES" | wc -l)
          if [ "$FILE_COUNT" -eq 1 ]; then
            BUILD_TAG=$(echo "$CHANGED_FILES" | ${pkgs.gawk}/bin/awk '{print toupper(substr($0,1,1)) substr($0,2,24)}')
          else
            BUILD_TAG=$(echo "$CHANGED_FILES" | head -n 2 | ${pkgs.gawk}/bin/awk '{print toupper(substr($0,1,1)) substr($0,2,11)}' | paste -sd '-' - | cut -c 1-25)
          fi

          if [ "$FILE_COUNT" -gt 2 ]; then
            EXTRA=$((FILE_COUNT - 2))
            BUILD_TAG="$BUILD_TAG+$EXTRA"
          fi

          BUILD_TAG=$(echo "$BUILD_TAG" | sed 's/-$//')
          [ -z "$BUILD_TAG" ] && BUILD_TAG="Update"
        fi
      fi

      mkdir -p /etc/nixos/modules
      echo "[ \"$BUILD_TAG\" ]" > /etc/nixos/modules/tag.nix
      if [ -d /etc/nixos/.git ]; then
        ${pkgs.git}/bin/git add /etc/nixos/modules/tag.nix 2>/dev/null || true
      fi
    }
  '';

  versionCheckHelper = ''
    fetch_gh_latest() {
      local repo="$1"
      local safe_repo
      safe_repo=$(printf '%s' "$repo" | tr '/' '_')
      # 持久化緩存到 ~/.cache/nix-ver（重啟不丟失），每 7 天 (604800秒) 才自動聯網核對一次
      local cache_dir="''${XDG_CACHE_HOME:-$HOME/.cache}/nix-ver"
      mkdir -p "$cache_dir" 2>/dev/null || true
      local cache_file="$cache_dir/$safe_repo"
      local now
      now=$(date +%s)
      local ttl=604800

      local saved_ver=""
      if [ -f "$cache_file" ]; then
        saved_ver=$(tr -d '\r\n' < "$cache_file" 2>/dev/null)
        local mtime
        mtime=$(stat -c %Y "$cache_file" 2>/dev/null || echo 0)
        if [ -n "$saved_ver" ] && [ "$saved_ver" != "?" ] && [ $((now - mtime)) -lt "$ttl" ]; then
          printf '%s' "$saved_ver"
          return 0
        fi
      fi

      if [ "$OFFLINE_MODE" = true ]; then
        if [ -n "$saved_ver" ]; then
          printf '%s' "$saved_ver"
        else
          printf '?'
        fi
        return 0
      fi

      local tag=""
      # 方案 A：透過 GitHub releases/latest 跳轉獲取版本號（不消耗 API 限額）
      tag=$(http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" HTTP_PROXY="$PROXY_URL" HTTPS_PROXY="$PROXY_URL" \
        ${pkgs.curl}/bin/curl -fsSIL -o /dev/null -w '%{url_effective}' --connect-timeout 3 --max-time 5 \
        "https://github.com/$repo/releases/latest" 2>/dev/null \
        | ${pkgs.gawk}/bin/awk -F'/tag/' '{print $2}' | tr -d '\r\n')

      # 方案 B：若跳轉未取到，回退至 GitHub API
      if [ -z "$tag" ]; then
        tag=$(http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" HTTP_PROXY="$PROXY_URL" HTTPS_PROXY="$PROXY_URL" \
          ${pkgs.curl}/bin/curl -fsSL --connect-timeout 3 --max-time 5 \
          -H "User-Agent: nixos-rebuild-helper" \
          "https://api.github.com/repos/$repo/releases/latest" 2>/dev/null \
          | ${pkgs.gawk}/bin/awk -F'"' '/"tag_name":/ {print $4; exit}' | tr -d '\r\n')
      fi

      # 校驗版本號格式有效，才更新持久化檔案；抓失敗時沿用舊的持久化版本號
      if [[ "$tag" =~ ^v?[0-9]+\.[0-9]+ ]]; then
        printf '%s' "$tag" > "$cache_file" 2>/dev/null || true
        printf '%s' "$tag"
      elif [ -n "$saved_ver" ]; then
        printf '%s' "$saved_ver"
      else
        printf '?'
      fi
    }

    get_ver_line() {
      # 1. 提取本地 dae 版本號
      local dae_cur="none"
      if command -v dae >/dev/null 2>&1; then
        dae_cur=$(dae --version 2>&1 | ${pkgs.gnugrep}/bin/grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)*(-[a-zA-Z0-9.]+)?' | head -n 1)
        [ -z "$dae_cur" ] && dae_cur="?"
      fi

      # 2. 提取本地 Hyprland 版本號
      local hypr_cur="none"
      local hypr_bin=""
      command -v Hyprland >/dev/null 2>&1 && hypr_bin="Hyprland"
      [ -z "$hypr_bin" ] && command -v hyprland >/dev/null 2>&1 && hypr_bin="hyprland"
      if [ -n "$hypr_bin" ]; then
        hypr_cur=$($hypr_bin --version 2>&1 | ${pkgs.gnugrep}/bin/grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)*' | head -n 1)
        [ -z "$hypr_cur" ] && hypr_cur="?"
      fi

      local tmp_dae="/tmp/nix-ver-dae.$$"
      local tmp_hypr="/tmp/nix-ver-hypr.$$"
      fetch_gh_latest "daeuniverse/dae" > "$tmp_dae" &
      fetch_gh_latest "hyprwm/Hyprland" > "$tmp_hypr" &
      wait

      local dae_up hypr_up
      dae_up=$(cat "$tmp_dae" 2>/dev/null || echo "?")
      hypr_up=$(cat "$tmp_hypr" 2>/dev/null || echo "?")
      rm -f "$tmp_dae" "$tmp_hypr"

      dae_up="''${dae_up#v}"
      hypr_up="''${hypr_up#v}"

      # 3. 始終顯示「當前版 -> 持久化最新版」，若已一致則在後方加上 ✓ 標記
      local dae_str="dae $dae_cur -> $dae_up"
      if [ "$dae_cur" != "?" ] && [ "$dae_cur" != "none" ] && [ "$dae_cur" = "$dae_up" ]; then
        dae_str="dae $dae_cur -> $dae_up (✓)"
      fi

      local hypr_str="hypr $hypr_cur -> $hypr_up"
      if [ "$hypr_cur" != "?" ] && [ "$hypr_cur" != "none" ] && [ "$hypr_cur" = "$hypr_up" ]; then
        hypr_str="hypr $hypr_cur -> $hypr_up (✓)"
      fi

      echo "$dae_str | $hypr_str"
    }
  '';

in
{
  boot.loader.systemd-boot.configurationLimit = 20;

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
      ${versionCheckHelper}

      if [ "$1" = "--rollback" ] || [ "$1" = "-r" ]; then
        echo "  [Rollback] Reverting temporary test state..."
        if sudo /nix/var/nix/profiles/system/bin/switch-to-configuration test; then
          echo "  [Done]     System restored to healthy generation."
          systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP 2>/dev/null
          send_notify "normal" "NixOS Rollback" "Temporary test changes reverted." "system-reboot"
          exit 0
        else
          echo "  [Error]    Rollback failed. Consider running 'sudo reboot'."
          send_notify "critical" "Rollback Failed" "Please check terminal output or reboot." "dialog-error"
          exit 1
        fi
      fi

      OFFLINE_MODE=false
      OFFLINE_FLAGS=""
      CUSTOM_PROXY=""

      for ((i=1; i<=$#; i++)); do
        arg="''${!i}"
        if [[ "$arg" == "-p" || "$arg" == "--proxy" ]]; then
          next_i=$((i+1))
          port="''${!next_i}"
          [[ -n "$port" && "$port" =~ ^[0-9]+$ ]] && CUSTOM_PROXY="http://127.0.0.1:$port"
        fi
      done

      PROXY_URL="''${CUSTOM_PROXY:-''${http_proxy:-$HTTP_PROXY}}"
      NET_LABEL="Direct"
      if [[ "$*" =~ "--offline" ]] || [[ "$*" =~ "-o" ]]; then
        OFFLINE_MODE=true
        OFFLINE_FLAGS="--offline --option substitute false"
        NET_LABEL="Offline"
      elif [ -n "$PROXY_URL" ]; then
        NET_LABEL="Proxy ($PROXY_URL)"
      fi

      cd /etc/nixos
      generate_build_tag

      HOST=$(hostname)
      BUILD_TARGET=""
      ARCH_LABEL="Standard"
      HAS_STANDALONE_HM=false

      if [ -f /etc/nixos/flake.nix ]; then
        BUILD_TARGET="--flake .#$HOST"
        ARCH_LABEL="Flake (.#$HOST)"
        grep -q "homeConfigurations" /etc/nixos/flake.nix && command -v home-manager >/dev/null 2>&1 && HAS_STANDALONE_HM=true
      else
        [ -f "$HOME/.config/home-manager/home.nix" ] && command -v home-manager >/dev/null 2>&1 && HAS_STANDALONE_HM=true
      fi

      ACTION_CMD="nixos-rebuild test''${BUILD_TARGET:+ $BUILD_TARGET}"

      echo ""
      echo "  ────────────────── NixOS Test ───────────────────"
      printf "  %-6s : %s\n" "Tag"    "$BUILD_TAG"
      printf "  %-6s : %s | %s | Ephemeral\n" "Mode" "$ARCH_LABEL" "$NET_LABEL"
      printf "  %-6s : %s\n" "Vers"   "$(get_ver_line)"
      printf "  %-6s : %s\n" "Action" "$ACTION_CMD"
      echo "  ─────────────────────────────────────────────────"

      START_TIME=$SECONDS
      if sudo http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" nixos-rebuild test $BUILD_TARGET $OFFLINE_FLAGS; then
        ELAPSED=$((SECONDS - START_TIME))
        if [ "$HAS_STANDALONE_HM" = true ]; then
          echo "  [Sync]   Applying Home Manager user configuration..."
          if [ -f /etc/nixos/flake.nix ]; then
            http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" home-manager switch --flake "/etc/nixos#$USER@$HOST" $OFFLINE_FLAGS || \
            http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" home-manager switch --flake "/etc/nixos#$USER" $OFFLINE_FLAGS || true
          else
            http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" home-manager switch $OFFLINE_FLAGS || true
          fi
        fi
        systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP 2>/dev/null
        play_success_sound
        echo "  [Done]   Test active [$BUILD_TAG] in ''${ELAPSED}s."
        send_notify "normal" "nix-test Ready [$BUILD_TAG]" "Temporary environment active (''${ELAPSED}s)." "emblem-default"
      else
        ELAPSED=$((SECONDS - START_TIME))
        echo "  [Error]  Test failed [$BUILD_TAG] after ''${ELAPSED}s."
        send_notify "critical" "nix-test Failed [$BUILD_TAG]" "Build failed after ''${ELAPSED}s." "dialog-error"
        exit 1
      fi
    '')

    # --- 2. nix-save ---
    (pkgs.writeShellScriptBin "nix-save" ''
      #!/usr/bin/env bash
      ${notifyHelper}
      ${cleanupHelper}
      ${generateTagHelper}
      ${versionCheckHelper}

      if [ "$1" = "--list" ] || [ "$1" = "-l" ]; then
        nixos-rebuild list-generations
        exit 0
      fi

      if [ "$1" = "--rollback" ] || [ "$1" = "-r" ]; then
        TARGET_GEN="$2"
        if [[ -n "$TARGET_GEN" && "$TARGET_GEN" =~ ^[0-9]+$ ]]; then
          read -p "  [Confirm] Rollback to generation $TARGET_GEN? [y/N] " confirm_rb
          [[ ! "$confirm_rb" =~ ^[Yy]$ ]] && echo "  [Cancel] Rollback aborted." && exit 0
          if sudo nix-env --profile /nix/var/nix/profiles/system --switch-generation "$TARGET_GEN" && \
             sudo /nix/var/nix/profiles/system/bin/switch-to-configuration switch; then
            echo "  [Done]    Switched to generation $TARGET_GEN."
            send_notify "normal" "NixOS Rollback" "Switched to generation $TARGET_GEN." "emblem-default"
          else
            echo "  [Error]   Failed to switch to generation $TARGET_GEN."
            send_notify "critical" "Rollback Failed" "Unable to switch to generation $TARGET_GEN." "dialog-error"
            exit 1
          fi
        else
          read -p "  [Confirm] Rollback to previous generation (N-1)? [y/N] " confirm_rb
          [[ ! "$confirm_rb" =~ ^[Yy]$ ]] && echo "  [Cancel] Rollback aborted." && exit 0
          if sudo nixos-rebuild switch --rollback; then
            echo "  [Done]    Reverted to previous generation."
            send_notify "normal" "NixOS Rollback" "Reverted to previous generation." "emblem-default"
          else
            echo "  [Error]   Rollback failed."
            send_notify "critical" "Rollback Failed" "Unable to revert to previous generation." "dialog-error"
            exit 1
          fi
        fi
        systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP 2>/dev/null
        exit 0
      fi

      OFFLINE_MODE=false
      OFFLINE_FLAGS=""
      CUSTOM_PROXY=""
      AUTO_YES=true

      for ((i=1; i<=$#; i++)); do
        arg="''${!i}"
        if [[ "$arg" == "-p" || "$arg" == "--proxy" ]]; then
          next_i=$((i+1))
          port="''${!next_i}"
          [[ -n "$port" && "$port" =~ ^[0-9]+$ ]] && CUSTOM_PROXY="http://127.0.0.1:$port"
        elif [[ "$arg" == "-y" || "$arg" == "--yes" ]]; then
          AUTO_YES=true
        elif [[ "$arg" == "-n" || "$arg" == "--no-push" ]]; then
          AUTO_YES=false
        fi
      done

      PROXY_URL="''${CUSTOM_PROXY:-''${http_proxy:-$HTTP_PROXY}}"
      NET_LABEL="Direct"
      if [[ "$*" =~ "--offline" ]] || [[ "$*" =~ "-o" ]]; then
        OFFLINE_MODE=true
        OFFLINE_FLAGS="--offline --option substitute false"
        NET_LABEL="Offline"
      elif [ -n "$PROXY_URL" ]; then
        NET_LABEL="Proxy ($PROXY_URL)"
      fi

      cd /etc/nixos
      generate_build_tag

      GIT_REMOTE=""
      GIT_URL=""
      GIT_BRANCH=""
      SYNC_LABEL="Local Only"
      if [ -d /etc/nixos/.git ]; then
        GIT_REMOTE=$(${pkgs.git}/bin/git remote 2>/dev/null | head -n 1)
        if [ -n "$GIT_REMOTE" ]; then
          GIT_URL=$(${pkgs.git}/bin/git remote get-url "$GIT_REMOTE" 2>/dev/null || true)
          GIT_BRANCH=$(${pkgs.git}/bin/git symbolic-ref --short HEAD 2>/dev/null || echo "main")
          if [ "$OFFLINE_MODE" = true ]; then
            SYNC_LABEL="Skip Push (Offline)"
          elif [ "$AUTO_YES" = true ]; then
            SYNC_LABEL="Auto-Push"
          else
            SYNC_LABEL="Ask Push"
          fi
        fi
      fi

      HOST=$(hostname)
      BUILD_TARGET=""
      ARCH_LABEL="Standard"
      HAS_STANDALONE_HM=false
      if [ -f /etc/nixos/flake.nix ]; then
        BUILD_TARGET="--flake .#$HOST"
        ARCH_LABEL="Flake (.#$HOST)"
        grep -q "homeConfigurations" /etc/nixos/flake.nix && command -v home-manager >/dev/null 2>&1 && HAS_STANDALONE_HM=true
      else
        [ -f "$HOME/.config/home-manager/home.nix" ] && command -v home-manager >/dev/null 2>&1 && HAS_STANDALONE_HM=true
      fi

      ACTION_CMD="nixos-rebuild switch''${BUILD_TARGET:+ $BUILD_TARGET}"

      echo ""
      echo "  ────────────────── NixOS Rebuild ──────────────────"
      printf "  %-6s : %s\n" "Tag"    "$BUILD_TAG"
      printf "  %-6s : %s | %s | %s\n" "Mode" "$ARCH_LABEL" "$NET_LABEL" "$SYNC_LABEL"
      [ -n "$GIT_URL" ] && printf "  %-6s : %s/%s (%s)\n" "Remote" "$GIT_REMOTE" "$GIT_BRANCH" "$GIT_URL"
      printf "  %-6s : %s\n" "Vers"   "$(get_ver_line)"
      printf "  %-6s : %s\n" "Action" "$ACTION_CMD"
      echo "  ───────────────────────────────────────────────────"

      START_TIME=$SECONDS
      if sudo http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" nixos-rebuild switch $BUILD_TARGET $OFFLINE_FLAGS; then
        ELAPSED=$((SECONDS - START_TIME))
        if [ "$HAS_STANDALONE_HM" = true ]; then
          echo "  [Sync]   Applying Home Manager user configuration..."
          if [ -f /etc/nixos/flake.nix ]; then
            http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" home-manager switch --flake "/etc/nixos#$USER@$HOST" $OFFLINE_FLAGS || \
            http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" home-manager switch --flake "/etc/nixos#$USER" $OFFLINE_FLAGS || true
          else
            http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" home-manager switch $OFFLINE_FLAGS || true
          fi
        fi

        cleanup_old_generations
        systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP 2>/dev/null
        play_success_sound

        if [ -z "$GIT_URL" ] || [ "$OFFLINE_MODE" = true ]; then
          echo "  [Done]   Build active [$BUILD_TAG] in ''${ELAPSED}s."
          send_notify "normal" "nix-save Ready [$BUILD_TAG]" "New generation active (''${ELAPSED}s)." "emblem-default"
          exit 0
        fi

        if [ "$AUTO_YES" = true ]; then
          confirm="Y"
        else
          send_notify "normal" "nix-save Ready [$BUILD_TAG]" "Generation active (''${ELAPSED}s). Confirm push." "emblem-default"
          read -p "  [Push]   Sync to $GIT_REMOTE/$GIT_BRANCH? [Y/n] " confirm
          confirm=''${confirm:-Y}
        fi

        if [[ "$confirm" =~ ^[Yy]$ ]]; then
          if [ -z "$(${pkgs.git}/bin/git config user.name)" ]; then
            ${pkgs.git}/bin/git config user.name "Rhys"
            ${pkgs.git}/bin/git config user.email "e3e0261f@pm.me"
          fi
          current_date=$(date "+%Y-%m-%d %H:%M:%S")
          if ! ${pkgs.git}/bin/git diff --cached --quiet; then
            ${pkgs.git}/bin/git commit -m "[$BUILD_TAG] Save config: $current_date" >/dev/null
          fi
          echo "  [Push]   Uploading to $GIT_REMOTE/$GIT_BRANCH..."
          if http_proxy="$PROXY_URL" https_proxy="$PROXY_URL" ${pkgs.git}/bin/git push -u "$GIT_REMOTE" "$GIT_BRANCH"; then
            echo "  [Done]   Build & sync complete [$BUILD_TAG] in ''${ELAPSED}s."
            send_notify "normal" "Build & Sync Done [$BUILD_TAG]" "Pushed to $GIT_REMOTE/$GIT_BRANCH (''${ELAPSED}s)." "emblem-default"
          else
            echo "  [Error]  Git push failed. Run 'git push' manually to inspect."
            send_notify "critical" "Git Push Failed" "System built, but git push encountered an error." "dialog-error"
            exit 1
          fi
        else
          echo "  [Done]   Saved locally [$BUILD_TAG] in ''${ELAPSED}s (push skipped)."
        fi
      else
        ELAPSED=$((SECONDS - START_TIME))
        echo "  [Error]  Build failed [$BUILD_TAG] after ''${ELAPSED}s."
        send_notify "critical" "nix-save Failed [$BUILD_TAG]" "Build failed after ''${ELAPSED}s." "dialog-error"
        exit 1
      fi
    '')

    # --- 3. nix-load ---
    (pkgs.writeShellScriptBin "nix-load" ''
      #!/usr/bin/env bash
      set -e
      ${notifyHelper}
      ${cleanupHelper}
      cd /etc/nixos
      if [ ! -d /etc/nixos/.git ]; then
        echo "  [Error]  /etc/nixos is not a Git repository."
        exit 1
      fi
      GIT_REMOTE=$(${pkgs.git}/bin/git remote 2>/dev/null | head -n 1)
      if [ -z "$GIT_REMOTE" ]; then
        echo "  [Error]  No Git remote configured."
        exit 1
      fi
      GIT_URL=$(${pkgs.git}/bin/git remote get-url "$GIT_REMOTE")
      GIT_BRANCH=$(${pkgs.git}/bin/git symbolic-ref --short HEAD 2>/dev/null || echo "main")
      TIMESTAMP=$(date "+%Y%m%d_%H%M%S")
      BACKUP_DIR="/etc/nixos/old/backup_$TIMESTAMP"
      HOST=$(hostname)
      BUILD_TARGET=""
      ARCH_LABEL="Standard"
      if [ -f /etc/nixos/flake.nix ]; then
        BUILD_TARGET="--flake .#$HOST"
        ARCH_LABEL="Flake (.#$HOST)"
      fi
      ACTION_CMD="nixos-rebuild switch''${BUILD_TARGET:+ $BUILD_TARGET}"
      echo ""
      echo "  ────────────────── NixOS Restore ──────────────────"
      printf "  %-6s : %s/%s (%s)\n" "Remote" "$GIT_REMOTE" "$GIT_BRANCH" "$GIT_URL"
      printf "  %-6s : %s\n" "Backup" "$BACKUP_DIR"
      printf "  %-6s : %s\n" "Mode"   "$ARCH_LABEL"
      printf "  %-6s : %s\n" "Action" "$ACTION_CMD"
      echo "  ───────────────────────────────────────────────────"
      mkdir -p "$BACKUP_DIR"
      find . -maxdepth 1 ! -name "." ! -name ".git" ! -name "old" ! -name "README.md" -exec mv {} "$BACKUP_DIR/" \;
      echo "  [Fetch]  Syncing from $GIT_REMOTE/$GIT_BRANCH..."
      ${pkgs.git}/bin/git fetch "$GIT_REMOTE" "$GIT_BRANCH"
      ${pkgs.git}/bin/git reset --hard "$GIT_REMOTE/$GIT_BRANCH"
      START_TIME=$SECONDS
      if sudo nixos-rebuild switch $BUILD_TARGET; then
        ELAPSED=$((SECONDS - START_TIME))
        if [ -f /etc/nixos/flake.nix ] && grep -q "homeConfigurations" /etc/nixos/flake.nix && command -v home-manager >/dev/null 2>&1; then
          home-manager switch --flake "/etc/nixos#$USER@$HOST" || home-manager switch --flake "/etc/nixos#$USER" || true
        elif [ -f "$HOME/.config/home-manager/home.nix" ] && command -v home-manager >/dev/null 2>&1; then
          home-manager switch || true
        fi
        cleanup_old_generations
        systemctl --user import-environment HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP 2>/dev/null
        play_success_sound
        echo "  [Done]   Restore & rebuild complete in ''${ELAPSED}s."
        send_notify "normal" "nix-load Complete" "System restored from remote (''${ELAPSED}s)." "emblem-default"
      else
        ELAPSED=$((SECONDS - START_TIME))
        echo "  [Error]  Rebuild failed. Previous config preserved at $BACKUP_DIR."
        send_notify "critical" "nix-load Failed" "Backup saved at $BACKUP_DIR." "dialog-error"
        exit 1
      fi
    '')
  ];
}
