"""Bloop face page server (local only). Serves index.html, takes questions, hands back replies.
POST /ask {text} -> {id}; the question goes to inbox.jsonl. A Claude session reads it and writes
{"id":..,"text":..} lines to outbox.jsonl. GET /reply?id=N -> {"text": ...} or {} while waiting. No AI, no keys here."""
import json, os, time
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from urllib.parse import urlparse, parse_qs

HERE = os.path.dirname(os.path.abspath(__file__))
INBOX, OUTBOX = os.path.join(HERE, "inbox.jsonl"), os.path.join(HERE, "outbox.jsonl")


REPO = os.path.dirname(os.path.dirname(HERE))
NOTES = os.path.join(REPO, "tools", "dashboard", "notes.json")
PROJ = os.path.expanduser("~/.claude/projects/C--drowned-world")


def _notes():
    try:
        return json.load(open(NOTES, encoding="utf-8"))
    except Exception:
        return {}


def quick(k):
    """Instant answers from files on this PC. No AI."""
    import glob
    if k == "usage":
        return "Usage: " + _notes().get("usage", "unknown")
    if k == "status":
        stopped, busy = set(_notes().get("stopped", [])), []
        for m in glob.glob(os.path.join(PROJ, "*", "subagents", "agent-*.meta.json")):
            try:
                d = json.load(open(m, encoding="utf-8"))
            except Exception:
                continue
            jl = m.replace(".meta.json", ".jsonl")
            fresh = os.path.exists(jl) and time.time() - os.path.getmtime(jl) < 900
            if not d.get("finished") and fresh and d.get("name") not in stopped:
                busy.append(d.get("name") or "a builder")
        return ("Working now: " + ", ".join(busy) + ".") if busy else "Nobody is working right now."
    if k == "guns":
        p = os.path.join(REPO, "art", "blender", "scripts", "real", "GUNS2_RESUME.md")
        try:
            lines = [l.strip("-* \n") for l in open(p, encoding="utf-8") if l.strip()]
            return "Guns: " + lines[-1][:220]
        except Exception:
            return "No guns notes yet."
    if k == "left":
        try:
            s = open(os.path.join(REPO, "docs", "handover.md"), encoding="utf-8").read()
            part = s.split("**In progress:**", 1)[1].split("**Flow rule", 1)[0]
            items = [l.strip("- ").split(":")[0] for l in part.splitlines() if l.startswith("- ")]
            return "Still to do: " + "; ".join(items)[:300]
        except Exception:
            return "I can't read the to-do list."
    if k == "stop":
        with open(INBOX, "a", encoding="utf-8") as f:
            f.write(json.dumps({"id": int(time.time() * 1000), "text": "STOP / PAUSE all work (boss said it to Bloop)", "at": time.strftime("%H:%M:%S")}) + "\n")
        return "Okay. I passed stop to Claude."
    return ""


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
        if u.path == "/quick":
            return self._json({"text": quick(parse_qs(u.query).get("k", [""])[0])})
        if u.path.endswith((".jsonl", ".py")):
            return self.send_error(404)
        return super().do_GET()


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", 8766), H).serve_forever()
