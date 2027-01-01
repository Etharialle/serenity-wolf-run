class_name PowerupPickup
extends Area2D

const GROW_TEX: String = "res://assets/sprites/actors_hd/pickup_grow_hd.png"
const FROST_TEX: String = "res://assets/sprites/actors_hd/pickup_frostwave_hd.png"
const SKY_TEX: String = "res://assets/sprites/actors_hd/pickup_skystep_hd.png"

@export var kind: GameRouter.PowerupKind = GameRouter.PowerupKind.GROW

var _bob: float = 0.0
var _collected: bool = false
var _tex: Texture2D = null
var _tex_kind: int = -1


func _ensure_texture() -> void:
	if _tex_kind == int(kind):
		return
	_tex_kind = int(kind)
	var path: String = GROW_TEX
	if kind == GameRouter.PowerupKind.FROSTWAVE:
		path = FROST_TEX
	elif kind == GameRouter.PowerupKind.SKYSTEP:
		path = SKY_TEX
	if ResourceLoader.exists(path):
		_tex = ResourceLoader.load(path) as Texture2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_bob += delta * 4.0
	queue_redraw()


func _draw() -> void:
	_ensure_texture()
	var y_off: float = sin(_bob) * 3.0
	var cy: float = -15.0 + y_off
	var sc: float = 1.0 + sin(_bob * 1.5) * 0.045

	if _tex != null:
		var sz: float = 28.0 * sc
		draw_texture_rect(_tex, Rect2(Vector2(-sz * 0.5, cy - sz * 0.5), Vector2(sz, sz)), false)
		return
	draw_circle(Vector2(0.0, cy), 10.0, Color(0.98, 0.72, 0.16, 1.0))


func _on_body_entered(body: Node2D) -> void:
	if _collected:
		return
	if body is WolfController:
		var wolf: WolfController = body as WolfController
		if wolf.is_controls_locked():
			return
		_collected = true
		wolf.collect_powerup(kind)
		GameRouter.award_score_at(GameRouter.POINTS_POWERUP, global_position + Vector2(0.0, -24.0), "powerup")
		queue_free()
