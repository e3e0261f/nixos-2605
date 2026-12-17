# /etc/nixos/modules/dae-h3.nix (或 dae.nix)
# echo '1' > /proc/sys/net/ipv6/conf/<ifname|all|default>/disable_ipv6
# sysctl net.ipv6.conf.<ifname|all|default>.disable_ipv6=1
{ config, pkgs, lib, ... }:   # 1️⃣ 這裡原本只有 { pkgs, lib, ... }:，要加上 config

let
  # unstable = import (builtins.fetchTarball "https://mirrors.cernet.edu.cn/nix-channels/nixos-unstable/nixexprs.tar.xz") { };
  unstable = import (builtins.fetchTarball {
    url = "https://mirrors.cernet.edu.cn/nix-channels/nixos-unstable/nixexprs.tar.xz";
    sha256 = "1vs06f1y06np3sa22mxzv3cylns83mh6vsspvj4754jdi378xhnf";
  }) { };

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
    package = unstable.dae;   # ⭐ 服務與上面的指令都會一起變成 2.1.3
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
            # Enable fast redirect for local TCP connections. There is a known kernel issue that breaks certain clients/proxies, such as nadoo/glider. Users may enable this experimental option at their own risks.
          enable_local_tcp_fast_redirect: true
            # The LAN interface to bind. Use it if you want to proxy LAN.
            # Multiple interfaces split by ",".
          lan_interface: wlp8s0, auto
            # The WAN interface to bind. Use it if you want to proxy localhost.
            # Multiple interfaces split by ",". Use "auto" to auto detect.
          wan_interface: auto
            # Automatically configure Linux kernel parameters like ip_forward and send_redirects. Check out
            # https://github.com/daeuniverse/dae/blob/main/docs/en/user-guide/kernel-parameters.md to see what will dae do.
          auto_config_kernel_parameter: true
            # 尝试把 DNS 监听绑定到本地回环地址
            # dns_listen: 127.0.0.1:53 
          tproxy_port_protect: true
            # This DNS will be used to check UDP connectivity of nodes. And if dns_upstream below contains tcp, it also be used to check
            # TCP DNS connectivity of nodes.
            # First is URL, others are IP addresses if given.
            # This DNS should have both IPv4 and IPv6 if you have double stack in local.
            # udp_check_dns: 'dns.google:53'
            # udp_check_dns: 'dns.google:53,8.8.8.8,2001:4860:4860::8888'
            # The HTTP request method to `tcp_check_url`. Use 'HEAD' by default because some server implementations bypass
            # accounting for this kind of traffic.
          tcp_check_http_method: HEAD
            # 🌟【核心降級修復】縮短健康度探測間隔與超時時間
            # 配置刷新时间
          check_interval: 1060s
            # 探測超時時間
          check_tolerance: 50ms
          tcp_check_url: 'http://1.1.1.1'
          udp_check_dns: '8.8.8.8:53'
          check_dns_tcp: false
            # 確保健康檢查網址穩定且支援雙棧或純 v4
            # Timeout to waiting for first data sending for sniffing. It is always 0 if dial_mode is ip. Set it higher is useful
            # in high latency LAN network.
          sniffing_timeout: 100ms
            # TLS implementation. tls is to use Go's crypto/tls. utls is to use uTLS, which can imitate browser's Client Hello.
          tls_implementation: utls
            # The Client Hello ID for uTLS to imitate. This takes effect only if tls_implementation is utls.
            # See more: https://github.com/daeuniverse/dae/blob/331fa23c16/component/outbound/transport/tls/utls.go#L17
          utls_imitate: chrome_auto
            # Multipath TCP (MPTCP) support. If is true, dae will try to use MPTCP to connect all nodes, but it will only take
            # effects when the node supports MPTCP. It can use for load balance and failover to multiple interfaces and IPs.
          mptcp: false
            # The maximum bandwidth for accessing the Internet. It is useful for some specific protocols (e.g., Hysteria2),
            # which will perform better with bandwith information provided. The unit can be b, kb, mb, gb, tb or bytes per second.
            # supported formats: https://v2.hysteria.network/docs/advanced/Full-Client-Config/#bandwidth
          bandwidth_max_tx: '50 mbps' # uplink, or '200 m' or '200 mb' or '200 mbps' or 25000000(which is 200/8*1000*1000)
          bandwidth_max_rx: '1 gbps' # downlink, or '1 g' or '1 gb' or '1 gbps' or 125000000(which is 1000/8*1000*1000)
      }

      subscription {
          my_sub: 'https://link.rockey-repo.org/link/CEYCDf96zE5dU6gY'
          my_sub: 'https://103.23.88.108/sub?target=clash&url=https://103.23.88.108/link/CEYCDf96zE5dU6gY&insert=false&config=http%3A%2F%2F103.23.88.108%2FACL4SSR_Online_Full_NoAuto1.ini&filename=%E5%87%A0%E9%B8%A1%E6%96%B0%E7%89%88%E8%AE%A2%E9%98%85&emoji=true&list=false&xudp=false&udp=false&tfo=false&expand=true&scv=true&fdn=false&new_name=true&filename=Jiji'
          my_sub: 'https://103.23.88.108/link/CEYCDf96zE5dU6gY'
          my_sub: 'https://link.rockey-repo.org/link/CEYCDf96zE5dU6gY?sub=4'
          my_sub: 'https://link.rockey-repo.org/link/CEYCDf96zE5dU6gY?sub=3'
          my_sub: 'https://link.rockey-repo.org/link/CEYCDf96zE5dU6gY?clash=2'
      }

      node {
        # 台灣 (10)
        tw_01: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14121?sni=doa9wox4.frontlesscodes.com'
        tw_02: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14122?sni=97v2dh1r.frontlesscodes.com'
        tw_03: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14123?sni=df3uvvqt.frontlesscodes.com'
        tw_04: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14124?sni=1ir4rc1n.frontlesscodes.com'
        tw_05: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14125?sni=44ir23ga.frontlesscodes.com'
        tw_06: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14126?sni=zm47dnh.frontlesscodes.com'
        tw_07: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14127?sni=a3490c9k.frontlesscodes.com'
        tw_08: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14128?sni=1g92k8qh.frontlesscodes.com'
        tw_09: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14129?sni=b4nrhqh8.frontlesscodes.com'
        tw_10: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14130?sni=84chrii9.frontlesscodes.com'

        # 香港 (20)
        hk_01: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14101?sni=9fxw0ksh.frontlesscodes.com'
        hk_02: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14102?sni=6d1dj2ao.frontlesscodes.com'
        hk_03: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14103?sni=5iljw8hk.frontlesscodes.com'
        hk_04: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14104?sni=ojfz36v.frontlesscodes.com'
        hk_05: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14105?sni=1c215eoq.frontlesscodes.com'
        hk_06: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14106?sni=91dienzy.frontlesscodes.com'
        hk_07: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14107?sni=75ks8cbb.frontlesscodes.com'
        hk_08: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14108?sni=2npni1hu.frontlesscodes.com'
        hk_09: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14109?sni=4kimuqcb.frontlesscodes.com'
        hk_10: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14110?sni=8e6kmumr.frontlesscodes.com'
        hk_11: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14111?sni=4qm3hbvl.frontlesscodes.com'
        hk_12: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14112?sni=4c2h6vf6.frontlesscodes.com'
        hk_13: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14113?sni=4id57ga6.frontlesscodes.com'
        hk_14: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14114?sni=6q4whagf.frontlesscodes.com'
        hk_15: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14115?sni=dq1gll8z.frontlesscodes.com'
        hk_16: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14116?sni=7zb4ma5q.frontlesscodes.com'
        hk_17: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14117?sni=cn1aqugk.frontlesscodes.com'
        hk_18: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14118?sni=d18s7ede.frontlesscodes.com'
        hk_19: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14119?sni=5jsqklri.frontlesscodes.com'
        hk_20: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14120?sni=6owf92hd.frontlesscodes.com'

        # 新加坡 (10)
        sg_01: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14131?sni=czflzrch.frontlesscodes.com'
        sg_02: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14132?sni=4h2qwzz7.frontlesscodes.com'
        sg_03: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14133?sni=9gv17uzp.frontlesscodes.com'
        sg_04: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14134?sni=1rh91bze.frontlesscodes.com'
        sg_05: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14135?sni=76qpqzls.frontlesscodes.com'
        sg_06: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14136?sni=as9zat77.frontlesscodes.com'
        sg_07: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14137?sni=bzthgnaq.frontlesscodes.com'
        sg_08: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14138?sni=56i7z1ux.frontlesscodes.com'
        sg_09: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14139?sni=7mjsktlj.frontlesscodes.com'
        sg_10: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14140?sni=d2d1srdk.frontlesscodes.com'

        # 日本 (10)
        jp_01: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14141?sni=9qaqulg.frontlesscodes.com'
        jp_02: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14142?sni=bh2gyh7o.frontlesscodes.com'
        jp_03: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14143?sni=i5eu871.frontlesscodes.com'
        jp_04: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14144?sni=8km2ohrd.frontlesscodes.com'
        jp_05: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14145?sni=c11wr0x9.frontlesscodes.com'
        jp_06: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14146?sni=b4e0hxun.frontlesscodes.com'
        jp_07: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14147?sni=dhca4v5p.frontlesscodes.com'
        jp_08: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14148?sni=29g0dt6.frontlesscodes.com'
        jp_09: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14149?sni=duizni4j.frontlesscodes.com'
        jp_10: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14150?sni=9r9vkiqn.frontlesscodes.com'

        # 美國 (10)
        us_01: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14151?sni=aay64bg3.frontlesscodes.com'
        us_02: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14152?sni=clksglbj.frontlesscodes.com'
        us_03: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14153?sni=5kqdavcr.frontlesscodes.com'
        us_04: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14154?sni=9storl8b.frontlesscodes.com'
        us_05: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14155?sni=2cvk3jgr.frontlesscodes.com'
        us_06: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14156?sni=2bexx397.frontlesscodes.com'
        us_07: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14157?sni=a80g1c8q.frontlesscodes.com'
        us_08: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14158?sni=73maxcmu.frontlesscodes.com'
        us_09: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14159?sni=bgrwfv4x.frontlesscodes.com'
        us_10: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14160?sni=9gk7qddy.frontlesscodes.com'

        # 英國 (5)
        uk_01: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14161?sni=ccc5v4ra.frontlesscodes.com'
        uk_02: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14162?sni=51b57i9b.frontlesscodes.com'
        uk_03: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14163?sni=9krmvtay.frontlesscodes.com'
        uk_04: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14164?sni=bqli2ayi.frontlesscodes.com'
        uk_05: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14165?sni=de3ism8c.frontlesscodes.com'

        # 馬來西亞 (5)
        my_01: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14166?sni=b7gn28qn.frontlesscodes.com'
        my_02: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14167?sni=8a09ztrp.frontlesscodes.com'
        my_03: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14168?sni=cdn8o37r.frontlesscodes.com'
        my_04: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14169?sni=9vmykfk4.frontlesscodes.com'
        my_05: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14170?sni=2u2s9r88.frontlesscodes.com'

        # 土耳其 (2)
        tr_01: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14197?sni=crkykeu0.frontlesscodes.com'
        tr_02: 'anytls://f087bafe-4ddc-4a2f-a9b5-546941c24cef@axtuapp-vhrvz4zqn.lmigz21pc.llguanglisf.com:14198?sni=cbp1angk.frontlesscodes.com'
      }

      # =======================================================
      # ⭐️ 穩定極速 DNS 解析
      # =======================================================
       dns {
         upstream {
           ali: 'udp://223.5.5.5:53'
           cf: 'https://cloudflare-dns.com'
           gg: 'tcp+udp://8.8.8.8:53'
           ocf: 'tcp+udp://${bestOpennicIp}:53'
           oocf: 'tcp+udp://95.216.99.249:53'
          apex_doh: 'https://fldv1.apiv2.a047.com/api-v2/AbXxDO0KgeEiu1lHNYNCvBNac5Tn7I1lyHtrr6xB0h042JdeH0wc2e0lv1swmlqfpY5tiYyK5ude'
         }
         routing {
           request {
             qtype(https) -> reject
             qtype(aaaa) -> reject
             qname(geosite:cn) -> ali
             qname(suffix: llguanglisf.com) -> apex_doh
             fallback: oocf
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
              filter: !name(regex: 'jp|sg|SG|hk|HK|广州|剩余|到期|3x|客服|支持AI|VN')
          }

      }

      # =======================================================
      # ⭐️ 路由分流規則（嚴格從上到下匹配）
      # =======================================================
      routing {
          # 1. 组播 / 链路本地 / 局域网私有 IPv6 直连放行
          # ipversion(6) && dip(ff00::/8, fe80::/10, fc00::/7) -> direct
          # 2. 如果希望国内 IPv6 走直连放行（需已配置 geoip dat），可放在 block 之前：
          ipversion(6) && dip(geoip:cn) -> direct
          ipversion(6) -> block
          
          # ⭐️【第 0 級最高優先】：系統底層、遊戲與核心直連
          #
          # l4proto(icmp) -> direct
          #
            # 1. 讓鏡像站域名走直連
          domain(suffix: hf-mirror.com) -> direct

          # 2. 【最關鍵】鎖死整個下載程序不准走代理！
          pname(.ollama-wrapped, ollama) -> direct

          # 1. R 星啟動器與網域改走代理 (for1)
          pname(Launcher.exe, LauncherPatcher.exe, SocialClubHelper.exe, PlayGTAV.exe) -> for1
          domain(suffix: rockstargames.com, suffix: rsg.sc) -> for1

          # 或是透過網域分流
          domain(suffix: rockstargames.com, suffix: rsg.sc) -> direct

          # # 其餘由遊戲進程發出的流量（如 TCP 登入驗證、更新下載）走代理
          pname(Albion-Online, albion-online) -> dl
          # # 1. Albion Online：登入與網頁走代理，遊戲世界(UDP)走直連
          domain(suffix: albiononline.com) -> direct
          domain(keyword: "albion.zone") -> direct
          # # 關鍵規則：將遊戲進程的 UDP 流量強制直連（解決高延遲）
          pname(Albion-Online, albion-online) -> direct

          # 1. 根據進程名稱強制走代理（針對 Linux / Wine / Proton 遊戲主程式）
          pname(lotroclient64.exe, lotroclient.exe, LotroLauncher.exe, wine64-preloader, wineserver) -> dl
          # 2. 根據《指環王OL》官方網域與美服伺服器 IP 段走代理（雙重保險）
          domain(suffix: lotro.com, suffix: standingstonegames.com, suffix: turbine.com) -> dl
          dip(198.252.160.0/24) -> dl

          
          # 确保给 Flatpak 的本地流量放行
          domain(keyword: dl.flathub.org) -> direct
          domain(keyword: hinet.net) -> direct
          
          domain(keyword: "argotunnel.com") -> direct
          domain(keyword: "cloudflare.com") -> dl
          pname(gix, Counter-Strike) -> direct(must)
          pname(Team, tf_linux64) -> direct
          # wow
          domain(keyword: "akamaitechnologies") -> direct
          pname(Wow.exe, Agent.exe) -> direct
          pname(Battle.net.exe) -> direct
          pname(wine, wineserver, winedevice.exe) -> direct
          
          # 2. Steam 流量精準分流
          # 下載伺服器域名字尾匹配（直連）
          domain(suffix: steamcontent.com) -> direct
          domain(suffix: steampipe.akamaized.net) -> direct
          domain(suffix: steam4shared.com) -> direct
          # Steam 官方更新與內容 CDN 全部強制走代理 (for1)
          domain(suffix: steamstatic.com) -> for1
          domain(suffix: steampowered.com) -> for1
          domain(suffix: steamcommunity.com) -> for1
          domain(suffix: steamusercontent.com) -> for1
          domain(suffix: fastly.net) -> for1
          domain(suffix: steamstatic.com) -> for1
          domain(keyword: "steamstatic.com") -> for1
          domain(keyword: "gettr.com") -> dl
          domain(keyword: "pornhub") -> dl
          domain(keyword: "github") -> for1
    
          # 【修正】Steam 國內下載/語音直連
          domain(geosite: steam@cn) -> direct
          # 让原神 / HoYoPlay 的下载与更新服务器走本地直连
          domain(suffix: hoyoverse.com, suffix: mihoyo.com, suffix: yuanshen.com) -> direct
          domain(keyword: autopatch) -> direct
          domain(keyword: deploy.static.akamaitechnologies.com) -> direct
          domain(suffix: winehq.org) -> for1

          # 【修正】Steam 商店、社群、圖片 CDN 強制走代理
          # domain(geosite: steam) -> for1
          # domain(suffix: steamstatic.com) -> for1
          # domain(suffix: steampowered.com) -> for1
          # domain(suffix: steamcommunity.com) -> for1
          # domain(suffix: steamusercontent.com) -> for1
          # domain(suffix: akamaized.net) -> direct
          # domain(suffix: steamloopback.host) -> for1
          # domain(suffix: steamapi-a.akamaihd.net) -> for1
          # domain(suffix: valve-networks.com) -> for1
          # domain(suffix: valvesoftware.com) -> for1

          # 3. 强制让本地的网络管理器（NetworkManager）和系统内核流量直连
          pname(NetworkManager, nm-dispatcher, dhcpcd, systemd-resolved, systemd-networkd, wpa_supplicant, iwd, dae, tf_linux64, nix) -> direct(must)

          # DNS直連防回環
           dip(223.5.5.5, 223.6.6.6, 119.29.29.29, 8.8.8.8, 192.168.1.0/24, 192.168.2.0/24, 192.168.99.0/24) -> direct
           dip(95.216.99.249, 104.64.128.211, 172.104.178.107, 103.1.184.110) -> direct
          
          # 22 port
          dip(192.168.2.0/24) && dport(22) -> google_ai
          # dport(22) -> for1

          # ⭐️【第 1 級：核心修復 3】正式加入 Geo 國內流量全直連！
          # （不管台灣節點卡死成什麼樣，所有國內網站 100% 走本機千兆直連，絕不掉線！）
          domain(geosite:cn) -> direct
          dip(geoip:cn) -> direct

          # 補充特定直連域名
          domain(suffix: z.luxury, suffix: rockey-repo.org) -> direct(must)
          domain(suffix: edu.cn) -> direct(must)
          domain(suffix: valve.net) -> direct(must)
          domain(suffix: cloudflare.com) -> direct
          domain(suffix: grok.com) -> for1

              # 1. 将 NixOS 官方及核心域名全部设置为直连
          domain(suffix: nixos.org) -> direct
          domain(suffix: nixos.org.cn) -> direct
          domain(suffix: cachix.org) -> direct  # 如果你用了 cachix 缓存

          # 2. 如果你使用了国内的镜像站，也必须确保它们直连
          domain(suffix: tsinghua.edu.cn) -> direct
          domain(suffix: ustc.edu.cn) -> direct
          domain(suffix: sjtu.edu.cn) -> direct

          # 1. Discord 核心全家桶（API + Gateway WebSocket + 媒体 CDN）
          domain(suffix: discord.gg) -> for1
          domain(suffix: discord.com) -> for1
          domain(suffix: discordapp.com) -> for1
          domain(suffix: discordapp.net) -> for1
          domain(suffix: discord.media) -> for1
          domain(suffix: gateway.discord.gg) -> for1

          # ⭐️【第 2 級】：Google AI 專屬池
          domain(suffix: aistudio.google.com) -> google_ai
          domain(suffix: google, suffix: google.dev, suffix: ai.google.dev) -> google_ai
          domain(suffix: gstatic.com, suffix: googleapis.com) -> google_ai
          domain(suffix: googleusercontent.com, suffix: gemini.google.com) -> google_ai
          domain(suffix: makersuite.google.com, suffix: alkalimakersuite.googleapis.com) -> google_ai
          domain(suffix: generativelanguage.googleapis.com, suffix: clients6.google.com) -> google_ai
          domain(suffix: chatgpt) -> google_ai

          # ⭐️【第 3 級】：開發與特定應用走代理
          pname(git) -> for1
          domain(suffix: github.com, suffix: gitlab.com, suffix: githubusercontent.com) -> for1
          domain(suffix: gitee.com) -> direct
          domain(suffix: itch.io) -> google_ai
          pname(curl, wget) -> for1
          # 修正筆誤：google-chrome 是進程名 (pname)，不是 domain
          pname(google-chrome, chrome, discord) -> for1
          domain(suffix: mega.nz) -> for1
          domain(suffix:discord) -> for1
          # 直连下载会遭遇严重的GFW丢包、连接重置和反复重试。
          # 这进一步打烂Wi-Fi 吞吐，导致 dae 的后台探测包彻底发不出去。
          # pname(aria2c) && !domain(geosite:cn) -> for1
          pname(aria2c) -> direct
          pname(fi6s) -> for1

          dip(geoip:private) -> direct(must)

      # =====================================================================
      # 黑暗企业与不透明遥测数据内核级封锁列表 (Block List for Core Telemetry)
      # =====================================================================
          # # 1. 高通 (Qualcomm) 基带影子通道阻断
          # domain(suffix: izatcloud.net) -> block
          domain(suffix: xtrapath1.izatcloud.net) -> block
          domain(suffix: xtrapath2.izatcloud.net) -> block
          domain(suffix: xtrapath3.izatcloud.net) -> block
          domain(suffix: cloud.izatcloud.net) -> block
          
          # 2. 英伟达 (NVIDIA) 显卡不透明遥测阻断
          domain(suffix: telemetry.nvidia.com) -> block
          domain(suffix: events.gfe.nvidia.com) -> block
          domain(suffix: gfe.nvidia.com) -> block
          domain(suffix: accounts.nvgs.nvidia.com) -> block
          dip(216.228.112.0/20) -> block

          # # 3. 英特尔 (Intel) ME 硬件级中控端口内核拦截
          # # Intel ME 常驻本地 16992(明文) 和 16993(TLS) 端口进行影子管理
          dport(16992, 16993) -> block

          # # 4. 苹果 (Apple) 系统级设备行为回执阻断
          domain(suffix: ocsp.apple.com) -> block
          domain(suffix: metrics.apple.com) -> block
          domain(suffix: api-global.apple-cloudkit.com) -> block

          # # 5. 谷歌 (Google) 数据收割与遥测阻断
          domain(suffix: android.bugreport.google.com) -> block
          domain(suffix: telemetry.google.com) -> block

          # # 6. 国家级骨干网监与反诈数据闸口阻断
          domain(suffix: sgic.gov.cn) -> block
          domain(suffix: miit.gov.cn) -> block
          domain(keyword: fanzha) -> block
          # ⭐️【終極兜底】：國外未知流量走 1倍 for1 省錢池！
          fallback: for1
      }
    '';
  };
}
