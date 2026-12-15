class_name TVMatch
extends Node2D
## Broadcast overlay + match controller for the café TV: runs the FBSim match, draws the score strip,
## ticker, goal banner and commentary captions, and speaks the commentary with the device's Arabic voice.

const W := 512.0
const H := 288.0
const FONT := preload("res://fonts/DejaVuSans-Bold.ttf")
const NAMES := [
	["المهدي", "سالم", "علي", "أسامة", "حمزة", "رضا", "يوسف", "طارق", "إدريس", "فتحي", "مراد"],
	["محمد", "أحمد", "مصطفى", "عمر", "كريم", "حسام", "إسلام", "محمود", "هاني", "ياسر", "تامر"]]
const TEAMS := ["ليبيا", "مصر"]

var m: FBSim
var replay := false
var replay_text := "إعادة"
var ticker := ""
var _tick_t := 0.0
var _flash := 0.0
var var_t := 0.0
var ceremony := false
var cer_title := ""
var cer_sub := ""
var cer_team := -1
var var_title := "VAR"
var var_sub := ""
var _flash_sub := ""
var caption := ""
var _cap_t := 0.0
var _t := 0.0
var _say_gap := 0.0
var _voice := ""
var _since_event := 0.0
var _kick_count := 0
signal goal(team: int)

func _ready() -> void:
	m = FBSim.new(int(Time.get_ticks_msec()) % 1000)
	m.event.connect(_on_event)
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		var vs := DisplayServer.tts_get_voices_for_language("ar")
		if vs.size() > 0:
			_voice = vs[0]

func _process(delta: float) -> void:
	_t += delta
	_tick_t = maxf(0.0, _tick_t - delta)
	_flash = maxf(0.0, _flash - delta)
	var_t = maxf(0.0, var_t - delta)
	_cap_t = maxf(0.0, _cap_t - delta)
	_say_gap = maxf(0.0, _say_gap - delta)
	if ceremony:
		_since_event = 0.0
	elif not replay:
		m.step(delta)
		_since_event += delta
		if m.state == "play" and _since_event > 9.0 and _say_gap <= 0.0:
			_filler()
	queue_redraw()

func pname(i: int) -> String:
	return NAMES[m.pl[i].team][m.pl[i].k]

func say(text: String) -> void:
	ticker = text
	_tick_t = 2.4

func _speak(text: String, loud: bool, gap := 3.2) -> void:
	caption = text
	_cap_t = maxf(3.0, text.length() * 0.09)
	_say_gap = gap
	if _voice != "":
		if loud:
			DisplayServer.tts_stop()
		elif DisplayServer.tts_is_speaking():
			return
		DisplayServer.tts_speak(text, _voice, 70, 1.05, 1.12, 0, loud)

func _pick(a: Array) -> String:
	return a[randi() % a.size()]

func _filler() -> void:
	_since_event = 0.0
	if m.owner < 0:
		return
	var o: int = m.owner
	var team: String = TEAMS[m.pl[o].team]
	_speak(_pick([
		"الكرة بحوزة %s، و%s يتحرك بها في وسط الملعب" % [team, pname(o)],
		"%s يبني الهجمة بهدوء من الخلف" % team,
		"سيطرة على الكرة من %s، والمنافس يغلق المساحات" % team,
		"%s يحاول إيجاد ثغرة في دفاع المنافس" % team,
		"إيقاع الماتش متوسط، والفريقان يتبادلان الاستحواذ"]), false, 5.0)

