{ pkgs, ... }:

{
  programs.ssh.extraConfig = ''
    Host github.com
      HostName ://github.com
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

      # 徹底根絕 HTTPS 帳號密碼彈窗：所有 GitHub 讀寫全部強制轉為 SSH
      url."git@github.com:" = {
        insteadOf = [
          "https://github.com"
          "http://github.com"
        ];
      };
    };
  };
}
