{ config, pkgs, lib, ... }:

{
  # ============================================================================
  # 一、联发科 MT7925 蓝牙芯片稳定性修复（保留，防止硬件提前休眠）
  # ============================================================================
  boot.kernelParams = [
    "btusb.enable_autosuspend=0"
  ];
  boot.extraModprobeConfig = ''
    options btusb enable_autosuspend=0
  '';

  # ============================================================================
  # 二、游戏手柄内核驱动模块（保留，解决手柄识别的核心）
  # ============================================================================
  boot.kernelModules = [
    "led_class_multicolor" # PS4/PS5 多彩灯条前置依赖
    "hid-playstation"      # PS4 (DualShock 4) / PS5 (DualSense) 官方内核驱动
    "hid_sony"             # PS3 及老款索尼设备
    "hid_nintendo"         # Nintendo Switch Pro / Joy-Con
    "xpad"                 # 有线 Xbox 及兼容第三方手柄
    "uinput"               # Steam Input / 虚拟手柄必需
    "uhid"                 # 用户态 HID 设备支持（BlueZ 默认模式使用）
  ];

  # ============================================================================
  # 三、全平台手柄权限与增强服务（保留）
  # ============================================================================
  hardware.steam-hardware.enable = true;
  hardware.xpadneo.enable = true;
  services.joycond.enable = true;

  services.udev.packages = [
    pkgs.game-devices-udev-rules
  ];

  # ============================================================================
  # 四、BlueZ 蓝牙协议栈与外设休眠设置
  # ============================================================================
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;

    settings = {
      General = {
        Experimental = true;     # 保留电量显示
        FastConnectable = false; # 保留 MT7925 防崩溃修复
      };
    };

    # 【新增核心设置】将蓝牙鼠标、键盘的闲置休眠超时设为 10 分钟
    input = {
      General = {
        IdleTimeout = 10; # 单位：分钟（10 表示闲置 10 分钟无操作才断开，设为 0 则永不主动断开）
      };
    };
  };

  services.blueman.enable = true;
}
