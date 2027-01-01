class_name CameraRig
extends Camera2D

const VIEWPORT_W: float = 640.0
const VIEWPORT_H: float = 360.0
const LOOK_AHEAD_X: float = 96.0
const REVERSAL_HYSTERESIS: float = 0.18
const VERTICAL_DEADZONE: float = 36.0
const HORIZ_SMOOTH: float = 6.5
const VERT_SMOOTH: float = 5.5

var target_wolf: WolfController = null
var _committed_dir: int = 1
var _reversal_timer: float = 0.0
var _look_offset_x: float = 64.0
var _anchor_y: float = 0.0
var _bounds_rect: Rect2 = Rect2(0.0, 0.0, VIEWPORT_W, VIEWPORT_H)


func _ready() -> void:
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS


func setup(wolf: WolfController, world_bounds: Rect2) -> void:
	target_wolf = wolf
	_bounds_rect = world_bounds
	_committed_dir = wolf.facing_dir if wolf != null else 1
	_look_offset_x = float(_committed_dir) * LOOK_AHEAD_X * 0.65

	# Clamp limits; if room is narrower/shorter than viewport, center cleanly.
	if _bounds_rect.size.x <= VIEWPORT_W:
		var cx: float = _bounds_rect.position.x + _bounds_rect.size.x * 0.5
		limit_left = int(floorf(cx - VIEWPORT_W * 0.5))
		limit_right = int(ceilf(cx + VIEWPORT_W * 0.5))
	else:
		limit_left = int(floorf(_bounds_rect.position.x))
		limit_right = int(ceilf(_bounds_rect.position.x + _bounds_rect.size.x))

	if _bounds_rect.size.y <= VIEWPORT_H:
		var cy: float = _bounds_rect.position.y + _bounds_rect.size.y * 0.5
		limit_top = int(floorf(cy - VIEWPORT_H * 0.5))
		limit_bottom = int(ceilf(cy + VIEWPORT_H * 0.5))
	else:
		limit_top = int(floorf(_bounds_rect.position.y))
		limit_bottom = int(ceilf(_bounds_rect.position.y + _bounds_rect.size.y))

	if target_wolf != null:
		_anchor_y = target_wolf.global_position.y - 32.0
		global_position = Vector2(target_wolf.global_position.x + _look_offset_x, _anchor_y)
	reset_smoothing()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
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
