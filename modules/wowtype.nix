{ pkgs, lib, ... }:

let
  username = "rhys";

  # 无 Flake 拉取 WowType 官方推荐的 release 分支（最新正式版）
  # 若想完全锁定版本，可把 URL 换成具体 tag，例如：
  # https://github.com/Gloridust/WowType/archive/refs/tags/v0.7.18.tar.gz
  # 并通过 `nix-prefetch-url --unpack <URL>` 算出 hash 后加上 sha256 = "...";
  wowtypeSrc = builtins.fetchTarball {
    url = "https://github.com/Gloridust/WowType/archive/refs/heads/release.tar.gz";
  };

  wowtype = pkgs.callPackage "${wowtypeSrc}/nix/package.nix" { };

  classicUiConf = pkgs.writeText "classicui.conf" ''
    Font="Noto Sans CJK TC 18"
    MenuFont="Noto Sans CJK TC 16"
    TrayFont="Noto Sans CJK TC 14"
    Vertical Candidate List=False
    Theme=Nord-Dark
    PerScreenDPI=True
  '';

  # 输入法顺序：1. 英文 (us) -> 2. WowType 主力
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

  fcitx5Config = pkgs.writeText "config" ''
    [Behavior]
    ShareInputState=No

    [Hotkey]
    EnumerateWithTriggerKeys=True
    EnumerateSkipFirst=False

    [Hotkey/TriggerKeys]
    0=Alt+space
  '';

  # WowType 核心设置（注意：开关和枚举值严格区分大小写！）
  wowtypeConf = pkgs.writeText "wowtype.conf" ''
    # 输入方案：Shuangpin（双拼）+ Xiaohe（小鹤，首字母必须大写）
    InputScheme=Shuangpin
    ShuangpinScheme=Xiaohe
    # 设为 True 可在编辑区直接显示双拼按键，False 则展开显示全拼
    ShuangpinShowKeys=False

    # 候选框：横排、每页 5 个
    CandidateLayout=Horizontal
    PageSize=5

    # 容错纠错（按错相邻键/多按漏按也能识别）
    TypoCorrection=True

    # 繁体输出（False=简体，True=通用繁体 s2t；也可在设置界面随时切换）
    Traditional=False

    # 单按 Shift 切中英文：Left（只用左 Shift）/ Both / Off（仅用 Alt+space 切输入法）
    ShiftToggle=Left

    # 标点与小工具
    PunctuationStyle=Fullwidth
    DateTime=True
    Calculator=True

    # 离线语音（按住右 Alt 说话；不需要的话改成 False）
    Voice=True
  '';
in
{
  fonts.packages = with pkgs; [
    noto-fonts-cjk-sans
  ];

  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5 = {
      waylandFrontend = true;
      addons = with pkgs; [
        wowtype
        fcitx5-gtk
        fcitx5-nord # 补上 Nord-Dark 主题包，确保你的 Theme=Nord-Dark 生效
        # 如果有 XWayland 下的 Qt6 应用无法输入，可取消下面这行注释：
        # kdePackages.fcitx5-qt
      ];
    };
  };

  # 放进系统包以提供 wowtype-config 图形设置窗口和 wowtype-check 自检工具
  # （切记：依然不要把 fcitx5 本身放进 systemPackages）
  environment.systemPackages = [
    wowtype
  ];

  # Wayland 下开启了 waylandFrontend = true 时，只保留 XMODIFIERS 给 XWayland 应用即可
  # 去掉 QT_IM_MODULE=fcitx 可避免 Wayland 下 Qt/Electron 应用候选框拖影或样式异常
  environment.sessionVariables = {
    XMODIFIERS = "@im=fcitx";
  };

  system.activationScripts.setupWowTypeRhys = lib.stringAfter [ "users" ] ''
    USER_HOME="/home/${username}"
    FCITX_CONF="$USER_HOME/.config/fcitx5"
    WOW_MARKER="$FCITX_CONF/conf/.wowtype-conf-src"

    mkdir -p "$FCITX_CONF/conf"

    cp -f --no-preserve=mode "${classicUiConf}" "$FCITX_CONF/conf/classicui.conf"
    cp -f --no-preserve=mode "${fcitx5Profile}" "$FCITX_CONF/profile"
    cp -f --no-preserve=mode "${fcitx5Config}" "$FCITX_CONF/config"

    # 用 marker 同步 wowtype.conf：
    # 只有在你修改 Nix 里的 wowtypeConf 时才覆盖；平时在 wowtype-config 图形界面里微调的设置会被保留
    if [ ! -f "$WOW_MARKER" ] || [ "$(cat "$WOW_MARKER")" != "${wowtypeConf}" ]; then
      cp -f --no-preserve=mode "${wowtypeConf}" "$FCITX_CONF/conf/wowtype.conf"
      printf '%s' "${wowtypeConf}" > "$WOW_MARKER"
    fi

    chown -R ${username}:users "$USER_HOME/.config/fcitx5"
  '';
}
