"""Sirve la compilación web de prueba solo en este computador.

Uso: python serve.py <carpeta compilada> <puerto>
"""
import sys
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

PHONE_PAGE = Path(__file__).with_name('telefono.html')


class PreviewHandler(SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path.split('?')[0] == '/telefono.html':
            body = PHONE_PAGE.read_bytes()
            self.send_response(200)
            self.send_header('Content-Type', 'text/html; charset=utf-8')
            self.send_header('Content-Length', str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        super().do_GET()

    def end_headers(self):
        # Sin esto el navegador puede mostrar la compilación anterior.
        self.send_header('Cache-Control', 'no-cache')
        super().end_headers()

    def log_message(self, *args):
        pass


if __name__ == '__main__':
    handler = partial(PreviewHandler, directory=sys.argv[1])
    ThreadingHTTPServer(('127.0.0.1', int(sys.argv[2])), handler).serve_forever()
