# /etc/nixos/modules/git.nix
{ pkgs, ... }:

{
  # ⭐️ 1. 全系統 SSH 客戶端設定：將 GitHub SSH 導向 443 埠
  programs.ssh.extraConfig = ''
    Host github.com
      HostName ://github.com
      Port 443
      User git
      ServerAliveInterval 60
  '';

  # ⭐️ 2. 全系統 Git 設定 (/etc/gitconfig)
  programs.git = {
    enable = true;

    config = {
      user = {
        name = "Rhys";
        email = "e3e0261f@pm.me";
        signingkey = "31C81A9DE1AB870A8EDC3486D7C2DF9FA0283056";
      };

      init.defaultBranch = "main";
      commit.gpgsign = true;

      # 🚀【讀加速】：需要時取消註解即可
      # url."https://gh-proxy.org".insteadOf = "https://github.com";

      # 🔐【寫安全】：觸發 git push 時自動轉為 SSH 走 443 埠
      url."git@github.com:" = {
        pushInsteadOf = [
          "https://github.com"
          "https://gh-proxy.org"
        ];
      };
    };
  };
}
