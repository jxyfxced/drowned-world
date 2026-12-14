"""Blocks until inbox.jsonl has more lines than already answered in outbox.jsonl, then prints the new questions and exits.
Run in the background so the Claude session is woken when the boss talks to Bloop."""
import json, os, time
HERE = os.path.dirname(os.path.abspath(__file__))
INBOX, OUTBOX = os.path.join(HERE, "inbox.jsonl"), os.path.join(HERE, "outbox.jsonl")


def ids(p):
    if not os.path.exists(p):
        return []
    out = []
    for line in open(p, encoding="utf-8"):
        try:
            out.append(json.loads(line))
        except Exception:
            pass
    return out


while True:
    done = {r.get("id") for r in ids(OUTBOX)}
    new = [q for q in ids(INBOX) if q.get("id") not in done]
    if new:
        for q in new:
            print(json.dumps(q, ensure_ascii=False))
        break
    time.sleep(3)
