{ pkgs, ... }:

{
  # 1. 全系統安裝 dunst、通知工具，以及用於彈出互動選單的 wofi（Wayland 下點擊選擇 Yes/No 必備）
  environment.systemPackages = with pkgs; [
    dunst
    libnotify
    wofi
  ];

  # 2. 將完整設定寫入 /etc/xdg/dunst/dunstrc
  environment.etc."xdg/dunst/dunstrc".text = ''
    [global]
    monitor = 0
    follow = none             # 必須為 none，確保固定出現在螢幕正中偏下

    # --- 顯示更多數據量：動態寬高、超限折疊提示與歷史紀錄 ---
    width = (400, 750)        # 動態寬度：遇到長日誌或大段數據自動撐大到 750px
    height = (0, 600)         # 動態高度：最大允許單條通知顯示高達 600px 的多行文本
    notification_limit = 5    # 同時最多顯示 5 條通知
    indicate_hidden = yes     # 超出 5 條時顯示 "(+N more)" 折疊提示
    history_length = 50       # 保留最近 50 條歷史通知（可用 dunstctl history-pop 調出）

    # --- 精準定位在螢幕中間稍微偏下（適配你的 2560x1600 螢幕） ---
    # 設為 bottom-center 後，配合 Hyprland 的 slide bottom 退出動畫會完美順著下方滑出螢幕底部
    origin = bottom-center
    offset = (0, 600)         # 螢幕高度 1600 的一半是 800，距離底部 600 剛好在「中間偏下」
    scale = 0

    # --- 富文本與長文本完整換行 ---
    word_wrap = yes
    ellipsize = end
    ignore_newline = no       # 保留換行符，完整展示多行數據
    format = "<b>%s</b>\n%b"
    markup = full

    # --- 藍牙點擊確認與互動選單設定 ---
    show_indicators = yes     # 在有互動動作的通知旁顯示 (A) 標記
    dmenu = ${pkgs.wofi}/bin/wofi --dmenu -p "選擇操作:"

    # --- 滑鼠點擊行為 ---
    mouse_left_click = do_action, close_current  # 左鍵點擊：若有確認動作(如藍牙配對/複製代碼)則觸發，否則直接關閉
    mouse_middle_click = close_all               # 中鍵點擊：清空所有通知
    mouse_right_click = close_current            # 右鍵點擊：僅關閉當前通知

    # --- 外觀與字體（保留 Nord 配色與圓角） ---
    corner_radius = 12
    frame_width = 2
    frame_color = "#88C0D0"
    separator_color = frame
    padding = 15
    horizontal_padding = 15
    font = JetBrainsMono Nerd Font 11

    [urgency_low]
    background = "#2E3440"
    foreground = "#D8DEE9"
    frame_color = "#4C566A"
    timeout = 15              # 靜止停留 15 秒後向下滑走消失

    [urgency_normal]
    background = "#2E3440"
    foreground = "#ECEFF4"
    frame_color = "#88C0D0"
    timeout = 15              # 靜止停留 15 秒後向下滑走消失

    [urgency_critical]
    background = "#3B4252"
    foreground = "#ECEFF4"
    frame_color = "#BF616A"
    timeout = 0

    # --- 專屬規則：藍牙配對/傳檔通知永不超時，確保你有充足時間點擊確認 ---
    [blueman]
    appname = blueman
    frame_color = "#A3BE8C"
    timeout = 0
  '';

  # 3. 確保使用者的 ~/.config/dunst/dunstrc 永遠指向系統設定
  systemd.user.tmpfiles.rules = [
    "d %h/.config/dunst 0755 - - -"
    "L+ %h/.config/dunst/dunstrc - - - - /etc/xdg/dunst/dunstrc"
  ];
}
