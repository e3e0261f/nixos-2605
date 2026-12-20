{ config, pkgs, lib, ... }:

let
  unstable = import (builtins.fetchTarball {
    url = "https://mirrors.cernet.edu.cn/nix-channels/nixos-unstable/nixexprs.tar.xz";
    sha256 = "1nxm48dj89igdk4zayx0p2b2g0narhk0028gqjcjaqf99cndr8dx";
  }) {
    config = {
      allowUnfree = config.nixpkgs.config.allowUnfree or pkgs.config.allowUnfree or false;
    };
  };
in
{
  # Hyprland 桌面會話與入口
  services.hypridle.enable = true;
  programs = {
    hyprland.enable = true;
    hyprlock.enable = true;
    hyprland.withUWSM = true;
    hyprland.xwayland.enable = true;
  };

  # 1. 確保 Hyprland 與其專屬 Portal 完整啟用，並明確指定路由順序
  xdg.portal = {
    enable = true;
    configPackages = [ unstable.hyprland ];
    xdgOpenUsePortal = true;
    config.common = {
      default = [ "*" ];
      "org.freedesktop.impl.portal.FileChooser" = [ "xapp" "gtk" ];
    };
    extraPortals = with pkgs; [
      xdg-desktop-portal-hyprland
      xdg-desktop-portal-gtk      # 解決 Chrome 呼叫 Nemo 檔案選擇器
    ];
    config.hyprland.default = [
      "hyprland"
      "gtk"
    ];
  };

  # 2. Place your Lua config files into /etc/xdg/MYHYprLUa/
  # Hyprland/Lua will read from /etc/xdg/ automatically if ~/.config/MYHYprLUa/ doesn't exist
  environment.etc."xdg/MYHYprLUa/default.lua".text = ''
    -- 基礎操作
    mainMod     = "SUPER"
    terminal    = "kitty"
    fileManager = "xdg-open ~"
    browser     = "xdg-open https://"
    menu        = "fuzzel"
    hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd("kitty"))
    hl.bind(mainMod .. " + SPACE", hl.dsp.global("quickshell:inspect_hud"))
    hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.window.close())
    hl.bind(mainMod .. " + SHIFT + DELETE", hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))
    hl.bind(mainMod .. " + SHIFT + CTRL + ALT + DELETE", hl.dsp.exec_cmd("hyprctl reload"))
    require("AUTOSTART")
    require("bindings")
    require("MONITORS")
    require("ENVIRONMENT")
    require("LOOKANDFEEL")
    require("MISC")
    require("INPUT")
    require("WINDOWSANDWORKSPACES")
    require("window_rules")
  '';

  environment.etc."xdg/MYHYprLUa/window_rules.lua".text = ''
    -- 🟢 新增：當工作區只有 1 個平鋪視窗（w[tv1]）或視窗處於最大化狀態（f[1]）時，取消圓角與邊框
    hl.window_rule({
      name = "no_rounding_single_tile",
      match = { float = false, workspace = "w[tv1]" },
      rounding = 0,
      border_size = 0,
    })
    hl.window_rule({
      name = "no_rounding_maximized",
      match = { float = false, workspace = "f[1]" },
      rounding = 0,
      border_size = 0,
    })

    -- 你原本的設定保持不變...
    local base    = {float = true, center = true, size = "2138 1566"}
    local audio   = { workspace = "4 silent", move = "80 80" }
    local term    = { workspace = "2 silent" }
    local chat    = { workspace = "3 silent" }
    local browser = { workspace = "1 silent", float = false, tile = true }

    hl.window_rule({ name = "suppress_max", match = { class = ".*" }, suppress_event = "maximize" })
    hl.window_rule({ name = "fix_drags",    match = { class = "^$", title = "^$", xwayland = true },float = true, no_focus = true })
    hl.window_rule({ name = "default_float", match = { class = ".*" }, float = true, center = true, size = "65% 70%" })

    hl.window_rule({ name = "tile_browser", match = { class = "^(google-chrome|com\\.google\\.Chrome|chromium-browser|firefox)$", title = "^(.* - Google Chrome|.* - Chromium|.* — Mozilla Firefox)$" }, tile = true, workspace = "1" })
    hl.window_rule({ name = "tile_code",    match = { class = "^(codium|vscodium|VSCodium|code)$" }, tile = true })
    hl.window_rule({ name = "tile_reaper",  match = { class = "^(REAPER)$", title = "^REAPER v.*$" }, tile = true })

    hl.window_rule({ name = "audio_pavu",   match = { class = "^(pavucontrol|org\\.pulseaudio\\.pavucontrol|pwvucontrol)$" }, float = true, center = true, size = "2423 1329", move = "80 80" })
    hl.window_rule({ name = "qpwgraph_ws4", match = { class = "org.rncbc.qpwgraph" }, tile = true, workspace = "4 silent" })
    hl.window_rule({ name = "easyeffects",  match = { class = "com.github.wwmm.easyeffects" },float = true, center = true, size = "2423 1329", move = "80 80" })

    hl.window_rule({ name = "float_nemo",   match = { class = "^(nemo)$" }, base })
    hl.window_rule({ name = "float_kitty", match = { class = "^(kitty)$" }, base })
    hl.window_rule({ name = "float_thunar", match = { class = "^(thunar)$" }, base })
    hl.window_rule({ name = "float_yazi",   match = { class = "yazi-float" }, base })

    hl.window_rule({ name = "auth_keys",    match = { class = "^(fido2-manage|pinentry-.*|gcr-prompter|.*polkit.*|yad|zenity)$" }, float = true, center = true, size = "440 300" })
    hl.window_rule({ name = "file_dialogs", match = { title = "^(Open File|Open Folder|Save As|Save File|另存為|另存新檔|開啟檔案|開啟資料夾|Choose Files|File Upload.*)$" }, float = true, center = true, size = "65% 70%" })
    hl.window_rule({ name = "file_progress",match = { title = "^(檔案操作進度|File Operation Progress|Confirm.*|屬性|Properties.*)$" }, float = true, center = true, size = "480 340" })
    hl.window_rule({ name = "archivers",    match = { class = "^(org\\.kde\\.ark|peazip.*)$" }, float = true, center = true, size = "55% 60%" })
    hl.window_rule({ name = "net_bluetooth",match = { class = "^(nm-connection-editor|blueman-manager)$" }, float = true, center = true, size = "520 560" })
    hl.window_rule({ name = "image_viewer", match = { class = "^(org\\.gnome\\.Loupe|imv|viewnior)$" }, float = true, center = true, size = "70% 75%" })
    hl.window_rule({ name = "browser_pip",  match = { title = "^(Picture-in-Picture|畫中畫|子母畫面)$" }, float = true, pin = true, keep_aspect_ratio = true, size = "26% 26%", move = "73% 72%" })

    hl.window_rule({ name = "discord_ws3",  match = { class = "discord" }, workspace = "3 silent" })
    hl.window_rule({ name = "spotify_ws3",  match = { class = "^(spotify|Spotify)$" }, workspace = "3 silent" })

    hl.window_rule({ name = "magic_kitty_top", match = { class = "kitty", title = "^magic_top$" }, workspace = "special:magic", float = true, center = false, size = "100% 80%", move = "0 0" })
    hl.window_rule({ name = "magic_kitty_bot", match = { class = "kitty", title = "^magic_bot$" }, workspace = "special:magic", float = true, center = false, size = "100% 20%", move = "0 80%" })
    hl.window_rule({ name = "tool_kitty_top",  match = { class = "kitty", title = "^tool_top$" },  workspace = "special:TOol",  float = true, size = "100% 80%", move = "0 0" })
    hl.window_rule({ name = "tool_kitty_bot",  match = { class = "kitty", title = "^tool_bot$" },  workspace = "special:TOol",  float = true, size = "100% 20%", move = "0 80%" })
    hl.window_rule({ name = "music_kitty_top", match = { class = "kitty", title = "^music_top$" }, workspace = "special:MUsic", float = true, size = "100% 80%", move = "0 0" })
    hl.window_rule({ name = "music_kitty_bot", match = { class = "kitty", title = "^music_bot$" }, workspace = "special:MUsic", float = true, size = "100% 20%", move = "0 80%" })

    -- 新增：v0.57.0 窗口規則（保留原有規則不變）
    hl.window_rule({
      name = "no_xdg_drags_all",
      match = { class = ".*" },
      no_xdg_drags = true,
    })
    local noWobbleRule = hl.window_rule({
      name = "no_wobble_example",
      match = { class = "^$" },
      no_wobble = true,
    })
    noWobbleRule:set_enabled(false)
    local noGlowRule = hl.window_rule({
      name = "no_glow_example",
      match = { class = "^$" },
      no_glow = true,
    })
    noGlowRule:set_enabled(false)

    -- 🟢 新增（v0.57.2）：圖層模糊規則範例（預設註釋不啟用，需要讓啟動器/HUD 也套用雨滴模糊時可取消註釋）
    -- hl.layer_rule({ match = { namespace = "launcher" }, blur = true })
    -- hl.layer_rule({ match = { namespace = "quickshell" }, blur = true })
  '';

  environment.etc."xdg/MYHYprLUa/bindings.lua".text = ''
        hl.bind("ALT + Tab", function()
          hl.dispatch(hl.dsp.window.cycle_next())
          hl.dispatch(hl.dsp.window.bring_to_top())
        end)

        hl.bind("ALT + SHIFT + Tab", function()
          hl.dispatch(hl.dsp.window.cycle_next({ next = false }))
          hl.dispatch(hl.dsp.window.bring_to_top())
        end)

        hl.bind(mainMod .. " + Tab", hl.dsp.workspace.toggle_special("magic"))
        hl.bind(mainMod .. " + CTRL + R", hl.dsp.exec_cmd("wall-random"))
        hl.bind(mainMod .. " + CTRL + W", hl.dsp.exec_cmd("wall-video"))
        hl.bind(mainMod .. " + SHIFT + CTRL + A", hl.dsp.exec_cmd("fish -c scc"))
        hl.bind(mainMod .. " + SHIFT + CTRL + Z", hl.dsp.exec_cmd("fish -c tcc"))
        hl.bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd("record-screen area"))
        hl.bind(mainMod .. " + CTRL + SHIFT + R", hl.dsp.exec_cmd("record-screen fullscreen"))

        hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
        hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(menu))
        hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
        hl.bind(mainMod .. " + H", hl.dsp.layout("togglesplit"))
        hl.bind(mainMod .. " + F", hl.dsp.window.float({ action = "toggle" }))
        hl.bind(mainMod .. " + ALT + F", hl.dsp.exec_cmd("hypr-remember-float"))
        hl.bind(mainMod .. " + SHIFT + CTRL + S", hl.dsp.exec_cmd("trans-gui"))

        hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
        hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
        hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
        hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

        hl.bind(mainMod .. " + CTRL + S", hl.dsp.exec_cmd("hyprshot -m region --freeze -o ~/Pictures/Screenshots"))
        hl.bind(mainMod .. " + ALT + S", hl.dsp.exec_cmd("hyprshot -m window --freeze -o ~/Pictures/Screenshots"))

        for i = 1, 10 do
            local key = i % 10
            hl.bind(mainMod .. " + " .. key,             hl.dsp.focus({ workspace = i }))
            hl.bind(mainMod .. " + SHIFT + " .. key,     hl.dsp.window.move({ workspace = i }))
        end

        hl.bind(mainMod .. " + A",         hl.dsp.workspace.toggle_special("TOol"))
        hl.bind(mainMod .. " + SHIFT + A", hl.dsp.window.move({ workspace = "special:TOol" }))
        hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special("magic"))
        hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))
        hl.bind(mainMod .. " + D",         hl.dsp.workspace.toggle_special("MUsic"))
        hl.bind(mainMod .. " + SHIFT + D", hl.dsp.window.move({ workspace = "special:MUsic" }))

        -- 新增：滾輪切換工作區綁定
        hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
        hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

        hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
        hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

        hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
        hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
        hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
        hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
        hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  { locked = true, repeating = true })
        hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  { locked = true, repeating = true })

        hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
        hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
        hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
        hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

        hl.bind(mainMod .. " + ALT + right", hl.dsp.window.resize({ x = 40,  y = 0 }))
        hl.bind(mainMod .. " + ALT + left",  hl.dsp.window.resize({ x = -40, y = 0 }))
        hl.bind(mainMod .. " + ALT + up",    hl.dsp.window.resize({ x = 0,   y = -40 }))
        hl.bind(mainMod .. " + ALT + down",  hl.dsp.window.resize({ x = 0,   y = 40 }))
    hl.bind("ALT + Z", hl.dsp.global("quickshell:strike_z"))
    hl.bind("ALT + X", hl.dsp.global("quickshell:strike_x"))
    hl.bind("ALT + C", hl.dsp.global("quickshell:toggle_clicker"))

    -- 🟢 新增（v0.57.2）：SUPER + SHIFT + B 輪詢切換多種模糊特效，並顯示右上角通知
