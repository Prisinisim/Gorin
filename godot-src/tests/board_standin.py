"""A stand-in for the Supabase daily_scores table, for the selftest (not part of the game).

Run: python3 tests/board_standin.py   (listens on 127.0.0.1:8765)
It keeps the same rules as the real table (ONLINE.md): one score per player per day (409),
score must equal stages*100 + lvl (400), a day of today or yesterday UTC only (403),
name 1-14 characters, lvl 1-30, no updates or deletes. GET understands day=eq., order and limit.
It also stands in for the visits table (the return counter): insert only, one row per player
per day (409), a day of today or yesterday (403), first_day not after day (400), never read.
"""
import json, datetime
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import urlparse, parse_qs

ROWS = []
VISITS = []

class H(BaseHTTPRequestHandler):
    def _send(self, code, body=None):
        data = b"" if body is None else json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def _ok(self):
        if not self.headers.get("apikey"):
            self._send(401, {"message": "No API key found in request"})
            return False
        return urlparse(self.path).path in ("/rest/v1/daily_scores", "/rest/v1/visits") or self._send(404) or False

    def do_GET(self):
        if not self._ok():
            return
        if urlparse(self.path).path == "/rest/v1/visits":
            return self._send(401, {"message": "permission denied for table visits"})
        q = parse_qs(urlparse(self.path).query)
        rows = list(ROWS)
        if "day" in q:
            rows = [r for r in rows if "eq." + r["day"] == q["day"][0]]
        rows.sort(key=lambda r: (-r["score"], r["created_at"]))
        rows = rows[: int(q.get("limit", ["1000"])[0])]
        cols = q.get("select", ["*"])[0]
        if cols != "*":
            rows = [{c: r[c] for c in cols.split(",")} for r in rows]
        self._send(200, rows)

    def do_POST(self):
        if not self._ok():
            return
        r = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))) or b"{}")
        today = datetime.datetime.now(datetime.timezone.utc).date()
        ok_days = {today.isoformat(), (today - datetime.timedelta(days=1)).isoformat()}
        if r.get("day") not in ok_days:
            return self._send(403, {"message": "new row violates row-level security policy"})
        if urlparse(self.path).path == "/rest/v1/visits":
            if set(r) != {"player", "day", "first_day"} or not r["first_day"] <= r["day"]:
                return self._send(400, {"code": "23514", "message": "violates check constraint"})
            if any(x["day"] == r["day"] and x["player"] == r["player"] for x in VISITS):
                return self._send(409, {"code": "23505", "message": "duplicate key value"})
            VISITS.append(r)
            print("VISIT", r["day"], r["first_day"], flush=True)
            return self._send(201)
        if not (1 <= len(r.get("name", "")) <= 14 and 1 <= r.get("lvl", 0) <= 30
                and r.get("score") == r.get("stages", 0) * 100 + r.get("lvl", 0)):
            return self._send(400, {"code": "23514", "message": "violates check constraint"})
        if any(x["day"] == r["day"] and x["player"] == r["player"] for x in ROWS):
            return self._send(409, {"code": "23505", "message": "duplicate key value"})
        r["created_at"] = datetime.datetime.now(datetime.timezone.utc).isoformat()
        ROWS.append(r)
        print("POST", r["name"], r["score"], flush=True)
        self._send(201)

    def do_PATCH(self):
        self._send(401, {"message": "permission denied"})
    do_DELETE = do_PATCH

    def log_message(self, *a):
        pass

if __name__ == "__main__":
    HTTPServer(("127.0.0.1", 8765), H).serve_forever()
