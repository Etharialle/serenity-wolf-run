extends Control

@onready var stage_label: Label = $TopBar/HBox/StageLabel
@onready var stats_label: Label = $TopBar/HBox/StatsLabel
@onready var timer_label: Label = $TopBar/HBox/TimerLabel

var _stage_name: String = "Stage"
var _biome_name: String = "Snowy Tundra"


func _ready() -> void:
	GameRouter.run_stats_changed.connect(_on_run_stats_changed)
	_on_run_stats_changed(GameRouter.wolf_form, GameRouter.lives)


func _exit_tree() -> void:
	if GameRouter.run_stats_changed.is_connected(_on_run_stats_changed):
		GameRouter.run_stats_changed.disconnect(_on_run_stats_changed)


func set_stage_info(stage_name: String, biome_name: String) -> void:
	_stage_name = stage_name
	_biome_name = biome_name
	stage_label.text = "%s  (%s)" % [_stage_name, _biome_name]


func set_timer_ms(ms: int) -> void:
	var tenths_total: int = maxi(0, ms) / 100
	var mins: int = tenths_total / 600
	var rem_tenths: int = tenths_total % 600
	var secs: int = rem_tenths / 10
	var tenth: int = rem_tenths % 10
	timer_label.text = "%02d:%02d.%d" % [mins, secs, tenth]


func _on_run_stats_changed(form: GameRouter.WolfForm, lives_left: int) -> void:
	if not is_inside_tree():
		return
	stats_label.text = "FORM: %s   |   LIVES: x%d" % [GameRouter.get_wolf_form_name(form), lives_left]
