class_name NetworkClient
extends Node

signal submit_finished(ok: bool, data: Dictionary, from_buffer: bool)
signal leaderboard_fetched(ok: bool, data: Dictionary, from_cache: bool)

const REQUEST_TIMEOUT_SEC := 2.0
static var base_url: String = "" # Например: "http://127.0.0.1:8080"

func submit_result(guid: String, nickname: String, score: int, depth: int, elapsed_seconds: int) -> void:
	var payload := {
		"guid": guid.strip_edges(),
		"nickname": nickname.strip_edges() if not nickname.strip_edges().is_empty() else "Игрок",
		"score": maxi(0, score),
		"depth": maxi(1, depth),
		"time_seconds": maxi(0, elapsed_seconds)
	}
	# Локальный рейтинг обновляем сразу, чтобы оффлайн/ошибка сети не теряла прогресс
	var local_res: Dictionary = LeaderboardSystem.submit_score(
		payload["guid"],
		payload["nickname"],
		payload["depth"],
		payload["time_seconds"]
	)
	LeaderboardCache.save_leaderboard(local_res.get("entries", []), -1)

	if base_url.strip_edges().is_empty():
		ResultBuffer.enqueue(payload)
		submit_finished.emit(false, {"reason": "endpoint_not_configured", "local": local_res}, false)
		return

	var http := HTTPRequest.new()
	http.timeout = REQUEST_TIMEOUT_SEC
	add_child(http)

	var err := http.request(
		base_url.rstrip("/") + "/submit_result",
		["Content-Type: application/json"],
		HTTPClient.METHOD_POST,
		JSON.stringify(payload)
	)
	if err != OK:
		ResultBuffer.enqueue(payload)
		http.queue_free()
		submit_finished.emit(false, {"reason": "request_start_failed", "local": local_res}, false)
		return

	var resp: Array = await http.request_completed
	http.queue_free()
	var code: int = int(resp[1]) if resp.size() > 1 else 0
	var raw_body: PackedByteArray = resp[3] if resp.size() > 3 else PackedByteArray()

	if code >= 200 and code < 300:
		var parsed: Dictionary = _parse_json_dict(raw_body.get_string_from_utf8())
		if parsed.has("top") and parsed["top"] is Array:
			LeaderboardCache.save_leaderboard(parsed["top"], int(parsed.get("rank", -1)))
		await flush_buffer()
		submit_finished.emit(true, parsed, false)
	else:
		ResultBuffer.enqueue(payload)
		submit_finished.emit(false, {"status_code": code, "local": local_res}, false)

func fetch_leaderboard(guid: String = "", top_limit: int = 50) -> void:
	if base_url.strip_edges().is_empty():
		var cached := LeaderboardCache.load_leaderboard()
		if (cached.get("entries", []) as Array).is_empty():
			cached["entries"] = LeaderboardSystem.load_entries()
		leaderboard_fetched.emit(true, cached, true)
		return

	var http := HTTPRequest.new()
	http.timeout = REQUEST_TIMEOUT_SEC
	add_child(http)

	var url := "%s/leaderboard?top=%d&guid=%s" % [
		base_url.rstrip("/"),
		maxi(1, top_limit),
		guid.uri_encode()
	]
	var err := http.request(url, [], HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		leaderboard_fetched.emit(false, LeaderboardCache.load_leaderboard(), true)
		return

	var resp: Array = await http.request_completed
	http.queue_free()
	var code: int = int(resp[1]) if resp.size() > 1 else 0
	var raw_body: PackedByteArray = resp[3] if resp.size() > 3 else PackedByteArray()

	if code >= 200 and code < 300:
		var parsed: Dictionary = _parse_json_dict(raw_body.get_string_from_utf8())
		if parsed.has("top") and parsed["top"] is Array:
			LeaderboardCache.save_leaderboard(parsed["top"], int(parsed.get("rank", -1)))
		leaderboard_fetched.emit(true, parsed, false)
	else:
		leaderboard_fetched.emit(false, LeaderboardCache.load_leaderboard(), true)

func flush_buffer() -> void:
	if base_url.strip_edges().is_empty():
		return
	var queued := ResultBuffer.load_all()
	for item in queued:
		var section: String = str(item.get("_section", ""))
		var clean_payload := {
			"guid": str(item.get("guid", "")),
			"nickname": str(item.get("nickname", "Игрок")),
			"score": int(item.get("score", 0)),
			"depth": int(item.get("depth", 1)),
			"time_seconds": int(item.get("time_seconds", 0))
		}
		var http := HTTPRequest.new()
		http.timeout = REQUEST_TIMEOUT_SEC
		add_child(http)
		var err := http.request(
			base_url.rstrip("/") + "/submit_result",
			["Content-Type: application/json"],
			HTTPClient.METHOD_POST,
			JSON.stringify(clean_payload)
		)
		if err != OK:
			http.queue_free()
			break
		var resp: Array = await http.request_completed
		http.queue_free()
		var code: int = int(resp[1]) if resp.size() > 1 else 0
		if code >= 200 and code < 300:
			ResultBuffer.remove_section(section)
			submit_finished.emit(true, clean_payload, true)
		else:
			break

func _parse_json_dict(raw: String) -> Dictionary:
	var j := JSON.new()
	if j.parse(raw) == OK and j.data is Dictionary:
		return j.data
	return {}
