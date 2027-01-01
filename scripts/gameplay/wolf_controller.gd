class_name WolfController
extends CharacterBody2D

signal hazard_downgraded(new_form: GameRouter.WolfForm)
signal life_lost_requested(cause: String)
signal game_over_requested()
signal frost_wave_requested(origin: Vector2, dir: int, forward_vx: float)

const BASE_MAX_SPEED: float = 205.0
const BASE_ACCEL: float = 980.0
const BASE_FRICTION: float = 760.0
const BASE_AIR_ACCEL: float = 720.0
const BASE_AIR_DRAG: float = 160.0
const JUMP_VELOCITY: float = -395.0
const GRAVITY: float = 980.0
const MAX_FALL_SPEED: float = 520.0

const COYOTE_DURATION: float = 0.11
const JUMP_BUFFER_DURATION: float = 0.11
const POUNCE_BUFFER_DURATION: float = 0.11
const LANDING_BOUND_DURATION: float = 0.12
const POUNCE_SPEED: float = 295.0
const POUNCE_ARC_VELOCITY: float = -145.0
const POUNCE_COOLDOWN: float = 0.24
const DIG_IN_PRIME_DURATION: float = 0.16
const INVULN_DURATION: float = 1.15
const CORNER_NUDGE_PX: int = 5

const DEEP_SNOW_GROWN_BONUS: float = 0.14

const MAX_AIR_HOPS: int = 2
const AIR_HOP_VELOCITIES: Array[float] = [-330.0, -265.0]
const AIR_HOP_COOLDOWN: float = 0.12
const AIR_HOP_MAX_SPEED_MUL: float = 0.72

const ATTACK_BUFFER_DURATION: float = 0.10
const ATTACK_COOLDOWN: float = 0.58
const MAX_ACTIVE_WAVES: int = 1
const ATTACK_FORWARD_TRIM: float = 0.55
const ATTACK_RECOIL_IMPULSE: float = 35.0

const STOMP_BOUNCE_VELOCITY: float = -265.0
const STOMP_BOUNCE_HIGH_VELOCITY: float = -365.0

@onready var visual: WolfVisual = $Visual
@onready var collider: CollisionShape2D = $CollisionShape2D

var biome: BiomeConfig = null
var surface_sampler: Callable = Callable() # func(world_pos: Vector2) -> String
var active_wave_counter: Callable = Callable() # func() -> int
var facing_dir: int = 1
var current_surface: String = "normal"
var wind_enabled: bool = true

var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var pounce_buffer_timer: float = 0.0
var landing_bound_timer: float = 0.0
var pounce_cooldown_timer: float = 0.0
var dig_in_prime_timer: float = 0.0
var invuln_timer: float = 0.0
var hurt_flash_timer: float = 0.0

var air_hops_left: int = 0
var air_hop_used_count: int = 0
var air_hop_cooldown_timer: float = 0.0
var air_hop_puff_timer: float = 0.0

var attack_buffer_timer: float = 0.0
var attack_cooldown_timer: float = 0.0
var sonic_flash_timer: float = 0.0

var is_pouncing: bool = false
var is_air_hopping: bool = false
var is_digging_in: bool = false
var is_dying: bool = false
var _death_elapsed: float = 0.0
var _was_digging_in: bool = false
var air_pounce_available: bool = true
var was_on_floor: bool = false
var _can_jump_cut: bool = false
var _controls_locked: bool = false
var _squash: Vector2 = Vector2.ONE
var _run_phase: float = 0.0


func _ready() -> void:
	floor_snap_length = 4.0
	_refresh_air_hops_for_form()
	_sync_visual_form()


func configure(biome_cfg: BiomeConfig, sampler: Callable, wave_counter: Callable = Callable()) -> void:
	biome = biome_cfg
	surface_sampler = sampler
	active_wave_counter = wave_counter
	_refresh_air_hops_for_form()
	_sync_visual_form()


func is_controls_locked() -> bool:
	return _controls_locked


func set_controls_locked(locked: bool) -> void:
	_controls_locked = locked
	if locked:
		velocity = Vector2.ZERO
		jump_buffer_timer = 0.0
		pounce_buffer_timer = 0.0
		attack_buffer_timer = 0.0


