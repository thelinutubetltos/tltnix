"""Relay in front of sd-server that frees the GPU before drawing.

Ollama keeps the chat model in video memory for a few minutes after each
reply, and on 8 GB cards that leaves no room for the image model. For image
requests this relay first asks Ollama to unload its models (keep_alive 0),
waits until they are gone, then forwards the request. Everything else is
passed through untouched. Ollama reloads the chat model on the next message.
"""
import http.server
import json
import os
import time
import urllib.error
import urllib.request

LISTEN = int(os.environ.get("RELAY_PORT", "7860"))
UPSTREAM = os.environ.get("SD_UPSTREAM", "http://127.0.0.1:7861")
OLLAMA = os.environ.get("OLLAMA_URL", "http://127.0.0.1:11434")
IMAGE_PATHS = ("/sdapi/v1/txt2img", "/sdapi/v1/img2img", "/v1/images/")


def ollama(path, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(OLLAMA + path, data=data, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.loads(r.read() or b"{}")


def free_gpu():
    try:
        loaded = [m["name"] for m in ollama("/api/ps").get("models", [])]
        for name in loaded:
            ollama("/api/generate", {"model": name, "keep_alive": 0})
        for _ in range(40):  # up to ~10 s for the runner to exit
            if not ollama("/api/ps").get("models"):
                break
            time.sleep(0.25)
        if loaded:
            print("unloaded from GPU:", ", ".join(loaded), flush=True)
    except (urllib.error.URLError, OSError, ValueError) as e:
        print("could not unload Ollama models:", e, flush=True)


class Relay(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def _forward(self):
        length = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(length) if length else None
        if self.command == "POST" and self.path.startswith(IMAGE_PATHS):
            free_gpu()
        headers = {k: v for k, v in self.headers.items() if k.lower() not in ("host", "content-length", "connection")}
        req = urllib.request.Request(UPSTREAM + self.path, data=body, headers=headers, method=self.command)
        try:
            with urllib.request.urlopen(req, timeout=900) as r:
                status, rheaders, payload = r.status, r.headers.items(), r.read()
        except urllib.error.HTTPError as e:
            status, rheaders, payload = e.code, e.headers.items(), e.read()
        except (urllib.error.URLError, OSError) as e:
            status, rheaders, payload = 502, [("Content-Type", "text/plain")], str(e).encode()
        self.send_response(status)
        for k, v in rheaders:
            if k.lower() not in ("transfer-encoding", "connection", "content-length"):
                self.send_header(k, v)
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

    do_GET = do_POST = do_PUT = do_DELETE = _forward

    def log_message(self, fmt, *args):
        pass


if __name__ == "__main__":
    http.server.ThreadingHTTPServer(("127.0.0.1", LISTEN), Relay).serve_forever()
