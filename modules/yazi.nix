# /etc/nixos/modules/yazi.nix
{ pkgs, ... }:

let
  imageViewer = pkgs.imv;
  tomlFormat = pkgs.formats.toml {};

  # 1. 將 settings 編譯為標準 yazi.toml
  yaziToml = tomlFormat.generate "yazi.toml" {
    manager = {
      show_hidden = true;
      sort_by = "natural";
      sort_dir_first = true;
      linemode = "size";
    };
    opener = {
      edit = [{ run = ''hx "$@"''; block = true; desc = "Helix"; }];
      image = [{ run = ''${imageViewer}/bin/${imageViewer.meta.mainProgram or imageViewer.pname} "$@"''; orphan = true; desc = "View Image"; }];
    };
    open = {
      prepend_rules = [
        { mime = "image/*"; use = "image"; }
        { mime = "text/*"; use = "edit"; }
        { url = "*.nix"; use = "edit"; }
        { url = "*.lua"; use = "edit"; }
        { url = "*.toml"; use = "edit"; }
        { url = "*.rs"; use = "edit"; }
        { url = "*.json"; use = "edit"; }
        { url = "*.md"; use = "edit"; }
        { url = "*.sh"; use = "edit"; }
        { url = "*.fish"; use = "edit"; }
      ];
    };
  };

  # 2. 將 keymap 編譯為標準 keymap.toml
  keymapToml = tomlFormat.generate "keymap.toml" {
    manager = {
      prepend_keymap = [
        {
          on = [ "c" "a" ];
          run = ''shell 'copyfile "$@"' --confirm'';
          desc = "Copy file (via copyfile/cf)";
        }
        { on = [ "g" "D" ]; run = "cd ~/DOwn"; desc = "Go to ~/DOwn"; }
        { on = [ "g" "n" ]; run = "cd /etc/nixos"; desc = "Go to /etc/nixos"; }
        { on = [ "g" "m" ]; run = "cd /etc/nixos/modules"; desc = "Go to /etc/nixos/modules"; }
        { on = [ "Y" ]; run = ''shell 'copyfile "$@"' --confirm''; desc = "Copy via copyfile"; }
      ];
    };
  };
in
{
  # 3. 安裝 Yazi 與預覽依賴套件 (取代 home.packages)
  environment.systemPackages = with pkgs; [
    yazi
    imageViewer
    file
    imagemagick
    ffmpegthumbnailer
    unar
    poppler-utils
    jq
    chafa
  ];

  # 4. 放置設定檔至 /etc/xdg/yazi/ 並指定 YAZI_CONFIG_HOME
  environment.etc."xdg/yazi/yazi.toml".source = yaziToml;
  environment.etc."xdg/yazi/keymap.toml".source = keymapToml;

  environment.sessionVariables = {
    YAZI_CONFIG_HOME = "/etc/xdg/yazi";
    EDITOR = "hx";
    VISUAL = "hx";
  };

  # 5. 全系統 Fish 函數 y (持久化記憶上次目錄，取代 programs.fish.functions.y)
  environment.etc."fish/functions/y.fish".text = ''
    function y --description "Yazi 檔案管理器（自動記憶最後目錄並同步切換）"
      set -l state_dir "$HOME/.local/state/yazi"
      set -l last_file "$state_dir/last-cwd"
      command mkdir -p "$state_dir"

      set -l target_args $argv
      if test (count $argv) -eq 0 -a -f "$last_file"
        set -l saved_cwd (command cat "$last_file" 2>/dev/null)
        if test -n "$saved_cwd" -a -d "$saved_cwd"
          set target_args "$saved_cwd"
        end
      end

      set -l tmp (command mktemp -t "yazi-cwd.XXXXXX")
      command yazi $target_args --cwd-file="$tmp"

      if test -f "$tmp"
        set -l exit_cwd (command cat "$tmp" 2>/dev/null)
        command rm -f "$tmp"
        if test -n "$exit_cwd" -a -d "$exit_cwd"
          echo "$exit_cwd" > "$last_file"
          if test "$exit_cwd" != "$PWD"
            builtin cd -- "$exit_cwd"
          end
        end
      end
    end
  '';
}
