# /etc/nixos/modules/dae.nix
{ config, pkgs, lib, ... }:

let
  bestOpennicIp =
    if builtins.pathExists /etc/nixos/modules/opennic-tester/best_opennic.txt
    then lib.strings.trim (builtins.readFile /etc/nixos/modules/opennic-tester/best_opennic.txt)
    else "95.216.99.249";
in

{
  networking.getaddrinfo.enable = true;
  networking.getaddrinfo.precedence = {
    "::1/128" = 50;
    "::/0" = 40;
    "2002::/16" = 30;
    "::/96" = 20;
    "::ffff:0:0/96" = 100;
  };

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
          # 關閉實驗性的本地快速重定向，防止長連接視頻流 (YouTube) 卡死斷開
          enable_local_tcp_fast_redirect: false
          wan_interface: auto
          auto_config_kernel_parameter: true
          tproxy_port_protect: true
          tcp_check_http_method: HEAD
          tcp_check_url: 'http://cp.cloudflare.com,1.1.1.1'
          udp_check_dns: 'dns.google:53,8.8.8.8'
          check_interval: 120s
          check_tolerance: 250ms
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
          my_sub: 'https://raw.githubusercontent.com/zhuhaiuk/free-nodes/main/clash_config.yaml'
          my_sub: 'https://raw.githubusercontent.com/zhuhaiuk/free-nodes/main/nodes.txt'
          # my_sub: 'https://raw.githubusercontent.com/python-net-dev/anytls-vless-reality-hysteria2-tuic-ss/refs/heads/main/.github/links/clash.yaml'
      }

      # =======================================================
      # ⭐️ 穩定極速 DNS 解析（海外解析強制走 TCP 代理，徹底根絕 GFW 投毒）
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
            qname(geosite:cn, suffix: cn, geosite:steam@cn, suffix: steamcontent.com, suffix: steamserver.net, suffix: steampipe.akamaized.net) -> ali
            fallback: ocf
          }
          response {
            fallback: accept
          }
        }
      }

      # =======================================================
      # ⭐️ 核心節點池
      # =======================================================
      group {
          # 1. GitHub 專屬探測池（拉長間隔與容差，避免拉代碼中途切換）
          github_group {
              policy: min_moving_avg
              tcp_check_url: 'http://cp.cloudflare.com,1.1.1.1'
              tcp_check_http_method: HEAD
              check_interval: 180s
              check_tolerance: 300ms
              filter: !name(regex: '2倍|3倍|4倍|5倍|6倍|8倍|10倍|2x|3x|4x|6x|2X|3X|4X|6X|剩余|到期|客服|支持AI')
          }

          # 2. YouTube & Gettr 專屬高速媒體流池（改用極輕量 204 探針 + 180s/300ms 防播放途中切節點斷流）
          media_group {
              policy: min_moving_avg
              tcp_check_url: 'http://www.gstatic.com/generate_204'
              tcp_check_http_method: HEAD
              check_interval: 180s
              check_tolerance: 300ms
              filter: !name(regex: '2倍|3倍|4倍|5倍|6倍|8倍|10倍|2x|3x|4x|6x|2X|3X|4X|6X|剩余|到期|客服|支持AI')
          }

          # 3. Google AI Studio 專屬池（排除 HK/SG/廣州防風控）
          google_ai {
              policy: min_moving_avg
              tcp_check_url: 'http://www.gstatic.com/generate_204'
              tcp_check_http_method: HEAD
              check_interval: 180s
              check_tolerance: 300ms
              filter: name(regex: 'tw|TW|台灣|台湾|us|US|美國|美国|uk|UK|英國|英国|jp|JP|日本|my|MY|馬來|马来|kr|KR|韓國|韩国') && !name(regex: 'sg|SG|新加坡|hk|HK|香港|广州|廣州|2倍|3倍|4倍|5倍|6倍|8倍|10倍|2x|3x|4x|6x|2X|3X|4X|6X|剩余|到期|客服|支持AI')
          }

          # 4. 日常通用池
          for1 {
              policy: min_moving_avg
              filter: !name(regex: '2倍|3倍|4倍|5倍|6倍|8倍|10倍|2x|3x|4x|6x|2X|3X|4X|6X|剩余|到期|客服|支持AI')
          }

          # 5. 大流量下載池
          dl {
              policy: min_moving_avg
              filter: !name(regex: '2倍|3倍|4倍|5倍|6倍|8倍|10倍|2x|3x|4x|6x|2X|3X|4X|6X|剩余|到期|客服')
          }
      }

      # =======================================================
      # ⭐️ 路由分流規則（嚴格從上到下匹配）
      # =======================================================
      routing {
          ipversion(6) -> block

          # 1. 內網與系統基礎進程直連（⚠️ 絕對不能写 direct(must)：意思是 “连 DNS 劫持也一起强制跳过！）
          dip(geoip:private) -> direct
          pname(NetworkManager, nm-dispatcher, dhcpcd, systemd-resolved, systemd-networkd, wpa_supplicant, iwd, nix) -> direct(must)

          # 2. 国内 DNS 直連防回環；海外 DNS (8.8.8.8 / 1.1.1.1) 明確走代理防投毒
          dip(223.5.5.5, 223.6.6.6, 119.29.29.29) -> direct
          dip(8.8.8.8, 1.1.1.1) -> for1

          # 3. 鎖死 Ollama 及其模型存儲域名走直連
          pname(.ollama-wrapped, ollama, ollama-cuda, ollama-rocm, ollama-vulkan) -> direct(must)
          domain(suffix: ollama.com, suffix: ollama.ai, suffix: cloudflarestorage.com) -> direct

          # 4. 其余下載與特定應用直連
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

          # 5. NixOS 與國內鏡像直連
          domain(suffix: nixos.org, suffix: nixos.org.cn, suffix: cachix.org) -> direct
          domain(suffix: tsinghua.edu.cn, suffix: ustc.edu.cn, suffix: sjtu.edu.cn, suffix: edu.cn, suffix: gitee.com) -> direct

          # 6. 國內域名直連（注意：dip(geoip:cn) 已移到海外域名規則下面，防止被污染 IP 誤傷海外域名）
          domain(geosite:cn) -> direct
          domain(suffix: z.luxury, suffix: rockey-repo.org, suffix: valve.net, suffix: cloudflare.com) -> direct

          # 7. 遊戲與特定代理規則
          pname(Launcher.exe, LauncherPatcher.exe, SocialClubHelper.exe, PlayGTAV.exe) -> for1
          domain(suffix: rockstargames.com, suffix: rsg.sc) -> for1
          pname(lotroclient64.exe, lotroclient.exe, LotroLauncher.exe, wine64-preloader) -> dl
          domain(suffix: lotro.com, suffix: standingstonegames.com, suffix: turbine.com) -> dl
          dip(198.252.160.0/24) -> dl

          # 8. Steam 分流
          domain(geosite: steam@cn) -> direct
          domain(suffix: steamcontent.com, suffix: steampipe.akamaized.net, suffix: steam4shared.com) -> direct
          domain(suffix: steamstatic.com, suffix: steampowered.com, suffix: steamcommunity.com, suffix: steamusercontent.com, suffix: fastly.net) -> for1

          # 9. GitHub 專屬分流
          domain(suffix: github.com, suffix: githubusercontent.com, suffix: githubassets.com, suffix: ghcr.io, suffix: github.io) -> github_group
          domain(keyword: "github") -> github_group
          pname(git, ssh) -> github_group

          # 10. YouTube / YouTube Kids & Gettr 專屬媒體池（統一出口 + 屏蔽 QUIC 強制 TCP）
          domain(suffix: youtube.com, suffix: youtubekids.com, suffix: youtu.be, suffix: ytimg.com, suffix: googlevideo.com, suffix: ggpht.com, suffix: gettr.com) && l4proto(udp) && dport(443) -> block
          domain(suffix: youtube.com, suffix: youtubekids.com, suffix: youtu.be, suffix: ytimg.com, suffix: googlevideo.com, suffix: ggpht.com, suffix: youtube-nocookie.com, suffix: jnn-pa.googleapis.com, suffix: youtubei.googleapis.com, suffix: doubleclick.net, suffix: googlesyndication.com, suffix: googleadservices.com) -> media_group
          domain(suffix: gettr.com, suffix: gettr.us, suffix: gettrapi.com) -> media_group
          
          # 11. Google AI Studio & 大模型專屬池
          domain(suffix: aistudio.google.com, suffix: gemini.google.com, suffix: ai.google.dev, suffix: google.dev, suffix: labs.google) -> google_ai
          domain(suffix: makersuite.google.com, suffix: alkalimakersuite.googleapis.com, suffix: generativelanguage.googleapis.com, suffix: clients6.google.com) -> google_ai
          domain(suffix: google.com, suffix: gstatic.com, suffix: googleapis.com, suffix: googleusercontent.com) -> google_ai
          domain(suffix: chatgpt.com, suffix: openai.com, suffix: oaistatic.com, suffix: oaiusercontent.com, suffix: itch.io) -> google_ai

          # 12. Discord & 其他常用工具
          domain(suffix: discord.gg, suffix: discord.com, suffix: discordapp.com, suffix: discordapp.net, suffix: discord.media) -> for1
          domain(suffix: gitlab.com, suffix: mega.nz, suffix: winehq.org, suffix: grok.com) -> for1
          domain(keyword: "pornhub") -> dl
          pname(curl, wget, discord, fi6s) -> for1

          # 13. 遙測屏蔽列表（僅屏蔽遙測子域名，不誤殺主站）
          domain(suffix: xtrapath1.izatcloud.net, suffix: xtrapath2.izatcloud.net, suffix: xtrapath3.izatcloud.net, suffix: cloud.izatcloud.net) -> block
          domain(suffix: telemetry.nvidia.com, suffix: events.gfe.nvidia.com, suffix: gfe.nvidia.com, suffix: accounts.nvgs.nvidia.com) -> block
          dip(216.228.112.0/20) -> block
          dport(16992, 16993) -> block
          domain(suffix: ocsp.apple.com, suffix: metrics.apple.com, suffix: api-global.apple-cloudkit.com) -> block
          domain(suffix: android.bugreport.google.com, suffix: telemetry.google.com) -> block
          domain(suffix: sgic.gov.cn, suffix: miit.gov.cn) -> block
          domain(keyword: fanzha) -> block

          # 14. 國內 IP 直連放這裡，確保前面所有海外域名都能走代理
          dip(geoip:cn) -> direct

          fallback: for1
      }
    '';
  };
}
