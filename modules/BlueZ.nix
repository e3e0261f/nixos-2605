{ config, pkgs, lib, ... }:

{
  # ============================================================================
  # 一、联发科 MT7925 蓝牙芯片稳定性修复（防 ACL 丢失、固件崩溃重置）
  # ============================================================================
  # 现象：dmesg 出现 "ACL packet for unknown connection handle" 并反复重新加载 BT_RAM_CODE_MT7925
  # 原因：USB 自动休眠会打断 MT7925 通信；若曾触发固件卡死，修改后需"完全关机断电10秒再开机"冷启动清零。
  boot.kernelParams = [
    "btusb.enable_autosuspend=0"
  ];
  boot.extraModprobeConfig = ''
    options btusb enable_autosuspend=0
  '';

  # ============================================================================
  # 二、游戏手柄内核驱动模块（解决“白灯不识别”的核心！）
  # ============================================================================
  # 症状：蓝牙能配对且亮白灯、Connected: yes，但无 /dev/hidraw 新增设备，Steam/系统认不到手柄。
  # 核心原因：内核未加载 hid-playstation 驱动（ls /sys/bus/hid/drivers/ 中缺少 playstation）。
  #
  # 【应急 & 排查命令（如以后重启又变白灯，直接按顺序敲这 4 行）】：
  #   1. 看 drivers 里有没有 playstation： ls /sys/bus/hid/drivers/
  #   2. 手动立刻加载并恢复蓝灯：         sudo modprobe -v hid-playstation
  #   3. 查开机加载服务有没有跳过/报错：  journalctl -u systemd-modules-load -b --no-pager
  #   4. 查是否被其他 .nix 文件拉黑了：   grep -rn "playstation" /etc/modprobe.d/ /etc/nixos/
  boot.kernelModules = [
    "led_class_multicolor" # hid-playstation 的前置依赖（PS4/PS5 多彩灯条驱动），提前加载防止依赖卡住
    "hid-playstation"      # 【最核心】PS4 (DualShock 4) / PS5 (DualSense) 官方内核驱动
    "hid_sony"             # PS3 (DualShock 3) 及老款索尼设备
    "hid_nintendo"         # Nintendo Switch Pro / Joy-Con
    "xpad"                 # 有线 Xbox 及兼容第三方手柄
    "hidp"                 # 经典蓝牙内核态 HID 协议层（配合 UserspaceHID = false 使用）
    "uinput"               # Steam Input / 虚拟手柄必需
    "uhid"                 # 用户态 HID 设备支持（UserspaceHID = true 时使用）
  ];

  # ============================================================================
  # 三、全平台手柄权限与增强服务
  # ============================================================================
  hardware.steam-hardware.enable = true; # 极其关键：为 PS4/PS5/Switch/Steam 补全 hidraw 普通用户权限
  hardware.xpadneo.enable = true;        # Xbox One / Series X|S 蓝牙手柄增强驱动（扳机震动/电量/键位修复）
  services.joycond.enable = true;        # Switch Joy-Con 左右合并与 Pro 手柄支持
  # 若使用 Xbox 官方 2.4GHz 无线接收器（非蓝牙），可取消下注释（需允许 unfree）：
  # hardware.xone.enable = true;

  services.udev.packages = [
    pkgs.game-devices-udev-rules         # 覆盖八位堂(8BitDo)、罗技、飞智、盖世小鸡等第三方手柄权限
  ];

  # ============================================================================
  # 四、BlueZ 蓝牙协议栈与秒连配置
  # ============================================================================
  # 【关于“蓝牙 2~3 秒按 PS 键自动回连”的关键条件】：
  #   1. 必须先在 bluetoothctl 中把设备设为信任： bluetoothctl trust <手柄MAC>
  #   2. 配对建议走完整流程：remove -> scan on -> pair -> trust -> connect
  #   3. 若发现重连后又变白灯无响应：
  #      检查 /etc/bluetooth/input.conf 中 UserspaceHID 状态；
  #      当前这套配置已验证 UserspaceHID = false + hid-playstation 可正常亮蓝灯。
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    # 注：pkgs.bluez 已默认包含 sixaxis 等全部插件，无需再写已弃用的 pkgs.bluezFull

    settings = {
      General = {
        Experimental = true;            # 开启电量显示等现代特性
        ControllerMode = "dual";        # 同时支持传统蓝牙(PS4/Switch)与 BLE 低功耗蓝牙(Xbox Series/新款8BitDo)
        # 必须为 false：联发科 MT7925 开启 FastConnectable 易触发 ACL handle 丢失导致芯片重启
        FastConnectable = false;
        Privacy = "device";             # 修复 BLE 手柄地址解析导致的无法自动回连
        # JustWorksRepairing = "always";  # 允许已配对手柄无缝重连，避免 Xbox 等进入断连死循环
        JustWorksRepairing = "confirm";
        # Class = "0x000100";             # 声明为桌面工作站类型，提高手柄兼容度
        Class = "0x1c0104";
      };

      LE = {
        MinConnectionInterval = 7;      # 8.75ms 低延迟轮询（提升 BLE 手柄响应并加速回连）
        MaxConnectionInterval = 9;      # 11.25ms
        ConnectionLatency = 0;
      };

      Policy = {
        AutoEnable = true;              # 开机自动开启蓝牙适配器
        ReconnectAttempts = 7;          # 链路意外中断后自动重连次数
        ReconnectIntervals = "1,1,2,4,8,16,32"; # 前两次每隔 1 秒立刻尝试重连
      };
    };

    input = {
      General = {
        # 强制覆盖其他模块（如 config.nix）可能冲突的设置，交由内核 hidp + hid-playstation 接管
        UserspaceHID = lib.mkForce false;
        ClassicBondedOnly = lib.mkForce false;
      };
    };
  };
}
