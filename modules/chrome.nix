# /etc/nixos/modules/chrome.nix
{ pkgs, ... }:

{
  environment.systemPackages = [
    (pkgs.google-chrome.override {
      commandLineArgs = [
        "--ozone-platform-hint=auto"
        "--enable-features=WaylandWindowDecorations"
      ];
    })
  ];
}
