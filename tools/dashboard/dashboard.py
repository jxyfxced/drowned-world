"""Studio camera: a live local dashboard of the AI builders (no Claude usage; reads files only).

Run:  python tools/dashboard/dashboard.py      then open http://127.0.0.1:8765
Reads: builder transcripts (~/.claude/projects/C--drowned-world/*/subagents), git log of origin/dev, picture folders,
SunnyBayUploads/pending.txt, docs/whats-new.md, and tools/dashboard/notes.json (usage + waiting list, written by A-AI).
Localhost only. Nothing leaves the PC.
"""
import glob, html, json, os, subprocess, time, urllib.parse
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
HOME = os.path.expanduser("~")
PROJ = os.path.join(HOME, ".claude", "projects", "C--drowned-world")
SHOTS = [
    os.path.join(os.environ.get("TEMP", ""), "claude", "s", "926107555572", "scratchpad", "shots"),
    os.path.join(HOME, "Documents", "SunnyBayUploads"),
    os.path.join(REPO, "docs", "thumbnails"),
]
PENDING = os.path.join(HOME, "Documents", "SunnyBayUploads", "pending.txt")
NOTES = os.path.join(os.path.dirname(__file__), "notes.json")
STUCK_MIN = 12  # no new step for this long while not finished = stuck


def iso(s):
    try:
        return datetime.fromisoformat(s.replace("Z", "+00:00")).timestamp()
    except Exception:
        return None


def builders():
    out = []
    for meta_path in glob.glob(os.path.join(PROJ, "*", "subagents", "agent-*.meta.json")):
        try:
            meta = json.load(open(meta_path, encoding="utf-8"))
        except Exception:
            continue
        jl = meta_path.replace(".meta.json", ".jsonl")
        steps = errors = 0
        first = last = None
        last_action = ""
        report = ""
        try:
            with open(jl, encoding="utf-8") as f:
                for line in f:
                    try:
                        d = json.loads(line)
                    except Exception:
                        continue
                    t = iso(d.get("timestamp") or "")
                    if t:
                        first = first or t
                        last = t
                    c = (d.get("message") or {}).get("content")
                    if not isinstance(c, list):
                        continue
                    for b in c:
                        if b.get("type") == "tool_use":
                            steps += 1
                            inp = b.get("input") or {}
                            if b.get("name") == "SubagentHandback":
                                report = str(inp.get("message", ""))[:600]
                            what = inp.get("description") or inp.get("command") or inp.get("file_path") or inp.get("pattern") or ""
                            last_action = f"{b.get('name')}: {str(what)[:110]}"
                        elif b.get("type") == "tool_result" and b.get("is_error"):
                            errors += 1
        except FileNotFoundError:
            pass
        now = time.time()
        done = bool(meta.get("finished"))
        if done:
            status = "done" if report else "failed"
        elif last and now - last > STUCK_MIN * 60:
            status = "stuck"
        else:
            status = "working"
        out.append({
            "name": meta.get("name") or meta.get("description", "?"),
            "job": meta.get("description", ""),
            "status": status, "steps": steps, "errors": errors,
            "mins": round(((last or now) - (first or now)) / 60) if first else 0,
            "idle": round((now - last) / 60) if last else None,
            "last": last or 0, "action": last_action, "report": report,
        })
    out.sort(key=lambda b: (b["status"] not in ("working", "stuck"), -b["last"]))
    return out


def git(*args):
    try:
        return subprocess.run(["git", "-C", REPO, *args], capture_output=True, text=True, timeout=10).stdout
    except Exception:
        return ""


def pictures(n=12):
    files = []
    for root in SHOTS:
        for ext in ("png", "jpg", "jpeg"):
            files += glob.glob(os.path.join(root, "**", "*." + ext), recursive=True)
    files = [f for f in files if not any(k in os.path.basename(f) for k in ("-before", "dashboard", "_Color", "HarpoonGun.png", "_Normal", "_Rough", "_Metal"))]
    files.sort(key=lambda f: os.path.getmtime(f), reverse=True)
    return [{"path": f, "name": os.path.basename(f), "age": round((time.time() - os.path.getmtime(f)) / 60)} for f in files[:n]]


