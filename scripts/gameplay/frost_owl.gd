class_name FrostOwl
extends CharacterBody2D

const PATROL_SPEED: float = 72.0
const PATROL_RADIUS: float = 96.0
const BOB_AMPLITUDE: float = 10.0
const BOB_FREQUENCY: float = 2.6
const OWL_TEX_PATH: String = "res://assets/sprites/actors_hd/frost_owl_hd.png"

@onready var contact_area: Area2D = $ContactArea

var move_dir: int = -1
var _spawn_pos: Vector2 = Vector2.ZERO
var _bob_phase: float = 0.0
var _flap_phase: float = 0.0
var _defeated: bool = false
var _owl_tex: Texture2D = null
var _tex_checked: bool = false


func _ready() -> void:
	# Lift bob center above the spawn marker so bottom-of-bob clears any one_way ledge below
	_spawn_pos = Vector2(global_position.x, global_position.y - BOB_AMPLITUDE - 4.0)
	global_position = _spawn_pos
	reset_physics_interpolation()
	contact_area.body_entered.connect(_on_contact_body_entered)


func is_defeated() -> bool:
	return _defeated


func _ensure_texture() -> void:
	if _tex_checked:
		return
	_tex_checked = true
	if ResourceLoader.exists(OWL_TEX_PATH):
		_owl_tex = ResourceLoader.load(OWL_TEX_PATH) as Texture2D


func _physics_process(delta: float) -> void:
	if _defeated:
		return

	_bob_phase += delta * BOB_FREQUENCY
	_flap_phase += delta * 11.0

	var next_x: float = global_position.x + float(move_dir) * PATROL_SPEED * delta
	if next_x <= _spawn_pos.x - PATROL_RADIUS:
		next_x = _spawn_pos.x - PATROL_RADIUS
		move_dir = 1
	elif next_x >= _spawn_pos.x + PATROL_RADIUS:
		next_x = _spawn_pos.x + PATROL_RADIUS
		move_dir = -1

	global_position = Vector2(next_x, _spawn_pos.y + sin(_bob_phase) * BOB_AMPLITUDE)

	for body: Node2D in contact_area.get_overlapping_bodies():
		if _defeated:
			return
		if body is WolfController:
			handle_wolf_contact(body as WolfController)

	queue_redraw()


func _on_contact_body_entered(body: Node2D) -> void:
	if _defeated:
		return
	if body is WolfController:
		handle_wolf_contact(body as WolfController)


func handle_wolf_contact(wolf: WolfController) -> void:
	if _defeated or wolf == null or wolf.is_controls_locked():
		return
	# Stompable from above -> bounces wolf AND refills SKYSTEP air-hops!
	var is_stomp: bool = wolf.velocity.y > 0.0 and wolf.global_position.y <= global_position.y - 8.0
	if is_stomp:
		_defeat(true)
		wolf.stomp_bounce()
	else:
		wolf.hit_hazard(global_position.x)


func hit_by_frost_wave(_dir: int) -> void:
	_defeat(true)


func defeat_by_shell(_dir: int) -> void:
	_defeat(true, GameRouter.POINTS_SHELL_CHAIN_BONUS)


func _defeat(award_points: bool = false, bonus: int = 0) -> void:
	if _defeated:
		return
	_defeated = true
	collision_layer = 0
	if contact_area != null:
		contact_area.set_deferred("monitoring", false)
	if award_points:
		AudioManager.play_sfx(AudioManager.Cue.STOMP, -4.0)
		GameRouter.award_score_at(GameRouter.POINTS_FROST_OWL + bonus, global_position + Vector2(0.0, -20.0), "enemy")
	queue_free()