func _refresh_air_hops_for_form() -> void:
	if GameRouter.wolf_form == GameRouter.WolfForm.SKYSTEP:
		air_hops_left = MAX_AIR_HOPS
		air_hop_used_count = 0
	else:
		air_hops_left = 0
		air_hop_used_count = 0
		is_air_hopping = false


func _sync_visual_form() -> void:
	if visual != null:
		visual.wolf_form = GameRouter.wolf_form
		visual.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _controls_locked:
		return
	if event.is_action_pressed("jump"):
		jump_buffer_timer = JUMP_BUFFER_DURATION
	if event.is_action_pressed("pounce"):
		pounce_buffer_timer = POUNCE_BUFFER_DURATION
	if event.is_action_pressed("attack"):
		attack_buffer_timer = ATTACK_BUFFER_DURATION


func _physics_process(delta: float) -> void:
	if is_dying:
		_death_elapsed += delta
		hurt_flash_timer = maxf(0.0, hurt_flash_timer - delta)
		velocity.y = minf(velocity.y + GRAVITY * 0.92 * delta, MAX_FALL_SPEED * 1.15)
		global_position += velocity * delta
		if visual != null:
			visual.visible = true
			visual.scale = Vector2(float(facing_dir), 1.0)
			visual.is_dying = true
			visual.death_elapsed = _death_elapsed
			visual.is_grounded = false
			visual.velocity_y = velocity.y
			visual.hurt_flash_timer = hurt_flash_timer
			visual.queue_redraw()
		return

	if _controls_locked:
		return

	_tick_timers(delta)

	var grounded_now: bool = is_on_floor()
	if grounded_now:
		if not was_on_floor:
			_on_landed()
		coyote_timer = COYOTE_DURATION
		air_pounce_available = true
		if GameRouter.wolf_form == GameRouter.WolfForm.SKYSTEP:
			air_hops_left = MAX_AIR_HOPS
			air_hop_used_count = 0
		current_surface = _sample_surface()
	else:
		current_surface = "air"

	var move_axis: float = Input.get_axis("move_left", "move_right")
	var holding_down: bool = Input.is_action_pressed("move_down")
	if absf(move_axis) > 0.1:
		facing_dir = 1 if move_axis > 0.0 else -1

	var accel_mul: float = biome.ground_accel_mul if biome != null else 0.85
	var fric_mul: float = biome.ground_friction_mul if biome != null else 0.45
	var air_drag_mul: float = biome.air_drag_mul if biome != null else 0.95
	var dig_mul: float = biome.dig_in_decel_mul if biome != null else 3.2
	var pounce_mul: float = biome.pounce_impulse_mul if biome != null else 1.05
	var wind_x: float = biome.wind_force_x if biome != null else 0.0

	var max_speed: float = BASE_MAX_SPEED
	if current_surface == "slip_ice":
		fric_mul = biome.slip_ice_friction_mul if biome != null else 0.18
		accel_mul *= 0.65
	elif current_surface == "deep_snow":
		var snow_mul: float = biome.deep_snow_speed_mul if biome != null else 0.60
		# Tier 1+ (WOLF / FROSTWAVE / SKYSTEP) deep snow resilience
		if GameRouter.wolf_form != GameRouter.WolfForm.PUP:
			snow_mul = minf(1.0, snow_mul + DEEP_SNOW_GROWN_BONUS)
		max_speed *= snow_mul
		fric_mul *= 1.65

	# Dig-In: hold Down on ground, or deliberately brake against high speed
	var reversing_hard: bool = grounded_now and absf(move_axis) > 0.1 and signf(move_axis) != signf(velocity.x) and absf(velocity.x) > 85.0
	is_digging_in = grounded_now and (holding_down or reversing_hard)
	if is_digging_in and not _was_digging_in and absf(velocity.x) > 85.0:
		AudioManager.play_sfx(AudioManager.Cue.DIG_IN, -6.0)
	_was_digging_in = is_digging_in
	if is_digging_in and absf(velocity.x) > 40.0:
		dig_in_prime_timer = DIG_IN_PRIME_DURATION

	# Horizontal acceleration / friction (with tangible wind speed bias while moving, zero idle creep!)
	var active_wind: float = wind_x if (wind_enabled and absf(wind_x) > 0.01 and not is_digging_in) else 0.0
	var wind_speed_bias: float = clampf(active_wind * 0.42, -34.0, 34.0)
	if grounded_now:
		if holding_down:
			var decel: float = BASE_FRICTION * dig_mul * delta
			velocity.x = move_toward(velocity.x, 0.0, decel)
		elif absf(move_axis) > 0.1:
			var target_vx: float = move_axis * max_speed + wind_speed_bias
			var rate: float = BASE_ACCEL * accel_mul
			if reversing_hard:
				rate = BASE_FRICTION * dig_mul
			# Preserve excess speed from Pounce / Landing Bound gently while running same direction
			if signf(move_axis) == signf(velocity.x) and absf(velocity.x) > absf(target_vx):
				velocity.x = move_toward(velocity.x, target_vx, BASE_FRICTION * fric_mul * 0.65 * delta)
			else:
				velocity.x = move_toward(velocity.x, target_vx, rate * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, BASE_FRICTION * fric_mul * delta)
	else:
		var air_cap: float = max_speed * (AIR_HOP_MAX_SPEED_MUL if is_air_hopping else 1.0)
		if absf(move_axis) > 0.1:
			var target_air_vx: float = move_axis * air_cap + wind_speed_bias
			if signf(move_axis) == signf(velocity.x) and absf(velocity.x) > absf(target_air_vx):
				var excess_rate: float = BASE_AIR_ACCEL if is_air_hopping else (BASE_AIR_DRAG * air_drag_mul)
				velocity.x = move_toward(velocity.x, target_air_vx, excess_rate * delta)
			else:
				velocity.x = move_toward(velocity.x, target_air_vx, BASE_AIR_ACCEL * delta)
		else:
			var idle_rate: float = BASE_AIR_ACCEL if (is_air_hopping and absf(velocity.x) > air_cap) else (BASE_AIR_DRAG * air_drag_mul)
			var idle_target: float = signf(velocity.x) * air_cap if (is_air_hopping and absf(velocity.x) > air_cap) else wind_speed_bias * 0.5
			velocity.x = move_toward(velocity.x, idle_target, idle_rate * delta)

	# Airborne gust impulse only when airborne (prevents idle static creep on ground)
	if not grounded_now and absf(active_wind) > 0.01:
		velocity.x += active_wind * 0.35 * delta

	# Jump / Landing Bound -> SKYSTEP Air-Hop -> Pounce (mutually exclusive on a single tick)
	var did_jump: bool = false
	if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
		var doing_bound: bool = landing_bound_timer > 0.0
		velocity.y = JUMP_VELOCITY * (1.06 if doing_bound else 1.0)
		if doing_bound:
			var bound_dir: float = signf(velocity.x) if absf(velocity.x) > 65.0 else float(facing_dir)
			var bound_speed: float = maxf(absf(velocity.x), BASE_MAX_SPEED * 1.18)
			velocity.x = bound_dir * bound_speed
			landing_bound_timer = 0.0
			_squash = Vector2(1.24, 0.78)
		else:
			_squash = Vector2(0.84, 1.20)
		coyote_timer = 0.0
		jump_buffer_timer = 0.0
		is_pouncing = false
		is_air_hopping = false
		_can_jump_cut = true
		did_jump = true
		AudioManager.play_sfx(AudioManager.Cue.JUMP, -5.0)
	elif jump_buffer_timer > 0.0 and _can_air_hop():
		try_air_hop()
	elif pounce_buffer_timer > 0.0 and pounce_cooldown_timer <= 0.0 and air_pounce_available:
		var prime_bonus: float = 1.08 if dig_in_prime_timer > 0.0 else 1.0
		var lunge_speed: float = POUNCE_SPEED * pounce_mul * prime_bonus
		if signf(velocity.x) == float(facing_dir):
			lunge_speed = maxf(lunge_speed, absf(velocity.x) + 45.0)
		velocity.x = float(facing_dir) * minf(lunge_speed, 370.0)
		velocity.y = minf(velocity.y, POUNCE_ARC_VELOCITY)
		is_pouncing = true
		is_air_hopping = false
		air_pounce_available = false
		if not grounded_now and coyote_timer <= 0.0:
			# Air-pounce and Skystep air-hops are mutually exclusive per airtime (prevents sky-skipping)
			air_hops_left = 0
		pounce_buffer_timer = 0.0
		pounce_cooldown_timer = POUNCE_COOLDOWN
		dig_in_prime_timer = 0.0
		coyote_timer = 0.0
		_can_jump_cut = false
		_squash = Vector2(1.28, 0.76)
		AudioManager.play_sfx(AudioManager.Cue.POUNCE, -4.5)

	# FROSTWAVE sonic tail ranged attack (light forward trim + recoil)
	if attack_buffer_timer > 0.0 and attack_cooldown_timer <= 0.0 and GameRouter.wolf_form == GameRouter.WolfForm.FROSTWAVE:
		try_fire_frost_wave()

	# Variable jump cut tied strictly to ground/coyote jumps (never cuts air-hops, pounce, or knockback)
	if _can_jump_cut and not did_jump:
		if velocity.y >= 0.0:
			_can_jump_cut = false
		elif not Input.is_action_pressed("jump") and velocity.y < -85.0:
			velocity.y *= 0.55
			_can_jump_cut = false

	# Gravity
	if not grounded_now:
		var grav_scale: float = 0.88 if is_pouncing and velocity.y < 0.0 else 1.0
		velocity.y = minf(velocity.y + GRAVITY * grav_scale * delta, MAX_FALL_SPEED)

	# Overhead corner nudge before move_and_slide when ascending
	if velocity.y < 0.0:
		_try_overhead_corner_nudge(delta)

	move_and_slide()
	was_on_floor = is_on_floor()

	_update_visuals(delta)


