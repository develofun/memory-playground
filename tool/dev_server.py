"""로컬 확인용 웹 서버: 브라우저가 예전 빌드를 캐시하지 않도록 no-store 헤더를 붙인다.

사용법: python3 tool/dev_server.py [포트=5560] [폴더=build/web]
"""

import functools
import http.server
import sys

port = int(sys.argv[1]) if len(sys.argv) > 1 else 5560
root = sys.argv[2] if len(sys.argv) > 2 else "build/web"


class NoCacheHandler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cache-Control", "no-store, must-revalidate")
        super().end_headers()


handler = functools.partial(NoCacheHandler, directory=root)
print(f"http://localhost:{port}  ({root}, 캐시 없음)")
http.server.ThreadingHTTPServer(("", port), handler).serve_forever()
