class_name LevelValidator
extends RefCounted

## Shared deterministic static + swept-BFS stage validator for all generated Reaches.
## Enforces:
## - Uniform row widths, exact W==1 / G>=1, and exact portal counts (1 each of 1,2,3,4 if any).
## - Bottom bedrock row strictly 'B' under solid terrain and '.' under pits.
## - Every grounded actor/pickup/hazard AND BreakableBlock ('X') sits on solid/standable support
##   (no floating crates over pits, no crates hovering above enemies).
## - Zero vertically stacked enemies, max X stack height <= 2, and FrostOwl clearance over x-4..x+4, y-1..y.
## - Stepped BFS reachability respecting intermediate solid walls, spike avoidance, and '4'->'G' continuity.

const ZONE_SEPARATOR_MIN_COLS: int = 8


static func is_solid_cell(ch: String) -> bool:
	return ch == "#" or ch == "B" or ch == "I" or ch == "D" or ch == "X"


static func is_standable_cell(ch: String) -> bool:
	return is_solid_cell(ch) or ch == "-"


static func _has_clear_arc(rows: Array[String], cur: Vector2i, nxt: Vector2i, w: int, h: int, blocked_col: int = -1) -> bool:
	# Ensure wolf does not teleport horizontally through solid walls, spikes, or a sealed BossBarrier column.
	if blocked_col >= 0:
		if cur.x == blocked_col or nxt.x == blocked_col:
			return false
		if (cur.x < blocked_col and nxt.x > blocked_col) or (cur.x > blocked_col and nxt.x < blocked_col):
			return false

	var step_dir: int = 1 if nxt.x > cur.x else (-1 if nxt.x < cur.x else 0)
	if step_dir == 0:
		var y_lo: int = mini(cur.y, nxt.y)
		var y_hi: int = maxi(cur.y, nxt.y)
		for yy: int in range(y_lo, y_hi + 1):
			if is_solid_cell(rows[yy].substr(cur.x, 1)):
				return false
		return true

	var peak_y: int = maxi(0, mini(cur.y, nxt.y) - (1 if abs(nxt.x - cur.x) >= 2 else 0))
	var x: int = cur.x + step_dir
	while x != nxt.x:
		# At intermediate column x, there must be at least one non-solid pass-through height in [peak_y..max(cur.y,nxt.y)]
		var clear_found: bool = false
		var y_bot: int = mini(h - 2, maxi(cur.y, nxt.y))
		for yy: int in range(peak_y, y_bot + 1):
			var ch: String = rows[yy].substr(x, 1)
			if not is_solid_cell(ch):
				# Cannot walk flat through a spike at floor level; must pass strictly above it
				if ch == "^" and yy == cur.y and nxt.y == cur.y:
					continue
				clear_found = true
				break
		if not clear_found:
			return false
		x += step_dir
	return true


