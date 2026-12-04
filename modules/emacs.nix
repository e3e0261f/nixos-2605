{ pkgs, lib, ... }:

let
  username = "rhys";

  # 1. 使用標準 nixpkgs 預裝所有 Elisp 套件 (取代 emacsWithPackagesFromUsePackage)
  myEmacs = (pkgs.emacsPackagesFor pkgs.emacs-pgtk).emacsWithPackages (epkgs: with epkgs; [
    use-package
    meow
    magit
    lsp-mode
    treesit-auto
    git-gutter
  ]);

  # 2. 將 extraConfig 與 init.el 合併為完整的 init.el
  emacsInitEl = pkgs.writeText "init.el" ''
    ;;; === 縮排與基礎設定 (原 extraConfig + init.el) ===
    (setq-default indent-tabs-mode nil
                  tab-width 2)

    (setq user-full-name "Rhys"
          user-mail-address "e3e0261f@pm.me"
          inhibit-startup-screen t
          ring-bell-function #'ignore
          visible-bell nil
          column-number-mode t
          show-paren-mode t
          electric-pair-mode t
          delete-selection-mode t
          global-display-line-numbers-mode t
          sentence-end-double-space nil)

    (require 'use-package)

    ;; === Meow 配置（Helix/Kakoune 手感）===
    (use-package meow
      :init (meow-global-mode 1)
      :config
      (setq meow-use-clipboard t
            meow-cheatsheet-layout meow-cheatsheet-layout-qwerty
            meow-normal-state-cursor 'box
            meow-insert-state-cursor 'hollow
            meow-motion-state-cursor 'hollow)
      (meow-motion-state-register ?n ?e ?i ?j ?k ?l)
      (define-key meow-insert-state-key (kbd "<escape>") 'meow-normal-state)
      (meow-define-keys 'insert state '(("," . meow-prev)
                                         ("." . meow-next)
                                         ("h" . meow-left)
                                         ("j" . meow-next)
                                         ("k" . meow-prev)
                                         ("l" . meow-right)
                                         (";" . meow-left)
                                         ("'" . meow-right)
                                         ("n" . meow-next)
                                         ("e" . meow-next)
                                         ("i" . meow-prev)
                                         ("j" . meow-prev)
                                         ("k" . meow-next)
                                         ("l" . meow-next)))
      (meow-define-keys 'normal '(("?" . meow-cheatsheet)))
      (add-hook 'meow-normal-state-entry-hook #'meow--self-insert-reset))

    ;; === Magit 配置 ===
    (use-package magit
      :bind (("C-x g" . magit-status)
             ("C-x G" . magit-dispatch)
             ("C-c g" . magit-file-dispatch))
      :config
      (setq magit-auto-revert-mode t
            magit-display-buffer-function #'magit-display-buffer-same-window-except-diff-v1
            magit-save-repository-buffers 'dontask))

    ;; === 可選擴展 ===
    (use-package lsp-mode
      :commands lsp
      :hook ((prog-mode . lsp-deferred))
      :config (setq lsp-completion-provider :none))

    (use-package treesit-auto
      :config (global-treesit-auto-mode))

    (use-package git-gutter
      :config (global-git-gutter-mode))
  '';
in
{
  # 3. 全系統安裝 Emacs 套件 (取代 programs.emacs)
  environment.systemPackages = [
    myEmacs
  ];

  # 4. 自動將 init.el 部署到 /home/rhys/.config/emacs/init.el (取代 home.file)
  system.activationScripts.setupEmacsRhys = lib.stringAfter [ "users" ] ''
    EMACS_DIR="/home/${username}/.config/emacs"
    mkdir -p "$EMACS_DIR"
    cp -f --no-preserve=mode "${emacsInitEl}" "$EMACS_DIR/init.el"
    chown -R ${username}:users "$EMACS_DIR"
  '';
}
