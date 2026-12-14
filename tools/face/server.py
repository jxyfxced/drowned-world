"""Bloop face page server (local only). Serves index.html, takes questions, hands back replies.
POST /ask {text} -> {id}; the question goes to inbox.jsonl. A Claude session reads it and writes
{"id":..,"text":..} lines to outbox.jsonl. GET /reply?id=N -> {"text": ...} or {} while waiting. No AI, no keys here."""
import json, os, time
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from urllib.parse import urlparse, parse_qs

HERE = os.path.dirname(os.path.abspath(__file__))
INBOX, OUTBOX = os.path.join(HERE, "inbox.jsonl"), os.path.join(HERE, "outbox.jsonl")


class H(SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=HERE, **k)

    def log_message(self, *a):
        pass

    def _json(self, obj):
        b = json.dumps(obj).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(b)))
        self.end_headers()
        self.wfile.write(b)

    def do_POST(self):
        if urlparse(self.path).path != "/ask":
            return self.send_error(404)
        n = int(self.headers.get("Content-Length", 0) or 0)
        text = str(json.loads(self.rfile.read(n) or b"{}").get("text", ""))[:500]
        qid = int(time.time() * 1000)
        with open(INBOX, "a", encoding="utf-8") as f:
            f.write(json.dumps({"id": qid, "text": text, "at": time.strftime("%H:%M:%S")}) + "\n")
        self._json({"id": qid})

    def do_GET(self):
        u = urlparse(self.path)
        if u.path == "/reply":
            qid = int(parse_qs(u.query).get("id", ["0"])[0])
            if os.path.exists(OUTBOX):
                for line in open(OUTBOX, encoding="utf-8"):
                    try:
                        r = json.loads(line)
                    except Exception:
                        continue
                    if r.get("id") == qid:
                        return self._json(r)
            return self._json({})
        if u.path.endswith((".jsonl", ".py")):
            return self.send_error(404)
        return super().do_GET()


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", 8766), H).serve_forever()
