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


static func _has_clear_arc(rows: Array[String], cur: Vector2i, nxt: Vector2i, w: int, h: int) -> bool:
	# Ensure wolf does not teleport horizontally through solid walls or spikes at intermediate columns.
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

	var grounded_chars: String = "MR^PFKWG@1234"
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
				if open_pit > max_pit_width:
					errs.append("%s: pit ending at col %d exceeds %d tiles (%d)" % [stage_name, x, max_pit_width, open_pit])

	# 2. Grounded support (including BreakableBlock 'X'!), counts, <=2-tile X cap, FrostOwl clearance
	var count_w: int = 0
	var count_g: int = 0
	var p_counts: Dictionary = {"1": 0, "2": 0, "3": 0, "4": 0}
	for x: int in range(w):
		var x_stack: int = 0
		for y: int in range(h):
			var ch: String = rows[y].substr(x, 1)
			if ch == "W":
				count_w += 1
			elif ch == "G":
				count_g += 1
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

	var visited: Dictionary = _run_bfs(rows, starts, main_end_x, w, h)
	for t: Vector2i in targets:
		if not visited.has(t):
			var tch: String = rows[t.y].substr(t.x, 1)
			errs.append("%s: '%s' at (%d,%d) is unreachable without SKYSTEP/breaking X" % [stage_name, tch, t.x, t.y])

	if portal4_pos.x >= 0 and goal_pos.x >= 0:
		var v4: Dictionary = _run_bfs(rows, [portal4_pos], main_end_x, w, h)
		if not v4.has(goal_pos):
			errs.append("%s: GoalCairn 'G' is unreachable from cave exit portal '4'" % stage_name)

	return errs


static func _run_bfs(rows: Array[String], starts: Array[Vector2i], main_end_x: int, w: int, h: int) -> Dictionary:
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
			if nx < 0 or nx >= w:
				continue
			if (cur.x < main_end_x) != (nx < main_end_x):
				continue
			var max_up: int = 2 if abs(dx) <= 3 else 0
			for ny: int in range(maxi(0, cur.y - max_up), h - 1):
				var dest_ch: String = rows[ny].substr(nx, 1)
				if is_solid_cell(dest_ch) or dest_ch == "^":
					continue
				if not is_standable_cell(rows[ny + 1].substr(nx, 1)):
					continue
				var nxt: Vector2i = Vector2i(nx, ny)
				if visited.has(nxt):
					continue
				if not _has_clear_arc(rows, cur, nxt, w, h):
					continue
				visited[nxt] = true
				queue.append(nxt)
	return visited
