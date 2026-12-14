"""Studio camera: a live local dashboard of the AI builders (no Claude usage; reads files only).

Run:  python tools/dashboard/dashboard.py      then open http://127.0.0.1:8765
Reads: builder transcripts (~/.claude/projects/C--drowned-world/*/subagents), git log of origin/dev, picture folders,
SunnyBayUploads/pending.txt, docs/whats-new.md, and tools/dashboard/notes.json (usage + waiting list, written by A-AI).
Localhost only. Nothing leaves the PC.
"""
import glob, html, sys, json, os, subprocess, time, urllib.parse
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


_CACHE = {}


def ttl(seconds):
    """Cache a heavy read for a few seconds so a 1-second refresh stays cheap."""
    def wrap(fn):
        def inner(*args):
            key = (fn.__name__, args)
            hit = _CACHE.get(key)
            now = time.time()
            if hit and now - hit[0] < seconds:
                return hit[1]
            val = fn(*args)
            _CACHE[key] = (now, val)
            return val
        return inner
    return wrap


_PARSED = {}


def parse_transcript(jl):
    """Parse one builder transcript; cached by file size + mtime so only changed files are re-read."""
    try:
        st = os.stat(jl)
        key = (st.st_size, st.st_mtime)
    except OSError:
        key = None
    hit = _PARSED.get(jl)
    if hit and hit[0] == key:
        return hit[1]
    steps = errors = 0
    first = last = None
    last_action = ""
    report = ""
    last_text = ""
    trail = []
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
                    if b.get("type") == "text" and (d.get("message") or {}).get("role") == "assistant" and b.get("text", "").strip():
                        last_text = b["text"].strip()[:600]
                    elif b.get("type") == "text" and "interrupted by user" in b.get("text", ""):
                        last_text = "stopped by hand (interrupted)"
                    if b.get("type") == "tool_use":
                        steps += 1
                        inp = b.get("input") or {}
                        if b.get("name") == "SubagentHandback":
                            report = str(inp.get("message", ""))[:600]
                        what = inp.get("description") or inp.get("command") or inp.get("file_path") or inp.get("pattern") or ""
                        last_action = f"{b.get('name')}: {str(what)[:110]}"
                        trail = (trail + [(b.get("name") or "?", str(what)[:90])])[-8:]
                    elif b.get("type") == "tool_result" and b.get("is_error"):
                        errors += 1
    except FileNotFoundError:
        pass

    if not report and last_text:
        report = last_text   # helpers that end with plain text (API runner helpers) count as a report
    val = (steps, errors, first, last, last_action, report, trail)
    _PARSED[jl] = (key, val)
    return val


def _stopped():
    try:
        return set(json.load(open(os.path.join(os.path.dirname(__file__), "notes.json"), encoding="utf-8")).get("stopped", []))
    except Exception:
        return set()


@ttl(2)
def builders():
    out = []
    for meta_path in glob.glob(os.path.join(PROJ, "*", "subagents", "agent-*.meta.json")):
        try:
            meta = json.load(open(meta_path, encoding="utf-8"))
        except Exception:
            continue
        jl = meta_path.replace(".meta.json", ".jsonl")
        steps, errors, first, last, last_action, report, trail = parse_transcript(jl)
        now = time.time()
        done = bool(meta.get("finished"))
        nm = meta.get("name") or meta.get("description", "?")
        if nm in _stopped():
            status = "stopped"
        elif done:
            bad = (not report) or any(k in report.lower() for k in ("credit balance", "interrupted", "api error", "rate limit", "usage limit", "stopped by hand"))
            status = "failed" if bad else "done"
            if bad:
                last_action = "FAILED: " + ((report.splitlines() or ["ended with no report (closed early)"])[0][:160] if report else "ended with no report (closed early)")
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
            "last": last or 0, "action": last_action, "report": report, "trail": trail,
            "id": os.path.basename(meta_path).split(".")[0],
        })
    # workers from run-agent.py (API runner) and the helpers it starts: tools/dashboard/workers.json
    try:
        wj = json.load(open(os.path.join(os.path.dirname(__file__), "workers.json"), encoding="utf-8"))
    except Exception:
        wj = {}
    now = time.time()
    for w in wj.get("workers", []):
        st, seen = iso(w.get("started")), iso(w.get("seen"))
        status = w.get("status", "working")
        if status == "working" and seen and now - seen > STUCK_MIN * 60:
            status = "stuck"
        cost = w.get("cost")
        out.append({
            "name": w.get("name", "?"), "job": (w.get("job") or "") + (f" · ${cost:.2f}" if cost else ""),
            "status": status, "steps": 0, "errors": 0,
            "mins": round(((seen or now) - (st or now)) / 60) if st else 0,
            "idle": round((now - seen) / 60) if seen else None,
            "last": seen or 0, "action": w.get("action", ""), "report": "", "trail": [],
            "id": "api-" + str(w.get("key", "")),
        })
    # every Claude session itself (desktop chat, terminal, API runner runs): busy if its log changed in the last 3 min
    import re as _re
    for jl in glob.glob(os.path.join(PROJ, "*.jsonl")):
        try:
            mt = os.path.getmtime(jl)
        except OSError:
            continue
        if now - mt > 180:
            continue
        sid = os.path.basename(jl)[:8]
        act = ""
        try:
            with open(jl, "rb") as f:
                f.seek(max(0, os.path.getsize(jl) - 40000))
                tail = f.read().decode("utf-8", "replace")
            m = _re.findall(r'"type":"tool_use","id":"[^"]+","name":"([^"]+)"', tail)
            act = ("using " + m[-1]) if m else "thinking"
        except Exception:
            pass
        out.append({"name": "Claude session " + sid, "job": "main session (the hive)", "status": "working", "steps": 0, "errors": 0,
                    "mins": 0, "idle": round((now - mt) / 60), "last": mt, "action": act, "report": "", "trail": [], "id": "sess-" + sid})
    out.sort(key=lambda b: (b["status"] not in ("working", "stuck"), -b["last"]))
    return out


