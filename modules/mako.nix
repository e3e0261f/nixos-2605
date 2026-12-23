{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    mako
    libnotify
    wl-clipboard # 確保 wl-copy 可用，點擊通知複製代碼必備
  ];

  environment.etc."xdg/mako/config".text = ''
    # --- 層級與位置（正中上方，不歪脖子；overlay 確保全螢幕也能彈出）---
    layer=overlay
    # anchor=top-center
    anchor=bottom-center
    width=520
    height=320
    outer-margin=16,0,0,0
    margin=8
    padding=16,22
    max-visible=3
    sort=-time

    # --- 字體與圖示 ---
    font=sans-serif 11
    icons=1
    max-icon-size=48
    icon-location=left

    # --- 富文本排版（標題放大加粗亮青色，正文柔和淡藍白）---
    text-alignment=left
    markup=1
    format=<span size="large" weight="bold" foreground="#7dcfff">%s</span>\n%b

    # --- 俏麗半透明琉璃外觀（配合 Hyprland 模糊/雨滴特效食用最佳）---
    border-size=2
    border-radius=18
    background-color=#1a1b2699
    border-color=#7dcfffcc
    text-color=#e2e8f0ff
    progress-color=over #bb9af7aa

    # --- 超時與點擊互動（已恢復 mako 官方預設值）---
    actions=1
    default-timeout=6000
    ignore-timeout=0
    max-history=15
    on-button-left=invoke-default-action
    on-button-right=dismiss
    on-button-middle=none

    # --- 彩蛋：複製成功提示變成精緻翡翠綠 ---
    [summary~=".*已复制.*"]
    border-color=#73dacaee
    background-color=#162422bb
    format=<span weight="bold" foreground="#73daca">%s</span>\n%b

    # --- 低優先級通知（柔和淡紫）---
    [urgency=low]
    border-color=#9d7cd8aa
    background-color=#1a1b2688
    default-timeout=3500

    # --- 緊急通知樣式（玫瑰紅邊框）---
    [urgency=critical]
    border-color=#f7768eee
    background-color=#2d1b24cc
    text-color=#ffe4e6ff
    format=<span size="large" weight="bold" foreground="#f7768e">%s</span>\n%b
    default-timeout=10000
  '';

  # 自動在每位使用者的 ~/.config/mako/config 建立軟連結指向 /etc/xdg/mako/config
  systemd.user.tmpfiles.rules = [
    "d %h/.config/mako 0755 - - -"
    "L+ %h/.config/mako/config - - - - /etc/xdg/mako/config"
  ];
}
