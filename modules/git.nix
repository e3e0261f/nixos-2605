# /etc/nixos/modules/git.nix
{ pkgs, ... }:

{
  programs.ssh.extraConfig = ''
    Host github.com
      HostName ssh.github.com
      Port 443
      User git
      IdentityFile ~/.ssh/id_ed25519
      IdentitiesOnly yes
      ServerAliveInterval 60
  '';

  programs.git = {
    enable = true;

    config = {
      user = {
        name = "Rhys";
        email = "e3e0261f@pm.me";
      };

      init.defaultBranch = "main";

      # 必須完整寫出 https://github.com（包含 :// 與結尾斜線）
      url."git@github.com:" = {
        insteadOf = [
          "https://github.com/"
          "http://github.com/"
        ];
      };
    };
  };
}
