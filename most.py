"""Pośrednik tylko do odczytu z lokalnego serwera terminala v63 lub nowszego."""
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
import http.client,json

ORIGIN='https://bsmotionstudio-bot.github.io'
class View(BaseHTTPRequestHandler):
    def log_message(self,*a):
        pass
    def reply(self,code,raw=b''):
        self.send_response(code)
        self.send_header('Cache-Control','no-store')
        self.send_header('Content-Type','application/json')
        self.send_header('Access-Control-Allow-Origin',ORIGIN)
        self.send_header('Access-Control-Allow-Methods','GET, OPTIONS')
        self.send_header('Access-Control-Allow-Private-Network','true')
        self.send_header('Content-Length',str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)
    def allowed(self):
        return (self.path=='/stan' and self.headers.get('Origin')==ORIGIN
                and self.headers.get('Host','').endswith('.ts.net')
                and self.headers.get('Tailscale-User-Login'))
    def do_OPTIONS(self):
        self.reply(204 if self.allowed() else 403)
    def do_GET(self):
        if not self.allowed():
            return self.reply(403)
        c=http.client.HTTPConnection('127.0.0.1',8873,timeout=4)
        try:
            c.request('GET','/stan')
            res=c.getresponse()
            raw=res.read(1000000)
            if res.status!=200 or not json.loads(raw).get('items'):
                return self.reply(503)
            self.reply(200,raw)
        except (ValueError,OSError,http.client.HTTPException,AttributeError):
            self.reply(503)
        finally:
            c.close()

if __name__=='__main__':
    ThreadingHTTPServer(('127.0.0.1',8874),View).serve_forever()
