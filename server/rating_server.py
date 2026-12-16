import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

HOST = "127.0.0.1"
PORT = 8080
DATA_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "leaderboard_data.json")


def load_records() -> list[dict]:
    if not os.path.exists(DATA_FILE):
        return []
    try:
        with open(DATA_FILE, "r", encoding="utf-8") as f:
            data = json.load(f)
            return data if isinstance(data, list) else []
    except Exception:
        return []


def save_records(records: list[dict]) -> None:
    with open(DATA_FILE, "w", encoding="utf-8") as f:
        json.dump(records, f, ensure_ascii=False, indent=2)


def validate_payload(payload: dict) -> tuple[bool, str]:
    guid = str(payload.get("guid", "")).strip()
    nickname = str(payload.get("nickname", "")).strip()
    depth = payload.get("depth")
    time_seconds = payload.get("time_seconds")
    score = payload.get("score")

    if not guid or len(guid) > 128:
        return False, "Invalid guid"
    if not nickname or len(nickname) > 64:
        return False, "Invalid nickname"
    if not isinstance(depth, int) or isinstance(depth, bool) or depth < 1 or depth > 1000:
        return False, "Invalid depth"
    if not isinstance(time_seconds, int) or isinstance(time_seconds, bool) or time_seconds < 0 or time_seconds > 86400:
        return False, "Invalid time_seconds"
    if not isinstance(score, int) or isinstance(score, bool) or score < 0 or score > 10_000_000:
        return False, "Invalid score"

    expected_score = max(0, depth * 1000 - time_seconds)
    if abs(score - expected_score) > 1:
        return False, "Score mismatch"

    return True, ""


def get_sorted_top(records: list[dict], top_limit: int = 50) -> list[dict]:
    sorted_list = sorted(
        records,
        key=lambda r: (-int(r.get("score", 0)), int(r.get("time_seconds", 0)))
    )
    return sorted_list[: max(1, min(top_limit, 100))]


def get_player_rank(records: list[dict], guid: str) -> int:
    if not guid:
        return -1
    sorted_list = sorted(
        records,
        key=lambda r: (-int(r.get("score", 0)), int(r.get("time_seconds", 0)))
    )
    for idx, item in enumerate(sorted_list, start=1):
        if item.get("guid") == guid:
            return idx
    return -1


class RatingHandler(BaseHTTPRequestHandler):
    def _send_json(self, status_code: int, payload: dict) -> None:
        raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status_code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def do_GET(self) -> None:
        parsed = urlparse(self.path)
        if parsed.path == "/health":
            self._send_json(200, {"status": "ok"})
            return

        if parsed.path == "/leaderboard":
            qs = parse_qs(parsed.query)
            try:
                top_limit = int(qs.get("top", ["50"])[0])
            except ValueError:
                top_limit = 50
            guid = str(qs.get("guid", [""])[0]).strip()

            records = load_records()
            top = get_sorted_top(records, top_limit)
            rank = get_player_rank(records, guid)
            self._send_json(200, {"top": top, "rank": rank})
            return

        self._send_json(404, {"error": "Not found"})

    def do_POST(self) -> None:
        parsed = urlparse(self.path)
        if parsed.path != "/submit_result":
            self._send_json(404, {"error": "Not found"})
            return

        content_len = int(self.headers.get("Content-Length", "0"))
        raw_body = self.rfile.read(content_len)
        try:
            payload = json.loads(raw_body.decode("utf-8"))
        except Exception:
            self._send_json(400, {"error": "Invalid JSON"})
            return

        if not isinstance(payload, dict):
            self._send_json(400, {"error": "Payload must be an object"})
            return

        ok, reason = validate_payload(payload)
        if not ok:
            self._send_json(400, {"error": reason})
            return

        guid = str(payload["guid"]).strip()
        nickname = str(payload["nickname"]).strip()
        depth = int(payload["depth"])
        time_seconds = int(payload["time_seconds"])
        score = int(payload["score"])

        records = load_records()
        existing = next((r for r in records if r.get("guid") == guid), None)
        if existing is not None:
            existing["nickname"] = nickname
            if score > int(existing.get("score", 0)):
                existing["score"] = score
                existing["depth"] = depth
                existing["time_seconds"] = time_seconds
        else:
            records.append({
                "guid": guid,
                "nickname": nickname,
                "score": score,
                "depth": depth,
                "time_seconds": time_seconds,
            })

        save_records(records)
        top = get_sorted_top(records, 50)
        rank = get_player_rank(records, guid)
        self._send_json(200, {"status": "ok", "rank": rank, "top": top})

    def log_message(self, format: str, *args) -> None:
        print(f"[rating_server] {self.address_string()} - {format % args}")


def main() -> None:
    server = ThreadingHTTPServer((HOST, PORT), RatingHandler)
    print(f"Rating server listening on http://{HOST}:{PORT}")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()