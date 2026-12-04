{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    btop
    zellij
    magic-wormhole-rs
    yazi
    aria2
    axel
    wl-clipboard
  ];

  environment.etc."xdg/btop/btop.conf".text = ''
    color_theme = "tokyo-night"
    vim_keys = True
    update_ms = 300
  '';
}
