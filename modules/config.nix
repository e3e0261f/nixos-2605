# /etc/nixos/modules/config.nix
# git clone https://github.com
# git clone https://github.com
{ config, pkgs, lib, ... }:

{
  environment.systemPackages = with pkgs; [
    # a command install
    # inputs.a-cli.packages.${pkgs.system}.default
    # helix git dae fish kitty git-crypt
  ];

  imports = [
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
    ./fuzzel.nix
    # ./mako.nix
    ./dunst.nix
    ./alarm.nix
    ./chrome.nix
    ./discord.nix
    ./fish.nix
    ./git.nix
    ./defaults.nix
    ./ollama.nix
    ./BlueZ.nix
    ./dev.nix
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

  # # ⭐️ 睡眠與喚醒解耦（嚴格限定僅在睡眠/喚醒執行，絕不在關機時強拔驅動導致內核崩潰）
  # systemd.services.mt7925e-sleep-fix = {
  #   description = "Cleanly unload mt7925e and eBPF/firewall hooks before sleep";
  #   before = [ "sleep.target" ];
  #   wantedBy = [ "sleep.target" ];
  #   serviceConfig = {
  #     Type = "oneshot";
  #     RemainAfterExit = true;
  #     # 睡前：先停網路掛鉤服務 -> 斷開 Wi-Fi -> 卸載驅動
  #     ExecStart = pkgs.writeShellScript "mt7925e-pre-sleep" ''
  #       ${pkgs.systemd}/bin/systemctl stop dae opensnitchd || true
  #       ${pkgs.networkmanager}/bin/nmcli radio wifi off || true
  #       ${pkgs.coreutils}/bin/sleep 1
  #       ${pkgs.kmod}/bin/modprobe -r mt7925e || true
  #     '';
  #     # 喚醒後：載入驅動 -> 恢復 Wi-Fi -> 啟動防火牆與 eBPF 代理
  #     ExecStop = pkgs.writeShellScript "mt7925e-post-wake" ''
  #       ${pkgs.kmod}/bin/modprobe mt7925e || true
  #       ${pkgs.coreutils}/bin/sleep 2
  #       ${pkgs.networkmanager}/bin/nmcli radio wifi on || true
  #       ${pkgs.systemd}/bin/systemctl restart NetworkManager || true
  #       ${pkgs.coreutils}/bin/sleep 1
  #       ${pkgs.systemd}/bin/systemctl start opensnitchd dae || true
  #     '';
  #   };
  # };

  # powerManagement = {
  #   enable = true;
  #   # 睡前：先关 Wi-Fi 射频再安全卸载 mt7925e，避免网卡带电进 S3 睡死
  #   powerDownCommands = ''
  #     ${pkgs.networkmanager}/bin/nmcli radio wifi off || true
  #     ${pkgs.coreutils}/bin/sleep 0.5
  #     ${pkgs.kmod}/bin/modprobe -r mt7925e || true
  #   '';
  #   # 醒来：重新扫描 PCIe、加载 mt7925e、再自动打开 Wi-Fi 射频
  #   powerUpCommands = ''
  #     echo 1 > /sys/bus/pci/rescan || true
  #     ${pkgs.coreutils}/bin/sleep 1
  #     ${pkgs.kmod}/bin/modprobe mt7925e || true
  #     ${pkgs.coreutils}/bin/sleep 1
  #     ${pkgs.networkmanager}/bin/nmcli radio wifi on || true
  #   '';
  # };
  #
  powerManagement = {
    enable = true;
  };

  systemd.services.mt7925e-sleep-fix = {
    description = "Unload mt7925e before sleep and reload after resume";
    before = [ "sleep.target" ];
    wantedBy = [ "sleep.target" ];
    unitConfig = {
      DefaultDependencies = false;
      StopWhenUnneeded = true;
    };
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      # 睡前：关 Wi-Fi 射频并安全卸载驱动
      ExecStart = pkgs.writeShellScript "mt7925e-pre-sleep" ''
        ${pkgs.networkmanager}/bin/nmcli radio wifi off || true
        ${pkgs.coreutils}/bin/sleep 0.5
        ${pkgs.kmod}/bin/modprobe -r mt7925e || true
      '';
      # 醒来：重新扫描 PCIe、加载驱动并恢复 Wi-Fi 射频
      ExecStop = pkgs.writeShellScript "mt7925e-post-resume" ''
        echo 1 > /sys/bus/pci/rescan || true
        ${pkgs.coreutils}/bin/sleep 1
        ${pkgs.kmod}/bin/modprobe mt7925e || true
        ${pkgs.coreutils}/bin/sleep 1
        ${pkgs.networkmanager}/bin/nmcli radio wifi on || true
      '';
    };
  };



  services.blueman.enable = true;
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;

  # # 啟用智慧卡支援
  # services.pcscd.enable = true;
  # hardware.gpgSmartcards.enable = true;

  # ⭐️ 啟用純記憶體壓縮 Swap (zram)
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
  };

  # TCP / 網路堆疊調優（已合併并清理無效內核參數）
  boot.kernel.sysctl = {
    "vm.swappiness" = 10;
    "net.ipv4.ip_forward" = 1;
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

  environment.sessionVariables = {
    XDG_DATA_DIRS = [
      "/run/current-system/sw/share"
      "/etc/profiles/per-user/rhys/share"
      "/home/rhys/.nix-profile/share"
      "/home/rhys/.local/share"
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
  };

  # 禁用 mt7925e 的 PCIe ASPM；声卡底层驱动参数：禁用硬件休眠，指定 ALC1150 初始化模型
  boot.extraModprobeConfig = ''
    options snd_hda_intel power_save=0 power_save_controller=N
    options snd_hda_codec_realtek model=alc1150
    options mt7925e disable_aspm=1
  '';

  # 开启容器基础支持
  virtualisation.containers.enable = true;
  virtualisation.podman = {
    enable = true;
    dockerCompat = true;
    defaultNetwork.settings.dns_enabled = true;
  };

  # 开启 libvirtd 和 KVM 虚拟化底层
  virtualisation.libvirtd = {
    enable = true;
    qemu = {
      package = pkgs.qemu_kvm;
      runAsRoot = true;
      swtpm.enable = true;
    };
  };

  i18n.defaultLocale = "en_US.UTF-8";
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
    # 禁用 EVGA X20 2.4G 鼠标接收器的 USB 自动挂起
    ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="3842", ATTR{idProduct}=="2402", TEST=="power/control", ATTR{power/control}="on"
    # 顺便禁用 MonsGeek 2.4G 键盘接收器的自动挂起
    ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="3151", ATTR{idProduct}=="4011", TEST=="power/control", ATTR{power/control}="on"
  '';

  # 載入 BBR 核心模組
  boot.kernelModules = [ "tcp_bbr" ];

  # --- 7. 使用者與 Git 設定 ---
  users.users."rhys" = {
    isNormalUser = true;
    description = "Rhys";
    extraGroups = [ "networkmanager" "wheel" "storage" "video" "render" "audio" "adbusers" "input" "podman" "bluetooth" "libvirtd" "kvm" "ydotool" "uinput" ];
    shell = pkgs.fish;
  };

  # 开启 udev 规则，确保 Steam 和普通用户有权限读写手柄设备
  services.udev.packages = [ pkgs.game-devices-udev-rules ];

  security.rtkit.enable = true;

  # 為 librime 加上 Lua 支援
  nixpkgs.overlays = [
    (final: prev: {
      librime = (prev.librime.override {
        plugins = [ prev.librime-lua ];
      }).overrideAttrs (old: {
        buildInputs = (old.buildInputs or [ ]) ++ [ prev.luajit ];
      });
    })
  ];

  # 🚀 1. 關閉耗時的 man-db 全域索引快取生成
  documentation = {
    enable = true;
    man.enable = true;
    man.cache.enable = false;
    nixos.enable = false;
  };

  # 🚀 2. 優化 Nix 評估與建構並行度
  nix.settings = {
    max-jobs = "auto";
    cores = 0;
  };

  programs.thunar.enable = true;
  programs.thunar.plugins = with pkgs; [
    thunar-archive-plugin
    thunar-volman
  ];
  services.tumbler.enable = true;

  # 开启 uinput 支持，允许创建虚拟手柄
  hardware.uinput.enable = true;
  # 启用 input-remapper 服务
  services.input-remapper.enable = true;
  # 进程级联网审计防火墙（若无需弹窗拦截可注释掉此行）
  services.opensnitch.enable = true;
  # 开启 ydotool 后台守护进程
  programs.ydotool.enable = true;
  # 开启 USB 设备重定向支持
  virtualisation.spiceUSBRedirection.enable = true;
  # FlatPak
  services.flatpak.enable = true;
  # 桌面管理器
  services.displayManager.ly.enable = true;
  # 把用户家目录下的 ~/.local/bin 自动加入全局 PATH
  environment.localBinInPath = true;
  services.dbus.enable = true;

  # 开启休眠支持与内核启动参数（已将 iommu=pt 移入此处）
  boot.resumeDevice = "/dev/nvme0n1p2";
  boot.kernelParams = [
    "resume=/dev/nvme0n1p2"
    "iommu=pt"
    "pcie_aspm.policy=performance"
    "swiotlb=262144"
  ];
  
  # 放宽内核的反向路径校验
  networking.firewall.checkReversePath = false;
  # --- 1. 核心與驅動 ---
  services.gnome.gnome-keyring.enable = true;
  # boot.kernelPackages = pkgs.linuxPackages_zen;
  services.xserver.videoDrivers = [ "amdgpu" ];
  # 全面禁止 IPV6
  networking.enableIPv6 = false;
  # 启用 LVM 支持
  services.lvm.enable = true;
  # Yubikey
  services.yubikey-agent.enable = false;
  # LocalSend
  programs.localsend.enable = true;
  xdg.mime.enable = true;
  # 允许所有非自由软件
  nixpkgs.config.allowUnfree = true;
  # 自动休眠
  services.hypridle.enable = true;
  # 強制關閉 Wi-Fi 晶片省電
  networking.networkmanager.wifi.powersave = false;
  # UEFI boot graceful
  boot.loader.systemd-boot.graceful = true;
  # 為 Chromium 啟用 Widevine DRM 模組
  nixpkgs.config.chromium.enableWideVine = true;
  time.timeZone = "Asia/Taipei";
  # 開啟遊戲全速效能調度
  programs.gamemode.enable = true;

  # 讀取腳本自動產生的 10 字母代號
  system.nixos.tags =
    let
      tagFile = /etc/nixos/tag.nix;
    in
      if builtins.pathExists tagFile then import tagFile else [ "Init" ];
}
