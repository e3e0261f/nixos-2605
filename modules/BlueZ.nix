{ config, pkgs, lib, ... }:

{
  # 1. 彻底禁用 btusb 自动休眠（同时写入内核参数与 modprobe 配置，确保重载模块也生效）
  boot.kernelParams = [
    "btusb.enable_autosuspend=0"
  ];
  boot.extraModprobeConfig = ''
    options btusb enable_autosuspend=0
  '';

  # 2. 加载游戏手柄内核驱动与内核态蓝牙 HID 模块
  boot.kernelModules = [
    "hid_playstation" # PS4 (DualShock 4) / PS5 (DualSense)
    "hid_sony"        # PS3
    "hid_nintendo"    # Switch Pro / Joy-Con
    "xpad"            # 有线 Xbox 及兼容手柄
    "hidp"            # 内核态蓝牙 HID
    "uinput"
    "uhid"
  ];

  # 3. 手柄权限与专有增强驱动
  hardware.steam-hardware.enable = true;
  hardware.xpadneo.enable = true;
  services.joycond.enable = true;
  services.udev.packages = [
    pkgs.game-devices-udev-rules
  ];

  # 4. 蓝牙核心配置（针对 MT7925 稳定性修复）
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      General = {
        Experimental = true;
        ControllerMode = "dual";
        # 必须为 false：联发科蓝牙开启 FastConnectable 容易触发 ACL handle 丢失和芯片重置
        FastConnectable = false;
        Privacy = "device";
        JustWorksRepairing = "always";
        Class = "0x000100";
      };

      # 注意：已移除激进的 BR.PageScanType/PageScanInterval 参数，避免触发 MT7925 固件崩溃

      LE = {
        MinConnectionInterval = 7;
        MaxConnectionInterval = 9;
        ConnectionLatency = 0;
      };

      Policy = {
        AutoEnable = true;
        ReconnectAttempts = 7;
        ReconnectIntervals = "1,1,2,4,8,16,32";
      };
    };

    input = {
      General = {
        UserspaceHID = lib.mkForce false;
        ClassicBondedOnly = lib.mkForce false;
      };
    };
  };
}
