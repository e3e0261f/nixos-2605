# /etc/nixos/modules/git.nix
{ pkgs, ... }:

{
  # 1. 全系統 SSH 客戶端設定：強制指定私鑰並走 443 埠穿透網路限制
  programs.ssh.extraConfig = ''
    Host github.com
      HostName ://github.com
      Port 443
      User git
      IdentityFile ~/.ssh/id_ed25519
      IdentitiesOnly yes
      ServerAliveInterval 60
  '';

  # 2. 全系統 Git 設定 (/etc/gitconfig)：任何 HTTPS GitHub 網址全部自動轉為 SSH
  programs.git = {
    enable = true;

    config = {
      user = {
        name = "Rhys";
        email = "e3e0261f@pm.me";
      };

      init.defaultBranch = "main";

      url."git@github.com:" = {
        insteadOf = [
          "https://github.com"
          "http://github.com"
        ];
      };
    };
  };
}