-- 🟢 進階版（v0.57.2）：SUPER + SHIFT + B 切換「材質 + 配色」主題預設
    local blur_themes = {
      {
        label = "赛博雨夜 (drops + 青紫微光)",
        general = { col = { active_border = { colors = {"rgba(33ccffee)", "rgba(bd93f9ee)"}, angle = 45 } } },
        decoration = {
          blur = { variant = "drops", vibrancy = 0.7, vibrancy_darkness = 0.45 },
          glow = { enabled = true, color = { colors = {"rgba(33ccff55)", "rgba(bd93f955)"}, angle = 45 }, range = 28, render_power = 3 },
        },
      },
      {
        label = "粉青极光 (aurora)",
        general = { col = { active_border = { colors = {"rgba(ff4d94ee)", "rgba(33ccffee)"}, angle = 45 } } },
        decoration = {
          blur = { variant = "aurora", aurora = { color1 = "rgba(ff4d94cc)", color2 = "rgba(33ccffcc)", intensity = 0.55 } },
          glow = { enabled = false },
        },
      },
      {
        label = "落樱液态玻璃 (acrylic)",
        general = { col = { active_border = { colors = {"rgba(ff99ccee)", "rgba(ffffffaa)"}, angle = 45 } } },
        decoration = {
          blur = { variant = "acrylic", acrylic = { tint = "rgba(ff88cc30)", aberration = 0.08 } },
          glow = { enabled = true, color = "rgba(ff88cc44)", range = 24, render_power = 3 },
        },
      },
      {
        label = "极地冰霜 (frost + 冰蓝内光)",
        general = { col = { active_border = { colors = {"rgba(88e0ffee)", "rgba(ffffffcc)"}, angle = 45 } } },
        decoration = {
          blur = { variant = "frost", vibrancy = 0.4, vibrancy_darkness = 0.2 },
          glow = { enabled = true, color = "rgba(88e0ff55)", range = 30, render_power = 3 },
        },
      },
      {
        label = "深海流体 (fluid_jar)",
        general = { col = { active_border = { colors = {"rgba(00ffccaa)", "rgba(0088ffaa)"}, angle = 45 } } },
        decoration = {
          blur = { variant = "fluid_jar", fluid_jar = { color = "rgba(00d4ffbb)", fill_amount = 0.5 } },
          glow = { enabled = false },
        },
      },
      {
        label = "纯净默认 (kawase)",
        general = { col = { active_border = { colors = {"rgba(33ccffee)", "rgba(bd93f9ee)"}, angle = 45 } } },
        decoration = {
          blur = { variant = "kawase", vibrancy = 0.25, vibrancy_darkness = 0.0 },
          glow = { enabled = false },
        },
      },
    }

    local theme_idx = 1
    hl.bind(mainMod .. " + SHIFT + B", function()
      theme_idx = (theme_idx % #blur_themes) + 1
      local t = blur_themes[theme_idx]
      hl.config({
        general = t.general,
        decoration = t.decoration,
      })
      hl.notification.create({
        text = "Theme: " .. t.label,
        timeout = 1800,
        icon = "info",
      })
    end)

    --# hl.bind("Q", function()
    --# local handle = io.open("/tmp/q_spam_enabled", "r")
    --# if handle then
    --# handle:close()
    --# hl.dispatch(hl.dsp.global("quickshell:press_q"))
    --# return { ok = true }
    --# else
    --# return { ok = false }
    --# end
    --# end, { auto_consuming = true, flags = "e" })
  '';
  environment.etc."xdg/MYHYprLUa/MONITORS.lua".text = "";
  environment.etc."xdg/MYHYprLUa/AUTOSTART.lua".text = ''
    hl.on("hyprland.start", function ()
    hl.exec_cmd("wpctl set-profile 122 1 && wpctl set-profile 122 16")
    hl.exec_cmd("uwsm app -- wall-random")
    hl.exec_cmd("uwsm app -- quickshell -d")
    hl.exec_cmd("uwsm app -- google-chrome")
    hl.exec_cmd("uwsm app -- qpwgraph")
    hl.exec_cmd("uwsm app -- discord")
    hl.exec_cmd("kitty --title magic_bot")
    -- 🟢 Launch Chinese input method (Fcitx5) automatically
    hl.exec_cmd("uwsm app -- fcitx5 -d")
    end)
  '';
  environment.etc."xdg/MYHYprLUa/ENVIRONMENT.lua".text = ''
    hl.env("XCURSOR_SIZE", "24")
    hl.env("HYPRCURSOR_SIZE", "24")
    -- 🟢 Required environment variables for Chinese input on Wayland
    hl.env("GTK_IM_MODULE", "fcitx")
    hl.env("QT_IM_MODULE", "fcitx")
    hl.env("XMODIFIERS", "@im=fcitx")
  '';
  environment.etc."xdg/MYHYprLUa/LOOKANDFEEL.lua".text = ''
    hl.config({
    cursor = {
    no_hardware_cursors = false,
    use_cpu_buffer = false,
    no_break_fs_vrr = true,
    min_refresh_rate = 60,
    warp_on_monitor_change = -1,
    },
    general = {
    gaps_in  = 0,
    gaps_out = 0,
    border_size = 1,
    col = {
    active_border   = { colors = {"rgba(33ccffee)", "rgba(bd93f9ee)"}, angle = 45 },
    inactive_border = "rgba(1e1e2eaa)",
    },
    resize_on_border = false,
    allow_tearing = true,
    --layout = "dwindle",
    layout = "scrolling",
    },
    scrolling = {
        column_width = 0.5,
        fullscreen_on_one_column = true,
        focus_fit_method = 1,
        follow_focus = 1,
        direction = "right",
    },
    decoration = {
    rounding       = 16,
    rounding_power = 4.0,
    active_opacity   = 1.0,
    inactive_opacity = 1.0,
    dim_inactive = false,
    dim_strength = 0.0,
    shadow = {
    enabled      = true,
    range        = 25,
    render_power = 4,
    color        = 0x44000000,
    },
    blur = {
    enabled   = true,
    size      = 7,
    passes    = 3,
    new_optimizations = true,
    ignore_opacity    = true,
    vibrancy          = 0.25,
    proportional      = true,
    -- 🟢 新增（v0.57.2）：啟用雨滴模糊效果
    variant = "drops",
    drops = {
      speed = 3.0,
    },
    glass = {
      refraction = 20.0,
      roughness  = 1.0,
      size       = 40.0,
    },
    },
    wobble = {
    enabled = true,
    },
    -- 🟢 新增（v0.57.2）：內發光與動態模糊（預設關閉，不影響目前習慣）
    glow = {
      enabled      = false,
      range        = 10,
      render_power = 3,
    },
    motion_blur = {
      enabled = false,
      samples = 7,
    },
    },
    -- 🟢 新增（v0.57.2）：blur.proportional = true 依賴此選項才會生效
    render = {
      use_shader_blur_blend = true,
    },
    animations = {
    enabled = true,
    },
    })
    hl.curve("easeOutQuint",   { type = "bezier", points = { {0.23, 1},    {0.32, 1}    } })
    hl.curve("easeInOutCubic", { type = "bezier", points = { {0.65, 0.05}, {0.36, 1}    } })
    hl.curve("linear",         { type = "bezier", points = { {0, 0},       {1, 1}       } })
    hl.curve("almostLinear",   { type = "bezier", points = { {0.5, 0.5},   {0.75, 1}    } })
    hl.curve("quick",          { type = "bezier", points = { {0.15, 0},    {0.1, 1}     } })
    hl.curve("easy",           { type = "spring", mass = 1, stiffness = 238.1191, dampening = 24.21279333 })
    hl.animation({ leaf = "global",        enabled = true,  speed = 10,   bezier = "default" })
    hl.animation({ leaf = "border",        enabled = true,  speed = 5.39, bezier = "easeOutQuint" })
    hl.animation({ leaf = "windows",       enabled = true,  speed = 4.79, spring = "easy" })
    hl.animation({ leaf = "windowsIn",     enabled = true,  speed = 4.1,  spring = "easy",         style = "popin 87%" })
    hl.animation({ leaf = "windowsOut",    enabled = true,  speed = 1.49, bezier = "linear",       style = "popin 87%" })
    hl.animation({ leaf = "fadeIn",        enabled = true,  speed = 1.73, bezier = "almostLinear" })
    hl.animation({ leaf = "fadeOut",       enabled = true,  speed = 1.46, bezier = "almostLinear" })
    hl.animation({ leaf = "fade",          enabled = true,  speed = 3.03, bezier = "quick" })
    hl.animation({ leaf = "layers",        enabled = true,  speed = 3.81, bezier = "easeOutQuint" })
    hl.animation({ leaf = "layersIn",      enabled = true,  speed = 4,    bezier = "easeOutQuint", style = "fade" })
    hl.animation({ leaf = "layersOut",     enabled = true,  speed = 1.5,  bezier = "linear",       style = "fade" })
    hl.animation({ leaf = "fadeLayersIn",  enabled = true,  speed = 1.79, bezier = "almostLinear" })
    hl.animation({ leaf = "fadeLayersOut", enabled = true,  speed = 1.39, bezier = "almostLinear" })
    hl.animation({ leaf = "workspaces",    enabled = true,  speed = 1.94, bezier = "almostLinear", style = "fade" })
    hl.animation({ leaf = "workspacesIn",  enabled = true,  speed = 1.21, bezier = "almostLinear", style = "fade" })
    hl.animation({ leaf = "workspacesOut", enabled = true,  speed = 1.94, bezier = "almostLinear", style = "fade" })
    hl.animation({ leaf = "zoomFactor",    enabled = true,  speed = 7,    bezier = "quick" })
    hl.config({
    dwindle = { preserve_split = true },
    master = { new_status = "master" },
    scrolling = { fullscreen_on_one_column = true },
    })
  '';
  environment.etc."xdg/MYHYprLUa/MISC.lua".text = ''
    hl.config({
    misc = {
    force_default_wallpaper = 0,
    disable_hyprland_logo   = true,
    focus_on_activate       = false,
    },
    })
  '';
  environment.etc."xdg/MYHYprLUa/INPUT.lua".text = ''
    hl.config({
    input = {
    accel_profile = "flat",
    kb_layout  = "us",
    follow_mouse = 1,
    sensitivity = 0,
    touchpad = { natural_scroll = false },
    },
    })
    hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace"
    })
  '';
  environment.etc."xdg/MYHYprLUa/WINDOWSANDWORKSPACES.lua".text = ''
    hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
    })
    hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
    class      = "^$",
    title      = "^$",
    xwayland   = true,
    float      = true,
    fullscreen = false,
    pin        = false,
    },
    no_focus = true,
    })
  '';

  environment.etc."xdg/hypr/hyprland.lua".text = ''
    package.path = "/etc/xdg/MYHYprLUa/?.lua;" .. package.path
    local function safe_load(m)
    local ok, err = pcall(require, m)
    if not ok then hl.exec_cmd("notify-send 'Error' 'Fail to load "..m.."'") end
    end
    safe_load("default")
  '';
}
