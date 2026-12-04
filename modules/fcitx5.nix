{ pkgs, lib, ... }:

let
  username = "rhys";

  rime-frost-src = pkgs.fetchFromGitHub {
    owner = "gaboolic";
    repo = "rime-frost";
    rev = "master";
    hash = "sha256-xgOTIbepRab/YbW1KZpmMJtOKN4CPOhc1ENe/HwhZIs=";
  };

  # Store your custom YAML & Fcitx5 configs cleanly in the Nix store
  defaultCustomYaml = pkgs.writeText "default.custom.yaml" ''
    patch:
      schema_list:
        - schema: rime_frost_double_pinyin_flypy
        - schema: rime_frost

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

  fcitx5Profile = pkgs.writeText "profile" ''
    [Groups/0]
    Name=Default
    Default Layout=us
    DefaultIM=keyboard-us

    [Groups/0/Items/0]
    Name=keyboard-us
    Layout=

    [Groups/0/Items/1]
    Name=rime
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
    # 1=F13
  '';
in
{
  # 1. System-wide CJK fonts & Fcitx5 setup
  fonts.packages = with pkgs; [
    noto-fonts-cjk-sans
  ];

  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5.waylandFrontend = true;
    fcitx5.addons = with pkgs; [
      fcitx5-rime
      fcitx5-gtk
    ];
  };

  # 2. Session environment variables (replaces home.sessionVariables)
  environment.sessionVariables = {
    XMODIFIERS = "@im=fcitx";
    QT_IM_MODULE = "fcitx";
    SDL_IM_MODULE = "fcitx";
  };

  # 3. Activation script to deploy rime-frost and config files for user 'rhys'
  system.activationScripts.setupRimeRhys = lib.stringAfter [ "users" ] ''
    USER_HOME="/home/${username}"
    RIME_DIR="$USER_HOME/.local/share/fcitx5/rime"
    FCITX_CONF="$USER_HOME/.config/fcitx5"
    MARKER="$RIME_DIR/.rime-frost-src"

    mkdir -p "$RIME_DIR" "$FCITX_CONF/conf"

    # Incremental rime-frost dictionary deployment
    if [ ! -f "$MARKER" ] || [ "$(cat "$MARKER")" != "${rime-frost-src}" ]; then
      cp -rfL --no-preserve=mode "${rime-frost-src}/"* "$RIME_DIR/"
      rm -rf "$RIME_DIR/README.md" "$RIME_DIR/build"
      printf '%s' "${rime-frost-src}" > "$MARKER"
    fi

    # Update custom YAML files and wipe build cache if changed
    if ! cmp -s "${defaultCustomYaml}" "$RIME_DIR/default.custom.yaml"; then
      cp -f --no-preserve=mode "${defaultCustomYaml}" "$RIME_DIR/default.custom.yaml"
      rm -rf "$RIME_DIR/build"
    fi

    if ! cmp -s "${flypyCustomYaml}" "$RIME_DIR/rime_frost_double_pinyin_flypy.custom.yaml"; then
      cp -f --no-preserve=mode "${flypyCustomYaml}" "$RIME_DIR/rime_frost_double_pinyin_flypy.custom.yaml"
      rm -rf "$RIME_DIR/build"
    fi

    # Deploy Fcitx5 UI, profile, and hotkey configs
    cp -f --no-preserve=mode "${classicUiConf}" "$FCITX_CONF/conf/classicui.conf"
    cp -f --no-preserve=mode "${fcitx5Profile}" "$FCITX_CONF/profile"
    cp -f --no-preserve=mode "${fcitx5Config}" "$FCITX_CONF/config"

    # Ensure user 'rhys' owns all files (since activationScripts run as root)
    chown -R ${username}:users "$USER_HOME/.local/share/fcitx5" "$USER_HOME/.config/fcitx5"
  '';
}
