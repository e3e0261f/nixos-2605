# /etc/nixos/modules/helix.nix
{ pkgs, lib, ... }:

let
  extraPackages = with pkgs; [
    ripgrep
    fd
    wl-clipboard
    lldb

    # HX 編輯器支援
    nil nixfmt taplo
    bash-language-server shellcheck
    lua-language-server marksman
    yaml-language-server
    rust-analyzer pyright
    gopls clang-tools
  ];

  tomlFormat = pkgs.formats.toml { };
  helixConfig = tomlFormat.generate "helix-config.toml" {
    theme = "tokyonight";

    editor = {
      line-number = "relative";
      cursorline = true;
      color-modes = true;
      bufferline = "multiple";
      soft-wrap.enable = true;
      soft-wrap.wrap-at-text-width = false;

      cursor-shape = {
        insert = "bar";
        normal = "block";
        select = "underline";
      };

      lsp = {
        display-inlay-hints = true;
        display-messages = true;
      };

      gutters = {
        layout = [ "diff" "diagnostics" "line-numbers" "spacer" ];
      };

      statusline = {
        left = [ "mode" "spinner" "file-name" "read-only-indicator" "file-modification-indicator" ];
        right = [ "diagnostics" "selections" "position" "file-encoding" "version-control" ];
      };
    };

    keys.normal = {
      "C-z" = "no_op";                       # ★ 新增：禁用 Ctrl+Z，徹底防止冷凍背景程式導致卡死
      "C-S-c" = "yank_joined_to_clipboard";
      "C-s" = ":w";
      "y" = "yank_joined_to_clipboard";
      "p" = "paste_clipboard_after";
      "P" = "paste_clipboard_before";
      "C-c" = "toggle_comments";

      space = {
        space = "file_picker";
        w = ":w";
        z = ":x";
        x = ":q!";
      };
    };

    keys.select = {
      "C-S-c" = "yank_joined_to_clipboard";
    };
  };

  helixWrapped = pkgs.symlinkJoin {
    name = "helix-wrapped";
    paths = [ pkgs.helix ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/hx \
        --add-flags "-c ${helixConfig}" \
        --suffix PATH : ${lib.makeBinPath extraPackages} \
        --set CARGO_HOME "/tmp/hx-cargo-home" \
        --set CARGO_TARGET_DIR "/tmp/hx-cargo-target"
    '';
    # ★ 上面兩行 --set 讓 hx 的背景檢查改用 /tmp 獨立空間，絕對不再跟終端機搶 package cache 鎖！
    inherit (pkgs.helix) meta;
  };
in
{
  environment.systemPackages = [ helixWrapped ];
}
