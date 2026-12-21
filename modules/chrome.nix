# /etc/nixos/modules/chrome.nix
{ pkgs, lib, ... }:

let
  # 1. 独立的下载与 Mako 通知脚本（避免在 input.conf 里写复杂引号转义出错）
  mpvDownloadScript = pkgs.writeShellScript "mpv-download" ''
    URL="$1"
    TITLE="$2"
    NOTIFY="${pkgs.libnotify}/bin/notify-send"
    YTDLP="${pkgs.yt-dlp}/bin/yt-dlp"

    # 第一阶段：按下快捷键立刻弹窗确认
    "$NOTIFY" -a "MPV 下载器" "⏳ 开始后台下载" "$TITLE"

    # 执行下载并将日志写入临时文件，方便失败时提取原因
    LOG_FILE=$(mktemp)
    if "$YTDLP" -P "$HOME/Downloads" "$URL" > "$LOG_FILE" 2>&1; then
      # 第二阶段：成功弹窗
      "$NOTIFY" -a "MPV 下载器" "✅ 下载完成 (已存至 ~/Downloads)" "$TITLE"
    else
      # 第三阶段：失败红色紧急弹窗，并显示具体报错信息
      ERR_MSG=$(tail -n 2 "$LOG_FILE")
      "$NOTIFY" -u critical -a "MPV 下载器" "❌ 下载失败: $TITLE" "$ERR_MSG"
    fi
    rm -f "$LOG_FILE"
  '';

  # 2. 定义全局 mpv 快捷键配置 (Ctrl+d 触发)
  mpvInputConf = pkgs.writeText "input.conf" ''
    Ctrl+d show-text "已发送下载任务至后台..." ; run "${mpvDownloadScript}" "''${path}" "''${media-title}"
  '';

  # 3. 加上 --input-default-bindings=yes 完整保留所有原生默认快捷键
  customMpv = pkgs.mpv.override {
    extraMakeWrapperArgs = [
      "--add-flags"
      "--input-default-bindings=yes"
      "--add-flags"
      "--input-conf=${mpvInputConf}"
    ];
  };

  # 4. 极简 Python HTTP 接收器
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

  systemd.user.services.mpv-bridge = {
    description = "Local HTTP bridge to launch MPV";
    wantedBy = [ "default.target" ];
    serviceConfig = {
      ExecStart = "${mpvBridge}";
      Restart = "always";
    };
  };

  environment.systemPackages = [
    customMpv
    pkgs.yt-dlp
    pkgs.libnotify
    (pkgs.google-chrome.override {
      commandLineArgs = [
        "--ozone-platform-hint=auto"
        "--enable-wayland-ime"
        "--enable-features=WaylandWindowDecorations"
        "--enable-features=Vulkan,DefaultANGLEVulkan,VulkanFromANGLE"
      ];
    })
  ];
}
