class_name Online
extends RefCounted
## The shared daily shrine boards, kept in a free Supabase project (setup in ONLINE.md at the
## repo root). Both values below are meant to be public: the publishable key only lets the
## game read the boards and post a day's score, as the table's rules allow.

const URL := "https://rmvfldephkszfaxefhgi.supabase.co"   # the project URL
const KEY := "sb_publishable_VMI6o50Bor55WeA3Kf3D9w_2AwYUcwm"   # the publishable key, safe to share

static var url := URL   # the selftest points this at a stand-in server
static var key := KEY

static func on() -> bool:
	return url != "" and key != ""

static func _headers() -> PackedStringArray:
	var h := PackedStringArray(["apikey: " + key, "Content-Type: application/json"])
	if not key.begins_with("sb_"):
		h.append("Authorization: Bearer " + key)   # the older anon key is a JWT and goes here too
	return h

## Reads rows from the board; done gets an Array, or null when the board can't be reached.
static func fetch(host: Node, query: String, done: Callable) -> void:
	if not on():
		done.call(null)
		return
	var rq := HTTPRequest.new()
	rq.timeout = 12
	host.add_child(rq)
	rq.request_completed.connect(func(res, code, _h, body):
		rq.queue_free()
		var d = null
		if res == HTTPRequest.RESULT_SUCCESS and code == 200:
			d = JSON.parse_string(body.get_string_from_utf8())
		done.call(d if d is Array else null))
	if rq.request(url + "/rest/v1/daily_scores?" + query, _headers()) != OK:
		rq.queue_free()
		done.call(null)

## Posts one day's score; done gets true once the board has it (or already had it).
static func post(host: Node, row: Dictionary, done: Callable) -> void:
	_insert(host, "daily_scores", row, done)

## The return counter: one row a day per save (random ID, today, the day the save began).
## The visits table only takes rows; anyone can read just the daily totals (view "returns").
static func visit(host: Node, row: Dictionary, done: Callable) -> void:
	_insert(host, "visits", row, done)

static func _insert(host: Node, table: String, row: Dictionary, done: Callable) -> void:
	if not on():
		done.call(false)
		return
	var rq := HTTPRequest.new()
	rq.timeout = 12
	host.add_child(rq)
	rq.request_completed.connect(func(res, code, _h, _b):
		rq.queue_free()
		# 409: this save already sent that day's row, which counts as sent
		done.call(res == HTTPRequest.RESULT_SUCCESS and (code == 201 or code == 409)))
	var h := _headers()
	h.append("Prefer: return=minimal")
	if rq.request(url + "/rest/v1/" + table, h, HTTPClient.METHOD_POST, JSON.stringify(row)) != OK:
		rq.queue_free()
		done.call(false)
