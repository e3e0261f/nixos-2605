# /etc/nixos/modules/kitty.nix
{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    kitty
  ];

  # ⭐️ 關鍵：告訴 Kitty 去 /etc/xdg/kitty 讀取設定檔
  environment.sessionVariables = {
    KITTY_CONFIG_DIRECTORY = "/etc/xdg/kitty";
  };

  environment.etc."xdg/kitty/kitty.conf".text = ''
    # 1. 字體設定（主字體用 Sarasa Mono TC，所有 Nerd Fonts v3 圖示強制交給 Symbols Nerd Font Mono）
    font_family Sarasa Mono TC
    font_size 16
    symbol_map U+23FB-U+23FE,U+2665,U+26A1,U+2B58,U+E000-U+E00A,U+E0A0-U+E0C8,U+E0CA,U+E0CC-U+E0D7,U+E200-U+E2A9,U+E300-U+E3E3,U+E5FA-U+E6B7,U+E700-U+E8EF,U+EA60-U+EC1E,U+ED00-U+EFCE,U+F000-U+F2FF,U+F300-U+F375,U+F400-U+F533,U+F0001-U+F1AF0 Symbols Nerd Font Mono

    # 2. 視窗與外觀設定
    confirm_os_window_close 0
    background_opacity 0.65
    window_padding_width 10
    open_url_with google-chrome-stable

    # 3. 滑鼠選中即自動複製到剪貼簿
    copy_on_select clipboard
    strip_trailing_spaces smart

    # 4. 快捷鍵綁定
    map ctrl+shift+c no_op
    map ctrl+shift+v paste_from_clipboard
  '';
}
