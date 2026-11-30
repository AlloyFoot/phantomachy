extends Node

const PLAYER_COLORS := [Color("ff4f7b"), Color("3fa7ff"), Color("4cd964"), Color("ffd23f")]

const KEYS := [
	{"name": "WASD",   "left": "A",    "right": "D",     "jump": "W",  "down": "S",    "shoot": "Q", "super": "E"},
	{"name": "Arrows", "left": "Left", "right": "Right", "jump": "Up", "down": "Down", "shoot": "/", "super": "."},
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

var setup: Array = []          # e.g. [{"player_number": 1, "fighter": <FighterData>}, ...]
var stocks := 3
var match_started := false
