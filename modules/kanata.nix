{ config, pkgs, lib, ... }:

{
  boot.kernelModules = [ "uinput" ];
  hardware.uinput.enable = true;
 # 确保 kanata 服务拥有完整的 uinput 与 input 权限
  users.groups.uinput = { };
  systemd.services.kanata-global-ad.serviceConfig = {
    SupplementaryGroups = [ "input" "uinput" ];
  };

  services.kanata = {
    enable = true;
    keyboards = {
      global-ad = {
        extraDefCfg = "process-unmapped-keys yes";
        config = ''
          (defsrc
            a d
          )

          (defvirtualkeys
            va a
            vd d
            la (layer-while-held a-down)
            ld (layer-while-held d-down)
          )

          (defalias
            a_base (multi (on-press press-vkey va) (on-press press-vkey la) (on-release release-vkey va) (on-release release-vkey la))
            d_base (multi (on-press press-vkey vd) (on-press press-vkey ld) (on-release release-vkey vd) (on-release release-vkey ld))

            d_over_a (multi (on-press release-vkey va) (on-press press-vkey vd) (on-release release-vkey vd) (on-release press-vkey va))
            a_over_d (multi (on-press release-vkey vd) (on-press press-vkey va) (on-release release-vkey va) (on-release press-vkey vd))
          )

          (deflayer base   @a_base   @d_base)
          (deflayer a-down @a_base   @d_over_a)
          (deflayer d-down @a_over_d @d_base)
        '';
      };
    };
  };
}
