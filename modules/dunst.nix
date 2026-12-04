{ pkgs, ... }:

{
  # 1. 全系統安裝 dunst 與通知工具 (取代 Home Manager 的 services.dunst.enable)
  environment.systemPackages = with pkgs; [
    dunst
    libnotify
  ];

  # 2. 將設定寫入 /etc/xdg/dunst/dunstrc (取代 services.dunst.settings)
  environment.etc."xdg/dunst/dunstrc".text = ''
    [global]
    monitor = 0
    follow = mouse
    width = 400
    height = 300
    origin = top-right
    offset = (20, 50)
    scale = 0
    notification_limit = 5

    word_wrap = yes
    format = "<b>%s</b>\n%b"
    markup = full

    frame_width = 2
    frame_color = "#88C0D0"
    separator_color = frame
    padding = 15
    horizontal_padding = 15
    font = JetBrainsMono Nerd Font 12

    mouse_left_click = close_current
    mouse_right_click = close_all

    [urgency_critical]
    background = "#3B4252"
    foreground = "#ECEFF4"
    frame_color = "#BF616A"
    timeout = 0
  '';
}