@ttl(3)
def git(*args):
    try:
        return subprocess.run(["git", "-C", REPO, *args], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=10).stdout or ""
    except Exception:
        return ""


@ttl(15)
def pictures(n=12):
    files = []
    for root in SHOTS:
        for ext in ("png", "jpg", "jpeg"):
            files += glob.glob(os.path.join(root, "**", "*." + ext), recursive=True)
    files = [f for f in files if not any(k in os.path.basename(f) for k in ("-before", "dashboard", "_Color", "HarpoonGun.png", "_Normal", "_Rough", "_Metal"))]
    files.sort(key=lambda f: os.path.getmtime(f), reverse=True)
    return [{"path": f, "name": os.path.basename(f), "age": round((time.time() - os.path.getmtime(f)) / 60)} for f in files[:n]]


ROOMS = [  # (team, keywords, wall art emoji-free svg color)
    ("Models (Blender)", ("model", "blender", "mesh"), "#f39c12"),
    ("Code", (), "#58a6ff"),
    ("Bosses & Monsters", ("boss", "monster", "creature", "glowjaw", "scary"), "#e74c3c"),
    ("UI & HUD", ("ui", "hud", "boost", "dashboard", "icon"), "#a371f7"),
    ("Art & Thumbnails", ("thumb", "art", "picture"), "#ff7eb6"),
    ("Uploads & QA", ("upload", "wire", "test"), "#2ecc71"),
    ("Audio & Voices", ("voice", "sound", "audio"), "#1abc9c"),
]


def room_of(b):
    t = (b["name"] + " " + b["job"]).lower()
    for name, keys, _ in ROOMS:
        if any(k in t for k in keys):
            return name
    return "Code"


def desk(b, col):
    lit = b is not None
    who = html.escape(b["name"]) if lit else ""
    person = (f'<rect x="20" y="4" width="10" height="10" fill="#f5c79a"/><rect x="18" y="14" width="14" height="12" fill="{col}"/>'
              if lit else "")
    return (f'<div class="desk" title="{who}"><svg viewBox="0 0 50 44" shape-rendering="crispEdges">'
            f'<rect x="10" y="30" width="30" height="4" fill="#8b5a2b"/><rect x="12" y="34" width="3" height="10" fill="#6b4220"/>'
            f'<rect x="35" y="34" width="3" height="10" fill="#6b4220"/>{person}'
            f'<rect x="14" y="16" width="22" height="13" fill="#333"/><rect class="{"scr on" if lit else "scr"}" x="16" y="18" width="18" height="9"/>'
            f'<rect x="23" y="29" width="4" height="2" fill="#333"/><rect x="18" y="36" width="14" height="3" fill="#444"/></svg>'
            f'<div class="dn">{who}</div></div>')


