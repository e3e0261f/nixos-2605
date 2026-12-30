# /etc/nixos/modules/dae-h3.nix (或 dae.nix)
# echo '1' > /proc/sys/net/ipv6/conf/<ifname|all|default>/disable_ipv6
# sysctl net.ipv6.conf.<ifname|all|default>.disable_ipv6=1
{ config, pkgs, lib, ... }:   # 1️⃣ 這裡原本只有 { pkgs, lib, ... }:，要加上 config

let
  # 直接使用絕對路徑讀取，無論你的 dae 設定寫在 configuration.nix 還是 modules/ 裡都能精準讀取
  bestOpennicIp =
    if builtins.pathExists /etc/nixos/modules/opennic-tester/best_opennic.txt
    then lib.strings.trim (builtins.readFile /etc/nixos/modules/opennic-tester/best_opennic.txt)
    else "95.216.99.249"; # 尚未執行腳本前的安全預設值（芬蘭節點）
in

{
  # 开启自定义地址排序配置
  networking.getaddrinfo.enable = true;

  # 通过调整 precedence（优先级）表，让系统内核在解析域名时
  # 优先选择 IPv4-mapped  地址（即优先走 IPv4），而不是盲目冲向 IPv6
  networking.getaddrinfo.precedence = {
    "::1/128" = 50;
    "::/0" = 40;
    "2002::/16" = 30;
    "::/96" = 20;
    "::ffff:0:0/96" = 100; # 🌟 核心：把 IPv4 的优先级设为 100（最高），压过原本的 IPv6
  };

   # ⭐ 把終端機用的 dae 指令也綁定到同一個服務套件版本
  environment.systemPackages = [ config.services.dae.package ];

  services.dae = {
    enable = true;
    package = pkgs.dae;
    assets = [
      pkgs.v2ray-geoip
      pkgs.v2ray-domain-list-community
    ];

    config = ''
      global {
          allow_insecure: false
          so_mark_from_dae: 0
          dial_mode: domain
          log_level: info
          tproxy_port: 7890
          enable_local_tcp_fast_redirect: true
          wan_interface: auto
          auto_config_kernel_parameter: true
          tproxy_port_protect: true
          # 只保留 IPv4 探针，彻底避免无意义的 tcp6/udp6 波动  # 保持 HEAD 方法即可，省流量且响应快
          tcp_check_http_method: HEAD
          tcp_check_url: 'http://cp.cloudflare.com,1.1.1.1'
          udp_check_dns: 'dns.google:53,8.8.8.8'
          check_interval: 60s
          check_tolerance: 150ms
          sniffing_timeout: 100ms
          tls_implementation: utls
          utls_imitate: chrome_auto
          mptcp: false
          bandwidth_max_tx: '50 mbps'
          bandwidth_max_rx: '1 gbps'
      }

      subscription {
          my_sub: 'https://103.23.88.108/link/CEYCDf96zE5dU6gY'
          my_sub: 'https://w1.wenliandy.com/s/f6577aeae13cee0aae50085b1fd363d8'
          my_sub: 'https://birch.niva.fyi/s/9a7097e819fec6d7638728784dd91f3a'
          my_sub: 'https://raw.githubusercontent.com/python-net-dev/anytls-vless-reality-hysteria2-tuic-ss/refs/heads/main/.github/links/clash.yaml'
          # my_sub: 'https://raw.githubusercontent.com/python-net-dev/anytls-vless-reality-hysteria2-tuic-ss/refs/heads/main/.github/links/v2.txt'
      }

      # =======================================================
      # ⭐️ 穩定極速 DNS 解析
      # =======================================================
      dns {
        upstream {
          ali: 'tcp+udp://223.5.5.5:53'
          tx: 'tcp+udp://119.29.29.29:53'
          gg: 'tcp+udp://8.8.8.8:53'
          clf: 'https://1.1.1.1/dns-query'
          ocf: 'tcp+udp://${bestOpennicIp}:53'
        }
        routing {
          request {
            qtype(https) -> reject
            qtype(aaaa) -> reject
            # 把 suffix: cn 也加上，确保国内及中转域名秒解析
            qname(geosite:cn, suffix: cn, geosite:steam@cn, suffix: steamcontent.com, suffix: steamserver.net, suffix: steampipe.akamaized.net) -> ali
            # 海外解析走 8.8.8.8（下面 routing 已移除 8.8.8.8 直连，会安全走代理出去）
            fallback: gg
          }
          response {
            fallback: accept
          }
        }
      }
      # =======================================================
      # ⭐️ 核心節點池
      # =======================================================
      group { # 在这里替换你想要的策略，如 random, min, fixed(0), min_avg10

         github_group {
              policy: min_moving_avg
              # 单独指定用 GitHub 作为健康检查目标，只保留真正能连通 GitHub 的节点
              tcp_check_url: 'https://github.com'
              tcp_check_http_method: HEAD
              check_interval: 60s
              check_tolerance: 150ms
              filter: !name(regex: '4倍|6倍|剩余|到期|客服|支持AI')
          }
          
          for1 {
              policy: min_moving_avg
              filter: !name(regex: '4倍|6倍|剩余|到期|客服|支持AI')
          }
          
          dl {
              policy: min_moving_avg
              # filter: subtag(my_sub) && !name(regex: '剩余|到期|客服')
              filter: !name(regex: '剩余|到期|客服')
          }
          google_ai {
              policy: min_moving_avg
              # filter: subtag(my_sub)  && !name(regex: 'HK|广州|剩余|到期|3x|客服|支持AI')
              filter: name(regex: 'tw|us|uk|jp|my|I') && !name(regex: 'sg|SG|hk|HK|广州|剩余|到期|3x|客服|支持AI')
          }

      }

      # =======================================================
      # ⭐️ 路由分流規則（嚴格從上到下匹配）
      # =======================================================
      routing {
          ipversion(6) -> block

          # 1. 内网与系统基础进程必须最优先直连
          dip(geoip:private) -> direct(must)
          pname(NetworkManager, nm-dispatcher, dhcpcd, systemd-resolved, systemd-networkd, wpa_supplicant, iwd, dae, nix) -> direct(must)

          # 2. 国内 DNS 服务器必须直连防回环（注意：不要把 8.8.8.8 放进来，让它走代理）
          dip(223.5.5.5, 223.6.6.6, 119.29.29.29) -> direct

          # 3. 锁死 Ollama 及其模型存储域名走直连（如果你查到的 ps comm 有别的名字，补进这里）
          pname(.ollama-wrapped, ollama, ollama-cuda, ollama-rocm, ollama-vulkan) -> direct(must)
          domain(suffix: ollama.com, suffix: ollama.ai, suffix: cloudflarestorage.com) -> direct

          # 4. 其余下载与特定应用直连
          domain(suffix: hf-mirror.com) -> direct
          pname(aria2c) -> direct
          pname(gix, Counter-Strike, Team, tf_linux64) -> direct(must)
          pname(Wow.exe, Agent.exe, Battle.net.exe, wine, wineserver, winedevice.exe) -> direct
          domain(keyword: "akamaitechnologies") -> direct
          domain(suffix: albiononline.com) -> direct
          pname(Albion-Online, albion-online) -> direct
          domain(suffix: hoyoverse.com, suffix: mihoyo.com, suffix: yuanshen.com) -> direct
          domain(keyword: autopatch) -> direct
          domain(keyword: dl.flathub.org, keyword: hinet.net, keyword: "argotunnel.com") -> direct

          # 5. NixOS 与国内镜像直连
          domain(suffix: nixos.org, suffix: nixos.org.cn, suffix: cachix.org) -> direct
          domain(suffix: tsinghua.edu.cn, suffix: ustc.edu.cn, suffix: sjtu.edu.cn, suffix: edu.cn, suffix: gitee.com) -> direct

          # 6. 国内域名与 IP 全直连
          domain(geosite:cn) -> direct
          dip(geoip:cn) -> direct
          domain(suffix: z.luxury, suffix: rockey-repo.org, suffix: valve.net, suffix: cloudflare.com) -> direct

          # 7. 游戏与特定代理规则
          pname(Launcher.exe, LauncherPatcher.exe, SocialClubHelper.exe, PlayGTAV.exe) -> for1
          domain(suffix: rockstargames.com, suffix: rsg.sc) -> for1
          pname(lotroclient64.exe, lotroclient.exe, LotroLauncher.exe, wine64-preloader) -> dl
          domain(suffix: lotro.com, suffix: standingstonegames.com, suffix: turbine.com) -> dl
          dip(198.252.160.0/24) -> dl

          # 8. Steam 分流
          domain(geosite: steam@cn) -> direct
          domain(suffix: steamcontent.com, suffix: steampipe.akamaized.net, suffix: steam4shared.com) -> direct
          domain(suffix: steamstatic.com, suffix: steampowered.com, suffix: steamcommunity.com, suffix: steamusercontent.com, suffix: fastly.net) -> for1

          # 9. Discord & 开发工具（移除 google-chrome/chrome，避免截胡后续域名规则）
          domain(suffix: discord.gg, suffix: discord.com, suffix: discordapp.com, suffix: discordapp.net, suffix: discord.media) -> for1
          domain(suffix: github.com, suffix: gitlab.com, suffix: githubusercontent.com, suffix: mega.nz, suffix: winehq.org, suffix: grok.com) -> for1
          domain(keyword: "github") -> github_group
          domain(keyword: "pornhub") -> dl
          pname(git, ssh, curl, wget, discord, fi6s) -> for1

          # 9.5 YouTube 专属优化：屏蔽 UDP/443 (QUIC) 强制走 TCP，且网页与视频流统一走 for1 防地区分裂
          domain(suffix: youtube.com, suffix: youtu.be, suffix: ytimg.com, suffix: googlevideo.com, suffix: ggpht.com) && l4proto(udp) && dport(443) -> block
          domain(suffix: youtube.com, suffix: youtu.be, suffix: ytimg.com, suffix: googlevideo.com, suffix: ggpht.com, suffix: youtubei.googleapis.com) -> for1

          # 10. Google AI 专属池（现在 Chrome 访问这些域名才能真正命中！）
          domain(suffix: aistudio.google.com, suffix: google.com, suffix: google.dev, suffix: ai.google.dev) -> google_ai
          domain(suffix: gstatic.com, suffix: googleapis.com, suffix: googleusercontent.com, suffix: gemini.google.com) -> google_ai
          domain(suffix: makersuite.google.com, suffix: alkalimakersuite.googleapis.com, suffix: generativelanguage.googleapis.com, suffix: clients6.google.com) -> google_ai
          domain(suffix: chatgpt.com, suffix: openai.com, suffix: itch.io) -> google_ai


          # 11. 遥测屏蔽列表
          domain(suffix: xtrapath1.izatcloud.net, suffix: xtrapath2.izatcloud.net, suffix: xtrapath3.izatcloud.net, suffix: cloud.izatcloud.net) -> block
          domain(suffix: telemetry.nvidia.com, suffix: events.gfe.nvidia.com, suffix: gfe.nvidia.com, suffix: accounts.nvgs.nvidia.com) -> block
          dip(216.228.112.0/20) -> block
          dport(16992, 16993) -> block
          domain(suffix: ocsp.apple.com, suffix: metrics.apple.com, suffix: api-global.apple-cloudkit.com) -> block
          domain(suffix: android.bugreport.google.com, suffix: telemetry.google.com) -> block
          domain(suffix: sgic.gov.cn, suffix: miit.gov.cn) -> block
          domain(keyword: fanzha) -> block

          fallback: for1
      }
    '';
  };
}
