# apispend.py - one place that counts the boss's API money, shared by run-agent.py, the talk page
# and the HQ dashboard. The real cost only arrives when a run ends, so while it works we keep a
# live estimate from the token counts (api-live.json); at the end the real cost replaces it.
import json, os, time, datetime

REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SPEND_FILE = os.path.join(REPO, "api-spend.json")
LIVE_FILE = os.path.join(REPO, "api-live.json")
PROMO_START = 99.23        # promo balance at 10:45 AM Dec 14; promo ends Dec 18 2:18 AM EST
LIVE_STALE = 30 * 60       # a live entry not touched for 30 min is a crashed run: ignored
# Token weights relative to an input token (same ratios on every Claude model).
W_IN, W_OUT, W_CW, W_CR = 1.0, 5.0, 1.25, 0.1
DEFAULT_RATE = 5e-6        # $ per weighted token; replaced by the real rate after the first run ends


def _read(path, default):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return default


def _write(path, data):
    tmp = f"{path}.{os.getpid()}.tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=1)
    for _ in range(5):          # another process may be reading it right now (Windows)
        try:
            os.replace(tmp, path)
            return
        except PermissionError:
            time.sleep(0.05)
    try:
        os.remove(tmp)
    except OSError:
        pass


def log_spend(cost, by="runner"):
    d = _read(SPEND_FILE, {"spent_total": 0.0, "runs": []})
    d["spent_total"] = round(d.get("spent_total", 0.0) + cost, 4)
    now = datetime.datetime.now().isoformat(timespec="seconds")
    d["runs"] = (d.get("runs", []) + [{"time": now, "cost": round(cost, 4), "by": by}])[-50:]
    d["updated"] = now
    d["promo_left"] = round(PROMO_START - d["spent_total"], 2)
    _write(SPEND_FILE, d)
    return d


def money():
    """Spent so far (finished runs + live estimates of running ones) and about how much is left."""
    d = _read(SPEND_FILE, {})
    spent = float(d.get("spent_total", 0.0))
    now = time.time()
    live = sum(e.get("cost", 0.0) for e in _read(LIVE_FILE, {}).values()
               if now - e.get("seen", 0) < LIVE_STALE)
    total = spent + live
    return {"spent": round(total, 2), "running": round(live, 2),
            "left": round(max(0.0, PROMO_START - total), 2), "start": PROMO_START}


class Meter:
    """Counts one run's tokens as messages stream in; writes a live cost estimate every few seconds."""

    def __init__(self, key, by):
        self.key, self.by, self.per_msg, self.last_write = key, by, {}, 0.0
        self.rate = float(_read(SPEND_FILE, {}).get("rate", DEFAULT_RATE))

    def add(self, message):
        u = getattr(message, "usage", None)
        if not u:
            return
        mid = getattr(message, "message_id", None) or id(message)
        # one API reply can arrive as several messages carrying the same usage: count it once
        self.per_msg[mid] = (u.get("input_tokens", 0) * W_IN + u.get("output_tokens", 0) * W_OUT
                             + u.get("cache_creation_input_tokens", 0) * W_CW
                             + u.get("cache_read_input_tokens", 0) * W_CR)
        if time.time() - self.last_write > 3:
            self._live(self.estimate())

    def tokens(self):
        return sum(self.per_msg.values())

    def estimate(self):
        return self.tokens() * self.rate

    def _live(self, cost):
        self.last_write = time.time()
        live = _read(LIVE_FILE, {})
        if cost is None:
            live.pop(self.key, None)
        else:
            live[self.key] = {"by": self.by, "cost": round(cost, 4), "seen": time.time()}
        _write(LIVE_FILE, live)

    def finish(self, real_cost):
        """Log the real cost (or the estimate if the run died before reporting one); learn the rate."""
        cost = real_cost if real_cost and real_cost > 0 else self.estimate()
        self._live(None)
        d = log_spend(cost, self.by) if cost > 0 else _read(SPEND_FILE, {})
        t = self.tokens()
        if real_cost and real_cost > 0 and t > 1000:
            old = float(d.get("rate", 0) or 0)
            d["rate"] = (real_cost / t) if not old else old * 0.5 + (real_cost / t) * 0.5
            _write(SPEND_FILE, d)
        return cost