def page():
    bs = builders()
    today = [b for b in bs if b["last"] and time.time() - b["last"] < 24 * 3600]
    notes = {}
    try:
        notes = json.load(open(NOTES, encoding="utf-8"))
    except Exception:
        pass
    commits = git("log", "origin/dev", "-14", "--date=format:%H:%M", "--pretty=%ad|%h|%s").strip().splitlines()
    stat = git("show", "--stat", "--format=", "origin/dev").strip().splitlines()[-8:]
    pend = []
    try:
        pend = [l for l in open(PENDING, encoding="utf-8").read().splitlines() if l.strip()][-6:]
    except Exception:
        pass
    E = html.escape
    color = {"working": "#2ecc71", "done": "#3498db", "stuck": "#f1c40f", "failed": "#e74c3c"}

    cards = "".join(
        f'<div class="card" style="border-color:{color[b["status"]]}"><div class="nm">{E(b["name"])}'
        f'<span class="st" style="background:{color[b["status"]]}">{b["status"].upper()}</span></div>'
        f'<div class="job">{E(b["job"])}</div><div class="meta">{b["mins"]} min · {b["steps"]} steps · '
        f'{b["errors"]} errors' + (f' · idle {b["idle"]} min' if b["status"] != "done" and b["idle"] is not None else "") +
        f'</div><div class="act">{E(b["action"])}</div></div>'
        for b in today[:12]) or '<div class="empty">No builders today</div>'

    pics = "".join(
        f'<figure><img src="/img?p={urllib.parse.quote(p["path"])}"><figcaption>{E(p["name"])} · {p["age"]}m ago</figcaption></figure>'
        for p in pictures())

    code = "".join(f'<div class="c"><b>{E(c.split("|")[0])}</b> <code>{E(c.split("|")[1])}</code> {E("|".join(c.split("|")[2:]))}</div>' for c in commits)
    code += '<div class="diff">' + "<br>".join(E(s) for s in stat) + "</div>"

    # scoreboard: worst first = most errors per step, then failed/stuck
    def badness(b):
        return (b["status"] in ("failed", "stuck")) * 100 + (b["errors"] / max(1, b["steps"])) * 50 + b["mins"] / 30
    ranked = sorted(today, key=badness, reverse=True)
    rows = ""
    for b in ranked[:10]:
        why = []
        if b["status"] in ("failed", "stuck"):
            why.append(b["status"])
        if b["steps"] and b["errors"] / b["steps"] > 0.15:
            why.append(f'{round(100 * b["errors"] / b["steps"])}% steps failed')
        if b["mins"] > 60:
            why.append("slow")
        red = bool(why)
        rows += (f'<tr class="{"bad" if red else ""}"><td>{E(b["name"])}</td><td>{b["status"]}</td><td>{b["mins"]}m</td>'
                 f'<td>{b["errors"]}/{b["steps"]}</td><td>{E(", ".join(why) or "fine")}</td></tr>')
    done_n = sum(b["status"] == "done" for b in today)
    fail_n = sum(b["status"] in ("failed", "stuck") for b in today)
    work_n = sum(b["status"] == "working" for b in today)
    wait = "".join(f"<li>{E(w)}</li>" for w in notes.get("waiting", []))
    usage = E(str(notes.get("usage", "?")))
    pendh = "".join(f"<li>{E(l[:140])}</li>" for l in pend)

    return f"""<!doctype html><html><head><meta charset="utf-8"><meta http-equiv="refresh" content="5">
<title>Studio Camera</title><style>
body{{margin:0;background:#0d1117;color:#e6edf3;font:15px Segoe UI,sans-serif}}
.grid{{display:grid;grid-template-columns:1.3fr 1fr;grid-template-rows:1fr 1fr;gap:10px;height:100vh;padding:10px;box-sizing:border-box}}
.z{{background:#161b22;border-radius:12px;padding:12px;overflow:hidden;display:flex;flex-direction:column}}
h2{{margin:0 0 8px;font-size:20px;letter-spacing:1px}}
.cards{{display:grid;grid-template-columns:repeat(auto-fill,minmax(250px,1fr));gap:8px;overflow:auto}}
.card{{border-left:8px solid;background:#0d1117;border-radius:8px;padding:8px}}
.nm{{font-weight:700;font-size:17px;display:flex;justify-content:space-between}}
.st{{color:#000;border-radius:6px;padding:1px 8px;font-size:12px}}
.job{{color:#9da7b3}}.meta{{font-size:12px;color:#7d8590;margin-top:2px}}.act{{font-size:12px;color:#c9d1d9;margin-top:4px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}}
.pics{{display:grid;grid-template-columns:repeat(4,1fr);gap:6px;overflow:auto}}
figure{{margin:0}}img{{width:100%;height:120px;object-fit:cover;border-radius:6px;background:#000}}
figcaption{{font-size:11px;color:#9da7b3;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}}
.c{{font-size:13px;margin:2px 0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}}code{{color:#79c0ff}}
.diff{{margin-top:8px;font:12px Consolas,monospace;color:#7ee787}}
.big{{display:flex;gap:16px;font-size:28px;font-weight:700;margin-bottom:6px}}
table{{width:100%;border-collapse:collapse;font-size:13px}}td{{padding:3px 6px;border-bottom:1px solid #30363d}}
tr.bad td{{color:#ff7b72;font-weight:600}}ul{{margin:4px 0;padding-left:18px;font-size:12px;color:#c9d1d9}}
.empty{{color:#7d8590}}
</style></head><body><div class="grid">
<div class="z"><h2>👷 BUILDERS (the floor)</h2><div class="cards">{cards}</div></div>
<div class="z"><h2>🎨 MODELS &amp; PICTURES</h2><div class="pics">{pics}</div></div>
<div class="z"><h2>💻 CODE (dev, live)</h2>{code}</div>
<div class="z"><h2>🏆 SCOREBOARD · who's failing</h2>
<div class="big"><span style="color:#2ecc71">{work_n} working</span><span style="color:#3498db">{done_n} done</span><span style="color:#e74c3c">{fail_n} failing</span><span style="color:#d2a8ff">usage {usage}</span></div>
<table><tr><td><b>builder</b></td><td><b>status</b></td><td><b>time</b></td><td><b>errors/steps</b></td><td><b>why</b></td></tr>{rows}</table>
<b style="margin-top:8px">Waiting on you</b><ul>{wait}</ul><b>Upload queue</b><ul>{pendh}</ul></div>
</div></body></html>"""


class H(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def do_GET(self):
        u = urllib.parse.urlparse(self.path)
        if u.path == "/img":
            p = urllib.parse.parse_qs(u.query).get("p", [""])[0]
            ok = any(os.path.abspath(p).startswith(os.path.abspath(r)) for r in SHOTS) and os.path.isfile(p)
            if not ok:
                self.send_error(404)
                return
            data = open(p, "rb").read()
            self.send_response(200)
            self.send_header("Content-Type", "image/png" if p.lower().endswith("png") else "image/jpeg")
            self.send_header("Cache-Control", "max-age=60")
            self.end_headers()
            self.wfile.write(data)
            return
        body = page().encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", 8765), H).serve_forever()
