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
    # 关键修改 1：改为 false（或直接删掉这一行），让外部链接直接走系统默认的 mimeapps，不经过 portal 弹窗！
    xdgOpenUsePortal = false; 
    config.common = {
      default = [ "*" ];
      "org.freedesktop.impl.portal.FileChooser" = [ "xapp" "gtk" ];
    };
    extraPortals = with pkgs; [
      xdg-desktop-portal-hyprland
      xdg-desktop-portal-gtk      # 仅保留给文件选择器（FileChooser）用
    ];
    config.hyprland = {
      default = [ "hyprland" ];
      # 关键修改 2：只在需要选择文件时才调用 gtk，平时不让 gtk 接管其他功能
      "org.freedesktop.impl.portal.FileChooser" = [ "gtk" ];
    };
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
    -- 🟢 新增：讓 Mako 通知彈窗吃滿 Hyprland 雨滴/玻璃模糊特效，並從頂部滑入
    hl.layer_rule({
      name = "mako_pretty",
      match = { namespace = "^notifications$" },
      blur = true,
      ignore_alpha = 0.2,
      animation = "slide top",
    })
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
    -- 🟢 修改（v0.57.2）：純 Mako 通知切換（移除 Hyprland 預設黑框回退，自動確保 Mako 運行）
    math.randomseed(os.time())
    math.random(); math.random()

    local function hsl_rgba(h, s, l, alpha_hex)
      local c = (1 - math.abs(2 * l - 1)) * s
      local x = c * (1 - math.abs((h / 60) % 2 - 1))
      local m = l - c / 2
      local r, g, b = 0, 0, 0
      if h < 60 then r, g, b = c, x, 0
      elseif h < 120 then r, g, b = x, c, 0
      elseif h < 180 then r, g, b = 0, c, x
      elseif h < 240 then r, g, b = 0, x, c
      elseif h < 300 then r, g, b = x, 0, c
      else r, g, b = c, 0, x end
      local R = math.min(255, math.max(0, math.floor((r + m) * 255 + 0.5)))
      local G = math.min(255, math.max(0, math.floor((g + m) * 255 + 0.5)))
      local B = math.min(255, math.max(0, math.floor((b + m) * 255 + 0.5)))
      return string.format("rgba(%02x%02x%02x%s)", R, G, B, alpha_hex),
             string.format("#%02x%02x%02x", R, G, B)
    end

    local variant_meta = {
      drops        = "🌧️ 窗格雨滴 · Drops",
      acrylic      = "🫧 液态玻璃 · Acrylic",
      aurora       = "🌌 极光光束 · Aurora",
      frost        = "❄️ 裂冰霜花 · Frost",
      prism        = "💎 棱镜折射 · Prism",
      fluid_jar    = "🌊 2D 流体 · Fluid Jar",
      heat_shimmer = "🔥 热浪微颤 · Heat Shimmer",
      haze         = "🌫️ 珠光柔雾 · Haze",
      ripple       = "💧 点击水波 · Ripple",
      water        = "🌀 高度水波 · Water",
    }
    local rand_variants = {
      "drops", "acrylic", "aurora", "frost", "prism",
      "fluid_jar", "heat_shimmer", "haze", "ripple", "water",
    }
    local last_variant = "drops"

    hl.bind(mainMod .. " + SHIFT + B", function()
      local variant
      repeat
        variant = rand_variants[math.random(1, #rand_variants)]
      until variant ~= last_variant
      last_variant = variant

      local h1 = math.random(0, 359)
      local h2 = (h1 + math.random(35, 135)) % 360
      local s1, l1 = math.random(75, 100) / 100, math.random(55, 72) / 100
      local s2, l2 = math.random(75, 100) / 100, math.random(55, 72) / 100
      local angle = math.random(0, 180)

      local border_c1, hex1 = hsl_rgba(h1, s1, l1, "ee")
      local border_c2, hex2 = hsl_rgba(h2, s2, l2, "ee")
      local glow_c1 = hsl_rgba(h1, s1, l1, "55")
      local glow_c2 = hsl_rgba(h2, s2, l2, "55")

      local size = math.random(5, 11)
      local passes = math.random(2, 4)
      local vib = math.random(25, 85) / 100
      local vib_dark = math.random(0, 60) / 100
      local glow_on = (math.random(1, 4) ~= 1)
      local glow_range = math.random(16, 40)
      local glow_power = math.random(2, 4)

      local blur_cfg = {
        variant = variant,
        size = size,
        passes = passes,
        vibrancy = vib,
        vibrancy_darkness = vib_dark,
      }

      local human_extra = ""
      local lua_extra = ""

      if variant == "drops" then
        local spd = math.random(15, 60) / 10
        local g_sz = math.random(24, 72)
        local g_ref = math.random(10, 20)
        local g_rgh = math.random(5, 10) / 10
        blur_cfg.drops = { speed = spd }
        blur_cfg.glass = { size = g_sz, refraction = g_ref, roughness = g_rgh }
        human_extra = string.format("水滴尺寸 %d · 流速 %.1f · 折射 %d · 立体感 %.1f", g_sz, spd, g_ref, g_rgh)
        lua_extra = string.format(
          "    drops = { speed = %.1f },\n    glass = { size = %d, refraction = %d, roughness = %.1f },\n",
          spd, g_sz, g_ref, g_rgh
        )
      elseif variant == "acrylic" then
        local alpha_byte = math.random(18, 56)
        local alpha_hex = string.format("%02x", alpha_byte)
        local alpha_pct = math.floor(alpha_byte / 255 * 100 + 0.5)
        local tint = hsl_rgba(h1, s1, l1, alpha_hex)
        local aber = math.random(2, 14) / 100
        local clar = math.random(65, 92) / 100
        local refr = math.random(16, 40)
        blur_cfg.acrylic = { tint = tint, aberration = aber, clarity = clar, refraction = refr }
        human_extra = string.format("玻璃染色 %s(%d%%) · 色散 %.2f · 通透 %.2f · 折射 %d", hex1, alpha_pct, aber, clar, refr)
        lua_extra = string.format(
          "    acrylic = { tint = \"%s\", aberration = %.2f, clarity = %.2f, refraction = %d },\n",
          tint, aber, clar, refr
        )
      elseif variant == "aurora" then
        local c1 = hsl_rgba(h1, s1, l1, "cc")
        local c2 = hsl_rgba(h2, s2, l2, "cc")
        local inten = math.random(35, 85) / 100
        local spd = math.random(8, 30) / 10
        blur_cfg.aurora = { color1 = c1, color2 = c2, intensity = inten, speed = spd }
        human_extra = string.format("浓度 %.2f · 流速 %.1f", inten, spd)
        lua_extra = string.format(
          "    aurora = { color1 = \"%s\", color2 = \"%s\", intensity = %.2f, speed = %.1f },\n",
          c1, c2, inten, spd
        )
      elseif variant == "fluid_jar" then
        local fc = hsl_rgba(h1, s1, l1, "bb")
        local fill = math.random(30, 80) / 100
        local dist = math.random(40, 100) / 10
        blur_cfg.fluid_jar = { color = fc, fill_amount = fill, distortion = dist }
        human_extra = string.format("液体 %s · 高度 %d%% · 扰动 %.1f", hex1, math.floor(fill * 100), dist)
        lua_extra = string.format(
          "    fluid_jar = { color = \"%s\", fill_amount = %.2f, distortion = %.1f },\n",
          fc, fill, dist
        )
      elseif variant == "haze" then
        local inten = math.random(25, 85) / 100
        local irid = math.random(40, 100) / 100
        blur_cfg.haze = { intensity = inten, iridescence = irid }
        human_extra = string.format("雾气浓度 %.2f · 虹彩偏色 %.2f", inten, irid)
        lua_extra = string.format(
          "    haze = { intensity = %.2f, iridescence = %.2f },\n",
          inten, irid
        )
      elseif variant == "prism" or variant == "heat_shimmer" then
        local g_sz = math.random(20, 80)
        local g_ref = math.random(8, 20)
        local g_rgh = math.random(3, 10) / 10
        blur_cfg.glass = { size = g_sz, refraction = g_ref, roughness = g_rgh }
        human_extra = string.format("纹理尺寸 %d · 折射 %d · 起伏度 %.1f", g_sz, g_ref, g_rgh)
        lua_extra = string.format(
          "    glass = { size = %d, refraction = %d, roughness = %.1f },\n",
          g_sz, g_ref, g_rgh
        )
      else
        human_extra = "跟随模糊半径与层数自适应"
      end

      hl.config({
        general = {
          col = {
            active_border = { colors = { border_c1, border_c2 }, angle = angle },
          },
        },
        decoration = {
          blur = blur_cfg,
          glow = {
            enabled = glow_on,
            color = { colors = { glow_c1, glow_c2 }, angle = angle },
            range = glow_range,
            render_power = glow_power,
          },
        },
      })

      local title = variant_meta[variant] or variant
      local glow_human = glow_on
        and string.format("开启（范围 %d · 强度 %d）", glow_range, glow_power)
        or "关闭"

        local body = string.format(
        "🎨 配色：%s → %s（角度 %d°）\n" ..
        "📐 模糊：半径 %d · %d 层 · 鲜艳度 %.2f / 暗部 %.2f\n" ..
        "💫 内光：%s\n" ..
        "🎛️ 参数：%s",
        hex1, hex2, angle,
        size, passes, vib, vib_dark,
        glow_human,
        human_extra
      )

      local glow_lua = glow_on
        and string.format(
          "  glow = {\n    enabled = true,\n    color = { colors = { \"%s\", \"%s\" }, angle = %d },\n    range = %d,\n    render_power = %d,\n  },",
          glow_c1, glow_c2, angle, glow_range, glow_power
        )
        or "  glow = {\n    enabled = false,\n  },"

      local copy_payload = string.format(
        "-- 主题：%s\n" ..
        "-- 配色：%s -> %s (角度 %d°)\n" ..
        "-- 模糊：半径 %d, %d 层, 鲜艳度 %.2f / 暗部 %.2f\n" ..
        "-- 内光：%s\n" ..
        "-- 参数：%s\n" ..
        "general = {\n" ..
        "  col = {\n" ..
        "    active_border = { colors = { \"%s\", \"%s\" }, angle = %d },\n" ..
        "  },\n" ..
        "},\n" ..
        "decoration = {\n" ..
        "  blur = {\n" ..
        "    variant = \"%s\",\n" ..
        "    size = %d,\n" ..
        "    passes = %d,\n" ..
        "    vibrancy = %.2f,\n" ..
        "    vibrancy_darkness = %.2f,\n" ..
        "%s" ..
        "  },\n" ..
        "%s\n" ..
        "},\n",
        title, hex1, hex2, angle,
        size, passes, vib, vib_dark,
        glow_human, human_extra,
        border_c1, border_c2, angle,
        variant, size, passes, vib, vib_dark,
        lua_extra, glow_lua
      )

      local ft = io.open("/tmp/hypr_blur_title.txt", "w")
      if ft then ft:write(title); ft:close() end
      local fb = io.open("/tmp/hypr_blur_body.txt", "w")
      if fb then fb:write(body); fb:close() end
      local fc = io.open("/tmp/hypr_blur_copy.lua", "w")
      if fc then fc:write(copy_payload); fc:close() end

      -- 純 Mako 通知：沒啟動時自動拉起 mako，左鍵點擊即複製完整代碼
      hl.exec_cmd([[sh -c '
        if ! pgrep -x mako >/dev/null 2>&1; then
          mako >/dev/null 2>&1 &
          sleep 0.25
        fi
        title=$(cat /tmp/hypr_blur_title.txt)
        body=$(cat /tmp/hypr_blur_body.txt)
        act=$(notify-send -a "HyprBlur" -t 15000 -h string:x-canonical-private-synchronous:hypr-blur-theme -A "default=📋 复制配置代码" "$title" "$body" 2>/tmp/hypr_notify_err.log)
        if [ "$act" = "default" ] && command -v wl-copy >/dev/null 2>&1; then
          wl-copy < /tmp/hypr_blur_copy.lua
          notify-send -a "HyprBlur" -t 2500 "✅ 已复制到剪贴板" "$title — 基本信息与 Lua 代码已复制"
        fi
      ']])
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

  environment.etc."xdg/MYHYprLUa/MONITORS.lua".text = ''
    hl.monitor({
      output              = "DP-3",
      mode                = "2560x1600@240",
 --     position            = "0x0",
      scale               = 1.0,
      bitdepth            = 10,
      cm                  = "hdr",    -- 全局开启 HDR auto wide
 --     supports_wide_color = 1,
 --     supports_hdr        = 1,
      vrr                 = 3,        -- 3: 全屏游戏或视频时自动开启 VRR（比 2 更适合观影防撕裂）

 --     -- === 1. 日常 SDR 桌面补光与色彩补偿 ===
      sdrbrightness       = 5.99,     -- 日常桌面补光倍率（范围 1.0~2.0，偏暗可调至 1.3~1.4）
      sdrsaturation       = 2.00,     -- 补偿 HDR 模式下的轻微泛白（若觉得过艳可改回 1.0）
      sdr_min_luminance   = 0.005,    -- 保持纯净黑位，防止暗部泛灰

 --     --=== 2. 高 nit HDR 观影峰值映射 ===
      min_luminance       = 0.005,    -- 屏幕最低黑位亮度（OLED 可设为 0，Mini-LED 建议 0.005）
      max_luminance       = 1000,     -- 屏幕峰值亮度（按你的显示器规格填写，如 HDR1000 填 1000，HDR600 填 600）
 --     max_avg_luminance   = 400,      -- 屏幕全屏持续平均亮度（决定大面积高光场景是否触发过曝裁切）
    })
  '';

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
    hl.exec_cmd("uwsm app -- dunst")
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
    use_shader_blur_blend = false,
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

    -- 1. 前段匀速缓慢下滑，末尾加速的曲线
    hl.curve("toastGlide", { type = "bezier", points = { {0.25, 0.1}, {0.85, 0.3} } })
    -- 2. 退场瞬间“咻”一下加速向下隐身消失的曲线
    hl.curve("whooshOut",  { type = "bezier", points = { {0.7, 0.0},  {1.0, 0.2} } })

    -- 【关键修正】不要在 layer_rule 里写死 animation = "slide top"，否则会强制把退场也变成往上滑！
    hl.layer_rule({
      name = "dunst_pretty",
      match = { namespace = "^notifications$" },
      blur = true,
      ignore_alpha = 0.2,
    })

    -- 【方向锁定】入场从上往下滑 (slide top)，退场往最底下加速滑走 (slide bottom)
    hl.animation({ leaf = "layersIn", enabled = true, speed = 100, bezier = "toastGlide", style = "slide top" })
    hl.animation({ leaf = "fadeLayersIn",  enabled = true, speed = 4,   bezier = "linear" })
    hl.animation({ leaf = "layersOut",     enabled = true, speed = 3,   bezier = "whooshOut",  style = "slide bottom" })
    hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 3,   bezier = "whooshOut" })

    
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
