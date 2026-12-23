{ pkgs, ... }:

let
  # 编写一个极简自动调透明脚本：通知出现 3 秒后变为 80% 透明（opacity 0.2）
  dunstFadeScript = pkgs.writeShellScript "dunst-fade.sh" ''
    # 新通知刚弹出时，立刻恢复 100% 不透明清晰显示
    ${pkgs.hyprland}/bin/hyprctl keyword layerrule "opacity 1.0 override, notifications" >/dev/null 2>&1
    sleep 3
    # 3 秒后变为 80% 透明度（即不透明度 0.2），安静挂在屏幕上不挡游戏/代码视线
    ${pkgs.hyprland}/bin/hyprctl keyword layerrule "opacity 0.2 override, notifications" >/dev/null 2>&1
  '';
in
{
  environment.systemPackages = with pkgs; [
    dunst
    libnotify
    wofi
  ];

  environment.etc."xdg/dunst/dunstrc".text = ''
    [global]
    monitor = 0
    follow = none

    # --- 大数据量与历史记录 ---
    width = (400, 750)
    height = (0, 600)
    notification_limit = 5
    indicate_hidden = yes
    history_length = 50
    stack_duplicates = true

    # --- 位置：固定在屏幕正中稍微偏下（2560x1600 屏幕的十分之六处） ---
    origin = bottom-center
    offset = (0, 600)
    scale = 0

    # --- 文本排版 ---
    word_wrap = yes
    ellipsize = end
    ignore_newline = no
    format = "<b>%s</b>\n%b"
    markup = full

    # --- 蓝牙点击确认与鼠标动作 ---
    show_indicators = yes
    dmenu = ${pkgs.wofi}/bin/wofi --dmenu -p "選擇操作:"
    mouse_left_click = do_action, close_current
    mouse_middle_click = close_all
    mouse_right_click = close_current

    # --- 外观与字体 ---
    corner_radius = 12
    frame_width = 2
    frame_color = "#88C0D0"
    separator_color = frame
    padding = 15
    horizontal_padding = 15
    font = JetBrainsMono Nerd Font 11

    # --- 停留 15 秒后自动完全消失 ---
    [urgency_low]
    background = "#2E3440"
    foreground = "#D8DEE9"
    frame_color = "#4C566A"
    timeout = 15

    [urgency_normal]
    background = "#2E3440"
    foreground = "#ECEFF4"
    frame_color = "#88C0D0"
    timeout = 15

    [urgency_critical]
    background = "#3B4252"
    foreground = "#ECEFF4"
    frame_color = "#BF616A"
    timeout = 15

    [blueman]
    appname = blueman
    frame_color = "#A3BE8C"
    timeout = 15

    # --- 触发自动半透明脚本 ---
    [auto_fade]
    summary = "*"
    script = ${dunstFadeScript}
  '';

  systemd.user.tmpfiles.rules = [
    "d %h/.config/dunst 0755 - - -"
    "L+ %h/.config/dunst/dunstrc - - - - /etc/xdg/dunst/dunstrc"
  ];
}
