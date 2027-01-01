extends Control

@onready var stage_label: Label = $TopBar/HBox/StageLabel
@onready var stats_label: Label = $TopBar/HBox/StatsLabel
@onready var score_label: Label = $TopBar/HBox/ScoreLabel
@onready var timer_label: Label = $TopBar/HBox/TimerLabel

var _stage_name: String = "Stage"
var _biome_name: String = "Snowy Tundra"


func _ready() -> void:
	GameRouter.run_stats_changed.connect(_on_run_stats_changed)
	GameRouter.score_changed.connect(_on_score_changed)
	_on_run_stats_changed(GameRouter.wolf_form, GameRouter.lives)
	_on_score_changed(GameRouter.total_score, GameRouter.stage_score)


func _exit_tree() -> void:
	if GameRouter.run_stats_changed.is_connected(_on_run_stats_changed):
		GameRouter.run_stats_changed.disconnect(_on_run_stats_changed)
	if GameRouter.score_changed.is_connected(_on_score_changed):
		GameRouter.score_changed.disconnect(_on_score_changed)


func set_stage_info(stage_name: String, biome_name: String) -> void:
	_stage_name = stage_name
	_biome_name = biome_name
	stage_label.text = "%s" % _stage_name


func set_remaining_time_sec(remaining_sec: float) -> void:
	var sec_ceil: int = maxi(0, int(ceilf(remaining_sec)))
	var mins: int = sec_ceil / 60
	var secs: int = sec_ceil % 60
	timer_label.text = "TIME %d:%02d" % [mins, secs]
	if sec_ceil <= 30:
		timer_label.modulate = Color(1.0, 0.38, 0.32, 1.0)
	elif sec_ceil <= 60:
		timer_label.modulate = Color(1.0, 0.84, 0.32, 1.0)
	else:
		timer_label.modulate = Color(0.96, 0.98, 1.0, 1.0)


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
	stats_label.text = "%s | x%d" % [GameRouter.get_wolf_form_name(form), lives_left]


func _on_score_changed(total_sc: int, _stage_sc: int) -> void:
	if not is_inside_tree():
		return
	score_label.text = "SCORE %06d" % total_sc