func _can_air_hop() -> bool:
	return (
		GameRouter.wolf_form == GameRouter.WolfForm.SKYSTEP
		and air_hops_left > 0
		and air_hop_cooldown_timer <= 0.0
	)


func try_air_hop() -> bool:
	if not _can_air_hop():
		return false
	var idx: int = clampi(air_hop_used_count, 0, AIR_HOP_VELOCITIES.size() - 1)
	velocity.y = AIR_HOP_VELOCITIES[idx]
	air_hops_left -= 1
	air_hop_used_count += 1
	air_hop_cooldown_timer = AIR_HOP_COOLDOWN
	air_hop_puff_timer = 0.20
	jump_buffer_timer = 0.0
	is_air_hopping = true
	is_pouncing = false
	air_pounce_available = false
	_can_jump_cut = false
	_squash = Vector2(0.86, 1.18)
	AudioManager.play_sfx(AudioManager.Cue.AIR_HOP, -5.0)
	return true


func try_fire_frost_wave() -> bool:
	if GameRouter.wolf_form != GameRouter.WolfForm.FROSTWAVE or attack_cooldown_timer > 0.0:
		return false
	var live_count: int = int(active_wave_counter.call()) if active_wave_counter.is_valid() else 0
	if live_count >= MAX_ACTIVE_WAVES:
		return false
	var launch_vx: float = velocity.x
	attack_buffer_timer = 0.0
	attack_cooldown_timer = ATTACK_COOLDOWN
	sonic_flash_timer = 0.18
	_squash = Vector2(1.16, 0.88)
	# Tail-whip commitment: trims forward sprint and applies light recoil without boosting retreat speed
	if signf(velocity.x) == float(facing_dir):
		velocity.x = velocity.x * ATTACK_FORWARD_TRIM - float(facing_dir) * ATTACK_RECOIL_IMPULSE
	elif absf(velocity.x) < 40.0:
		velocity.x -= float(facing_dir) * ATTACK_RECOIL_IMPULSE
	var origin: Vector2 = global_position + Vector2(float(facing_dir) * 16.0, -12.0)
	frost_wave_requested.emit(origin, facing_dir, launch_vx)
	AudioManager.play_sfx(AudioManager.Cue.FROST_WAVE, -4.5)
	return true


