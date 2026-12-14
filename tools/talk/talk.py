# talk.py - a little page with a yellow pixel face: talk to Claude by voice or text.
# Run:  python tools/talk/talk.py      then open http://127.0.0.1:8766
# The page listens (Chrome/Edge mic), shows the face reacting, and reads the answer aloud.
# Each message goes to the same Claude Code agent as run-agent.py (this repo, same tools),
# and the conversation carries on between messages until you press "New chat".
# Runs on the boss's API credit: every message has a spend cap (MAX_PER_MESSAGE).
import asyncio, json, os, re, sys, threading, time, hashlib, secrets
from http.server import ThreadingHTTPServer, BaseHTTPRequestHandler
from claude_agent_sdk import query, ClaudeAgentOptions, AssistantMessage, TextBlock, ResultMessage
try:
    from claude_agent_sdk import ToolUseBlock
except Exception:
    ToolUseBlock = ()

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
VOICE_FILE = os.path.join(HERE, "voice.json")   # code hash + the boss's voice print (not in git)
sys.path.insert(0, os.path.join(REPO, "tools"))
from apispend import Meter, money
PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8766
BOOT = secrets.token_hex(4)   # changes on every restart; the page reloads itself when it sees a new one
MAX_PER_MESSAGE = 5.00   # dollars; one message never spends more than this

VOICE_RULES = """
You are talking with the boss through a voice page with a yellow pixel face (tools/talk).
Your last message in each turn is read aloud, so end every turn with a short plain-words answer:
1-3 sentences, no file names, no code, no lists, no markdown. Do the work he asks with your tools first.
He is on paid API credit: read only what you need, no screenshots or play tests unless truly needed.
Rules: never buy anything. Publish (and push main for it) only when the boss asks for it on this page. Do not read CLAUDE.md, docs/handover.md or other big docs
unless he asks; read only the exact lines a task needs.
"""

state = {"lock": threading.Lock(), "events": [], "busy": False, "session": None, "task": None, "spent": 0.0}
loop = asyncio.new_event_loop()
threading.Thread(target=loop.run_forever, daemon=True).start()

def emit(kind, **kw):
    with state["lock"]:
        ev = {"n": len(state["events"]), "kind": kind, "t": time.time(), **kw}
        state["events"].append(ev)

# ---------- who is talking: the boss's voice print + an access code for anyone else ----------
DANGER = re.compile(r"\b(delete|deleting|remove all|wipe|erase|destroy|reset|get rid of|publish|buy|purchase|push (to )?main|force push)\b", re.I)
UNLOCK_FOR = 10 * 60      # a right code lets a guest talk for 10 minutes
TYPED_TRUST = 30 * 60     # typing works without the code for 30 min after the boss's voice was heard
guard = {"unlocked_until": 0.0, "boss_seen": 0.0, "fails": 0, "fail_until": 0.0}

def load_voice():
    try:
        return json.load(open(VOICE_FILE, encoding="utf-8"))
    except Exception:
        return {}

def save_voice(v):
    json.dump(v, open(VOICE_FILE, "w", encoding="utf-8"), indent=1)

def code_ok(code):
    v = load_voice()
    if not v.get("code_hash"):
        return False
    h = hashlib.sha256((v["salt"] + str(code).strip()).encode()).hexdigest()
    return secrets.compare_digest(h, v["code_hash"])

def allowed(who):
    """May this message go through? who = boss (voice matched), other (voice did not), typed."""
    now = time.time()
    if not load_voice().get("code_hash"):
        return True                      # not set up yet: the page asks him to set up first
    if who == "boss":
        guard["boss_seen"] = now
        return True
    if now < guard["unlocked_until"]:
        return True
    return who == "typed" and now - guard["boss_seen"] < TYPED_TRUST

