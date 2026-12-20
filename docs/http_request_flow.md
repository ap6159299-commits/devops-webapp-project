# HTTP Request Flow
Browser -> DNS (A/AAAA) -> TCP 3-way handshake -> IP routing -> UFW (allow 22, 80, 443) -> Nginx (:80) -> proxy_pass 127.0.0.1:8000 -> Gunicorn + Flask (webapp user) -> HTTP 200 OK response.
