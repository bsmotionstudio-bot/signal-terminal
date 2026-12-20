"""Wyłącznie zaszyfrowany stan skanera. Bez udostępniania portu terminala."""
from http.server import BaseHTTPRequestHandler,HTTPServer
import os,json,http.client,secrets,base64,time
from pathlib import Path
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

folder=Path.home()/'.signal-live'
origin='https://bsmotionstudio-bot.github.io'
class View(BaseHTTPRequestHandler):
    def log_message(self,*a): pass
    def do_GET(self):
        if self.path!='/stan' or self.headers.get('Origin')!=origin:
            return self.send_error(403)
        try:
            if time.monotonic()-self.server.last>2:
                c=http.client.HTTPConnection('127.0.0.1',8873,timeout=3)
                try:
                    c.request('GET','/stan')
                    r=c.getresponse()
                    raw=r.read(1000000)
                    d=json.loads(raw)
                    if r.status!=200 or not d.get('items') or abs(time.time()-d['now'])>20:
                        raise ValueError()
                finally:
                    c.close()
                nonce=secrets.token_bytes(12)
                self.server.payload=nonce+self.server.cipher.encrypt(nonce,raw,None)
                self.server.last=time.monotonic()
            b=self.server.payload
        except Exception:
            return self.send_error(503)
        self.send_response(200)
        self.send_header('Cache-Control','no-store')
        self.send_header('Access-Control-Allow-Origin',origin)
        self.send_header('Content-Type','application/octet-stream')
        self.send_header('Content-Length',str(len(b)))
        self.end_headers();self.wfile.write(b)

if __name__=='__main__':
    os.umask(0o077)
    folder.mkdir(exist_ok=True,mode=0o700)
    key=folder/'klucz'
    if not key.exists():key.write_bytes(AESGCM.generate_key(bit_length=256))
    s=HTTPServer(('127.0.0.1',8875),View)
    s.cipher=AESGCM(key.read_bytes())
    s.last=float('-inf')
    s.serve_forever()