def hq(bs):
    rooms = ""
    for name, _, col in ROOMS:
        here = [b for b in bs if b["status"] == "working" and room_of(b) == name]
        seats = here[:3] + [None] * (3 - min(3, len(here)))
        art = (f'<svg class="art" viewBox="0 0 30 20" shape-rendering="crispEdges"><rect width="30" height="20" fill="#3b2a1a"/>'
               f'<rect x="2" y="2" width="26" height="16" fill="{col}"/><rect x="8" y="6" width="14" height="8" fill="#fff8"/></svg>')
        plant = ('<svg class="plant" viewBox="0 0 12 20" shape-rendering="crispEdges"><rect x="3" y="13" width="6" height="7" fill="#a0522d"/>'
                 '<rect x="2" y="4" width="8" height="9" fill="#2e8b57"/><rect x="4" y="1" width="4" height="4" fill="#3cb371"/></svg>'
                 '<svg class="shelf" viewBox="0 0 20 20" shape-rendering="crispEdges"><rect y="6" width="20" height="2" fill="#6b4220"/>'
                 '<rect y="15" width="20" height="2" fill="#6b4220"/><rect x="2" y="1" width="3" height="5" fill="#e74c3c"/>'
                 '<rect x="6" y="2" width="3" height="4" fill="#3498db"/><rect x="11" y="10" width="3" height="5" fill="#f1c40f"/></svg>')
        rooms += (f'<div class="room" style="border-top-color:{col}"><div class="rn">{html.escape(name)}'
                  f'<span class="badge" style="background:{col}">{len(here)}</span></div>'
                  f'<div class="wall">{art}{plant}</div><div class="desks">{"".join(desk(b, col) for b in seats)}</div></div>')
    return rooms


