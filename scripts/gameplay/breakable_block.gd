class_name BreakableBlock
extends StaticBody2D

const ICE_BLOCK_TEX: String = "res://assets/sprites/actors_hd/block_ice_hd.png"
const TIMBER_BLOCK_TEX: String = "res://assets/sprites/actors_hd/block_timber_hd.png"

@onready var collider: CollisionShape2D = $CollisionShape2D

var biome_style: String = "tundra"
var _shattered: bool = false
var _ice_tex: Texture2D = null
var _timber_tex: Texture2D = null
var _tex_checked: bool = false


func _ensure_textures() -> void:
	if _tex_checked:
		return
	_tex_checked = true
	if ResourceLoader.exists(ICE_BLOCK_TEX):
		_ice_tex = ResourceLoader.load(ICE_BLOCK_TEX) as Texture2D
	if ResourceLoader.exists(TIMBER_BLOCK_TEX):
		_timber_tex = ResourceLoader.load(TIMBER_BLOCK_TEX) as Texture2D


func apply_biome(biome_id: String) -> void:
	biome_style = biome_id
	queue_redraw()


func is_shattered() -> bool:
	return _shattered


func shatter() -> void:
	if _shattered:
		return
	_shattered = true
	collision_layer = 0
	if collider != null:
		collider.set_deferred("disabled", true)
	AudioManager.play_sfx(AudioManager.Cue.BLOCK_BREAK, -4.5)
	GameRouter.award_score_at(GameRouter.POINTS_BREAKABLE_BLOCK, global_position + Vector2(0.0, -20.0), "block")
	queue_free()


func _draw() -> void:
	_ensure_textures()
	var r: Rect2 = Rect2(Vector2(-16.0, -32.0), Vector2(32.0, 32.0))
	var is_timber: bool = (biome_style == "pine_forest_stub" or biome_style == "ghost_timber")
	var tex: Texture2D = _timber_tex if is_timber else _ice_tex
	if tex != null:
		# Subtle grounded shadow so breakable blocks sit naturally on snow or mossy turf
		draw_set_transform(Vector2(0.0, 0.5), 0.0, Vector2(1.15, 0.18))
		draw_circle(Vector2.ZERO, 16.0, Color(0.04, 0.07, 0.14, 0.36))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var tint: Color = Color(0.95, 0.84, 0.78, 1.0) if biome_style == "ghost_timber" else Color.WHITE
		draw_texture_rect(tex, r, false, tint)
		return
	draw_rect(r, Color(0.46, 0.30, 0.18, 1.0) if is_timber else Color(0.48, 0.84, 0.98, 0.92))
