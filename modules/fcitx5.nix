{ pkgs, lib, ... }:

let
  username = "rhys";

  rime-frost-src = pkgs.fetchFromGitHub {
    owner = "gaboolic";
    repo = "rime-frost";
    rev = "master";
    hash = "sha256-xgOTIbepRab/YbW1KZpmMJtOKN4CPOhc1ENe/HwhZIs=";
  };

  defaultCustomYaml = pkgs.writeText "default.custom.yaml" ''
    patch:
      schema_list:
        - schema: rime_frost_double_pinyin_flypy
        - schema: rime_frost

      "menu/page_size": 5

      "ascii_composer/good_old_caps_lock": true
      "ascii_composer/switch_key/Caps_Lock": noop
      "ascii_composer/switch_key/Shift_L": commit_code
      "ascii_composer/switch_key/Shift_R": noop

      "punctuator/half_shape/.": "."
      "punctuator/full_shape/.": "."
  '';

  flypyCustomYaml = pkgs.writeText "rime_frost_double_pinyin_flypy.custom.yaml" ''
    patch:
      "switches/@1/reset": 0
      "traditionalize/opencc_config": s2tw.json
  '';

  classicUiConf = pkgs.writeText "classicui.conf" ''
    Font="Noto Sans CJK TC 18"
    MenuFont="Noto Sans CJK TC 16"
    TrayFont="Noto Sans CJK TC 14"
    Vertical Candidate List=False
    Theme=Nord-Dark
    PerScreenDPI=True
  '';

  # ⭐️ 輸入法順序：1. 英文 (us) -> 2. 雙拼主力 (shuangpin) -> 3. Rime 備用
  fcitx5Profile = pkgs.writeText "profile" ''
    [Groups/0]
    Name=Default
    Default Layout=us
    DefaultIM=shuangpin

    [Groups/0/Items/0]
    Name=keyboard-us
    Layout=

    [Groups/0/Items/1]
    Name=shuangpin
    Layout=

    [Groups/0/Items/2]
    Name=rime
    Layout=

    [GroupOrder]
    0=Default
  '';

  # ⭐️ 雙拼設定（完全還原截圖手感：小鶴方案 + 5候選詞 + 英文/符號/拆字/筆畫輔助）
  shuangpinConf = pkgs.writeText "shuangpin.conf" ''
    # 雙拼方案：Xiaohe (小鶴)
    ShuangpinProfile=Xiaohe
    # 顯示目前雙拼模式
    ShowShuangpinMode=True
    # 每頁候選字詞數量
    PageSize=5
    # 顯示英文候選詞
    SpellEnabled=True
    # 顯示符號候選詞
    SymbolsEnabled=True
    # 顯示拆字候選詞
    ChaiziEnabled=True
    # 啟用 Unicode CJK 擴充區 B 之後的更多字符
    ExtBEnabled=True
    # 輸入 h(橫), s(豎), p(撇), n(捺), z(折) 時顯示筆畫候選詞
    StrokeCandidateEnabled=True
  '';

  # ⭐️ 雲端拼音設定（對應截圖中的啟用雲端拼音與候選順序）
  cloudpinyinConf = pkgs.writeText "cloudpinyin.conf" ''
    # 啟用雲端拼音
    ToggleKey=
    MinimumPinyinLength=2
    Backend=Baidu
    Proxy=
    # 雲拼音候選字詞順序 (2 = 第2位)
    CandidateOrder=2
  '';

  fcitx5Config = pkgs.writeText "config" ''
    [Behavior]
    ShareInputState=No

    [Hotkey]
    EnumerateWithTriggerKeys=True
    EnumerateSkipFirst=False

    [Hotkey/TriggerKeys]
    0=Alt+space
    # 1=F13
  '';
in
{
  fonts.packages = with pkgs; [
    noto-fonts-cjk-sans
  ];

  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5.waylandFrontend = true;
    fcitx5.addons = with pkgs; [
      qt6Packages.fcitx5-chinese-addons # ⭐️ 提供穩定的 Shuangpin (小鶴雙拼) 與雲拼音
      fcitx5-rime
      fcitx5-gtk
    ];
  };

  environment.sessionVariables = {
    XMODIFIERS = "@im=fcitx";
    QT_IM_MODULE = "fcitx";
    SDL_IM_MODULE = "fcitx";
  };

  system.activationScripts.setupRimeRhys = lib.stringAfter [ "users" ] ''
    USER_HOME="/home/${username}"
    RIME_DIR="$USER_HOME/.local/share/fcitx5/rime"
    FCITX_CONF="$USER_HOME/.config/fcitx5"
    MARKER="$RIME_DIR/.rime-frost-src"

    mkdir -p "$RIME_DIR" "$FCITX_CONF/conf"

    if [ ! -f "$MARKER" ] || [ "$(cat "$MARKER")" != "${rime-frost-src}" ]; then
      cp -rfL --no-preserve=mode "${rime-frost-src}/"* "$RIME_DIR/"
      rm -rf "$RIME_DIR/README.md" "$RIME_DIR/build"
      printf '%s' "${rime-frost-src}" > "$MARKER"
    fi

    if ! ${pkgs.diffutils}/bin/cmp -s "${defaultCustomYaml}" "$RIME_DIR/default.custom.yaml"; then
      cp -f --no-preserve=mode "${defaultCustomYaml}" "$RIME_DIR/default.custom.yaml"
      rm -rf "$RIME_DIR/build"
    fi

    if ! ${pkgs.diffutils}/bin/cmp -s "${flypyCustomYaml}" "$RIME_DIR/rime_frost_double_pinyin_flypy.custom.yaml"; then
      cp -f --no-preserve=mode "${flypyCustomYaml}" "$RIME_DIR/rime_frost_double_pinyin_flypy.custom.yaml"
      rm -rf "$RIME_DIR/build"
    fi

    # 部署 Fcitx5 介面、輸入法順序與小鶴雙拼設定
    cp -f --no-preserve=mode "${classicUiConf}" "$FCITX_CONF/conf/classicui.conf"
    cp -f --no-preserve=mode "${shuangpinConf}" "$FCITX_CONF/conf/shuangpin.conf"
    cp -f --no-preserve=mode "${cloudpinyinConf}" "$FCITX_CONF/conf/cloudpinyin.conf"
    cp -f --no-preserve=mode "${fcitx5Profile}" "$FCITX_CONF/profile"
    cp -f --no-preserve=mode "${fcitx5Config}" "$FCITX_CONF/config"

    chown -R ${username}:users "$USER_HOME/.local/share/fcitx5" "$USER_HOME/.config/fcitx5"
  '';
}
