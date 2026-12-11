extends Node
## Autoload "Profile": everything the player keeps between sessions (saved in user://),
## plus the settings the menu hands to the game.

signal changed

const PATH := "user://profile.json"
const DAILY := [50, 75, 100, 150, 200, 300, 500]

## id -> [kind, arabic name, price, extra]
const ITEMS := {
	"tile_ivory": ["tile", "عاج كلاسيكي", 0, {"body": Color(0.82, 0.78, 0.68), "pip": Color(0.05, 0.04, 0.04), "metal": 0.0}],
	"tile_ebony": ["tile", "أبنوس", 300, {"body": Color(0.09, 0.09, 0.1), "pip": Color(0.92, 0.86, 0.7), "metal": 0.1}],
	"tile_jade": ["tile", "زمرد", 500, {"body": Color(0.14, 0.47, 0.33), "pip": Color(0.94, 0.96, 0.9), "metal": 0.05}],
	"tile_ruby": ["tile", "ياقوت", 500, {"body": Color(0.56, 0.09, 0.12), "pip": Color(0.97, 0.9, 0.78), "metal": 0.05}],
	"tile_royal": ["tile", "أزرق ملكي", 800, {"body": Color(0.12, 0.2, 0.46), "pip": Color(0.95, 0.8, 0.4), "metal": 0.15}],
	"tile_gold": ["tile", "ذهب", 1500, {"body": Color(0.8, 0.62, 0.2), "pip": Color(0.1, 0.06, 0.03), "metal": 0.75}],
	"title_new": ["title", "لاعب جديد", 0, {}],
	"title_regular": ["title", "زبون القهوة", 200, {}],
	"title_boss": ["title", "ريّس الطاولة", 600, {}],
	"title_cheat": ["title", "ملك الغش", 1200, {}],
	"title_haj": ["title", "الحاج الكبير", 2000, {}],
}

## id -> [arabic text, goal, reward]
const QUESTS := {
	"play": ["العب 3 جولات", 3, 60],
	"win": ["اكسب جولة", 1, 80],
	"caught": ["امسك غشاش", 1, 100],
}

var d := {}
## Chosen in the menu, read by the game.
var session := {"players": 4, "target": 100, "intro": true}

func _ready() -> void:
	d = _default()
	if FileAccess.file_exists(PATH):
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				for k in parsed:
					d[k] = parsed[k]
	_roll_day()

func _default() -> Dictionary:
	return {
		"name": "لاعب", "coins": 150, "xp": 0,
		"owned": {"tile_ivory": true, "title_new": true},
		"equipped": {"tile": "tile_ivory", "title": "title_new"},
		"streak": 0, "last_claim": "",
		"quest_day": "", "quest": {}, "quest_claimed": {},
		"stats": {"rounds": 0, "wins": 0, "matches": 0, "caught": 0},
		"volume": 1.0, "seen_intro": false,
	}

func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
	changed.emit()

func today() -> String:
	return Time.get_date_string_from_system()

func _yesterday() -> String:
	return Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) - 86400)

func _roll_day() -> void:
	if d["quest_day"] != today():
		d["quest_day"] = today()
		d["quest"] = {}
		d["quest_claimed"] = {}

# ---- coins, xp, level
func coins() -> int:
	return int(d["coins"])

func add_coins(n: int) -> void:
	d["coins"] = maxi(0, coins() + n)
	save()

func add_xp(n: int) -> void:
	d["xp"] = int(d["xp"]) + n
	save()

## Level n starts at 60*(n-1)^2 xp.
func level() -> int:
	return int(sqrt(float(d["xp"]) / 60.0)) + 1

func level_progress() -> float:
	var l := level()
	var lo := 60.0 * (l - 1) * (l - 1)
	var hi := 60.0 * l * l
	return clampf((float(d["xp"]) - lo) / (hi - lo), 0.0, 1.0)

# ---- shop
func owns(id: String) -> bool:
	return d["owned"].has(id)

func equipped(kind: String) -> String:
	return String(d["equipped"].get(kind, ""))

func buy(id: String) -> bool:
	var price: int = ITEMS[id][2]
	if owns(id) or coins() < price:
		return false
	d["coins"] = coins() - price
	d["owned"][id] = true
	d["equipped"][ITEMS[id][0]] = id
	save()
	return true

func equip(id: String) -> void:
	if owns(id):
		d["equipped"][ITEMS[id][0]] = id
		save()

func tile_skin() -> Dictionary:
	return ITEMS[equipped("tile")][3]

func title_text() -> String:
	return ITEMS[equipped("title")][1]

# ---- daily reward
func can_claim() -> bool:
	return d["last_claim"] != today()

## Day (0-6) the next claim falls on; a missed day starts the week again.
func daily_index() -> int:
	if d["last_claim"] == today() or d["last_claim"] == _yesterday():
		return int(d["streak"]) % 7
	return 0

func claim_daily() -> int:
	if not can_claim():
		return 0
	var i := daily_index()
	var gain: int = DAILY[i]
	d["streak"] = i + 1
	d["last_claim"] = today()
	add_coins(gain)
	return gain

# ---- quests
func event(ev: String, n := 1) -> void:
	_roll_day()
	if QUESTS.has(ev):
		d["quest"][ev] = int(d["quest"].get(ev, 0)) + n
	var key: String = {"play": "rounds", "win": "wins", "caught": "caught"}.get(ev, "")
	if key != "":
		d["stats"][key] = int(d["stats"][key]) + n
	save()

func quest_progress(id: String) -> int:
	return mini(int(d["quest"].get(id, 0)), int(QUESTS[id][1]))

func quest_done(id: String) -> bool:
	return quest_progress(id) >= int(QUESTS[id][1])

func quest_claimable(id: String) -> bool:
	return quest_done(id) and not d["quest_claimed"].has(id)

func claim_quest(id: String) -> int:
	if not quest_claimable(id):
		return 0
	d["quest_claimed"][id] = true
	var gain: int = QUESTS[id][2]
	add_coins(gain)
	add_xp(gain / 2)
	return gain

func any_quest_ready() -> bool:
	for id in QUESTS:
		if quest_claimable(id):
			return true
	return false

func reset_all() -> void:
	d = _default()
	_roll_day()
	save()
