{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    # --- 1. Rust 完整開發工具鏈與 WASM 構建 ---
    rustc                     # Rust 語言編譯器本體
    cargo                     # Rust 官方套件管理器與建構工具
    clippy                    # Rust 程式碼規範與潛在 Bug 靜態分析器
    rustfmt                   # Rust 程式碼自動格式化工具
    trunk                     # WASM 前端專案打包與熱重載伺服器
    wasm-bindgen-cli          # Rust 轉譯 WebAssembly 黏合代碼生成 CLI
    lld                       # LLVM 旗下的極速現代鏈接器

    # --- 2. C/C++ 與底層建構工具鏈 ---
    gcc                       # GNU C/C++ 編譯器套裝
    gnumake                   # Make 專案建構工具
    ninja                     # 極速小型編譯構建系統
    libtool                   # 通用庫支援腳本
    pkg-config                # 自動檢測並提供庫編譯參數的工具
    glibc                     # GNU C 核心執行庫
    libgcc                    # GCC 基礎執行時支援庫

    # --- 3. 跨語言開發環境與輔助 ---
    devbox                    # 基於 Nix 的便攜式隔離開發環境
    ruby                      # Ruby 解釋器
    luajit                    # 極速 Lua 即時編譯器
    tsx                       # TypeScript 增強執行環境
    opencc                    # 開源中文繁簡體轉換工具庫
    wev                       # Wayland 鍵盤按鍵與滑鼠事件即時檢測器

    # --- 4. 系統底層圖形與輸入協議依賴 (GUI 開發必備) ---
    libxkbcommon              # 鍵盤按鍵映射與合成解析庫
    libGL                     # OpenGL 核心渲染規範支援庫
    # wayland                   # Wayland 通訊協定底層核心庫
    libX11                    # X11 基礎協議客戶端庫
    libXcursor                # X11 游標管理庫
    libXi                     # X11 輸入擴展庫 (XInput)
    libXrandr                 # X11 螢幕動態解析度擴展庫
    glib                      # GNOME 跨平台底層核心 C 函數庫

    # --- 5. 嵌入式硬體開發燒錄套裝 ---
    # esptool                   # 樂鑫 ESP8266/ESP32 系列晶片 ROM 燒錄工具
    # espflash                  # 現代 Rust 撰寫的 ESP32 高速燒錄器
    # tio                       # 專注於硬體除錯的終端序列埠 (Serial) 工具
    #
    # =========================================================================
    # 3. 程式碼託管、Git 傳輸與資料查詢 (開機拉配置必備)
    # =========================================================================
    git                       # 分散式版本控制核心本體
    gh                        # GitHub 官方命令列客戶端 (管理 Repo/PR/Token)
    gitoxide                  # gix - Rust 重新實現的純粹高效 Git 客戶端
    jql                       # 終端極度乾淨、好用的 JSON 查詢過濾工具
    jq                        # 經典通用 JSON 解析器

    # =========================================================================
    # 4. 基礎網路通訊、DNS 診斷與加密金鑰 (救命連網鏈)
    # =========================================================================
    openssl                   # SSL/TLS 協議與密碼學核心 (Git 認證與證書基礎)
    openssh                   # SSH 遠端連線客戶端與金鑰生成工具

    # =========================================================================
    # 5. 終端多媒體、相簿與基礎高精計算 (無 GUI 下的感官延伸)
    # =========================================================================
    mpv                       # 萬能極簡極客播放器 (也是終端檢視圖片的救命工具)
    bc                        # 經典 Unix 任意精度計算語言
    calc                      # 互動式 C 風格高級任意精度計算器
    libqalculate              # 終端全能高精度計算器庫

    # =========================================================================
    # 6. 系統資訊、核心進程與磁碟硬體探針 (除錯監控)
    # =========================================================================
    procps                    # 核心進程管理工具集 (ps, top, free, sysctl)
    killall                   # 依程式名稱批量強制終止進程
    binutils                  # strings 與 readelf 二進位剖析工具集
    xxd                       # 十六進位/二進位互轉工具 (顯微鏡必備)
    iotop                     # 實時監控各進程硬碟 I/O 讀寫頻寬佔用
    sysstat                   # 包含 sar, iostat 等系統底層效能瓶頸採集套件
    dust                      # 終端可視化目錄硬碟空間佔用分析 (du 現代版)
    mtr                       # 結合 ping 與 traceroute 的全動態路由診斷器
    iw                        # Linux 官方底層無線網卡硬體配置工具
    ethtool                   # 物理網卡硬體狀態、速率與暫存器診斷
    alsa-utils                # ALSA 底層音訊除錯工具 (aplay, amixer)
    pciutils                  # lspci - PCI-E 匯流排與顯卡硬體拓撲查詢
    usbutils                  # lsusb - 物理 USB 總線硬體枚舉與狀態查詢
    # keyd                      # 系統底層鍵盤映射重定義守護進程
    lm_sensors                # CPU/主機板溫度與風扇轉速感測器
    power-profiles-daemon     # 系統電源效能模式切換守護進程
    brightnessctl             # 螢幕背光硬體調節工具
    ddcutil                   # 透過 DDC/CI 協議調節外接顯示器硬體亮度

    # =========================================================================
    # 7. 磁碟分割、維護與檔案系統工具
    # =========================================================================
    parted                    # 命令列動態磁碟分區調整工具
    gptfdisk                  # gdisk - GUID 分區表 (GPT) 專用進階維護工具
    lvm2                      # 邏輯捲軸管理工具 (LVM)

    # =========================================================================
    # 8. 萬能解壓縮工具全家桶 (任何壓縮包直接搞定)
    # =========================================================================
    ouch                      # 主力 Rust 萬能解壓縮工具 (極速且智慧識別格式)
    _7zz                      # 官方最新 7-Zip 完整單獨執行檔
    p7zip                     # 經典 POSIX 移植版 7z 工具
    unzip                     # 傳統 ZIP 解壓縮工具
    unrar                     # 專用 RAR 格式提取工具
    unar                      # 處理舊 Windows 壓縮包編碼亂碼的救星
    dtrx                      # 智慧解壓縮工具 (自動包裝資料夾，防止壓縮包炸彈)

    # =========================================================================
    # 9. 基礎桌面與音訊支撐組件 (若加載桌面則提供底座，純終端下亦無害)
    # =========================================================================
    pamixer                   # 終端 PulseAudio/PipeWire 音量控制
    playerctl                 # 多媒體播放控制 CLI (鍵盤切歌/暫停)
    appimage-run              # 直接執行通用 Linux AppImage 的黑魔法
    material-symbols          # Google Material 符號圖示字型
    rubik                     # 現代幾何無襯線字型
    cascadia-code             # 微軟高質感終端程式碼字型 (支援連字)
    papirus-icon-theme        # 扁平化現代開源圖示主題
    qt6.qtbase                # Qt6 基礎圖形庫核心
    qt6.qtimageformats        # Qt6 額外圖像格式支援插件
    qt6.qtdeclarative         # Qt6 QML/Quick 動態介面引擎
    qt6.qtshadertools         # Qt6 著色器轉換與渲染工具
    hyprlauncher              # 應用程式啟動器
    hyprshutdown              # 關機/重啟控制腳本
    wlogout                   # 圖形化登出/鎖定/關機選單
    hyprpaper                 # 壁紙渲染守護進程
    hyprpicker                # 螢幕顏色吸管工具
    swappy                    # 截圖即時標註與編輯工具
    grim                      # Wayland 原生截圖核心抓取工具
    slurp                     # Wayland 區域螢幕選取框工具
    noto-fonts
    nerd-fonts."m+"

  ];
}
