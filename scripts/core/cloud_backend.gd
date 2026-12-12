class_name CloudBackend
extends Node
## ---------------------------------------------------------------------------
## OPTIONAL cloud save + leaderboard client.
##
## The game is fully offline. Nothing here runs unless a backend URL is set, so
## the APK never needs a server. To enable it, call:
##
##     CloudBackend.create("https://your-host.example/api", "optional-key")
##
## Expected endpoints (any server that speaks JSON works):
##   POST /save      { "player": id, "code": "RR1...." }   -> { "ok": true }
##   GET  /save/{id}                                        -> { "code": "RR1..." }
##   POST /score     { "player": id, "name": name, "score": n } -> { "rank": n }
##   GET  /leaderboard                                      -> { "rows": [ {name, score} ] }
##
## Errors are returned as { ok = false }. The caller keeps playing offline.
## ---------------------------------------------------------------------------

var base_url := ""
var api_key := ""
var timeout := 8.0


static func create(url: String, key := "") -> CloudBackend:
	var c := CloudBackend.new()
	c.base_url = url
	c.api_key = key
	return c


func enabled() -> bool:
	return base_url != ""


func _request(path: String, method: int, body: Dictionary) -> Dictionary:
	if not enabled():
		return {"ok": false, "error": "no backend configured"}
	var http := HTTPRequest.new()
	http.timeout = timeout
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if api_key != "":
		headers.append("Authorization: Bearer " + api_key)
	var payload := "" if method == HTTPClient.METHOD_GET else JSON.stringify(body)
	var err := http.request(base_url + path, headers, method, payload)
	if err != OK:
		http.queue_free()
		return {"ok": false, "error": "request failed"}
	var res: Array = await http.request_completed
	http.queue_free()
	if res.size() < 4:
		return {"ok": false, "error": "no response"}
	var code: int = res[1]
	var text: String = (res[3] as PackedByteArray).get_string_from_utf8()
	if code < 200 or code >= 300:
		return {"ok": false, "error": "http %d" % code}
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		var out: Dictionary = parsed
		out["ok"] = true
		return out
	return {"ok": false, "error": "bad json"}


func upload_save(player_id: String, save_code: String) -> Dictionary:
	return await _request("/save", HTTPClient.METHOD_POST, {"player": player_id, "code": save_code})


func download_save(player_id: String) -> Dictionary:
	return await _request("/save/" + player_id.uri_encode(), HTTPClient.METHOD_GET, {})


func upload_score(player_id: String, name: String, score: float) -> Dictionary:
	return await _request("/score", HTTPClient.METHOD_POST,
		{"player": player_id, "name": name, "score": score})


func leaderboard() -> Dictionary:
	return await _request("/leaderboard", HTTPClient.METHOD_GET, {})
