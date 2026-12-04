{ pkgs, ... }:

{
  services.keyd = {
    enable = true;
    keyboards = {
      default = {
        ids = [ "*" ];
        settings = {
          main = {
            capslock = "f13";
          };

          # ⭐️ 3. 核心层：按住这个键（Insert / 原Caps）时的所有动作
          ins_mod = {
            space = "enter";
            w = "up";
            a = "left";
            s = "down";
            d = "right";
            h = "left";
            j = "down";
            k = "up";
            l = "right";
          };

        };
      };
    };
  };
}
