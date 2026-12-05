{ pkgs, ... }:

{
  # 1. 全系統安裝 mako 與通知工具 (取代 home.packages)
  environment.systemPackages = with pkgs; [
    mako
    libnotify
  ];

  # 2. 將 Mako 設定寫入 /etc/xdg/mako/config (取代 Home Manager 的 services.mako)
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
    default-timeout=8000
    sort=-time

    # --- 緊急通知樣式 (extraConfig) ---
    [urgency=critical]
    border-color=#BF616A
    background-color=#3B4252F0
    text-color=#ECEFF4
    default-timeout=0
  '';
}
