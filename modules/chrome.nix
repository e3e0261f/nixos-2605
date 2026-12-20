# /etc/nixos/modules/chrome.nix
{ pkgs, lib, ... }:

let
  # 1. 定义全局 mpv 快捷键配置 (input.conf)
  mpvInputConf = pkgs.writeText "input.conf" ''
    Alt+d run "/bin/sh" "-c" "${pkgs.yt-dlp}/bin/yt-dlp -P ~/Downloads '\$\{path}' && ${pkgs.libnotify}/bin/notify-send 'MPV 下载完成' '\$\{media-title}'" ; show-text "后台开始下载: \$\{media-title}"
  '';

  # 2. 包装定制版 mpv，自动加载上述 input.conf 并集成 yt-dlp
  customMpv = pkgs.mpv.override {
    extraMakeWrapperArgs = [
      "--add-flags"
      "--input-conf=${mpvInputConf}"
    ];
  };

  # 3. 极简 Python HTTP 接收器（调用上面定制好的 customMpv）
  mpvBridge = pkgs.writeScript "mpv-bridge" ''
    #!${pkgs.python3}/bin/python3
    from http.server import BaseHTTPRequestHandler, HTTPServer
    import urllib.parse, subprocess

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            qs = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
            url = qs.get("url", [None])[0]
            if url:
                subprocess.Popen(["${customMpv}/bin/mpv", url])
            self.send_response(200)
            self.send_header("Access-Control-Allow-Origin", "*")
            self.end_headers()
            self.wfile.write(b"ok")
        def log_message(self, *args):
            pass

    HTTPServer(("127.0.0.1", 19888), Handler).serve_forever()
  '';
in
{
  programs.chromium.enable = lib.mkForce false;

  # 4. 后台自启的本机桥梁服务
  systemd.user.services.mpv-bridge = {
    description = "Local HTTP bridge to launch MPV";
    wantedBy = [ "default.target" ];
    serviceConfig = {
      ExecStart = "${mpvBridge}";
      Restart = "always";
    };
  };

  # 5. 安装系统级软件包（注意：如果其他模块里也写了 pkgs.mpv，建议删掉重复的，避免冲突）
  environment.systemPackages = [
    customMpv
    pkgs.yt-dlp
    pkgs.libnotify
    (pkgs.google-chrome.override {
      commandLineArgs = [
        "--ozone-platform-hint=auto"
        "--enable-wayland-ime"
        "--enable-features=WaylandWindowDecorations"
      ];
    })
  ];
}