func _on_event(kind: String, d: Dictionary) -> void:
	_since_event = 0.0
	var who := ""
	if d.has("i"):
		who = pname(d.i)
	var team_name := ""
	if d.has("team"):
		team_name = TEAMS[d.team]
	match kind:
		"kickoff":
			if m.t < 1.0:
				_speak("أهلاً بكم في مباراة ليبيا ومصر... صافرة البداية، وينطلق اللقاء", true)
			else:
				_speak("ننطلق من جديد من منتصف الملعب، والكرة مع %s" % team_name, true)
		"pass":
			_kick_count += 1
			if d.lofted and d.dist > 26.0 and _say_gap <= 0.0:
				_speak(_pick(["كرة طويلة من %s نحو %s" % [who, pname(d.to)], "%s يرسل كرة عالية خلف الدفاع" % who]), false, 4.0)
		"shot":
			say("تسديدة!")
			if d.penalty:
				_speak("%s يسدد ركلة الجزاء!" % who, true, 2.0)
			elif d.dist > 24.0:
				_speak(_pick(["تسديدة من بعيد من %s!" % who, "%s يجرب من خارج المنطقة!" % who]), true, 2.0)
			else:
				_speak(_pick(["%s يسدد!" % who, "تسديدة قوية من %s!" % who, "%s في وضعية جيدة... يسدد!" % who]), true, 2.0)
		"save":
			say("تصدٍّ!")
			_speak(_pick(["%s يتصدى ببراعة!" % who, "حارس المرمى %s يمنع الهدف!" % who, "تصدٍّ رائع من %s!" % who]), true, 2.5)
		"miss":
			_speak(_pick(["الكرة تمر بعيداً عن المرمى", "تسديدة بعيدة عن الخشبات الثلاث", "%s يهدر الفرصة!" % who]), false, 2.5)
		"goal":
			var tm: int = d.team
			_flash = 3.6
			_flash_sub = "%s  •  %s" % [pname(d.i), TEAMS[tm]]
			goal.emit(tm)
			_speak("جوووول! %s يسجل لـ%s! النتيجة %s %d، %s %d" % [pname(d.i), TEAMS[tm], TEAMS[0], d.score[0], TEAMS[1], d.score[1]], true, 5.0)
		"foul":
			say("مخالفة")
			_speak(_pick(["صافرة الحكم، مخالفة من %s على %s" % [who, pname(d.victim)], "الحكم يطلق صافرته، تدخل خشن من %s" % who]), true, 3.0)
		"card":
			say("بطاقة صفراء")
			_speak("بطاقة صفراء لـ%s" % who, true, 3.0)
		"penalty":
			var_check("VAR", "مراجعة ركلة الجزاء... صحيحة", 3.5)
			say("ركلة جزاء!")
			_speak("ركلة جزاء لـ%s!" % team_name, true, 3.0)
		"corner":
			say("ركنية")
			_speak(_pick(["ركنية لـ%s" % team_name, "ضربة ركنية، والكرة عند %s" % team_name]), false, 3.0)
		"throwin":
			say("رمية تماس")
		"goalkick":
			say("ضربة مرمى")
		"freekick":
			say("ركلة حرة")
			_speak("ركلة حرة لـ%s" % team_name, false, 3.0)
		"tackle":
			if d.won and _say_gap <= 0.0 and randf() < 0.5:
				_speak(_pick(["تدخل ناجح من %s" % who, "%s يستخلص الكرة بذكاء" % who]), false, 3.5)
		"intercept":
			if _say_gap <= 0.0 and randf() < 0.35:
				_speak("%s يقطع الكرة" % who, false, 3.5)
		"halftime":
			say("نهاية الشوط الأول")
			_speak("صافرة نهاية الشوط الأول، النتيجة %s %d، %s %d" % [TEAMS[0], d.score[0], TEAMS[1], d.score[1]], true, 4.0)
		"fulltime":
			say("نهاية المباراة")
			_speak("صافرة النهاية! انتهت المباراة %s %d، %s %d" % [TEAMS[0], d.score[0], TEAMS[1], d.score[1]], true, 4.0)

