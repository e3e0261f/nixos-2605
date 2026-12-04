# /etc/nixos/modules/a.nix
{ pkgs, ... }:

let
  a-src = pkgs.fetchFromGitHub {
    owner = "e3e0261f";
    repo = "a";
    # 預設分支名稱為 GAi-a
    rev = "GAi-a";
    # 第一次執行 nix-save 會報錯並顯示正確的 sha256，貼上替換即可
    hash = "sha256-y800ZM37MmJyf6imaPInjNByDhHxDK0MNMggIbyqyWQ=";
  };

  # 直接呼叫倉庫內的 default.nix 進行編譯打包
  a-pkg = pkgs.callPackage "${a-src}/default.nix" { };
in
{
  # 1. 將編譯好的 `a` 執行檔安裝到全系統 PATH
  environment.systemPackages = [
    a-pkg
  ];

  # 2. 自動註冊倉庫內的 Fish 函數（如果 default.nix 沒有自動安裝 fish 函數）
  environment.etc."fish/functions/a.fish" = {
    source = "${a-src}/.config/fish/functions/a.fish";
  };
}
