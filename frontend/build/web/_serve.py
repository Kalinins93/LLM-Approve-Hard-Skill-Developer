import http.server, sys
class H(http.server.SimpleHTTPRequestHandler):
    def guess_type(self, path):
        t = super().guess_type(path)
        if t.startswith('text/') or t == 'application/javascript':
            return t + '; charset=utf-8'
        return t
http.server.test(HandlerClass=H, port=8090, bind='127.0.0.1')