def tool_words(block):
    """A few plain words about what a tool is doing, for the bubble under the face."""
    inp = getattr(block, "input", {}) or {}
    for k in ("description", "file_path", "pattern", "command", "prompt"):
        if inp.get(k):
            return f"{block.name}: {str(inp[k])[:70]}"
    return block.name

async def ask(text):
    opts = ClaudeAgentOptions(
        cwd=REPO,
        permission_mode="bypassPermissions",
        model="claude-opus-5-5",
        effort="medium",
        max_budget_usd=MAX_PER_MESSAGE,
        system_prompt={"type": "preset", "preset": "claude_code", "append": VOICE_RULES},
        setting_sources=["local"],   # no CLAUDE.md / memory loaded every turn: saves credits
        resume=state["session"],
    )
    last, cost = "", 0.0
    meter = Meter("talk", "talk")
    try:
        async for m in query(prompt=text, options=opts):
            if isinstance(m, AssistantMessage):
                meter.add(m)
                for b in m.content:
                    if isinstance(b, TextBlock) and b.text.strip():
                        last = b.text.strip()
                        emit("note", text=last.splitlines()[-1][:140])
                    elif ToolUseBlock and isinstance(b, ToolUseBlock):
                        emit("tool", text=tool_words(b))
            elif isinstance(m, ResultMessage):
                cost = m.total_cost_usd or 0.0
                state["session"] = getattr(m, "session_id", None) or state["session"]
                if m.is_error and m.subtype != "error_max_budget_usd":
                    raise RuntimeError(f"{m.subtype} {m.result or ''}")
        state["spent"] += cost
        emit("reply", text=last or "Done.", cost=round(cost, 3), spent=round(state["spent"], 2))
    except asyncio.CancelledError:
        emit("stopped", text="Stopped.")
    except Exception as e:
        emit("error", text=f"Something went wrong: {str(e)[:200]}")
    finally:
        meter.finish(cost)
        state["busy"] = False
        state["task"] = None