## a small national flag (stand-in for the federation crests, which are not in the project)
func _flag(at: Vector2, team: int) -> void:
	var w := 24.0
	var h := 16.0
	var r := Rect2(at - Vector2(w, h) / 2.0, Vector2(w, h))
	if team == 0:   # Libya: red / black / green, white crescent and star
		draw_rect(Rect2(r.position, Vector2(w, h * 0.25)), Color(0.9, 0.1, 0.12))
		draw_rect(Rect2(r.position + Vector2(0, h * 0.25), Vector2(w, h * 0.5)), Color(0.04, 0.04, 0.04))
		draw_rect(Rect2(r.position + Vector2(0, h * 0.75), Vector2(w, h * 0.25)), Color(0.0, 0.55, 0.22))
		draw_circle(at + Vector2(-0.8, 0), 3.2, Color.WHITE)
		draw_circle(at + Vector2(0.2, 0), 2.6, Color(0.04, 0.04, 0.04))
		draw_circle(at + Vector2(3.0, 0), 1.0, Color.WHITE)
	else:           # Egypt: red / white / black, gold emblem
		draw_rect(Rect2(r.position, Vector2(w, h / 3.0)), Color(0.8, 0.07, 0.15))
		draw_rect(Rect2(r.position + Vector2(0, h / 3.0), Vector2(w, h / 3.0)), Color.WHITE)
		draw_rect(Rect2(r.position + Vector2(0, h * 2.0 / 3.0), Vector2(w, h / 3.0 + 0.5)), Color(0.04, 0.04, 0.04))
		draw_circle(at, 2.4, Color(0.78, 0.6, 0.15))
	draw_rect(r, Color(1, 1, 1, 0.9), false, 1.0)

const LOGO_PATH := "res://assets/krg_logo.png"

## "Presented by KRG": the real logo file when it is in the project, otherwise a KRG badge + the game name
func _sponsor(at: Vector2, k: float) -> void:
	draw_string(FONT, at + Vector2(-8, 4) * k, "برعاية", HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * k), Color(0.8, 0.8, 0.85))
	var x := at.x + 40.0 * k
	if ResourceLoader.exists(LOGO_PATH):
		var tex: Texture2D = load(LOGO_PATH)
		var h := 18.0 * k
		draw_texture_rect(tex, Rect2(x, at.y - h / 2.0, h * tex.get_width() / tex.get_height(), h), false)
		return
	draw_rect(Rect2(x, at.y - 8.0 * k, 40.0 * k, 16.0 * k), Color(1.0, 0.72, 0.2))
	draw_string(FONT, Vector2(x + 4.0 * k, at.y + 5.0 * k), "KRG", HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), Color(0.08, 0.06, 0.04))
	draw_string(FONT, Vector2(x + 46.0 * k, at.y + 4.5 * k), "خانة وغش", HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k), Color(1.0, 0.85, 0.5))

func _clock_text() -> String:
	var gs := int(m.t * 90.0 * 60.0 / FBSim.MATCH_SECONDS)
	if m.state == "halftime":
		return "45:00"
	if m.state == "fulltime":
		return "90:00"
	return "%02d:%02d" % [gs / 60, gs % 60]

func _draw() -> void:
	_draw_hud()

