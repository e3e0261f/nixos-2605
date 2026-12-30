# /etc/nixos/modules/copyfile.nix
{ pkgs, ... }:

let
  copyfile = pkgs.writeShellScriptBin "copyfile" ''
    #!/usr/bin/env bash
    set -e

    CACHE_DIR="/tmp/copyfile-cache"
    mkdir -p "$CACHE_DIR"

    # ⭐️ 失敗時的 Mako 紅色緊急通知
    notify_err() {
        echo "❌ $1" >&2
        ${pkgs.libnotify}/bin/notify-send \
            -u critical \
            -i dialog-error \
            -t 4000 \
            "❌ 剪貼簿複製失敗" "$1"
        exit 1
    }

    # ⭐️ 成功時的 Mako 綠色/常規通知
    notify_ok() {
        echo "📋 $1"
        ${pkgs.libnotify}/bin/notify-send \
            -t 3000 \
            -i edit-copy \
            "📋 剪貼簿已就緒" "$1\n$2"
    }

    # 0. 顯示幫助
    show_help() {
        echo "用法:"
        echo "  copyfile <檔案>             - 原樣複製到剪貼簿"
        echo "  copyfile -t <檔案>          - 自動追加 .txt 後綴複製 (Apple 懶人模式)"
        echo "  copyfile <檔案> .txt        - 自動追加 .txt 後綴"
        echo "  copyfile <檔案> <新檔名>    - 自訂完整新檔名複製"
        echo "  <指令> | copyfile [檔名]    - 將管道輸出轉存為 TXT 檔案並複製 (預設自動命名)"
    }

    MIME_TYPE="text/uri-list"
    MODE_NAME="可在 Dolphin / Discord / 瀏覽器 直接 Ctrl+V 貼上"

    # 🌟 新增：檢測是否為管道 (Stdin) 輸入模式 (標準輸入不是終端機)
    if [ ! -t 0 ]; then
        if [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
            show_help
            exit 0
        fi

        # 過濾掉可能習慣性輸入的 -t / --txt 參數
        if [ "$1" = "-t" ] || [ "$1" = "--txt" ]; then
            shift
        fi

        # 決定檔名：若有傳入檔名則使用該檔名，否則自動生成時間戳 .txt
        if [ -n "$1" ]; then
            TARGET_NAME="$1"
        else
            TARGET_NAME="pipe_$(date +%Y%m%d_%H%M%S).txt"
        fi

        TARGET_PATH="$CACHE_DIR/$TARGET_NAME"
        rm -f "$TARGET_PATH"

        # 將管道內容寫入暫存檔案
        cat > "$TARGET_PATH" || notify_err "無法寫入管道內容至暫存快取"

        # 若管道完全沒有輸出內容，給出提示避免誤貼空檔案
        if [ ! -s "$TARGET_PATH" ]; then
            notify_err "管道輸出為空，已取消複製"
        fi

        echo "file://$TARGET_PATH" | ${pkgs.wl-clipboard}/bin/wl-copy -t "$MIME_TYPE"
        notify_ok "已將管道輸出轉為檔案：$TARGET_NAME" "$MODE_NAME"
        exit 0
    fi

    # --- 以下為原有的檔案參數模式 ---
    if [ $# -eq 0 ] || [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
        show_help
        exit 0
    fi

    AUTO_TXT=0
    if [ "$1" = "-t" ] || [ "$1" = "--txt" ]; then
        AUTO_TXT=1
        shift
    fi

    SRC_FILE="$1"
    [ ! -e "$SRC_FILE" ] && notify_err "找不到來源檔案: $SRC_FILE"

    SRC_ABS="$(${pkgs.coreutils}/bin/realpath "$SRC_FILE" 2>/dev/null)" || notify_err "無法解析檔案路徑: $SRC_FILE"
    SRC_BASE="$(basename "$SRC_FILE")"

    # 1. 處理 -t 模式 (copyfile -t foo.nix -> foo.nix.txt)
    if [ "$AUTO_TXT" -eq 1 ]; then
        TARGET_NAME="''${SRC_BASE}.txt"
        TARGET_PATH="$CACHE_DIR/$TARGET_NAME"
        rm -f "$TARGET_PATH"
        cp -L "$SRC_ABS" "$TARGET_PATH" || notify_err "無法寫入暫存快取"

        echo "file://$TARGET_PATH" | ${pkgs.wl-clipboard}/bin/wl-copy -t "$MIME_TYPE"
        notify_ok "已自動轉為 TXT：$SRC_BASE ➜ $TARGET_NAME" "$MODE_NAME"
        exit 0
    fi

    # 2. 處理後綴快捷模式 (copyfile foo.nix .txt -> foo.nix.txt)
    if [ $# -eq 2 ] && [[ "$2" =~ ^\.[a-zA-Z0-9]+$ ]]; then
        TARGET_NAME="''${SRC_BASE}$2"
        TARGET_PATH="$CACHE_DIR/$TARGET_NAME"
        rm -f "$TARGET_PATH"
        cp -L "$SRC_ABS" "$TARGET_PATH" || notify_err "無法寫入暫存快取"

        echo "file://$TARGET_PATH" | ${pkgs.wl-clipboard}/bin/wl-copy -t "$MIME_TYPE"
        notify_ok "已追加後綴：$SRC_BASE ➜ $TARGET_NAME" "$MODE_NAME"
        exit 0
    fi

    # 3. 自訂完整改名模式 (copyfile foo.nix newname.txt)
    if [ $# -eq 2 ] && [ ! -e "$2" ]; then
        TARGET_NAME="$2"
        TARGET_PATH="$CACHE_DIR/$TARGET_NAME"
        rm -f "$TARGET_PATH"
        cp -L "$SRC_ABS" "$TARGET_PATH" || notify_err "無法寫入暫存快取"

        echo "file://$TARGET_PATH" | ${pkgs.wl-clipboard}/bin/wl-copy -t "$MIME_TYPE"
        notify_ok "已改名複製：$SRC_BASE ➜ $TARGET_NAME" "$MODE_NAME"
        exit 0
    fi

    # 4. 常規多檔案原名複製模式
    for file in "$@"; do
        [ ! -e "$file" ] && notify_err "找不到檔案：$file"
    done

    {
        for file in "$@"; do
            echo "file://$(${pkgs.coreutils}/bin/realpath "$file")"
        done
    } | ${pkgs.wl-clipboard}/bin/wl-copy -t "$MIME_TYPE"

    if [ $# -eq 1 ]; then
        notify_ok "已複製檔案：$SRC_BASE" "$MODE_NAME"
    else
        notify_ok "已批次複製 $# 個檔案到剪貼簿！" "$MODE_NAME"
    fi
  '';
in
{
  environment.systemPackages = [
    copyfile
    pkgs.libnotify
    pkgs.wl-clipboard
  ];

  # ⭐️ 為 Fish 提供絲滑的自動補全
  programs.fish.interactiveShellInit = ''
    complete -c copyfile -s t -l txt -d "自動追加 .txt 並複製 (Apple 懶人模式)"
    complete -c copyfile -s h -l help -d "顯示幫助訊息"
    complete -c copyfile -F
  '';
}