def diff_page():
    E = html.escape
    d = git("show", "--format=%h %s (%ar)", "origin/dev")
    lines = d.splitlines()
    out = []
    for i, l in enumerate(lines, 1):
        c = "add" if l.startswith("+") and not l.startswith("+++") else "del" if l.startswith("-") and not l.startswith("---") else "hd" if l.startswith(("diff", "@@")) else ""
        out.append(f'<div class="{c}"><i>{i}</i>{E(l)}</div>')
    return ("<!doctype html><html><head><meta charset='utf-8'><title>Diff</title><style>body{background:#0d1117;color:#e6edf3;"
            "font:12px Consolas,monospace;margin:10px}.add{color:#7ee787;background:#12261e}.del{color:#ff7b72;background:#2d1517}"
            ".hd{color:#79c0ff}i{display:inline-block;width:50px;color:#555;font-style:normal}div{white-space:pre}</style></head><body>"
            "<a href='/' style='color:#79c0ff'>back</a>" + "".join(out) + "</body></html>")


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
    color = {"working": "#2ecc71", "done": "#3498db", "stuck": "#f1c40f", "failed": "#e74c3c", "stopped": "#7f8c8d"}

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
    files_n = len(git("ls-files").splitlines())
    last_file = (git("diff", "--name-only", "origin/dev~1", "origin/dev").strip().splitlines() or ["?"])[-1]
    when = git("log", "-1", "--format=%ar", "origin/dev").strip()
    dl = [l for l in git("show", "--format=", "-U0", "origin/dev").splitlines() if l[:1] in "+-" and not l.startswith(("+++", "---"))][:14]
    code = (f'<div class="cm"><b>{files_n} files watched</b> · <a href="/diff" target="_blank">Inspect</a> · '
            f'latest <code>{E(last_file)}</code> · {E(when)}</div>' + code +
            '<div class="dl">' + "".join(f'<div class="{"add" if l[0] == "+" else "del"}"><i>{i}</i>{E(l[:160])}</div>' for i, l in enumerate(dl, 1)) + "</div>")
    roster = ""
    for b in today[:24]:
        steps = "".join(f"<li><b>{E(n)}</b> {E(w)}</li>" for n, w in b["trail"])
        roster += (f'<div class="chip" data-id="{b["id"]}" data-st="{b["status"]}" onclick="tog(this)"><span class="dot" style="background:{color[b["status"]]}"></span>'
                   f'<b>{E(b["name"])}</b> <span class="cj">{E(b["job"][:40])}</span>'
                   f'<div class="more"><ol>{steps}</ol><div class="rep">{E(b["report"] or "(no report yet)")}</div></div></div>')
    hqrooms = hq(bs)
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
    slept = E(str(notes.get("slept", "")))
    try:
        sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
        from apispend import money
        m = money()   # read fresh on every refresh: finished runs + live estimate of running ones
    except Exception:
        m = {"spent": 0.0, "left": 99.23, "running": 0.0}
    spent_v, left_v, run_v = m["spent"], m["left"], m["running"]
    pct = max(0.0, min(100.0, left_v / 99.23 * 100))
    mcol = "#2ecc71" if left_v >= 40 else ("#f1c40f" if left_v >= 15 else "#e74c3c")
    api = (f'<div style="display:flex;align-items:center;gap:12px;font-weight:700;color:#e6edf3">API money'
           f'<div style="flex:1;max-width:520px;height:16px;background:#21262d;border-radius:8px;overflow:hidden">'
           f'<div style="width:{pct:.1f}%;height:100%;background:{mcol}"></div></div>'
           f'<span style="color:{mcol}">${spent_v:.2f} spent · about ${left_v:.2f} left</span>'
           + (f'<span style="font-weight:400;opacity:.7">(${run_v:.2f} of it is running now, live)</span>' if run_v else '') + '</div>'
           f'<div style="font-size:.8em;opacity:.6;margin-top:3px">promo ends Dec 18 2:18 AM · estimate, Console Billing has the real number</div>')
    uchk = E(str(notes.get("usage_checked", "")))
    pendh = "".join(f"<li>{E(l[:140])}</li>" for l in pend)

    return f"""<!doctype html><html><head><meta charset="utf-8">
<title>Studio Camera</title><style>
body{{margin:0;background:#0d1117;color:#e6edf3;font:15px Segoe UI,sans-serif}}
.grid{{display:grid;grid-template-columns:1.3fr 1fr;grid-template-rows:1fr 1fr;gap:10px;height:100vh;padding:10px;box-sizing:border-box}}
#hq{{padding:10px 10px 0}}.hqh{{font-weight:700;letter-spacing:1px;margin-bottom:6px}}
.office{{display:grid;grid-template-columns:repeat(7,1fr);gap:4px;background:#5b3a29;padding:4px;border-radius:8px}}
.room{{background:linear-gradient(#f3e3c3 62%,#b98a5a 62%);border-top:6px solid;padding:4px;color:#3b2a1a;min-width:0}}
.rn{{font:700 11px monospace;display:flex;justify-content:space-between}}.badge{{color:#fff;border-radius:6px;padding:0 5px}}
.wall{{display:flex;gap:4px;align-items:flex-end;height:28px}}.art{{width:30px}}.plant{{width:12px}}.shelf{{width:20px}}
.desks{{display:flex}}.desk{{flex:1;text-align:center}}.desk svg{{width:100%;image-rendering:pixelated}}
.dn{{font:9px monospace;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;height:11px}}
.scr{{fill:#111}}.scr.on{{fill:#7fe3ff;animation:fl 1.3s infinite steps(2)}}@keyframes fl{{50%{{fill:#b9f3ff}}}}
#roster{{display:flex;flex-wrap:wrap;gap:6px;padding:8px 10px}}.chip{{background:#161b22;border-radius:14px;padding:4px 10px;cursor:pointer;font-size:13px}}
.dot{{display:inline-block;width:9px;height:9px;border-radius:50%;margin-right:5px}}.cj{{color:#9da7b3}}
.more{{display:none;font-size:12px;max-width:520px}}.chip.open .more{{display:block}}.rep{{color:#c9d1d9;white-space:pre-wrap;margin-top:4px}}
.cm{{font-size:13px;margin-bottom:4px}}a{{color:#79c0ff}}.dl{{font:12px Consolas,monospace;margin-top:6px;overflow:auto}}
.dl i{{display:inline-block;width:24px;color:#555;font-style:normal}}.add{{color:#7ee787}}.del{{color:#ff7b72}}
#gear{{position:fixed;top:6px;right:10px;font-size:22px;cursor:pointer;z-index:9}}#menu{{display:none;position:fixed;top:36px;right:10px;background:#21262d;padding:10px;border-radius:8px;z-index:9;font-size:13px}}
#menu label{{display:block}}body.compact .z,body.compact .room{{padding:2px}}body.compact .card{{padding:3px}}
body.light{{background:#f6f8fa;color:#1f2328}}body.light .z,body.light .chip,body.light #menu{{background:#fff}}body.light .card{{background:#f6f8fa}}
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
</style></head><body><div id="gear" onclick="m=document.getElementById('menu');m.style.display=m.style.display=='block'?'none':'block'">&#9881;</div>
<div id="menu"><label>Refresh <select id="o_rate"><option>1</option><option>2</option><option>5</option><option>10</option><option>30</option></select> s</label>
<label><input type="checkbox" id="o_hq"> HQ</label><label><input type="checkbox" id="o_roster"> Roster</label><label><input type="checkbox" id="o_z0"> Builders</label>
<label><input type="checkbox" id="o_z1"> Pictures</label><label><input type="checkbox" id="o_z2"> Code</label><label><input type="checkbox" id="o_z3"> Scoreboard</label>
<label><input type="checkbox" id="o_compact"> Compact</label><label><input type="checkbox" id="o_light"> Light</label><label><input type="checkbox" id="o_sound"> Sounds</label></div>
<div id="live"><div id="hq"><div class="hqh">HQ snapshot · <span id="ago" data-t="{int(time.time())}">0s ago</span></div><div class="office">{hqrooms}</div></div>
<div id="roster">{roster}</div><div class="grid">
<div class="z"><h2>👷 BUILDERS (the floor)</h2><div class="cards">{cards}</div></div>
<div class="z"><h2>🎨 MODELS &amp; PICTURES</h2><div class="pics">{pics}</div></div>
<div class="z"><h2>💻 CODE (dev, live)</h2>{code}</div>
<div class="z"><h2>🏆 SCOREBOARD · who's failing</h2>
<div style="background:#3a2f00;color:#ffd166;padding:8px 12px;border-radius:8px;margin:6px 0;font-weight:700">{slept}</div><div style="background:#0d1117;border:1px solid #30363d;padding:8px 12px;border-radius:8px;margin:6px 0">{api}</div><div class="big"><span style="color:#2ecc71">{work_n} working</span><span style="color:#3498db">{done_n} done</span><span style="color:#e74c3c">{fail_n} failing</span><span style="color:#d2a8ff">usage {usage} <b id="uage" data-t="{uchk}" style="font-size:1.1em;color:#ffd166"></b></span><script>(function(){{var e=document.getElementById("uage");if(!e||!e.dataset.t)return;var m=Math.round((Date.now()-Date.parse(e.dataset.t))/60000);e.textContent="· checked "+(m<1?"just now":m+" min ago");}})()</script></div>
<table><tr><td><b>builder</b></td><td><b>status</b></td><td><b>time</b></td><td><b>errors/steps</b></td><td><b>why</b></td></tr>{rows}</table>
<b style="margin-top:8px">Waiting on you</b><ul>{wait}</ul><b>Upload queue</b><ul>{pendh}</ul></div>
</div></div>
<script>
const D={{rate:"1",hq:1,roster:1,z0:1,z1:1,z2:1,z3:1,compact:0,light:0,sound:0}};
let S=Object.assign({{}},D,JSON.parse(localStorage.getItem("dashS2")||"{{}}"));let open=new Set(JSON.parse(localStorage.getItem("dashOpen")||"[]"));let prev={{}};
function tog(c){{c.classList.toggle("open");c.classList.contains("open")?open.add(c.dataset.id):open.delete(c.dataset.id);localStorage.setItem("dashOpen",JSON.stringify([...open]))}}
function beep(f,d){{if(!S.sound)return;try{{const a=new AudioContext(),o=a.createOscillator(),g=a.createGain();o.frequency.value=f;g.gain.value=.08;o.connect(g);g.connect(a.destination);o.start();o.stop(a.currentTime+d)}}catch(e){{}}}}
function apply(){{document.getElementById("hq").style.display=S.hq?"":"none";document.getElementById("roster").style.display=S.roster?"":"none";
document.querySelectorAll(".z").forEach((z,i)=>z.style.display=S["z"+i]?"":"none");document.body.classList.toggle("compact",!!S.compact);document.body.classList.toggle("light",!!S.light);
document.querySelectorAll(".chip").forEach(c=>{{if(open.has(c.dataset.id))c.classList.add("open");const p=prev[c.dataset.id],n=c.dataset.st;if(p&&p!=n){{if(n=="done")beep(880,.15);else if(n=="failed"||n=="stuck")beep(160,.4)}}prev[c.dataset.id]=n}})}}
for(const k in D){{const e=document.getElementById("o_"+k);if(!e)continue;if(e.type=="checkbox")e.checked=!!S[k];else e.value=S[k];
e.onchange=()=>{{S[k]=e.type=="checkbox"?(e.checked?1:0):e.value;localStorage.setItem("dashS2",JSON.stringify(S));apply();if(k=="rate")loop()}}}}
let timer;function loop(){{clearTimeout(timer);timer=setTimeout(async()=>{{try{{const t=await (await fetch("/")).text();const x=new DOMParser().parseFromString(t,"text/html");
const y=scrollY;document.getElementById("live").replaceWith(x.getElementById("live"));apply();scrollTo(0,y)}}catch(e){{}}loop()}},S.rate*1000)}}
setInterval(()=>{{const a=document.getElementById("ago");if(a)a.textContent=Math.round(Date.now()/1000-a.dataset.t)+"s ago"}},1000);
apply();loop();
</script></body></html>"""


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
        body = (diff_page() if u.path == "/diff" else page()).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1]) if len(sys.argv) > 1 else 8765), H).serve_forever()
