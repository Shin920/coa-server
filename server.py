"""COA 발행 페이지 사내 서버.

public/ 폴더의 정적 파일만 내보냅니다. 표준 라이브러리만 씁니다(Python 3.9 이상).
cert.pem, key.pem 이 있으면 HTTPS, 없으면 HTTP로 뜹니다.

    python server.py              # 0.0.0.0:8447
    python server.py --port 9000
"""
import argparse
import http.server
import os
import ssl
import sys

BASE = os.path.dirname(os.path.abspath(__file__))
PUBLIC = os.path.join(BASE, "public")
CERT = os.path.join(BASE, "cert.pem")
KEY = os.path.join(BASE, "key.pem")

# pythonw(창 없이 실행)에서는 표준 출력이 없으므로 로그를 파일로 남김
if sys.stdout is None or sys.stderr is None:
    _log = open(os.path.join(BASE, "server.log"), "a", encoding="utf-8", buffering=1)
    sys.stdout = sys.stdout or _log
    sys.stderr = sys.stderr or _log


class Handler(http.server.SimpleHTTPRequestHandler):
    server_version = "COA/1"
    sys_version = ""
    timeout = 30  # 아무것도 보내지 않는 연결은 30초 뒤 끊음

    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=PUBLIC, **kwargs)

    def setup(self):
        super().setup()  # 소켓 시간 제한 적용
        # TLS 핸드셰이크를 요청 스레드에서 처리: 멈춘 연결 하나가 서버 전체를 막지 않도록
        if isinstance(self.request, ssl.SSLSocket):
            self.request.do_handshake()

    def list_directory(self, path):  # 폴더 목록은 보여주지 않음
        self.send_error(404)
        return None

    def end_headers(self):
        self.send_header("Cache-Control", "no-cache")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header("X-Frame-Options", "SAMEORIGIN")
        super().end_headers()

    def log_message(self, fmt, *args):
        sys.stdout.write("%s %s - %s\n" % (self.log_date_time_string(), self.client_address[0], fmt % args))
        sys.stdout.flush()


Handler.extensions_map.update({".html": "text/html; charset=utf-8", ".js": "text/javascript; charset=utf-8",
                               ".css": "text/css; charset=utf-8", ".webmanifest": "application/manifest+json"})


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--host", default=os.environ.get("COA_HOST", "0.0.0.0"))
    ap.add_argument("--port", type=int, default=int(os.environ.get("COA_PORT", "8447")))
    a = ap.parse_args()

    httpd = http.server.ThreadingHTTPServer((a.host, a.port), Handler)
    scheme = "http"
    if os.path.exists(CERT) and os.path.exists(KEY):
        ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        ctx.minimum_version = ssl.TLSVersion.TLSv1_2
        ctx.load_cert_chain(CERT, KEY)
        httpd.socket = ctx.wrap_socket(httpd.socket, server_side=True, do_handshake_on_connect=False)
        scheme = "https"
    print("COA 서버 시작: %s://%s:%d/" % (scheme, a.host, a.port), flush=True)
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
