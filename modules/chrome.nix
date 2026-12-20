# /etc/nixos/modules/chrome.nix
{ pkgs, lib, ... }:

{
  # 強制關閉 NixOS 的 Chromium 政策模組，避免產生 /etc/opt/chrome/policies 導致變成「由貴機構管理」
  programs.chromium.enable = lib.mkForce false;

  environment.systemPackages = [
    (pkgs.google-chrome.override {
      commandLineArgs = [
        "--ozone-platform-hint=auto"
        "--enable-wayland-ime"
        "--enable-features=WaylandWindowDecorations,AiModeOmniboxEntryPoint,AllowAiModeMatches"
      ];
    })
  ];
}
