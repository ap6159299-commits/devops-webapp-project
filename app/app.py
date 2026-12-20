import configparser, os, socket
from datetime import datetime, timezone
from pathlib import Path
from dotenv import load_dotenv
from flask import Flask, jsonify

load_dotenv()
p = configparser.ConfigParser()
p.read(os.getenv("CONFIG_FILE", str(Path(__file__).resolve().parent.parent / "config" / "app.conf")))
s = p["app"] if "app" in p else {}
NAME = os.getenv("APP_NAME", s.get("name", "STDE202-DevOps-WebApp"))
ENV = os.getenv("APP_ENV", s.get("env", "production"))
VER = os.getenv("APP_VERSION", s.get("version", "1.0.0"))
HOST = os.getenv("APP_HOST", s.get("host", "127.0.0.1"))
PORT = int(os.getenv("APP_PORT", s.get("port", "8000")))

app = Flask(__name__)

@app.route("/")
def index():
    now = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")
    return f"<h1>{NAME} (v{VER})</h1><p>{ENV} | {socket.gethostname()} | {now}</p><a href='/health'>/health</a>", 200

@app.route("/health")
def health():
    return jsonify(status="ok", service=NAME, version=VER, timestamp=datetime.now(timezone.utc).isoformat()), 200

@app.route("/api/info")
def info():
    return jsonify(service=NAME, environment=ENV, version=VER, hostname=socket.gethostname()), 200

if __name__ == "__main__":
    app.run(host=HOST, port=PORT, debug=False)
