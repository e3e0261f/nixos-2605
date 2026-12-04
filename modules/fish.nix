{ pkgs, ... }:

{
  # 1. Enable Fish shell system-wide and initialize Starship
  programs.fish = {
    enable = true;
    interactiveShellInit = ''
      ${pkgs.starship}/bin/starship init fish | source
    '';
  };

  # 2. Define your custom smart 'cd' function globally for Fish
  environment.etc."fish/functions/cd.fish".text = ''
    function cd --description "智能 cd：如果目標是檔案，自動進入其所在目錄"
        if test (count $argv) -eq 0
            builtin cd ~
            return
        end

        set -l target $argv[1]
        set target (string replace -r '^~' "$HOME" $target)

        if test -f "$target"
            builtin cd (path dirname "$target")
        else
            builtin cd $argv
        end
    end
  '';

  # 3. Install Starship and configure it via STARSHIP_CONFIG in /etc/xdg/
  environment.systemPackages = with pkgs; [
    starship
  ];

  environment.sessionVariables = {
    STARSHIP_CONFIG = "/etc/xdg/starship.toml";
  };

  environment.etc."xdg/starship.toml".text = ''
    [directory]
    truncation_length = 0
    fish_style_pwd_dir_length = 0
  '';
}