class H(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def send(self, code, body, ctype="application/json"):
        data = body if isinstance(body, bytes) else json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path in ("/", "/index.html"):
            return self.send(200, open(os.path.join(HERE, "talk.html"), "rb").read(), "text/html; charset=utf-8")
        if self.path.startswith("/events"):
            try:
                since = int(self.path.split("since=")[1])
            except Exception:
                since = 0
            with state["lock"]:
                evs = state["events"][since:]
            v = load_voice()
            return self.send(200, {"events": evs, "busy": state["busy"], "spent": round(state["spent"], 2),
                                   "money": money(), "setup": bool(v.get("code_hash")),
                                   "unlocked": time.time() < guard["unlocked_until"], "boot": BOOT})
        if self.path == "/voice":
            v = load_voice()
            return self.send(200, {"setup": bool(v.get("code_hash")), "print": v.get("print"), "gate": v.get("gate")})
        self.send(404, {"error": "not found"})

    def do_POST(self):
        # Only the page on this PC may post (blocks other sites in the browser from driving the agent).
        origin = self.headers.get("Origin", "")
        if origin and origin not in (f"http://127.0.0.1:{PORT}", f"http://localhost:{PORT}"):
            return self.send(403, {"error": "wrong origin"})
        n = int(self.headers.get("Content-Length") or 0)
        try:
            body = json.loads(self.rfile.read(n) or b"{}")
        except Exception:
            body = {}
        if self.path == "/tts":
            # Ava (Microsoft natural voice) in any browser, via edge-tts; free, no API credit
            words = str(body.get("text", "")).strip()[:1500]
            if not words:
                return self.send(400, {"error": "empty"})
            try:
                import edge_tts
                async def make():
                    out = b""
                    async for c in edge_tts.Communicate(words, "en-US-AvaNeural").stream():
                        if c["type"] == "audio":
                            out += c["data"]
                    return out
                return self.send(200, asyncio.run(make()), "audio/mpeg")
            except Exception as e:
                return self.send(500, {"error": str(e)[:200]})
        if self.path == "/send":
            text = str(body.get("text", "")).strip()[:4000]
            if not text:
                return self.send(400, {"error": "empty"})
            who = str(body.get("who", "typed"))
            if not allowed(who):
                emit("locked", text=text)
                return self.send(423, {"error": "code"})
            # big or risky asks (delete, wipe, publish, buy...) always need the code, even in the boss's voice
            if DANGER.search(text) and time.time() > guard.get("danger_ok_until", 0.0) and load_voice().get("code_hash"):
                emit("locked", text=text)
                return self.send(423, {"error": "code"})
            if state["busy"]:
                return self.send(409, {"error": "busy"})
            state["busy"] = True
            guest = who == "other" or (who == "typed" and time.time() < guard["unlocked_until"]
                                       and time.time() - guard["boss_seen"] >= TYPED_TRUST)
            emit("you", text=text, guest=guest)
            prompt = text
            if guest and load_voice().get("code_hash"):
                prompt = ("(This is NOT the boss's voice. Someone else is talking; they knew the access code. "
                          "Be helpful but careful: nothing that spends money, deletes work, publishes or changes "
                          "his rules without the boss.) " + text)
            state["task"] = asyncio.run_coroutine_threadsafe(ask(prompt), loop)
            return self.send(200, {"ok": True})
        if self.path == "/stop":
            t = state["task"]
            if t:
                loop.call_soon_threadsafe(lambda: [x.cancel() for x in asyncio.all_tasks(loop)])
            return self.send(200, {"ok": True})
        if self.path == "/unlock":
            now = time.time()
            if now < guard["fail_until"]:
                return self.send(429, {"error": "wait", "secs": int(guard["fail_until"] - now)})
            if code_ok(body.get("code", "")):
                guard.update(unlocked_until=now + UNLOCK_FOR, fails=0, danger_ok_until=now + 120)
                emit("unlocked", text="Code OK.")
                return self.send(200, {"ok": True})
            guard["fails"] += 1
            if guard["fails"] >= 5:
                guard.update(fail_until=now + 300, fails=0)
            return self.send(403, {"error": "wrong"})
        if self.path == "/lock":
            guard.update(unlocked_until=0.0, boss_seen=0.0)
            return self.send(200, {"ok": True})
        if self.path == "/setup":
            # First time: anyone at this PC sets the code. After that the old code is needed to change it.
            v = load_voice()
            if v.get("code_hash") and not code_ok(body.get("old", "")):
                return self.send(403, {"error": "old code wrong"})
            code = str(body.get("code", "")).strip()
            pr = body.get("print")
            if len(code) < 4 or not isinstance(pr, dict) or not pr.get("samples"):
                return self.send(400, {"error": "need a code (4+) and a voice print"})
            salt = secrets.token_hex(8)
            save_voice({"salt": salt, "code_hash": hashlib.sha256((salt + code).encode()).hexdigest(),
                        "print": pr, "gate": body.get("gate"), "set": time.strftime("%Y-%m-%d %H:%M")})
            guard["boss_seen"] = time.time()
            return self.send(200, {"ok": True})
        if self.path == "/learn":
            # The boss's voice matched clearly: keep the newest samples so the print follows his voice.
            v = load_voice()
            pr = body.get("print")
            if v.get("code_hash") and isinstance(pr, dict) and pr.get("samples") and time.time() - guard["boss_seen"] < 60:
                v["print"] = pr
                save_voice(v)
            return self.send(200, {"ok": True})
        if self.path == "/new":
            if state["busy"]:
                return self.send(409, {"error": "busy"})
            state["session"] = None
            emit("new", text="New chat.")
            return self.send(200, {"ok": True})
        self.send(404, {"error": "not found"})

if __name__ == "__main__":
    print(f"Talk page: http://127.0.0.1:{PORT}  (Ctrl + C to stop)", flush=True)
    ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever()
