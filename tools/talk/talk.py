# talk.py - a little page with a yellow pixel face: talk to Claude by voice or text.
# Run:  python tools/talk/talk.py      then open http://127.0.0.1:8766
# The page listens (Chrome/Edge mic), shows the face reacting, and reads the answer aloud.
# Each message goes to the same Claude Code agent as run-agent.py (this repo, same tools),
# and the conversation carries on between messages until you press "New chat".
# Runs on the boss's API credit: every message has a spend cap (MAX_PER_MESSAGE).
import asyncio, json, os, sys, threading, time, datetime
from http.server import ThreadingHTTPServer, BaseHTTPRequestHandler
from claude_agent_sdk import query, ClaudeAgentOptions, AssistantMessage, TextBlock, ResultMessage
try:
    from claude_agent_sdk import ToolUseBlock
except Exception:
    ToolUseBlock = ()

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
SPEND_FILE = os.path.join(REPO, "api-spend.json")
PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8766
MAX_PER_MESSAGE = 5.00   # dollars; one message never spends more than this

VOICE_RULES = """
You are talking with the boss through a voice page with a yellow pixel face (tools/talk).
Your last message in each turn is read aloud, so end every turn with a short plain-words answer:
1-3 sentences, no file names, no code, no lists, no markdown. Do the work he asks with your tools first.
He is on paid API credit: read only what you need, no screenshots or play tests unless truly needed.
Follow CLAUDE.md and docs/handover.md rules (never push main, never publish, never buy anything).
"""

state = {"lock": threading.Lock(), "events": [], "busy": False, "session": None, "task": None, "spent": 0.0}
loop = asyncio.new_event_loop()
threading.Thread(target=loop.run_forever, daemon=True).start()

def emit(kind, **kw):
    with state["lock"]:
        ev = {"n": len(state["events"]), "kind": kind, "t": time.time(), **kw}
        state["events"].append(ev)

def log_spend(cost):
    try:
        d = json.load(open(SPEND_FILE, encoding="utf-8"))
    except Exception:
        d = {"spent_total": 0.0, "runs": []}
    d["spent_total"] = round(d.get("spent_total", 0.0) + cost, 4)
    now = datetime.datetime.now().isoformat(timespec="seconds")
    d["runs"] = (d.get("runs", []) + [{"time": now, "cost": round(cost, 4), "by": "talk"}])[-50:]
    d["updated"] = now
    json.dump(d, open(SPEND_FILE, "w", encoding="utf-8"), indent=1)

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
        setting_sources=["user", "project", "local"],
        resume=state["session"],
    )
    last, cost = "", 0.0
    try:
        async for m in query(prompt=text, options=opts):
            if isinstance(m, AssistantMessage):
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
        if cost:
            log_spend(cost)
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
            return self.send(200, {"events": evs, "busy": state["busy"], "spent": round(state["spent"], 2)})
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
        if self.path == "/send":
            text = str(body.get("text", "")).strip()[:4000]
            if not text:
                return self.send(400, {"error": "empty"})
            if state["busy"]:
                return self.send(409, {"error": "busy"})
            state["busy"] = True
            emit("you", text=text)
            state["task"] = asyncio.run_coroutine_threadsafe(ask(text), loop)
            return self.send(200, {"ok": True})
        if self.path == "/stop":
            t = state["task"]
            if t:
                loop.call_soon_threadsafe(lambda: [x.cancel() for x in asyncio.all_tasks(loop)])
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
