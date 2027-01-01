class_name CameraRig
extends Camera2D

const VIEWPORT_W: float = 640.0
const VIEWPORT_H: float = 360.0
const LOOK_AHEAD_X: float = 96.0
const REVERSAL_HYSTERESIS: float = 0.18
const VERTICAL_DEADZONE: float = 36.0
const HORIZ_SMOOTH: float = 6.5
const VERT_SMOOTH: float = 5.5
const LIMIT_SMOOTH: float = 5.5

var target_wolf: WolfController = null
var _committed_dir: int = 1
var _reversal_timer: float = 0.0
var _look_offset_x: float = 64.0
var _anchor_y: float = 0.0
var _bounds_rect: Rect2 = Rect2(0.0, 0.0, VIEWPORT_W, VIEWPORT_H)
var _cur_limit_left: float = 0.0
var _cur_limit_right: float = VIEWPORT_W
var _cur_limit_top: float = 0.0
var _cur_limit_bottom: float = VIEWPORT_H
var _target_limit_left: float = 0.0
var _target_limit_right: float = VIEWPORT_W
var _target_limit_top: float = 0.0
var _target_limit_bottom: float = VIEWPORT_H
var _limits_gliding: bool = false


func _ready() -> void:
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS


func setup(wolf: WolfController, world_bounds: Rect2) -> void:
	target_wolf = wolf
	_committed_dir = wolf.facing_dir if wolf != null else 1
	_look_offset_x = float(_committed_dir) * LOOK_AHEAD_X * 0.65
	set_bounds(world_bounds, true)

	if target_wolf != null:
		_anchor_y = target_wolf.global_position.y - 32.0
		global_position = Vector2(target_wolf.global_position.x + _look_offset_x, _anchor_y)
	reset_smoothing()
	reset_physics_interpolation()


func set_bounds(world_bounds: Rect2, snap: bool = false) -> void:
	_bounds_rect = world_bounds
	var next_left: float = 0.0
	var next_right: float = VIEWPORT_W
	var next_top: float = 0.0
	var next_bottom: float = VIEWPORT_H

	# Clamp limits; if room is narrower/shorter than viewport, center cleanly.
	if _bounds_rect.size.x <= VIEWPORT_W:
		var cx: float = _bounds_rect.position.x + _bounds_rect.size.x * 0.5
		next_left = floorf(cx - VIEWPORT_W * 0.5)
		next_right = ceilf(cx + VIEWPORT_W * 0.5)
	else:
		next_left = floorf(_bounds_rect.position.x)
		next_right = ceilf(_bounds_rect.position.x + _bounds_rect.size.x)

	if _bounds_rect.size.y <= VIEWPORT_H:
		var cy: float = _bounds_rect.position.y + _bounds_rect.size.y * 0.5
		next_top = floorf(cy - VIEWPORT_H * 0.5)
		next_bottom = ceilf(cy + VIEWPORT_H * 0.5)
	else:
		next_top = floorf(_bounds_rect.position.y)
		next_bottom = ceilf(_bounds_rect.position.y + _bounds_rect.size.y)

	_target_limit_left = next_left
	_target_limit_right = next_right
	_target_limit_top = next_top
	_target_limit_bottom = next_bottom

	if snap:
		_cur_limit_left = next_left
		_cur_limit_right = next_right
		_cur_limit_top = next_top
		_cur_limit_bottom = next_bottom
		_limits_gliding = false
		_apply_limits()
	else:
		# Seed from current visible viewport edge when tightening so gliding starts immediately without a dead pause
		var vis_center_x: float = get_screen_center_position().x if is_inside_tree() else global_position.x
		var vis_left: float = vis_center_x - VIEWPORT_W * 0.5
		var vis_right: float = vis_center_x + VIEWPORT_W * 0.5
		if _target_limit_left > _cur_limit_left:
			_cur_limit_left = clampf(vis_left, _cur_limit_left, _target_limit_left)
		if _target_limit_right < _cur_limit_right:
			_cur_limit_right = clampf(vis_right, _target_limit_right, _cur_limit_right)
		_limits_gliding = true


func _apply_limits() -> void:
	limit_left = int(roundf(_cur_limit_left))
	limit_right = int(roundf(_cur_limit_right))
	limit_top = int(roundf(_cur_limit_top))
	limit_bottom = int(roundf(_cur_limit_bottom))


func _physics_process(delta: float) -> void:
	if _limits_gliding:
		var k: float = clampf(delta * LIMIT_SMOOTH, 0.0, 1.0)
		_cur_limit_left = lerpf(_cur_limit_left, _target_limit_left, k)
		_cur_limit_right = lerpf(_cur_limit_right, _target_limit_right, k)
		_cur_limit_top = lerpf(_cur_limit_top, _target_limit_top, k)
		_cur_limit_bottom = lerpf(_cur_limit_bottom, _target_limit_bottom, k)
		if (
			absf(_cur_limit_left - _target_limit_left) < 0.8
			and absf(_cur_limit_right - _target_limit_right) < 0.8
			and absf(_cur_limit_top - _target_limit_top) < 0.8
			and absf(_cur_limit_bottom - _target_limit_bottom) < 0.8
		):
			_cur_limit_left = _target_limit_left
			_cur_limit_right = _target_limit_right
			_cur_limit_top = _target_limit_top
			_cur_limit_bottom = _target_limit_bottom
			_limits_gliding = false
		_apply_limits()

	if not is_instance_valid(target_wolf):
		return

	var desired_dir: int = target_wolf.facing_dir
	if desired_dir != _committed_dir:
		if absf(target_wolf.velocity.x) > 40.0:
			_reversal_timer += delta
			if _reversal_timer >= REVERSAL_HYSTERESIS:
				_committed_dir = desired_dir
				_reversal_timer = 0.0
		else:
			_reversal_timer = 0.0
	else:
		_reversal_timer = 0.0

	var target_look: float = float(_committed_dir) * LOOK_AHEAD_X
	_look_offset_x = lerpf(_look_offset_x, target_look, clampf(delta * HORIZ_SMOOTH, 0.0, 1.0))

	var wolf_y: float = target_wolf.global_position.y - 32.0
	if target_wolf.is_on_floor():
		# Smooth ground-snap bias
		_anchor_y = lerpf(_anchor_y, wolf_y, clampf(delta * VERT_SMOOTH, 0.0, 1.0))
	else:
		# Generous vertical deadzone while airborne
		if wolf_y < _anchor_y - VERTICAL_DEADZONE:
			_anchor_y = wolf_y + VERTICAL_DEADZONE
		elif wolf_y > _anchor_y + VERTICAL_DEADZONE:
			_anchor_y = wolf_y - VERTICAL_DEADZONE

	var desired_x: float = target_wolf.global_position.x + _look_offset_x
	global_position.x = lerpf(global_position.x, desired_x, clampf(delta * 10.0, 0.0, 1.0))
	global_position.y = lerpf(global_position.y, _anchor_y, clampf(delta * 8.0, 0.0, 1.0))
