# /etc/nixos/modules/defaults.nix
{ pkgs, ... }:

{
  # =======================================================
  # ⭐️ 1. 基礎核心軟體安裝
  # =======================================================
  environment.systemPackages = with pkgs; [
    nemo-with-extensions # 檔案管理器（含完整外掛）
    mpv                  # 影音播放器
    kdePackages.ark      # 壓縮檔管理器
    unrar                # 讓 Ark 支援解壓縮 .rar 檔
  ];

  # =======================================================
  # ⭐️ 2. XDG 桌面溝通橋樑與底層服務
  # =======================================================
  xdg.portal = {
    enable = true;
    extraPortals = with pkgs; [
      xdg-desktop-portal-hyprland # 解決 Hyprland 截圖與螢幕分享
      xdg-desktop-portal-gtk      # 解決 Chrome 呼叫 Nemo 檔案選擇器
    ];
  };

  services.gvfs.enable = true;    # 垃圾桶、外接硬碟自動掛載
  services.udisks2.enable = true; # 隨身碟管理
  services.tumbler.enable = true; # 讓 Nemo 顯示圖片與影片縮圖
  security.polkit.enable = true;  # 系統權限驗證

  # =======================================================
  # ⭐️ 3. XDG MIME 檔案與協定預設關聯
  # =======================================================
  xdg.mime = {
    enable = true;
    defaultApplications = {
      # 預設瀏覽器：Google Chrome
      "text/html"                   = "google-chrome.desktop";
      "x-scheme-handler/http"       = "google-chrome.desktop";
      "x-scheme-handler/https"      = "google-chrome.desktop";
      "x-scheme-handler/about"      = "google-chrome.desktop";
      "x-scheme-handler/unknown"    = "google-chrome.desktop";

      # 預設檔案管理器：Nemo
      "inode/directory"             = "nemo.desktop";

      # 預設純文字編輯器：Helix
      "text/plain"                  = "Helix.desktop";
      "application/json"            = "Helix.desktop";
      "text/markdown"               = "Helix.desktop";

      # 預設多媒體播放器：mpv
      "audio/x-wav"                 = "mpv.desktop";
      "audio/vnd.wave"              = "mpv.desktop";
      "audio/flac"                  = "mpv.desktop";
      "audio/mpeg"                  = "mpv.desktop";
      "video/mp4"                   = "mpv.desktop";
      "video/x-matroska"            = "mpv.desktop";
      "video/webm"                  = "mpv.desktop";

      # 預設壓縮檔管理器：Ark
      "application/zip"             = "org.kde.ark.desktop";
      "application/x-tar"           = "org.kde.ark.desktop";
      "application/x-7z-compressed" = "org.kde.ark.desktop";
      "application/x-rar"           = "org.kde.ark.desktop";
    };
  };

  # =======================================================
  # ⭐️ 4. 全域環境變數預設值
  # =======================================================
  environment.sessionVariables = {
    BROWSER        = "google-chrome";
    FILEMANAGER    = "nemo";
    EDITOR         = "hx";
    VISUAL         = "hx";
    NIXOS_OZONE_WL = "1";
  };

  # =======================================================
  # ⭐️ 5. Chrome 隱私政策 (關閉歷史紀錄)
  # =======================================================
  environment.etc."opt/chrome/policies/managed/disable-history.json".text = builtins.toJSON {
    SavingBrowserHistoryDisabled = true;
  };
  # =======================================================
  # ⭐️ 6. 其他
  # =======================================================
  # 1. 確保 Hyprland 與其專屬 Portal 完整啟用，並明確指定路由順序
  programs.hyprland.enable = true;
  xdg.portal.config.hyprland = {
    default = [ "hyprland" "gtk" ];
  };

  # 2. 啟用 dconf 並鎖定 Nemo 右鍵「在終端機開啟」的終端機程式 (以 kitty 為例)
  programs.dconf.enable = true;
  programs.dconf.profiles.user.databases = [{
    settings = {
      "org/cinnamon/desktop/default-applications/terminal" = {
        exec = "kitty"; # 如果你用的是 alacritty 或 foot，請改掉這裡的名字
      };
    };
  }];
}
