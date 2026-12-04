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
    # 1. 字體設定
    font_family SFMono Nerd Font
    font_size 16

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