func stomp_bounce() -> void:
	if _controls_locked:
		return
	var high: bool = Input.is_action_pressed("jump") or jump_buffer_timer > 0.0
	velocity.y = STOMP_BOUNCE_HIGH_VELOCITY if high else STOMP_BOUNCE_VELOCITY
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	is_pouncing = false
	is_air_hopping = false
	_can_jump_cut = false
	air_pounce_available = true
	if GameRouter.wolf_form == GameRouter.WolfForm.SKYSTEP:
		air_hops_left = MAX_AIR_HOPS
		air_hop_used_count = 0
	_squash = Vector2(0.84, 1.22)


func _tick_timers(delta: float) -> void:
	coyote_timer = maxf(0.0, coyote_timer - delta)
	jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)
	pounce_buffer_timer = maxf(0.0, pounce_buffer_timer - delta)
	landing_bound_timer = maxf(0.0, landing_bound_timer - delta)
	pounce_cooldown_timer = maxf(0.0, pounce_cooldown_timer - delta)
	dig_in_prime_timer = maxf(0.0, dig_in_prime_timer - delta)
	invuln_timer = maxf(0.0, invuln_timer - delta)
	hurt_flash_timer = maxf(0.0, hurt_flash_timer - delta)
	air_hop_cooldown_timer = maxf(0.0, air_hop_cooldown_timer - delta)
	air_hop_puff_timer = maxf(0.0, air_hop_puff_timer - delta)
	attack_buffer_timer = maxf(0.0, attack_buffer_timer - delta)
	attack_cooldown_timer = maxf(0.0, attack_cooldown_timer - delta)
	sonic_flash_timer = maxf(0.0, sonic_flash_timer - delta)