static func validate_stage(stage_name: String, rows: Array[String], max_pit_width: int = 4) -> Array[String]:
	var errs: Array[String] = []
	var h: int = rows.size()
	if h < 4:
		errs.append("%s: too few rows" % stage_name)
		return errs
	var w: int = rows[0].length()
	for r: int in range(h):
		if rows[r].length() != w:
			errs.append("%s: row %d width mismatch (%d != %d)" % [stage_name, r, rows[r].length(), w])
			return errs

	var grounded_chars: String = "MR^PFKWG@1234[]"
	var pit_run: int = 0
	var main_end_x: int = w
	for x: int in range(w):
		var all_dot: bool = true
		for r: int in range(h):
			if rows[r].substr(x, 1) != ".":
				all_dot = false
				break
		if all_dot:
			pit_run += 1
			if pit_run >= ZONE_SEPARATOR_MIN_COLS and main_end_x == w:
				main_end_x = x - pit_run + 1
		else:
			pit_run = 0

	# 1. Bottom bedrock row strictly 'B' under solid and '.' under pits + pit width cap
	# Detect unique BossExitBarrier ']' column early so ONLY its immediate 6-tile chasm [exit+1..exit+6] uses the collapsing-bridge cap.
	var exit_barrier_col: int = -1
	var exit_barrier_count: int = 0
	for cx_scan: int in range(main_end_x):
		for cy_scan: int in range(h):
			if rows[cy_scan].substr(cx_scan, 1) == "]":
				exit_barrier_col = cx_scan
				exit_barrier_count += 1
	if exit_barrier_count != 1:
		exit_barrier_col = -1

	var open_pit: int = 0
	for x: int in range(w):
		var top_ch: String = rows[h - 2].substr(x, 1)
		var bot_ch: String = rows[h - 1].substr(x, 1)
		if is_solid_cell(top_ch):
			if bot_ch != "B":
				errs.append("%s: bedrock row (%d,%d) is '%s' instead of 'B'" % [stage_name, x, h - 1, bot_ch])
			open_pit = 0
		else:
			if bot_ch != ".":
				errs.append("%s: pit bedrock (%d,%d) is '%s' instead of '.'" % [stage_name, x, h - 1, bot_ch])
			if x < main_end_x:
				open_pit += 1
				var in_bridge_chasm: bool = (exit_barrier_col >= 0 and x > exit_barrier_col and x <= exit_barrier_col + 6)
				var cap: int = 6 if in_bridge_chasm else max_pit_width
				if open_pit > cap:
					errs.append("%s: pit ending at col %d exceeds %d tiles (%d)" % [stage_name, x, cap, open_pit])

	# 2. Grounded support (including BreakableBlock 'X'!), counts, <=2-tile X cap, FrostOwl clearance, Boss gates
	var count_w: int = 0
	var count_g: int = 0
	var count_boss: int = 0
	var count_entry: int = 0
	var count_exit: int = 0
	var w_pos: Vector2i = Vector2i(-1, -1)
	var boss_pos: Vector2i = Vector2i(-1, -1)
	var entry_pos: Vector2i = Vector2i(-1, -1)
	var exit_pos: Vector2i = Vector2i(-1, -1)
	var p_counts: Dictionary = {"1": 0, "2": 0, "3": 0, "4": 0}
	for x: int in range(w):
		var x_stack: int = 0
		for y: int in range(h):
			var ch: String = rows[y].substr(x, 1)
			if ch == "W":
				count_w += 1
				w_pos = Vector2i(x, y)
			elif ch == "G":
				count_g += 1
			elif ch == "@":
				count_boss += 1
				boss_pos = Vector2i(x, y)
			elif ch == "[":
				count_entry += 1
				entry_pos = Vector2i(x, y)
			elif ch == "]":
				count_exit += 1
				exit_pos = Vector2i(x, y)
			elif p_counts.has(ch):
				p_counts[ch] = int(p_counts[ch]) + 1

			if ch == "X":
				x_stack += 1
				if x_stack > 2:
					errs.append("%s: X wall taller than 2 tiles at (%d,%d)" % [stage_name, x, y])
				if y + 1 >= h or not is_solid_cell(rows[y + 1].substr(x, 1)):
					errs.append("%s: floating 'X' at (%d,%d) with no solid support below" % [stage_name, x, y])
			else:
				x_stack = 0

			if grounded_chars.contains(ch):
				if y + 1 >= h or not is_standable_cell(rows[y + 1].substr(x, 1)):
					errs.append("%s: floating '%s' at (%d,%d) with no floor below" % [stage_name, ch, x, y])
			if (ch == "M" or ch == "R") and y + 1 < h:
				var below: String = rows[y + 1].substr(x, 1)
				if below == "M" or below == "R":
					errs.append("%s: vertically stacked enemy '%s' above '%s' at (%d,%d)" % [stage_name, ch, below, x, y])
			if ch == "O":
				for oy: int in range(maxi(0, y - 1), y + 1):
					for ox: int in range(maxi(0, x - 4), mini(w, x + 5)):
						var och: String = rows[oy].substr(ox, 1)
						if is_solid_cell(och) or och == "-":
							errs.append("%s: FrostOwl at (%d,%d) clips '%s' at (%d,%d)" % [stage_name, x, y, och, ox, oy])

	if count_w != 1:
		errs.append("%s: expected exactly 1 WolfSpawn 'W', found %d" % [stage_name, count_w])
	if count_g < 1:
		errs.append("%s: missing GoalCairn 'G'" % stage_name)

	var total_portals: int = int(p_counts["1"]) + int(p_counts["2"]) + int(p_counts["3"]) + int(p_counts["4"])
	if total_portals > 0:
		for pk: String in ["1", "2", "3", "4"]:
			if int(p_counts[pk]) != 1:
				errs.append("%s: expected exactly 1 portal '%s', found %d" % [stage_name, pk, int(p_counts[pk])])

	# 2b. Boss chamber gate structural invariants (whenever any of '@', '[', ']' appears)
	var has_boss_gates: bool = (count_boss > 0 or count_entry > 0 or count_exit > 0)
	if has_boss_gates:
		if count_boss != 1 or count_entry != 1 or count_exit != 1 or count_g != 1:
			errs.append("%s: boss stage must have exactly 1 '@', 1 '[', 1 ']', and 1 'G' (found @=%d [=%d ]=%d G=%d)" % [stage_name, count_boss, count_entry, count_exit, count_g])
		else:
			if not (w_pos.x < entry_pos.x and entry_pos.x < boss_pos.x and boss_pos.x < exit_pos.x):
				errs.append("%s: boss chamber ordering must satisfy W < [ < @ < ] (W=%d [=%d @=%d ]=%d)" % [stage_name, w_pos.x, entry_pos.x, boss_pos.x, exit_pos.x])
			if entry_pos.y + 1 >= h or not is_solid_cell(rows[entry_pos.y + 1].substr(entry_pos.x, 1)):
				errs.append("%s: BossEntryGate '[' must stand on solid terrain (not one-way ledge)" % stage_name)
			if exit_pos.y + 1 >= h or not is_solid_cell(rows[exit_pos.y + 1].substr(exit_pos.x, 1)):
				errs.append("%s: BossExitBarrier ']' must stand on solid terrain (not one-way ledge)" % stage_name)
			if entry_pos.x >= main_end_x or exit_pos.x >= main_end_x:
				errs.append("%s: boss gates must lie inside main stage bounds" % stage_name)
			var clear_w: int = exit_pos.x - entry_pos.x - 1
			if clear_w < 22 or clear_w > 28:
				errs.append("%s: boss chamber inner clear width %d outside [22..28]" % [stage_name, clear_w])
			for cx: int in range(entry_pos.x, mini(main_end_x, exit_pos.x + 1)):
				if rows[h - 1].substr(cx, 1) == ".":
					errs.append("%s: open pit at col %d inside boss fighting chamber" % [stage_name, cx])
			for cx: int in range(entry_pos.x, mini(main_end_x, exit_pos.x + 1)):
				for cy: int in range(h):
					if rows[cy].substr(cx, 1) == "O":
						errs.append("%s: FrostOwl 'O' at (%d,%d) is not allowed inside boss chamber" % [stage_name, cx, cy])

	# 3. Stepped BFS reachability (PUP/WOLF without SKYSTEP, treating X as solid, avoiding spikes)
	var starts: Array[Vector2i] = []
	var targets: Array[Vector2i] = []
	var portal4_pos: Vector2i = Vector2i(-1, -1)
	var goal_pos: Vector2i = Vector2i(-1, -1)
	for y: int in range(h):
		for x: int in range(w):
			var ch: String = rows[y].substr(x, 1)
			if ch == "W" or ch == "2":
				starts.append(Vector2i(x, y))
			elif ch == "P" or ch == "F" or ch == "K" or ch == "G" or ch == "1" or ch == "3":
				targets.append(Vector2i(x, y))
			if ch == "4":
				portal4_pos = Vector2i(x, y)
			elif ch == "G":
				goal_pos = Vector2i(x, y)

	if has_boss_gates and count_boss == 1 and count_entry == 1 and count_exit == 1:
		if not (exit_pos.x < goal_pos.x):
			errs.append("%s: GoalCairn 'G' (col %d) must sit strictly behind Exit Boss Barrier ']' (col %d)" % [stage_name, goal_pos.x, exit_pos.x])
		# Phase 1 (Locked): exit barrier column is completely impassable!
		var locked_visited: Dictionary = _run_bfs(rows, starts, main_end_x, w, h, exit_pos.x)
		if not locked_visited.has(entry_pos):
			errs.append("%s: Boss Entry Gate '[' at (%d,%d) is unreachable" % [stage_name, entry_pos.x, entry_pos.y])
		if not locked_visited.has(boss_pos):
			errs.append("%s: Boss '@' at (%d,%d) is unreachable" % [stage_name, boss_pos.x, boss_pos.y])
		for t: Vector2i in targets:
			if t.x < exit_pos.x and not locked_visited.has(t):
				var tch: String = rows[t.y].substr(t.x, 1)
				errs.append("%s: pre-barrier '%s' at (%d,%d) is unreachable without SKYSTEP/breaking X" % [stage_name, tch, t.x, t.y])
		if goal_pos.x >= 0 and locked_visited.has(goal_pos):
			errs.append("%s: GoalCairn 'G' is reachable even while Boss Barrier ']' is sealed!" % stage_name)

		# Phase 2 (Post-defeat): upright barrier collapses into a solid 6-tile bridge spanning [exit_pos.x+1..exit_pos.x+6] at floor row exit_pos.y+1!
		var bridge_span: Vector3i = Vector3i(exit_pos.x + 1, exit_pos.x + 6, exit_pos.y + 1)
		var unlocked_visited: Dictionary = _run_bfs(rows, starts, main_end_x, w, h, -1, bridge_span)
		if goal_pos.x >= 0 and not unlocked_visited.has(goal_pos):
			errs.append("%s: GoalCairn 'G' at (%d,%d) is unreachable even after Boss Barrier collapses into bridge" % [stage_name, goal_pos.x, goal_pos.y])
		var chamber_visited: Dictionary = _run_bfs(rows, [boss_pos], main_end_x, w, h, -1, bridge_span)
		if goal_pos.x >= 0 and not chamber_visited.has(goal_pos):
			errs.append("%s: GoalCairn 'G' is unreachable from boss chamber across collapsed bridge" % stage_name)
	else:
		var visited: Dictionary = _run_bfs(rows, starts, main_end_x, w, h, -1)
		for t: Vector2i in targets:
			if not visited.has(t):
				var tch: String = rows[t.y].substr(t.x, 1)
				errs.append("%s: '%s' at (%d,%d) is unreachable without SKYSTEP/breaking X" % [stage_name, tch, t.x, t.y])

	if portal4_pos.x >= 0 and goal_pos.x >= 0:
		var p4_bridge: Vector3i = Vector3i(exit_pos.x + 1, exit_pos.x + 6, exit_pos.y + 1) if (has_boss_gates and count_exit == 1) else Vector3i(-1, -1, -1)
		if has_boss_gates and count_exit == 1 and portal4_pos.x >= exit_pos.x:
			errs.append("%s: Cave exit portal '4' at col %d cannot bypass BossExitBarrier ']' (col %d)" % [stage_name, portal4_pos.x, exit_pos.x])
		var v4: Dictionary = _run_bfs(rows, [portal4_pos], main_end_x, w, h, -1, p4_bridge)
		if not v4.has(goal_pos):
			errs.append("%s: GoalCairn 'G' is unreachable from cave exit portal '4'" % stage_name)

	return errs


