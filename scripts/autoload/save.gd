extends Node
## Persistent progression + settings (autoload "Save").

var PATH := "user://bot_save.json" if "--bot" in OS.get_cmdline_user_args() else "user://save.json"

signal changed

var chaos := 0.0             # spendable currency
var run_chaos := 0.0         # earned since last rebirth (rebirth requirement)
var lifetime_chaos := 0.0
var stars := 0               # unspent rebirth stars
var stars_total := 0
var rebirths := 0
var city_seed := 1234
var owned := {}              # item id -> level (0/absent = locked)
var perks := {}              # star perk id -> level
var stats := {"voxels": 0, "buildings": 0, "cars": 0, "people": 0, "planes": 0, "best_combo": 0, "glass": 0, "time": 0.0}
var challenges: Array = []   # [{id, goal, progress, reward}]
var equipped := "hammer"
var tutorial_done := false
var trial_id := ""           # weapon on a temporary supply-drop trial (never saved)
var settings := {
	"sensitivity": 1.0, "fov": 75.0, "master": 0.8, "sfx": 0.9, "music": 0.5,
	"view": 900.0, "render_scale": 0.85, "shadows": true, "ssao": false, "fullscreen": false, "show_fps": false,
	"first_person": false, "invert_y": false, "day_cycle": true,
}

func _ready() -> void:
	load_game()
	_setup_input()
	apply_settings()

func load_game() -> void:
	if not FileAccess.file_exists(PATH):
		owned = {"hammer": 1, "car": 1}
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(d) != TYPE_DICTIONARY:
		owned = {"hammer": 1, "car": 1}
		return
	chaos = d.get("chaos", 0.0)
	run_chaos = d.get("run_chaos", 0.0)
	lifetime_chaos = d.get("lifetime_chaos", 0.0)
	stars = int(d.get("stars", 0))
	stars_total = int(d.get("stars_total", 0))
	rebirths = int(d.get("rebirths", 0))
	city_seed = int(d.get("city_seed", 1234))
	owned = d.get("owned", {"hammer": 1, "car": 1})
	perks = d.get("perks", {})
	stats.merge(d.get("stats", {}), true)
	challenges = d.get("challenges", [])
	equipped = d.get("equipped", "hammer")
	tutorial_done = d.get("tutorial_done", false)
	settings.merge(d.get("settings", {}), true)
	for k in owned:
		owned[k] = int(owned[k])
	if owned.has("flamethrower"):  # removed weapon: refund it
		owned.erase("flamethrower")
		chaos += 40000.0
		if equipped == "flamethrower":
			equipped = "hammer"
	for k in perks:
		perks[k] = int(perks[k])

func save_game() -> void:
	var owned_save := owned.duplicate()
	if trial_id != "":
		owned_save.erase(trial_id)
	var d := {
		"chaos": chaos, "run_chaos": run_chaos, "lifetime_chaos": lifetime_chaos, "stars": stars,
		"stars_total": stars_total, "rebirths": rebirths, "city_seed": city_seed, "owned": owned_save,
		"perks": perks, "stats": stats, "challenges": challenges, "equipped": equipped,
		"tutorial_done": tutorial_done, "settings": settings,
	}
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))

func reset_all() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	var s := settings.duplicate()
	chaos = 0.0; run_chaos = 0.0; lifetime_chaos = 0.0; stars = 0; stars_total = 0; rebirths = 0
	city_seed = 1234; owned = {"hammer": 1, "car": 1}; perks = {}; challenges = []; equipped = "hammer"
	tutorial_done = false
	trial_id = ""
	for k in stats:
		stats[k] = 0
	settings = s
	save_game()
	changed.emit()

func level(id: String) -> int:
	return int(owned.get(id, 0))

func perk(id: String) -> int:
	return int(perks.get(id, 0))

func add_chaos(v: float) -> void:
	chaos += v
	run_chaos += v
	lifetime_chaos += v
	changed.emit()

func spend(v: float) -> bool:
	if chaos < v:
		return false
	chaos -= v
	changed.emit()
	return true

func apply_settings() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(settings.master, 0.0001)))
	for b in ["SFX", "Music"]:
		var i := AudioServer.get_bus_index(b)
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(settings.sfx if b == "SFX" else settings.music, 0.0001)))
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if settings.render_scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = settings.render_scale
	var fs: bool = settings.fullscreen
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(want)

func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN], "move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT], "jump": [KEY_SPACE], "sprint": [KEY_SHIFT], "crouch": [KEY_CTRL, KEY_C],
		"interact": [KEY_E], "power": [KEY_Q], "slam": [KEY_F], "titan": [KEY_G], "shop": [KEY_TAB, KEY_B], "create": [KEY_X],
		"camera": [KEY_V], "pause": [KEY_ESCAPE, KEY_P], "map": [KEY_M], "reload": [KEY_R], "horn": [KEY_H],
		"slot1": [KEY_1], "slot2": [KEY_2], "slot3": [KEY_3], "slot4": [KEY_4], "slot5": [KEY_5],
		"slot6": [KEY_6], "slot7": [KEY_7], "slot8": [KEY_8], "slot9": [KEY_9], "slot10": [KEY_0],
		"weapon_wheel": [KEY_Z], "bullet_time": [KEY_Y], "laser_eyes": [KEY_J], "slot11": [KEY_MINUS], "slot12": [KEY_EQUAL], "time": [KEY_T],
	}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in keys[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
	for a in [["weapon_wheel", MOUSE_BUTTON_MIDDLE], ["fire", MOUSE_BUTTON_LEFT], ["alt_fire", MOUSE_BUTTON_RIGHT], ["next_weapon", MOUSE_BUTTON_WHEEL_DOWN], ["prev_weapon", MOUSE_BUTTON_WHEEL_UP]]:
		if not InputMap.has_action(a[0]):
			InputMap.add_action(a[0])
		var m := InputEventMouseButton.new()
		m.button_index = a[1]
		InputMap.action_add_event(a[0], m)
