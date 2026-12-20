{ config, pkgs, lib, ... }:

let
  username = "rhys";

  # ⭐️ 使用标准的 fetchFromGitHub 固定版本与 Hash
  # 彻底避免每次 rebuild 时重复向 GitHub 检查缓存，极大加快构建速度
  wowtypeSrc = pkgs.fetchFromGitHub {
    owner = "Gloridust";
    repo = "WowType";
    # 锁定推荐的稳定分支 release，或固定具体的 release tag（如 "v0.7.18"）
    rev = "release";
    hash = "sha256-tFCSpj03iHFCAVUCjcz2VqUbjQ79+PAoohwUJnFSkJQ="; # 如果提示 hash 不匹配，填入提示给出的真实 hash 即可
  };

  # 编译打包 WowType
  wowtype = pkgs.callPackage "${wowtypeSrc}/nix/package.nix" { };

  # ⭐️ 界面配置：Nord-Dark 皮肤 + 台湾正体思源黑体
  classicUiConf = pkgs.writeText "classicui.conf" ''
    Font="Noto Sans CJK TC 18"
    MenuFont="Noto Sans CJK TC 16"
    TrayFont="Noto Sans CJK TC 14"
    Vertical Candidate List=False
    Theme=Nord-Dark
    PerScreenDPI=True
  '';

  # ⭐️ Fcitx5 输入法顺序：1. 美式英语 -> 2. WowType
  fcitx5Profile = pkgs.writeText "profile" ''
    [Groups/0]
    Name=Default
    Default Layout=us
    DefaultIM=wowtype

    [Groups/0/Items/0]
    Name=keyboard-us
    Layout=

    [Groups/0/Items/1]
    Name=wowtype
    Layout=

    [GroupOrder]
    0=Default
  '';

  # 全局快捷键：Alt+Space 唤起与切换
  fcitx5Config = pkgs.writeText "config" ''
    [Behavior]
    ShareInputState=No

    [Hotkey]
    EnumerateWithTriggerKeys=True
    EnumerateSkipFirst=False

    [Hotkey/TriggerKeys]
    0=Alt+space
  '';

  # ⭐️ WowType 专属配置（小鹤双拼 + 5候选 + 智能纠错 + 离线语音）
  wowtypeConf = pkgs.writeText "wowtype.conf" ''
    InputScheme=Shuangpin
    ShuangpinScheme=Xiaohe
    ShuangpinShowKeys=False

    CandidateLayout=Horizontal
    PageSize=5
    TypoCorrection=True

    Traditional=False
    ShiftToggle=Left

    # PunctuationStyle=Fullwidth
    PunctuationStyle=Halfwidth
    DateTime=True
    Calculator=True
    Voice=True
  '';

in
{
  # 确保中文字体可用
  fonts.packages = with pkgs; [
    noto-fonts-cjk-sans
  ];

  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5 = {
      waylandFrontend = true;
      addons = with pkgs; [
        wowtype            # 核心引擎
        fcitx5-gtk         # GTK 应用支持
        kdePackages.fcitx5-qt # ⭐️ Qt6/Qt5 应用支持（彻底解决 Telegram/OBS 等软件打不了字的问题）
        fcitx5-nord        # Nord 主题包
      ];
    };
  };

  # 导出图形设置窗口与诊断命令
  environment.systemPackages = [
    wowtype
  ];

  # Wayland 环境标准输入法变量
  environment.sessionVariables = {
    XMODIFIERS = "@im=fcitx";
    # 告诉 SDL/游戏 引擎使用 fcitx
    SDL_IM_MODULE = "fcitx";
  };

  # ⭐️ 优化的部署脚本：加装“智能防覆写保护”
  system.activationScripts.setupWowTypeRhys = lib.stringAfter [ "users" ] ''
    USER_HOME="/home/${username}"
    FCITX_CONF="$USER_HOME/.config/fcitx5"
    MARKER_DIR="$FCITX_CONF/.nix-markers"

    mkdir -p "$FCITX_CONF/conf" "$MARKER_DIR"

    # 1. 只有当 Nix 里的 UI / 快捷键配置有实际变更时，才更新写入
    if [ ! -f "$MARKER_DIR/classicui" ] || [ "$(cat "$MARKER_DIR/classicui")" != "${classicUiConf}" ]; then
      cp -f --no-preserve=mode "${classicUiConf}" "$FCITX_CONF/conf/classicui.conf"
      printf '%s' "${classicUiConf}" > "$MARKER_DIR/classicui"
    fi

    if [ ! -f "$MARKER_DIR/config" ] || [ "$(cat "$MARKER_DIR/config")" != "${fcitx5Config}" ]; then
      cp -f --no-preserve=mode "${fcitx5Config}" "$FCITX_CONF/config"
      printf '%s' "${fcitx5Config}" > "$MARKER_DIR/config"
    fi

    # 2. profile 智能写入：如果文件不存在，或者显式变更，才初始化；避免覆盖用户在 GUI 临时调的顺序
    if [ ! -f "$FCITX_CONF/profile" ] || [ ! -f "$MARKER_DIR/profile" ] || [ "$(cat "$MARKER_DIR/profile")" != "${fcitx5Profile}" ]; then
      cp -f --no-preserve=mode "${fcitx5Profile}" "$FCITX_CONF/profile"
      printf '%s' "${fcitx5Profile}" > "$MARKER_DIR/profile"
    fi

    # 3. WowType 核心参数配置（带 Marker 保护，平时在 wowtype-config 图形界面的微调不会丢失）
    if [ ! -f "$MARKER_DIR/wowtype" ] || [ "$(cat "$MARKER_DIR/wowtype")" != "${wowtypeConf}" ]; then
      cp -f --no-preserve=mode "${wowtypeConf}" "$FCITX_CONF/conf/wowtype.conf"
      printf '%s' "${wowtypeConf}" > "$MARKER_DIR/wowtype"
    fi

    # 保证权限归属普通用户
    chown -R ${username}:users "$FCITX_CONF"
  '';
}
