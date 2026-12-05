{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    mako
    libnotify
  ];

  environment.etc."xdg/mako/config".text = ''
    # --- 高度與顯示數量 ---
    height=200
    max-visible=3

    # --- 布局 ---
    anchor=top-right
    width=450
    margin=20
    padding=15

    # --- 文本處理 ---
    text-alignment=left
    markup=1
    format=<b>%s</b>\n%b

    # --- 外觀 ---
    border-size=2
    border-radius=10
    background-color=#2E3440F0
    border-color=#88C0D0
    text-color=#D8DEE9

    # --- 邏輯 ---
    default-timeout=50000
    ignore-timeout=1
    sort=-time

    # --- 緊急通知樣式 ---
    [urgency=critical]
    border-color=#BF616A
    background-color=#3B4252F0
    text-color=#ECEFF4
    default-timeout=5000
  '';

  # 自動在每位使用者的 ~/.config/mako/config 建立軟連結指向 /etc/xdg/mako/config
  systemd.user.tmpfiles.rules = [
    "d %h/.config/mako 0755 - - -"
    "L+ %h/.config/mako/config - - - - /etc/xdg/mako/config"
  ];
}