func _draw() -> void:
	_ensure_texture()
	var d: float = float(move_dir)
	var flap: float = sin(_flap_phase)

	if _owl_tex != null:
		# Pivot at torso center (-12.0) with subtle wingbeat squash/stretch and pitch
		draw_set_transform(
			Vector2(0.0, -12.0 + flap * 1.6),
			flap * 0.045 * d,
			Vector2(d * (1.0 + flap * 0.03), 1.0 - flap * 0.055)
		)
		var tex_sz: Vector2 = _owl_tex.get_size()
		var dw: float = 46.0
		var dh: float = dw * (tex_sz.y / maxf(1.0, tex_sz.x))
		draw_texture_rect(_owl_tex, Rect2(Vector2(-dw * 0.5, -dh * 0.45), Vector2(dw, dh)), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	# Clean painterly Arctic Snowy Owl fallback (matches Balto/Ghibli palette until Astra paints frost_owl_hd.png!)
	draw_set_transform(Vector2(0.0, -12.0), 0.0, Vector2(d, 1.0))
	var wing_y: float = flap * 11.0
	var ink: Color = Color(0.14, 0.19, 0.28, 0.95)

	# Far wing
	var far_wing: PackedVector2Array = PackedVector2Array([
		Vector2(-2.0, -2.0),
		Vector2(-16.0, -10.0 - wing_y * 0.7),
		Vector2(-20.0, -2.0 - wing_y * 0.5),
		Vector2(-8.0, 4.0),
	])
	draw_colored_polygon(far_wing, Color(0.72, 0.80, 0.90, 1.0))
	draw_polyline(far_wing, ink, 1.3, true)

	# Streamlined snowy owl body & barred slate tail feathers
	var tail: PackedVector2Array = PackedVector2Array([
		Vector2(-11.0, 1.0),
		Vector2(-22.0, 4.0),
		Vector2(-20.0, 8.0),
		Vector2(-9.0, 6.0),
	])
	draw_colored_polygon(tail, Color(0.56, 0.66, 0.78, 1.0))
	draw_polyline(tail, ink, 1.2, true)

	# Plump snowy-white chest & dappled slate back
	draw_circle(Vector2(0.0, 0.0), 9.5, Color(0.94, 0.97, 1.0, 1.0))
	draw_arc(Vector2(0.0, 0.0), 9.5, 0.0, TAU, 20, ink, 1.4, true)
	draw_circle(Vector2(8.0, -3.5), 6.2, Color(0.95, 0.98, 1.0, 1.0))
	draw_arc(Vector2(8.0, -3.5), 6.2, 0.0, TAU, 16, ink, 1.3, true)

	# Fierce feathered ear tufts, hooked golden beak & glowing amber predator eye
	draw_colored_polygon(PackedVector2Array([Vector2(4.0, -8.5), Vector2(1.0, -13.0), Vector2(8.0, -9.2)]), Color(0.42, 0.52, 0.66, 1.0))
	draw_colored_polygon(PackedVector2Array([Vector2(13.2, -3.8), Vector2(17.5, -1.5), Vector2(13.0, -0.5)]), Color(0.92, 0.68, 0.18, 1.0))
	draw_circle(Vector2(10.5, -4.5), 2.3, Color(1.0, 0.76, 0.16, 1.0))
	draw_circle(Vector2(11.0, -4.5), 1.1, ink)
	draw_line(Vector2(7.8, -6.5), Vector2(13.0, -5.6), ink, 1.5, true)

	# Sweeping near wing with frost-cyan feather tips
	var near_wing: PackedVector2Array = PackedVector2Array([
		Vector2(2.0, -1.0),
		Vector2(-9.0, -12.0 + wing_y),
		Vector2(-19.0, -6.0 + wing_y),
		Vector2(-12.0, 3.0 + wing_y * 0.4),
		Vector2(2.0, 4.0),
	])
	draw_colored_polygon(near_wing, Color(0.88, 0.94, 0.99, 1.0))
	draw_line(Vector2(-9.0, -12.0 + wing_y), Vector2(-19.0, -6.0 + wing_y), Color(0.45, 0.88, 1.0, 0.90), 2.2, true)
	draw_polyline(near_wing, ink, 1.4, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
