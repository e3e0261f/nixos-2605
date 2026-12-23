{ config, pkgs, lib, ... }:

{
  # ============================================================================
  # 一、联发科 MT7925 蓝牙芯片稳定性修复（保持原样）
  # ============================================================================
  boot.kernelParams = [
    "btusb.enable_autosuspend=0"
  ];
  boot.extraModprobeConfig = ''
    options btusb enable_autosuspend=0
  '';

  # ============================================================================
  # 二、游戏手柄内核驱动模块（保持原样）
  # ============================================================================
  boot.kernelModules = [
    "led_class_multicolor"
    "hid-playstation"
    "hid_sony"
    "hid_nintendo"
    "xpad"
    "hidp"
    "uinput"
    "uhid"
  ];

  # ============================================================================
  # 三、全平台手柄权限与增强服务（保持原样）
  # ============================================================================
  hardware.steam-hardware.enable = true;
  hardware.xpadneo.enable = true;
  services.joycond.enable = true;

  services.udev.packages = [
    pkgs.game-devices-udev-rules
  ];

  # ============================================================================
  # 四、BlueZ 蓝牙协议栈（兼顾游戏手柄秒连 + 手机正常配对传输）
  # ============================================================================
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;

    settings = {
      General = {
        Experimental = true;
        ControllerMode = "dual";
        FastConnectable = false;
        Privacy = "device";
        # 【修改 1】改为 confirm：恢复标准安全数字核对，避免安卓/荣耀手机配对时协商冲突
        JustWorksRepairing = "confirm";
        # 【修改 2】改为 0x1c0104：向手机声明电脑支持音频、网络与文件传输服务，同时兼容手柄
        Class = "0x1c0104";
      };

      LE = {
        # 【修改 3】放宽 BLE 轮询间隔（7.5ms -> 15ms~30ms）：避免蓝牙鼠标/手柄把 MT7925 射频通道占满导致手机 Page Timeout
        MinConnectionInterval = 12;
        MaxConnectionInterval = 24;
        ConnectionLatency = 0;
      };

      Policy = {
        AutoEnable = true;
        # 【修改 4】删掉 ReconnectAttempts 和 ReconnectIntervals：
        # 防止电脑在手机省电自动断开后无限疯狂重连；手柄按 PS/Xbox 键依然可以主动回连电脑
      };
    };

    input = {
      General = {
        UserspaceHID = lib.mkForce false;
        ClassicBondedOnly = lib.mkForce false;
      };
    };
  };

  # ============================================================================
  # 五、补全图形界面管理与手机文件传输（OBEX）服务
  # ============================================================================
  services.blueman.enable = true;
}