func _draw_hud() -> void:
	var score: Array = m.score
	var x0 := 10.0
	var y0 := 8.0
	draw_rect(Rect2(x0, y0, 290, 28), Color(0.04, 0.04, 0.07, 0.94))
	draw_rect(Rect2(x0, y0, 290, 2), Color(1.0, 0.72, 0.2))
	_flag(Vector2(x0 + 18, y0 + 15), 0)
	draw_string(FONT, Vector2(x0 + 34, y0 + 21), "ليبيا", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	draw_rect(Rect2(x0 + 82, y0 + 4, 50, 22), Color(0.14, 0.14, 0.2))
	draw_string(FONT, Vector2(x0 + 82, y0 + 21), "%d - %d" % [score[0], score[1]], HORIZONTAL_ALIGNMENT_CENTER, 50, 17, Color(1, 0.9, 0.4))
	draw_string(FONT, Vector2(x0 + 140, y0 + 21), "مصر", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	_flag(Vector2(x0 + 192, y0 + 15), 1)
	draw_rect(Rect2(x0 + 210, y0 + 4, 1, 22), Color(1, 1, 1, 0.25))
	draw_string(FONT, Vector2(x0 + 218, y0 + 21), _clock_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	# bottom bar
	draw_rect(Rect2(0, H - 22, W, 22), Color(0.04, 0.04, 0.07, 0.94))
	draw_rect(Rect2(0, H - 22, W, 2), Color(1.0, 0.72, 0.2))
	draw_circle(Vector2(16, H - 10), 4.0, Color(1, 0.1, 0.1, 0.5 + 0.5 * sin(_t * 5.0)))
	draw_string(FONT, Vector2(26, H - 5), "LIVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	draw_string(FONT, Vector2(78, H - 6), "تصفيات كأس الأمم", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.8, 0.8, 0.86))
	_sponsor(Vector2(W / 2 + 30, H - 11), 1.0)
	if replay:
		draw_rect(Rect2(W - 96, 10, 86, 24), Color(0.9, 0.1, 0.1, 0.95))
		draw_string(FONT, Vector2(W - 96, 28), replay_text, HORIZONTAL_ALIGNMENT_CENTER, 86, 17, Color.WHITE)
	if _tick_t > 0.0 and not replay:
		var k := minf(_tick_t * 3.0, 1.0)
		var ty := H - 78.0 - (1.0 - k) * 16.0
		draw_rect(Rect2(10, ty, 150, 22), Color(0.95, 0.75, 0.15, 0.95 * k))
		draw_string(FONT, Vector2(18, ty + 16), ticker, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.08, 0.06, 0.04, k))
	# commentary caption
	if _cap_t > 0.0 and caption != "":
		var ck := minf(_cap_t * 3.0, 1.0)
		draw_rect(Rect2(40, H - 52, W - 80, 26), Color(0.0, 0.0, 0.0, 0.62 * ck))
		draw_string(FONT, Vector2(46, H - 33), caption, HORIZONTAL_ALIGNMENT_CENTER, W - 92, 14, Color(1, 1, 1, ck))
	_draw_var()
	_draw_cer()
	if _flash > 0.0 and not replay:
		var k2 := minf(_flash / 3.6 * 3.0, 1.0)
		draw_rect(Rect2(0, H / 2 - 38, W, 76), Color(0, 0, 0, 0.6 * k2))
		draw_string(FONT, Vector2(0, H / 2 + 8), "جــــــوووول!", HORIZONTAL_ALIGNMENT_CENTER, W, 44, Color(1, 0.9, 0.2, k2))
		draw_string(FONT, Vector2(0, H / 2 + 30), _flash_sub, HORIZONTAL_ALIGNMENT_CENTER, W, 17, Color(1, 1, 1, k2))

func var_check(title: String, sub: String, t: float) -> void:
	var_title = title
	var_sub = sub
	var_t = t

func _draw_var() -> void:
	if var_t <= 0.0:
		return
	var r := Rect2(W / 2.0 - 100.0, 58.0, 200.0, 34.0)
	draw_rect(r, Color(0.04, 0.05, 0.1, 0.92))
	draw_rect(r, Color(1.0, 0.85, 0.2), false, 1.0)
	draw_rect(Rect2(r.position, Vector2(40, 34)), Color(1.0, 0.85, 0.2))
	draw_string(FONT, r.position + Vector2(5, 23), "VAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.05, 0.05, 0.08))
	draw_string(FONT, r.position + Vector2(48, 21), var_sub, HORIZONTAL_ALIGNMENT_LEFT, 148, 13, Color.WHITE)

func _draw_cer() -> void:
	if cer_title == "":
		return
	var r := Rect2(W / 2.0 - 130.0, H - 82.0, 260.0, 40.0)
	draw_rect(r, Color(0.03, 0.05, 0.1, 0.9))
	draw_rect(Rect2(r.position, Vector2(4, 40)), Color(1.0, 0.82, 0.3))
	var x := r.position.x + 14.0
	if cer_team >= 0:
		_flag(Vector2(x + 12.0, r.position.y + 20.0), cer_team)
		x += 34.0
	draw_string(FONT, Vector2(x, r.position.y + 17.0), cer_title, HORIZONTAL_ALIGNMENT_LEFT, 220, 16, Color.WHITE)
	draw_string(FONT, Vector2(x, r.position.y + 34.0), cer_sub, HORIZONTAL_ALIGNMENT_LEFT, 220, 11, Color(0.85, 0.85, 0.9))
