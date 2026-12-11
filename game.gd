extends Node

const PLAYER_COLORS := [Color("ff4f7b"), Color("3fa7ff"), Color("4cd964"), Color("ffd23f")]

const KEYS := [
	{"name": "WASD",   "left": "A",    "right": "D",     "jump": "W",  "down": "S",    "shoot": "Q", "super": "E"},
	{"name": "Arrows", "left": "Left", "right": "Right", "jump": "Up", "down": "Down", "shoot": ".", "super": "/"},
	{"name": "IJKL",   "left": "J",    "right": "L",     "jump": "I",  "down": "K",    "shoot": "U", "super": "O"},
	{"name": "TFGH",   "left": "F",    "right": "H",     "jump": "T",  "down": "G",    "shoot": "R", "super": "Y"},
]

const FIGHTERS := [
	preload("res://fighters/flint.tres"), 
	preload("res://fighters/rush.tres"), 
	preload("res://fighters/tomb.tres"), 
	preload("res://fighters/snare.tres"), 
]

const STAGE_NAME := "Colosseum"
const SHAKE_LEVELS := [0.0, 0.5, 1.0, 1.5]
const SHAKE_NAMES := ["Off", "Low", "Normal", "Strong"]

var setup: Array = []
var stocks := 3
var match_started := false
var last_freeze_time: float = -10.0
var shake_index := 2


func screen_shake() -> float:
	return SHAKE_LEVELS[shake_index]


const SETTINGS_PATH := "user://settings.cfg"


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	stocks = clampi(int(cfg.get_value("match", "stocks", stocks)), 1, 9)
	shake_index = clampi(int(cfg.get_value("accessibility", "screen_shake", shake_index)), 0, SHAKE_LEVELS.size() - 1)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("match", "stocks", stocks)
	cfg.set_value("accessibility", "screen_shake", shake_index)
	cfg.save(SETTINGS_PATH)
