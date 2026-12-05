{ pkgs, ... }:

{
  nixpkgs.config.allowUnfree = true;
  environment.systemPackages = with pkgs; [
    # --- 1. 瀏覽器與通訊 ---
    # google-chrome             # Google Chrome 穩定版瀏覽器
    (discord.override {
      withOpenASAR = true;
    })                        # 注入 OpenASAR 輕量優化補丁的 Discord 客戶端

    pwvucontrol               # 基於 GTK 的 PipeWire 音量混音器
    qpwgraph                  # 節點式 PipeWire 音訊/MIDI 補丁連接圖
    libcava                   # 音訊可視化 CAVA 核心共享庫
    # steam-run                 # 在 NixOS 上模擬標準 FHS 運行任意閉源二進位的神器
    sl                        # 治癒手滑敲錯 ls 的蒸汽車頭動畫
    loupe                     # GNOME 現代簡潔硬體加速圖片檢視器
    waypaper                  # 基於 GUI 的 Wayland 動態壁紙前端切換器
    tesseract                 # 開源多國語言光學字元識別 (OCR) 引擎
    crow-translate            # 基於 Qt 的螢幕選詞即時翻譯工具
    pcmanfm-qt                # 極度輕量迅速的 Qt 檔案管理器
    wtype

  ];

  # Hyprland 桌面會話與入口
  programs.hyprland = {
    enable = true;
  };
  services.hypridle.enable = true;
  programs.hyprlock.enable = true;

  xdg.portal = {
    enable = true;
    extraPortals = [ 
      pkgs.xdg-desktop-portal-hyprland 
      pkgs.xdg-desktop-portal-xapp
    ];
    config = {
      common = {
        "org.freedesktop.impl.portal.FileChooser" = [ "xapp" "gtk" ];
      };
    };
    configPackages = [ pkgs.hyprland ];
    config.common.default = "*"; 
  };
}
