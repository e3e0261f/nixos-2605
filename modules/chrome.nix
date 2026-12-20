{ pkgs, lib, ... }:

let
  mpvBridge = pkgs.writeScript "mpv-bridge" ''
    #!${pkgs.python3}/bin/python3
    from http.server import BaseHTTPRequestHandler, HTTPServer
    import urllib.parse, subprocess

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            qs = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
            url = qs.get("url", [None])[0]
            if url:
                subprocess.Popen(["${pkgs.mpv}/bin/mpv", url])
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
  systemd.user.services.mpv-bridge = {
    description = "Local HTTP bridge to launch MPV";
    wantedBy = [ "default.target" ];
    serviceConfig = {
      ExecStart = "${mpvBridge}";
      Restart = "always";
    };
  };
}