static func _run_bfs(rows: Array[String], starts: Array[Vector2i], main_end_x: int, w: int, h: int, blocked_col: int = -1, bridge_span: Vector3i = Vector3i(-1, -1, -1)) -> Dictionary:
	var visited: Dictionary = {}
	var queue: Array[Vector2i] = []
	for s: Vector2i in starts:
		visited[s] = true
		queue.append(s)

	var qi: int = 0
	while qi < queue.size():
		var cur: Vector2i = queue[qi]
		qi += 1
		for dx: int in range(-4, 5):
			var nx: int = cur.x + dx
			if nx < 0 or nx >= w or nx == blocked_col:
				continue
			if (cur.x < main_end_x) != (nx < main_end_x):
				continue
			var max_up: int = 2 if abs(dx) <= 3 else 0
			for ny: int in range(maxi(0, cur.y - max_up), h - 1):
				var dest_ch: String = rows[ny].substr(nx, 1)
				if is_solid_cell(dest_ch) or dest_ch == "^":
					continue
				var on_bridge: bool = (bridge_span.z == ny + 1 and nx >= bridge_span.x and nx <= bridge_span.y)
				if not on_bridge and not is_standable_cell(rows[ny + 1].substr(nx, 1)):
					continue
				var nxt: Vector2i = Vector2i(nx, ny)
				if visited.has(nxt):
					continue
				if not _has_clear_arc(rows, cur, nxt, w, h, blocked_col):
					continue
				visited[nxt] = true
				queue.append(nxt)
	return visited
