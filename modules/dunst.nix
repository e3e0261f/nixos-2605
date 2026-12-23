{ pkgs, ... }:

{
  # 1. 全系統安裝 dunst、通知工具，以及用於彈出互動選單的 wofi（Wayland 下點擊選擇 Yes/No 必備）
  environment.systemPackages = with pkgs; [
    dunst
    libnotify
    wofi # 如果你已經裝了 rofi-wayland 或 fuzzel，也可以在下方 dmenu 參數替換
  ];

  # 2. 將設定寫入 /etc/xdg/dunst/dunstrc（取代 Home Manager）
  environment.etc."xdg/dunst/dunstrc".text = ''
    [global]
    monitor = 0
    follow = mouse

    # --- 顯示更多數據量：加寬、加高、顯示超限折疊數量與歷史紀錄 ---
    width = (400, 750)        # 動態寬度：最小 400px，遇到長日誌/大段數據自動撐大到 750px
    height = (0, 600)         # 動態高度：最大允許單條通知顯示高達 600px 的海量文本
    origin = top-right
    offset = (20, 50)
    scale = 0
    notification_limit = 8    # 同時最多顯示 8 條通知（超出部分會顯示 "(+N more)" 提示）
    indicate_hidden = yes     # 顯示被折疊隱藏的通知數量
    history_length = 50       # 保留最近 50 條歷史通知（可用 dunstctl history-pop 隨時調出）

    # --- 富文本與長文本自動換行 ---
    word_wrap = yes
    ellipsize = end
    ignore_newline = no       # 保留換行符，完整展示多行數據
    format = "<b>%s</b>\n%b"
    markup = full

    # --- 互動與藍牙點擊確認核心設定 ---
    show_indicators = yes     # 在有互動按鈕的通知旁顯示 (A) 標記，一眼看出可點擊確認
    dmenu = ${pkgs.wofi}/bin/wofi --dmenu -p "選擇操作:" # 彈出互動選單讓你選 Yes/Confirm

    # --- 滑鼠點擊行為（兼顧日常關閉與藍牙點擊確認） ---
    mouse_left_click = do_action, close_current  # 左鍵點擊：若有確認動作(如藍牙配對)則觸發，否則直接關閉
    mouse_middle_click = close_all               # 中鍵點擊：清空所有通知
    mouse_right_click = close_current            # 右鍵點擊：僅關閉當前通知

    # --- 外觀與字體（保留你原有的 Nord 配色與圓角） ---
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
    timeout = 5

    [urgency_normal]
    background = "#2E3440"
    foreground = "#ECEFF4"
    frame_color = "#88C0D0"
    timeout = 10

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

  # 3. 確保你的使用者目錄不會被舊的軟連結殘留覆蓋（自動清理並指向系統配置）
  systemd.user.tmpfiles.rules = [
    "d %h/.config/dunst 0755 - - -"
    "L+ %h/.config/dunst/dunstrc - - - - /etc/xdg/dunst/dunstrc"
  ];
}