func _on_landed() -> void:
	_can_jump_cut = false
	is_air_hopping = false
	air_hop_used_count = 0
	if GameRouter.wolf_form == GameRouter.WolfForm.SKYSTEP:
		air_hops_left = MAX_AIR_HOPS
	else:
		air_hops_left = 0
	if is_pouncing:
		landing_bound_timer = LANDING_BOUND_DURATION
		is_pouncing = false
		_squash = Vector2(1.22, 0.80)
	else:
		_squash = Vector2(1.14, 0.86)


func _try_overhead_corner_nudge(delta: float) -> void:
	var motion: Vector2 = Vector2(0.0, velocity.y * delta)
	if not test_move(global_transform, motion):
		return
	for offset: int in range(1, CORNER_NUDGE_PX + 1):
		var right_xf: Transform2D = global_transform.translated(Vector2(float(offset), 0.0))
		if not test_move(right_xf, motion):
			global_position.x += float(offset)
			return
		var left_xf: Transform2D = global_transform.translated(Vector2(-float(offset), 0.0))
		if not test_move(left_xf, motion):
			global_position.x -= float(offset)
			return


func _sample_surface() -> String:
	if not surface_sampler.is_valid():
		return "normal"
	for probe_x: float in [0.0, -10.0, 10.0]:
		var tag: String = str(surface_sampler.call(global_position + Vector2(probe_x, 2.0)))
		if not tag.is_empty():
			return tag
	return "normal"


func _update_visuals(delta: float) -> void:
	_squash = _squash.lerp(Vector2.ONE, clampf(delta * 14.0, 0.0, 1.0))
	var speed_ratio: float = clampf(absf(velocity.x) / BASE_MAX_SPEED, 0.0, 1.4)
	if is_on_floor() and speed_ratio > 0.08:
		_run_phase += delta * (10.0 + speed_ratio * 10.0)
	else:
		_run_phase = 0.0

	visual.scale = Vector2(float(facing_dir) * _squash.x, _squash.y)
	visual.wolf_form = GameRouter.wolf_form
	visual.is_digging_in = is_digging_in
	visual.is_pouncing = is_pouncing
	visual.is_air_hopping = is_air_hopping
	visual.is_grounded = is_on_floor()
	visual.velocity_y = velocity.y
	visual.run_phase = _run_phase
	visual.speed_ratio = speed_ratio
	visual.sonic_flash_timer = sonic_flash_timer
	visual.air_hop_puff_timer = air_hop_puff_timer
	visual.hurt_flash_timer = hurt_flash_timer

	# Keep sprite visible during the instant impact flash, then enter i-frame blink
	if hurt_flash_timer > 0.0:
		visual.visible = true
	elif invuln_timer > 0.0:
		visual.visible = (int(floorf(invuln_timer * 18.0)) % 2) == 0
	else:
		visual.visible = true
	visual.queue_redraw()


func collect_powerup(kind: GameRouter.PowerupKind = GameRouter.PowerupKind.GROW) -> void:
	if _controls_locked:
		return
	var prev_form: GameRouter.WolfForm = GameRouter.wolf_form
	GameRouter.apply_powerup(kind)
	if GameRouter.wolf_form != prev_form:
		_refresh_air_hops_for_form()
	AudioManager.play_sfx(AudioManager.Cue.POWERUP, -3.5)
	_squash = Vector2(1.25, 1.25)
	_sync_visual_form()


