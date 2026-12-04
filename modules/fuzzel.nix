{ pkgs, ... }:

{
  # 1. Install fuzzel (and foot terminal if used) system-wide
  environment.systemPackages = with pkgs; [
    fuzzel
    foot
  ];

  # 2. Place fuzzel.ini in /etc/xdg/fuzzel/fuzzel.ini
  environment.etc."xdg/fuzzel/fuzzel.ini".text = ''
    [main]
    terminal=${pkgs.foot}/bin/foot
    font=FiraCode Nerd Font:size=12
    anchor=center
    width=40
    lines=8
    horizontal-pad=20
    vertical-pad=20
    placeholder=搜索应用...

    [colors]
    background=2E3440FF
    text=D8DEE9FF
    match=88C0D0FF
    selection=4C566AFF
    selection-text=ECEFF4FF
    border=88C0D0FF

    [border]
    width=2
    radius=10
  '';
}
