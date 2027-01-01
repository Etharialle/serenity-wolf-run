class_name CavePortal
extends Area2D

signal warp_requested(source_portal: CavePortal, target_id: String)

@export var portal_id: String = "cave_a_in"
@export var target_portal_id: String = "cave_a_out"
@export var enters_subterranean: bool = true
@export var biome_style: String = "tundra"

const CAVE_TUNDRA_TEX: String = "res://assets/sprites/actors_hd/cave_den_tundra_hd.png"
const CAVE_PINE_TEX: String = "res://assets/sprites/actors_hd/cave_den_pine_hd.png"

var _wolf_inside: WolfController = null
var _pulse: float = 0.0
var _tundra_tex: Texture2D = null
var _pine_tex: Texture2D = null
var _tex_checked: bool = false


func _ensure_textures() -> void:
	if _tex_checked:
		return
	_tex_checked = true
	if ResourceLoader.exists(CAVE_TUNDRA_TEX):
		_tundra_tex = ResourceLoader.load(CAVE_TUNDRA_TEX) as Texture2D
	if ResourceLoader.exists(CAVE_PINE_TEX):
		_pine_tex = ResourceLoader.load(CAVE_PINE_TEX) as Texture2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func apply_biome(biome_id: String) -> void:
	biome_style = biome_id
	queue_redraw()


func _process(delta: float) -> void:
	_pulse += delta * 3.5
	if _wolf_inside != null:
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _wolf_inside == null or not is_instance_valid(_wolf_inside):
		return
	if _wolf_inside.is_controls_locked() or not _wolf_inside.is_on_floor():
		return
	if target_portal_id.is_empty():
		return
	if event.is_action_pressed("move_down") or event.is_action_pressed("move_up"):
		get_viewport().set_input_as_handled()
		warp_requested.emit(self, target_portal_id)


func _on_body_entered(body: Node2D) -> void:
	if body is WolfController:
		_wolf_inside = body as WolfController
		queue_redraw()


func _on_body_exited(body: Node2D) -> void:
	if body == _wolf_inside:
		_wolf_inside = null
		queue_redraw()


func _draw() -> void:
	_ensure_textures()
	var is_woodland: bool = (biome_style == "pine_forest_stub" or biome_style == "ghost_timber")
	var tex: Texture2D = _pine_tex if is_woodland else _tundra_tex
	var inner_glow: Color = Color(0.96, 0.78, 0.32, 0.22 + 0.08 * sin(_pulse)) if is_woodland else Color(0.24, 0.78, 0.96, 0.22 + 0.08 * sin(_pulse))

	if tex != null:
		# Soft base ground shadow anchoring the hillside cave mound flush into the earth
		draw_set_transform(Vector2(0.0, 0.5), 0.0, Vector2(1.5, 0.20))
		draw_circle(Vector2.ZERO, 22.0, Color(0.04, 0.07, 0.14, 0.42))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var tex_sz: Vector2 = tex.get_size()
		var dw: float = 64.0
		var dh: float = dw * (tex_sz.y / maxf(1.0, tex_sz.x))
		var portal_tint: Color = Color(0.95, 0.84, 0.78, 1.0) if biome_style == "ghost_timber" else Color.WHITE
		draw_texture_rect(tex, Rect2(Vector2(-dw * 0.5, -dh + 1.0), Vector2(dw, dh)), false, portal_tint)
		draw_circle(Vector2(0.0, -16.0), 10.0, inner_glow)
	else:
		draw_rect(Rect2(Vector2(-22.0, -36.0), Vector2(44.0, 36.0)), Color(0.32, 0.44, 0.58, 1.0))

	if _wolf_inside != null and not target_portal_id.is_empty():
		var font: Font = ThemeDB.fallback_font
		if font != null:
			var prompt: String = "v CAVE" if enters_subterranean else "^ EXIT"
			var y_bob: float = -48.0 + sin(_pulse * 1.6) * 2.0
			draw_rect(Rect2(Vector2(-24.0, y_bob - 11.0), Vector2(48.0, 14.0)), Color(0.08, 0.12, 0.20, 0.88))
			draw_string(font, Vector2(-24.0, y_bob), prompt, HORIZONTAL_ALIGNMENT_CENTER, 48.0, 9, Color(1.0, 0.94, 0.56, 1.0))
