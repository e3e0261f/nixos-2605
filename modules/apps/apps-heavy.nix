{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    vscodium
    # llama-cpp
    mistral-rs
    # ollama-vulkan

    bandwhich
    # --- 1. 隱私網絡與代理穿透 ---
    tor                       # 洋蔥路由暗網與本地 Socks5 匿名代理伺服器
    # cloudflared               # Cloudflare Tunnel 穿透與安全隧道客戶端

    # --- 2. 開發環境與遊戲平台主體 ---
    # vscodium                  # 完全去除微軟遙測的乾淨開源 VS Code
    # steam                     # 威爾福 Steam 遊戲平台本體
    # heroic                    # 開源 Epic / GOG 遊戲平台啟動器
    fontconfig

    # --- 3. 桌面動態渲染引擎 ---
    # linux-wallpaperengine     # 在 Linux 上運行 Wallpaper Engine 創意工坊壁紙的後台引擎
    mpvpaper                  # 將任意視頻作為 Wayland 動態壁紙的底層渲染器

    # --- 4. 大型命令列多執行緒下載器 ---

    # --- 5. 檔案系統輔助與可選桌面檔案管理器 ---
    # nemo                      # 功能齊全的 Cinnamon 桌面檔案管理器
    # thunar                    # XFCE 輕量級檔案管理器
    # thunar-volman             # Thunar 可移動介質自動掛載管理插件
    # thunar-archive-plugin     # Thunar 右鍵壓縮包整合插件
    peazip                    # 支援超多冷門格式的高級圖形壓縮管理器

    # --- 6. 行動端、認證硬體與終端工具 ---
    # android-tools             # ADB 與 Fastboot 安卓調試工具集
    # libfido2                  # FIDO2 / WebAuthn 物理密鑰通訊庫
    # fido2-manage              # 物理安全密鑰管理與設定工具

    # --- 7. 終端試算表 ---
    # sc-im                     # 終端裡帶有 Vim 快捷鍵的電子表格程式
    # sc                        # 經典 Unix 試算表計算器

    # --- 2. 密碼與代理圖形端 ---
    # keepassxc                 # 本地強加密密碼管理器
    # clash-verge-rev           # 基於 Tauri 的現代代理核心圖形客戶端

    # --- 3. 專業音訊、剪輯與創作工作站 ---
    # reaper                    # 專業級數位音訊工作站 (DAW)
    # tenacity                  # 乾淨無隱私追蹤的 Audacity 純開源繼承者
    losslesscut               # 基於 FFmpeg 的無損音視頻極速剪切工具
    shotcut
    gimp                      # GNU 旗艦級開源點陣圖像處理軟體
    # crosspipe                 # PipeWire 跨設備音訊橋接轉發工具
    # easyeffects               # PipeWire 系統級音效等化器與降噪處理器
    # aubio                     # 音訊特徵提取與音高/節拍分析庫

    # --- 4. 遊戲設計、地圖編輯與娛樂 ---
    # tiled                     # 經典靈活的 2D 瓦片地圖編輯器
    # ldtk                      # 現代靈動的 2D 關卡設計器 (Level Designer)
    # --- 5. 圖片檢視、OCR 與翻譯 ---
    # gimagereader              # Tesseract OCR 圖形化前端

    # --- 6. 檔案管理與操作增強 ---
    # wl-kbptr                  # Wayland 下完全用鍵盤代替滑鼠指針操作的神器

    # --- 7. 虛擬化平台與遠端桌面 (Windows 虛擬機套件) ---
    # virt-manager              # KVM/QEMU 虛擬機圖形化管理面板
    # virt-viewer               # 虛擬機圖形控制台客戶端
    # spice                     # SPICE 虛擬化通訊協議核心庫
    # spice-gtk                 # SPICE 協議的 GTK 圖形客戶端組件
    # freerdp                   # 現代高效的 RDP 遠端桌面協定客戶端
    # lutris
    # bottles

    # --- 8. 客製化 FHS 隔離運行環境 ---
    (let base = pkgs.appimageTools.defaultFhsEnvArgs; in
      pkgs.buildFHSEnv (base // {
        name = "fhs";
        targetPkgs = pkgs: (base.targetPkgs pkgs) ++ (with pkgs; [
          pkg-config
          ncurses
        ]);
        profile = "export FHS=1";
        runScript = "bash";
        extraOutputsToInstall = ["dev"];
      })
    )
  ];

  # Bat 程式碼高亮檢視器配置
  programs.bat.enable = true;

}
