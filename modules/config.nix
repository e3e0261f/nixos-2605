# /etc/nixos/modules/dev.nix
# git clone https://gist.github.com/e3e0261f/951488c7b640b599b33c1aec6bc4399b
# git clone https://github.com/e3e0261f/etc-nixos-2605.git
{ config, pkgs, lib, ... }:

{
    environment.systemPackages = with pkgs; [
    # a command install
    # inputs.a-cli.packages.${pkgs.system}.default
    # helix git dae fish kitty git-crypt
  ];
  imports =
    [ # Include the results of the hardware scan.
      ./nix-save.nix
      ./keyd.nix
      ./pipewire.nix
      ./fonts.nix
      ./login.nix
      ./auth.nix
      ./openssh.nix
      ./hyprland.nix
      ./shell.nix
      ./helix.nix
      # ./fcitx5.nix
      ./wowtype.nix
      ./copyfile.nix
      ./scripts.nix
      ./tools.nix
      ./wall-random.nix
      ./quickshell.nix
      ./kitty.nix
      ./auth.nix
      ./fuzzel.nix
      # ./mako.nix
      ./dunst.nix
      ./alarm.nix
      ./chrome.nix
      ./dev.nix
      ./discord.nix
      ./fonts.nix
      ./fish.nix
      ./git.nix
      ./defaults.nix
      ./ollama.nix
      ./BlueZ.nix
      # ./kanata.nix
      # ./openmega.nix
      # =======================================================
      # ⭐️ 軟體安裝分層控制中心（在新電腦上裝機時由上往下解封）
      # =======================================================
      ./apps/apps-dev.nix    # ⭐️ 第 2 步解封：編譯套件
      ./apps/apps-gui.nix    # ⭐️ 第 3 步解封：裝上瀏覽器與日常軟體
      ./apps/apps-heavy.nix  # ⭐️ 第 4 步解封：裝上 Steam、VSCode 與 4K 桌布
      # ./apps/apps-sec.nix    # ⭐️ 第 5 步解封：後台慢慢拉取 40+ 滲透套件
    ];
  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [
    icu
    stdenv.cc.cc
    zlib
  ];

  # Zoxide 智慧路徑跳轉 (自動注入 Fish)
  programs.zoxide = {
    enable = true;
    enableFishIntegration = true;
  };

    # 1. 透過 UUID 掛載 sda (465.8G XFS FastSSD)
  fileSystems."/mnt/ssd" = {
    device = "/dev/disk/by-uuid/bd90b02c-6551-4fe7-99cd-ce3f9d162be9";
    fsType = "xfs";
    options = [ "defaults" "noatime" "nofail" "discard" ];
  };

  # 2. 透過 UUID 掛載 sdb1 (931.5G exFAT ShareDisk)
  fileSystems."/mnt/sharedisk" = {
    device = "/dev/disk/by-uuid/7EFE-DCC4";
    fsType = "exfat";
    options = [
      "defaults"
      "noatime"
      "nofail"
      "uid=1000"   # 讓 rhys 擁有完整讀寫權限
      "gid=100"    # users 群組
      "dmask=0022"
      "fmask=0133"
    ];
  };

    # 確保 /mnt/ssd 在掛載後永遠屬於 rhys:users
  system.activationScripts.fixSsdPerms = {
    deps = [ "specialfs" ];
    text = ''
      if mountpoint -q /mnt/ssd; then
        chown rhys:users /mnt/ssd
        chmod 0755 /mnt/ssd
      fi
    '';
  };

  # 平时不想常驻挂载
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (action.id.indexOf("org.freedesktop.udisks2.") === 0 && subject.isInGroup("wheel")) {
        return polkit.Result.YES;
      }
    });
  '';
   
  # 睡眠唤醒解耦
  powerManagement = {
    enable = true;
    powerDownCommands = ''
      /run/current-system/sw/bin/modprobe -r mt7925e || true
    '';
    resumeCommands = ''
      /run/current-system/sw/bin/sleep 2
      /run/current-system/sw/bin/modprobe mt7925e || true
      /run/current-system/sw/bin/systemctl restart NetworkManager
      /run/current-system/sw/bin/sleep 1
      # ⭐️ 核心解藥：網卡重載完成後，立即命令 dae 重新掛載 eBPF 探針！
      /run/current-system/sw/bin/systemctl stop dae || true
      /run/current-system/sw/bin/systemctl start dae || true
      # /run/current-system/sw/bin/systemctl start dae || true
      # /etc/profiles/per-user/rhys/bin/caelestia shell -d || true
    '';
  };
  
  services.blueman.enable = true;
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;

  # # 啟用智慧卡支援; 只要开启了它，一碰到 GPG 2.4+，它就只会让你的系统硬生生卡在那里 5 秒钟，除了制造高血压之外没有任何贡献。
  # services.pcscd.enable = true;
  # hardware.gpgSmartcards.enable = true;

  # ⭐️ 啟用純記憶體壓縮 Swap (zram)
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
  };

  # TCP / 網路堆疊調優
  boot.kernel.sysctl = {
    "vm.swappiness" = 10;
    "net.core.default_qdisc" = "fq";
    "net.ipv4.tcp_congestion_control" = "bbr";
    "net.ipv4.tcp_fastopen" = 3;
    "net.ipv4.tcp_slow_start_after_idle" = 0;
    "net.ipv4.tcp_tw_reuse" = 1;
    "net.ipv4.tcp_fin_timeout" = 15;
    "net.core.rmem_max" = 16777216;
    "net.core.wmem_max" = 16777216;
    "net.ipv4.tcp_rmem" = "4096 87380 16777216";
    "net.ipv4.tcp_wmem" = "4096 65536 16777216";
  };

  # home-manager.useGlobalPkgs = true;
  # home-manager.useUserPackages = true;

  # home-manager.users.rhys = {
  #   home.username = "rhys";
  #   home.homeDirectory = "/home/rhys";
  #   home.stateVersion = "26.05";
  # };
  
  environment.sessionVariables = {
    XDG_DATA_DIRS = [
      "/run/current-system/sw/share"
      "/etc/profiles/per-user/rhys/share"
      "/home/rhys/.nix-profile/share"
      "/home/rhys/.local/share"
      # "/var/lib/flatpak/exports/share"
      # "$HOME/.local/share/flatpak/exports/share"
    ];
    LANGUAGE = "zh_TW:zh_CN:zh:en";
    QT_QPA_PLATFORM = "wayland;xcb";
    GDK_BACKEND = "wayland,x11,*";
    ANKI_WAYLAND = "1";
    DIRENV_LOG_FORMAT = "";
    QS_ICON_THEME = "Papirus-Dark";
  };
  
  # # Fcitx5 輸入法
  # i18n.inputMethod = {
  #   enable = true;
  #   type = "fcitx5";
  #   fcitx5.waylandFrontend = true;
  #   fcitx5.addons = with pkgs; [
  #     fcitx5-gtk
  #     fcitx5-rime
  #     qt6Packages.fcitx5-chinese-addons
  #     fcitx5-nord
  #     kdePackages.fcitx5-qt
  #   ];
  # };
  
  programs.fish.enable = true;
  
  services.udisks2.enable = true;
  services.printing.enable = true;
  services.gvfs.enable = true; 
  
  # --- 網路與系統服務 ---
  networking.hostName = "nixos";
  networking.networkmanager = {
    enable = true;
    insertNameservers = [ "223.5.5.5" ]; 
    # connectionConfig = {
    # "ipv4.route-metric" = 100;
    # "ipv6.route-metric" = 100;
    # };
  };

  #   # ⭐️ 强行给系统指定静态保底 DNS，确保 resolv.conf 永远有服务器可用
  # networking.nameservers = [ "223.5.5.5" "1.1.1.1" ];

  # oOPen FLack on my nixos
  # nix.settings.experimental-features = [ "nix-command" "flakes" ];

  boot.kernel.sysctl = {
    "net.ipv4.ip_forward" = 1;
    "iommu" = "pt";          # 開啟 IOMMU 直通，大幅減輕 swiotlb 負擔
    "swiotlb" = 131072;    # 將彈跳緩衝區從 64MB 強制擴容至 256MB，徹底杜絕 buffer full！
  };

  # 禁用 mt7925e 的 PCIe ASPM（需重启生效，或 sudo modprobe -r mt7925e && sudo modprobe mt7925e）
  # 1. 声卡底层驱动参数：禁用硬件休眠，指定 ALC1150 初始化模型
  boot.extraModprobeConfig = ''
    options snd_hda_intel power_save=0 power_save_controller=N
    options snd_hda_codec_realtek model=alc1150
    options mt7925e disable_aspm=1

  '';

  # 开启容器基础支持
  virtualisation.containers.enable = true;
  virtualisation.podman = {
    enable = true;
    # 自动创建一个名为 docker 的软链接/兼容别名，这样你敲 docker 命令其实跑的是 podman
    dockerCompat = true; 
    defaultNetwork.settings.dns_enabled = true;
  };
  # 开启 libvirtd 和 KVM 虚拟化底层
  virtualisation.libvirtd = {
    enable = true;
    qemu = {
      package = pkgs.qemu_kvm;
      runAsRoot = true;
      swtpm.enable = true;  # Win11 需要的 TPM
    };
  };

  #   # 2. 开启并配置 Steam（这会自动处理绝大多数 FHS 兼容性问题）
  # programs.steam.enable = true;
  # hardware.steam-hardware.enable = true; # ⭐️ 補上這行，自動載入官方控制器 udev 規則

  # # ⭐️ 雙重保險：針對藍牙連線的 PS4 手柄（一代 05c4 / 二代 09cc）強制開放 hidraw 存取權限
  # services.udev.extraRules = ''
  #   KERNEL=="hidraw*", KERNELS=="*054C:05C4*", MODE="0660", TAG+="uaccess"
  #   KERNEL=="hidraw*", KERNELS=="*054C:09CC*", MODE="0660", TAG+="uaccess"
  # '';

  # environment.sessionVariables = {
  #   SDL_JOYSTICK_HIDAPI = "0";
  #   # 若第 2 組才有效，把下面這行也取消註解：
  #   # SDL_JOYSTICK_HIDAPI_PS4 = "0";
  # };

  # # 蓝牙
  # hardware.bluetooth = {
  #   enable = true;
  #   powerOnBoot = true;
  #   settings = {
  #     General = {
  #       Experimental = true;
  #       ControllerMode = "dual";
  #       JustWorksRepairing = "always";
  #     };
  #   };
  #   input = {
  #     General = {
  #       ClassicBondedOnly = true;
  #       UserspaceHID = false;
  #     };
  #   };
  # };
  #
  #
  i18n.defaultLocale = "en_US.UTF-8"; # 保持系统英文界面（若想系统也变中文可改 "zh_CN.UTF-8" 或 "zh_TW.UTF-8"）
  i18n.supportedLocales = [
    "en_US.UTF-8/UTF-8"
    "zh_CN.UTF-8/UTF-8"
    "zh_TW.UTF-8/UTF-8"
  ];
    # 1. Steam 與手把基礎設施（必須開啟 uinput）
  programs.steam = {
    enable = true;
    extraCompatPackages = with pkgs; [
      proton-ge-bin
      gamescope
    ];
    fontPackages = with pkgs; [
      noto-fonts-cjk-sans-static
      noto-fonts-cjk-serif-static
      wqy_microhei
      wqy_zenhei
      liberation_ttf
    ];
  };
  hardware.steam-hardware.enable = true;

  # 2. 針對所有 Sony / 藍牙 PS4 手把開放 hidraw 讀寫權限（相容原廠與副廠）
  services.udev.extraRules = ''
    # 原廠 PS4 一代與二代
    KERNEL=="hidraw*", KERNELS=="*054C:05C4*", MODE="0660", TAG+="uaccess"
    KERNEL=="hidraw*", KERNELS=="*054C:09CC*", MODE="0660", TAG+="uaccess"
    # 針對透過藍牙 UHID 掛載的 Wireless Controller 放行權限
    KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{name}=="Wireless Controller", MODE="0660", TAG+="uaccess"
    KERNEL=="hidraw*", ATTRS{idVendor}=="3151", MODE="0666", TAG+="uaccess"
  '';

  # ⚠️ 務必確保沒有設定 SDL_JOYSTICK_HIDAPI = "0"，否則 Steam 會被強制屏蔽

  # 確保開機就載入 PS4/PS5 官方核心驅動，不會發生連上藍牙卻沒觸發驅動的問題
  # 載入 BBR 核心模組
  boot.kernelModules = [ "tcp_bbr" ];

    # --- 7. 使用者與 Git 設定 ---
  users.users."rhys" = {
    isNormalUser = true;
    description = "Rhys";
    extraGroups = [ "networkmanager" "wheel" "storage" "video" "render" "audio" "adbusers" "input" "podman" "bluetooth" "libvirtd" "kvm" "ydotool" "uinput" ];
    shell = pkgs.fish;
  };

    # 2. 开启 udev 规则，确保 Steam 和普通用户有权限读写手柄设备
  services.udev.packages = [ pkgs.game-devices-udev-rules ];

  
  #   hardware.bluetooth = {
  #   enable = true;
  #   powerOnBoot = true;
  #   settings = {
  #     General = {
  #       Experimental = true;
  #       # 注意：不要再写 ControllerMode = "dual"，部分网卡会导致经典 HID 信道权限拒绝
  #     };
  #   };
  #   input = {
  #     General = {
  #       UserspaceHID = true;
  #       ClassicBondedOnly = false;
  #     };
  #   };
  # };




  security.rtkit.enable = true;

    # 1. 為 librime 加上 Lua 支援，否則白霜詞庫的 Lua 腳本會全部報錯
  nixpkgs.overlays = [
    (final: prev: {
      librime = (prev.librime.override {
        plugins = [ prev.librime-lua ];
      }).overrideAttrs (old: {
        buildInputs = (old.buildInputs or [ ]) ++ [ prev.luajit ];
      });
    })
  ];

   # 🚀 1. 關閉耗時的 man-db 全域索引快取生成（man 指令照常可用，每次 rebuild 省下 15~25 秒）
  documentation = {
    enable = true;
    man.enable = true;
    man.cache.enable = false;
    nixos.enable = false; # 不在本地編譯龐大的 NixOS 離線 HTML 手冊
  };

  # 🚀 2. 優化 Nix 評估與建構並行度
  nix.settings = {
    max-jobs = "auto";
    cores = 0; # 使用全部 CPU 核心並行編譯
  };

  programs.thunar.enable = true;
  programs.thunar.plugins = with pkgs; [
    thunar-archive-plugin # 壓縮檔右鍵整合
    thunar-volman         # 隨身碟自動掛載
  ];
  services.tumbler.enable = true; # 支援圖片與影片縮圖預覽



  # 禁用校验极其严格的新版驱动，逼迫系统使用宽容度更高的旧版 hid-sony 驱动
  # boot.blacklistedKernelModules = [ "" ];
    # 开启 uinput 支持，允许创建虚拟手柄
  hardware.uinput.enable = true;
  # 启用 input-remapper 服务（自带图形界面，方便映射左摇杆和开关快捷键）
  services.input-remapper.enable = true;
  # 这是 Linux 下最直观的进程级联网审计防火墙。只要任何未知程序（或其拉起的子进程）尝试连接外网，它会立刻弹窗/记录：进程路径、PID、命令行参数、目标 IP/域名、端口、协议，一眼就能揪出后台偷连行为。
  services.opensnitch.enable = true;
  # 🚀 开启 ydotool 后台极轻量守护进程（原生处理内核 input 权限）
  programs.ydotool.enable = true;
  # 开启 USB 设备重定向支持（对鼠标/键盘直通非常关键！）
  virtualisation.spiceUSBRedirection.enable = true;
  # FlatPak
  services.flatpak.enable = true;
  # 桌面管理器
  services.displayManager.ly.enable = true;
  # services.displayManager.lemurs.enable = true;
  # 启用 COSMIC 登录管理器
  # services.displayManager.cosmic-greeter.enable = true;
  # 启用 COSMIC 桌面环境
  # services.desktopManager.cosmic.enable = true;
  # 这一行告诉 NixOS：“把用户家目录下的 ~/.local/bin 自动加入全局命令（PATH）”
  environment.localBinInPath = true;
  services.dbus.enable = true;
  # 挂载 swap 文件
  # swapDevices = [ { device = "/swapfile"; } ];
  # 开启休眠支持
  boot.resumeDevice = "/dev/nvme0n1p2"; # 这里的设备名要对应你挂载 / 的分区
  boot.kernelParams = [
    "resume=/dev/nvme0n1p2"
    "pcie_aspm.policy=performance"
    "swiotlb=262144"   # 把 DMA 缓冲池从默认 64MB(32768) 扩大到 512MB(262144)
  ];
  # --- 1. 核心與驅動 ---
  services.gnome.gnome-keyring.enable = true;
  # boot.kernelPackages = pkgs.linuxPackages_zen;
  services.xserver.videoDrivers = [ "amdgpu" ];
  # 全面禁止IPV6 
  networking.enableIPv6 = false;
  # 3. 启用 LVM 支持（确保开机自动激活卷组）
  services.lvm.enable = true;
  # YUbikey
  services.yubikey-agent.enable = false;
  # Android 端安装 LocalSend，打开即可 https://localsend.org/zh-TW/download?utm_source=chatgpt.com
  programs.localsend.enable = true;
  xdg.mime.enable = true; # 必须开启，这是系统处理“打开方式”的底层核心
  #允许所有非自由软件
  nixpkgs.config.allowUnfree = true;
  # 自动休眠
  services.hypridle.enable = true;
  # ⭐️ 強制關閉 Wi-Fi 晶片省電
  networking.networkmanager.wifi.powersave = false;
  # UEfi token install error
  boot.loader.systemd-boot.graceful = true;
  # ⭐️ 為 Chromium 啟用 Widevine DRM 模組
  nixpkgs.config.chromium.enableWideVine = true;
  time.timeZone = "Asia/Taipei";
  # ⭐️ 開啟遊戲全速效能調度
  programs.gamemode.enable = true;
  # TAgs for start list
  # system.nixos.tags = [ "AUdio-NEt" ];
    # 讀取腳本自動產生的 10 字母代號（若檔案尚未建立則預設為 Init）
  system.nixos.tags =
    let
      tagFile = /etc/nixos/tag.nix;
    in
      if builtins.pathExists tagFile then import tagFile else [ "Init" ];
}