func _begin_death_sequence(from_pit: bool, source_x: float) -> void:
	_controls_locked = true
	is_dying = true
	_death_elapsed = 0.0
	is_pouncing = false
	is_air_hopping = false
	is_digging_in = false
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	pounce_buffer_timer = 0.0
	attack_buffer_timer = 0.0
	air_hop_puff_timer = 0.0
	sonic_flash_timer = 0.0
	collision_layer = 0
	collision_mask = 0
	if collider != null:
		collider.set_deferred("disabled", true)
	z_index = 25
	if from_pit:
		hurt_flash_timer = 0.14
		velocity = Vector2(0.0, 220.0)
	else:
		hurt_flash_timer = 0.24
		var knock_dir: float = -1.0 if global_position.x < source_x else 1.0
		velocity = Vector2(knock_dir * 72.0, -310.0)
	if visual != null:
		visual.visible = true
		visual.scale = Vector2(float(facing_dir), 1.0)
		visual.is_dying = true
		visual.death_elapsed = 0.0
		visual.is_grounded = false
		visual.air_hop_puff_timer = 0.0
		visual.sonic_flash_timer = 0.0
		visual.hurt_flash_timer = hurt_flash_timer
		visual.queue_redraw()


func _is_play_mode_locked() -> bool:
	return GameRouter.play_mode == GameRouter.PlayMode.LEVEL_COMPLETE or GameRouter.play_mode == GameRouter.PlayMode.GAME_OVER or GameRouter.play_mode == GameRouter.PlayMode.PAUSED


func hit_hazard(source_x: float) -> void:
	if _controls_locked or invuln_timer > 0.0 or _is_play_mode_locked():
		return
	var outcome: String = GameRouter.apply_hazard_hit()
	_refresh_air_hops_for_form()
	_sync_visual_form()
	if outcome == "downgraded":
		invuln_timer = INVULN_DURATION
		hurt_flash_timer = 0.16
		var knock_dir: float = -1.0 if global_position.x < source_x else 1.0
		var knock_mag: float = biome.hazard_knockback if biome != null else 260.0
		velocity = Vector2(knock_dir * knock_mag * 0.85, -220.0)
		coyote_timer = 0.0
		landing_bound_timer = 0.0
		jump_buffer_timer = 0.0
		is_pouncing = false
		is_air_hopping = false
		_can_jump_cut = false
		_squash = Vector2(0.80, 1.24)
		if visual != null:
			visual.visible = true
			visual.hurt_flash_timer = hurt_flash_timer
			visual.queue_redraw()
		AudioManager.play_sfx(AudioManager.Cue.HURT, -3.5)
		hazard_downgraded.emit(GameRouter.wolf_form)
	elif outcome == "life_lost":
		_begin_death_sequence(false, source_x)
		AudioManager.play_sfx(AudioManager.Cue.LIFE_LOST, -3.0)
		life_lost_requested.emit("hazard")
	elif outcome == "game_over":
		_begin_death_sequence(false, source_x)
		game_over_requested.emit()


func fall_in_pit(cause: String = "pit") -> void:
	if _controls_locked or _is_play_mode_locked():
		return
	var outcome: String = GameRouter.apply_pit_fall()
	_refresh_air_hops_for_form()
	_sync_visual_form()
	if outcome == "game_over":
		_begin_death_sequence(true, global_position.x)
		game_over_requested.emit()
	else:
		_begin_death_sequence(true, global_position.x)
		AudioManager.play_sfx(AudioManager.Cue.LIFE_LOST, -3.0)
		life_lost_requested.emit(cause)


func get_collider_rect_local() -> Rect2:
	if collider != null and collider.shape is RectangleShape2D:
		var rect_shape: RectangleShape2D = collider.shape as RectangleShape2D
		return Rect2(collider.position - rect_shape.size * 0.5, rect_shape.size)
	return Rect2(Vector2(-13.0, -22.0), Vector2(26.0, 22.0))


func get_debug_state_string() -> String:
	return "Form:%s | Pos:(%.0f,%.0f) | Vel:(%.0f,%.0f) | Surf:%s | Floor:%s | Hops:%d | Pounce:%s | Dig:%s" % [
		GameRouter.get_wolf_form_name(),
		global_position.x,
		global_position.y,
		velocity.x,
		velocity.y,
		current_surface,
		str(is_on_floor()),
		air_hops_left,
		str(is_pouncing),
		str(is_digging_in),
	]
