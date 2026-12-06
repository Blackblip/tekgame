
extends Node2D

@onready var player = $GridContainer.get_meta("Player")
@onready var turnHandler = $".."

@export var sound_handler: AudioStreamPlayer

var icons: Array = []
var protection_icons: Dictionary = {}
var schedule: Dictionary = {}
var scheduled_recap: Dictionary = {}
var turn_visuals: Array[Dictionary] = []
var active_recap_tiles: Dictionary = {}
var is_my_turn: bool = false


func _ready():
	turnHandler.turn_changed.connect(_turn_changed)

	if not turnHandler.isPrep:
		is_my_turn = str(turnHandler.current_turn) == str(player - 1)

	call_deferred("_refresh_protection_icons")


# --------------------------------------------------
# GENERAL HELPERS
# --------------------------------------------------

func _own_grid_data() -> Dictionary:
	if player == 1:
		return MatchSettings.grid_data_p1

	return MatchSettings.grid_data_p2


func _get_action_points() -> int:
	if player == 1:
		return MatchSettings.actionsLeftP1

	return MatchSettings.actionsLeftP2


func _set_action_points(value: int):

	if player == 1:
		MatchSettings.actionsLeftP1 = value
	else:
		MatchSettings.actionsLeftP2 = value

	$"../../CenterContainer/UI/PActions".text = str(value)


func _play_sound(sound_name: String):

	var handler: Node = sound_handler

	if not is_instance_valid(handler):

		if player == 1:
			handler = get_node_or_null("../../SoundsP1")

		elif player == 2:
			handler = get_node_or_null("../../SoundsP2")

	if is_instance_valid(handler) and handler.has_method("play_sound"):
		handler.call("play_sound", sound_name)


func _set_source_animation(tile_pos, animation: String):

	for b in $GridContainer/BUILDINGS.get_children():

		if b.name == str(tile_pos) and b is AnimatedSprite2D:
			b.play(animation)
			return


func _release_source(tile_pos):

	var own_data = _own_grid_data()
	var source_data = own_data.get(str(tile_pos))

	if source_data != null:
		source_data["action_scheduled_on"] = ""

	_set_source_animation(tile_pos, "default")


func remove_action_icon(action_data):

	var icon = action_data.get("icon_instance")

	if is_instance_valid(icon):
		icons.erase(icon)
		icon.queue_free()


func _unregister_turn_visual(node: Node):

	for i in range(turn_visuals.size() - 1, -1, -1):

		var tracked = turn_visuals[i].get("node")

		if not is_instance_valid(tracked) or tracked == node:
			turn_visuals.remove_at(i)


func _register_turn_visual(node: Node, tween: Tween = null):

	if not is_instance_valid(node):
		return

	turn_visuals.append({
		"node": node,
		"tween": tween
	})

	if node is CanvasItem:
		node.visible = is_my_turn

	if tween != null and tween.is_valid() and not is_my_turn:
		tween.pause()

	if node is AnimatedSprite2D and not is_my_turn:
		node.pause()


func _set_turn_visuals_active(active: bool):

	for i in range(turn_visuals.size() - 1, -1, -1):

		var entry = turn_visuals[i]
		var node = entry.get("node")
		var tween = entry.get("tween")

		if not is_instance_valid(node):
			turn_visuals.remove_at(i)
			continue

		if node is CanvasItem:
			node.visible = active

		if tween != null and tween.is_valid():

			if active:
				tween.play()
			else:
				tween.pause()

		if node is AnimatedSprite2D:

			if active:
				node.play()
			else:
				node.pause()


# --------------------------------------------------
# CONNECTED TILE SEARCH
# --------------------------------------------------

func _get_connected_hit_tiles(
	target_grid: TileMapLayer,
	target_tile: Vector2i,
	requested_size: int,
	target_data_dictionary: Dictionary
) -> Array[Vector2i]:

	var result: Array[Vector2i] = []
	var checked: Dictionary = {}
	var queue: Array[Vector2i] = [target_tile]

	var max_size = max(requested_size, 1)

	while not queue.is_empty() and result.size() < max_size:

		var current: Vector2i = queue.pop_front()
		var key = str(current)

		if checked.has(key):
			continue

		checked[key] = true

		var tile_data = target_data_dictionary.get(key)

		if tile_data == null:
			continue

		var protection: Dictionary = tile_data.get("protected", {})
		var is_protected = protection.get("isProtected", false)

		# Only unprotected tiles are affected.
		if not is_protected:
			result.append(current)

		# Search neighboring tiles.
		# Protected tiles can still be traversed.
		for neighbor in target_grid.get_surrounding_cells(current):

			var neighbor_key = str(neighbor)

			if checked.has(neighbor_key):
				continue

			if target_data_dictionary.has(neighbor_key):
				queue.append(neighbor)

	return result


# --------------------------------------------------
# ICON HELPERS
# --------------------------------------------------

func _place_icon_on_tile(icon: Node, tile_pos):

	var own_grid: TileMapLayer = $GridContainer/grid

	own_grid.add_child(icon)

	var global_pos = own_grid.to_global(
		own_grid.map_to_local(tile_pos)
	)

	if icon is Node2D:
		icon.global_position = global_pos

	elif icon is Control:
		icon.global_position = global_pos

	else:
		push_error("Icon root must be a Node2D or Control.")
		icon.queue_free()
		return false

	if icon is CanvasItem:
		icon.z_index = 1000

	return true


func _spawn_hammer_icon(tile_pos):

	var hammer_scene = load("res://Assets/Icons/hammer.tscn")

	if hammer_scene == null:
		push_error("Could not load res://Assets/Icons/hammer.tscn")
		return null

	var hammer_instance = hammer_scene.instantiate()

	if not _place_icon_on_tile(hammer_instance, tile_pos):
		return null

	hammer_instance.name = str(tile_pos)
	icons.append(hammer_instance)

	return hammer_instance


func _refresh_protection_icons():

	var own_data = _own_grid_data()

	var protect_config = Configs.defensive_actions.get("Protect", {})
	var shield_path = str(protect_config.get("ShieldIconPath", ""))

	var shield_resource: Resource = null

	if shield_path != "":

		shield_resource = load(shield_path)

		if shield_resource == null:
			push_error("Could not load shield icon: " + shield_path)

	for cell_key in own_data.keys():

		var key = str(cell_key)
		var tile_data = own_data[cell_key]

		var protection = tile_data.get("protected", {})
		var is_protected = false

		if protection is Dictionary:
			is_protected = protection.get("isProtected", false)

		# Remove shield when protection expires.
		if not is_protected:

			var old_icon = protection_icons.get(key)

			if is_instance_valid(old_icon):
				old_icon.queue_free()

			protection_icons.erase(key)
			continue

		# Keep existing shield.
		var existing_icon = protection_icons.get(key)

		if is_instance_valid(existing_icon):
			continue

		if shield_resource == null:
			continue

		var shield_instance: Node = null

		if shield_resource is PackedScene:
			shield_instance = shield_resource.instantiate()

		elif shield_resource is Texture2D:

			var sprite = Sprite2D.new()
			sprite.texture = shield_resource
			shield_instance = sprite

		if shield_instance == null:
			push_error("ShieldIconPath must point to a scene or texture.")
			continue

		var tile_position = tile_data.get("tile_pos", null)

		if tile_position == null:
			shield_instance.queue_free()
			continue

		if not _place_icon_on_tile(shield_instance, tile_position):
			continue

		shield_instance.name = str(key, "_Shield")
		shield_instance.visible = is_my_turn

		protection_icons[key] = shield_instance

	# Clean up shields belonging to removed tiles.
	for key in protection_icons.keys():

		if not own_data.has(key):

			var old_icon = protection_icons[key]

			if is_instance_valid(old_icon):
				old_icon.queue_free()

			protection_icons.erase(key)


# --------------------------------------------------
# TURN HANDLING
# --------------------------------------------------

func _turn_changed(turn):

	is_my_turn = str(turn) == str(player - 1)

	for icon in icons:

		if is_instance_valid(icon):
			icon.visible = is_my_turn

	for shield in protection_icons.values():

		if is_instance_valid(shield):
			shield.visible = is_my_turn

	_set_turn_visuals_active(is_my_turn)

	if is_my_turn:
		recap_performed()


# --------------------------------------------------
# RECAP / MISSILE ANIMATIONS
# --------------------------------------------------

func recap_performed():

	for recap in scheduled_recap.keys():

		var data = scheduled_recap[recap]

		if data.get("Type", "") != "Bomb":
			continue

		# Prevent duplicate missile spawns.
		if data.get("Started", false):
			continue

		var recap_key = str(data.get("Tile", recap))

		if active_recap_tiles.has(recap_key):

			var active_instance = active_recap_tiles[recap_key]

			if is_instance_valid(active_instance):
				continue

			active_recap_tiles.erase(recap_key)

		var offensive_data = Configs.offensive_actions.get(data.get("Action", ""))

		if offensive_data == null or not offensive_data.get("Instance", ""):
			continue

		var scene = load(offensive_data.Instance)

		if scene == null:
			push_error("Could not load offensive instance: " + str(offensive_data.Instance))
			continue

		var own_grid: TileMapLayer = $GridContainer/grid

		var instance = scene.instantiate()
		own_grid.add_child(instance)

		# Missile always travels to the original target.
		var global_pos = own_grid.to_global(
			own_grid.map_to_local(data.Tile)
		)

		instance.global_position = Vector2(global_pos.x, -1250)
		instance.rotation_degrees = 180
		instance.name = str(data.Tile, " incoming instance")
		instance.z_index = 1000

		active_recap_tiles[recap_key] = instance

		data["Started"] = true

		var tween = create_tween()

		tween.tween_property(
			instance,
			"global_position",
			Vector2(global_pos.x, global_pos.y),
			0.6
		)

		_register_turn_visual(instance, tween)

		tween.finished.connect(
			missile_hit.bind(data, instance, recap_key)
		)


func missile_hit(data, instance, recap_key: String):

	if not is_instance_valid(instance):

		active_recap_tiles.erase(recap_key)
		return

	var explosion_scene = load("res://Assets/sprites/boomboom/explosion.tscn")

	if explosion_scene == null:

		destroy(instance)
		active_recap_tiles.erase(recap_key)
		scheduled_recap.erase(data.Tile)
		return

	var own_grid: TileMapLayer = $GridContainer/grid

	var hit_tiles: Array = data.get("HitTiles", [data.Tile])

	if hit_tiles.is_empty():

		destroy(instance)
		active_recap_tiles.erase(recap_key)
		scheduled_recap.erase(data.Tile)
		return

	# Track how many explosions must finish.
	data["PendingExplosions"] = hit_tiles.size()

	# Spawn an explosion on every affected tile.
	for hit_tile in hit_tiles:

		var explosion_instance: AnimatedSprite2D = explosion_scene.instantiate()

		own_grid.add_child(explosion_instance)

		var global_pos = own_grid.to_global(
			own_grid.map_to_local(hit_tile)
		)

		explosion_instance.global_position = global_pos
		explosion_instance.name = str(hit_tile, " explosion")

		_register_turn_visual(explosion_instance)

		explosion_instance.animation_finished.connect(
			explosion_anim_finished.bind(
				explosion_instance,
				hit_tile,
				recap_key,
				data
			)
		)

	_play_sound("Explosion")

	# Only one missile is destroyed.
	destroy(instance)


func explosion_anim_finished(instance, tile, recap_key: String, data: Dictionary):

	if is_instance_valid(instance):

		_unregister_turn_visual(instance)
		instance.queue_free()

	data["PendingExplosions"] = max(
		int(data.get("PendingExplosions", 1)) - 1,
		0
	)

	# Wait until every explosion has finished.
	if data["PendingExplosions"] <= 0:

		active_recap_tiles.erase(recap_key)
		scheduled_recap.erase(data.Tile)


func destroy(instance):

	if is_instance_valid(instance):

		_unregister_turn_visual(instance)
		instance.queue_free()


# --------------------------------------------------
# PROTECTION
# --------------------------------------------------

func _tick_protection():

	var own_data = _own_grid_data()

	for cell in own_data.keys():

		var tile_data = own_data[cell]
		var protection: Dictionary = tile_data.get("protected", {})

		if not protection.get("isProtected", false):
			continue

		var turns_left = int(protection.get("protectedFor", 0))
		turns_left -= 1

		protection["protectedFor"] = max(turns_left, 0)

		if turns_left <= 0:
			protection["isProtected"] = false

		tile_data["protected"] = protection


# --------------------------------------------------
# PERFORM SCHEDULED ACTIONS
# --------------------------------------------------

func perform_scheduled_actions():

	_tick_protection()

	var completed: Array = []
	var own_data = _own_grid_data()

	for a in schedule.keys():

		var aa = schedule[a]

		if aa == null:
			completed.append(a)
			continue

		# ------------------------------------------
		# OFFENSIVE ACTIONS
		# ------------------------------------------

		if aa.Type == "Offensive":

			var config = Configs.offensive_actions.get(aa.Action)

			if config == null:

				completed.append(a)
				remove_action_icon(aa)
				continue

			var source_data = own_data.get(str(aa.From_building))

			# Check that the source building still exists.
			if source_data == null or source_data.get("building", "") != config.Source_building:

				_release_source(aa.From_building)
				completed.append(a)
				remove_action_icon(aa)
				continue

			# Travel countdown.
			if aa.Turns_left > 0:

				aa.Turns_left -= 1

				if aa.Turns_left != 0:
					continue

			var target_grid: TileMapLayer
			var target_data_dictionary: Dictionary
			var perspective_dictionary: Dictionary

			if player == 1:

				target_grid = $"../P2G/GridContainer/grid"
				target_data_dictionary = MatchSettings.grid_data_p2
				perspective_dictionary = MatchSettings.grid_data_p2_p1_perspective

			else:

				target_grid = $"../P1G/GridContainer/grid"
				target_data_dictionary = MatchSettings.grid_data_p1
				perspective_dictionary = MatchSettings.grid_data_p1_p2_perspective

			var target_handler = target_grid.get_parent().get_parent()

			var target_data = target_data_dictionary.get(str(aa.tile_pos))

			var target_protected = false

			if target_data != null:

				var protection: Dictionary = target_data.get("protected", {})
				target_protected = protection.get("isProtected", false)

			# Only continue if the original target isn't protected.
			if not target_protected and target_data != null:

				# Size determines the number of connected tiles affected.
				var requested_size = int(config.get("Size", 1))

				var hit_tiles = _get_connected_hit_tiles(
					target_grid,
					aa.tile_pos,
					requested_size,
					target_data_dictionary
				)

				# Register the missile on the target player's handler.
				target_handler.scheduled_recap[aa.tile_pos] = {
					"Type": "Bomb",
					"Action": aa.Action,
					"Tile": aa.tile_pos,
					"HitTiles": hit_tiles
				}

				# Apply damage to all affected tiles.
				for hit_tile in hit_tiles:

					var hit_key = str(hit_tile)
					var hit_data = target_data_dictionary.get(hit_key)

					if hit_data == null:
						continue

					# Protected tiles are skipped.
					var protection: Dictionary = hit_data.get("protected", {})

					if protection.get("isProtected", false):
						continue

					if hit_data.get("building", "") != "":

						var destroyed_building = hit_data.get("building", "")

						if Configs.buildings.has(destroyed_building):

							var points = Configs.buildings[destroyed_building].PointsOnDestroy

							if player == 1:
								MatchSettings.scoreP1 += points
							else:
								MatchSettings.scoreP2 += points

						var perspective_data = perspective_dictionary.get(hit_key)

						if perspective_data != null:
							perspective_data["marked"] = "correct"

						hit_data["broken"] = true
						hit_data["building"] = ""

					else:

						var perspective_data = perspective_dictionary.get(hit_key)

						if perspective_data != null:
							perspective_data["marked"] = "incorrect"

			# Release the source building.
			_release_source(aa.From_building)

			completed.append(a)
			remove_action_icon(aa)


		# ------------------------------------------
		# DEFENSIVE ACTIONS
		# ------------------------------------------

		elif aa.Type == "Defensive":

			var config = Configs.defensive_actions.get(aa.Action)

			if config == null:

				completed.append(a)
				remove_action_icon(aa)
				continue

			var source_data = own_data.get(str(aa.From_building))

			# Check that the source building still exists.
			if source_data == null or source_data.get("building", "") != config.Source_building:

				_release_source(aa.From_building)
				completed.append(a)
				remove_action_icon(aa)
				continue

			# Preparation countdown.
			if aa.Turns_left > 0:

				aa.Turns_left -= 1

				if aa.Turns_left != 0:
					continue

			var target_data = own_data.get(str(aa.tile_pos))

			if target_data == null:

				_release_source(aa.From_building)
				completed.append(a)
				remove_action_icon(aa)
				continue

			if config.Type == "Repair":

				target_data.broken = false

			elif config.Type == "Protect":

				var protection: Dictionary = target_data.get("protected", {})

				protection["isProtected"] = true
				protection["protectedFor"] = max(
					int(config.get("Duration", 1)),
					1
				)

				target_data["protected"] = protection

			# Release the source building.
			_release_source(aa.From_building)

			completed.append(a)
			remove_action_icon(aa)


		# ------------------------------------------
		# BUILD ACTIONS
		# ------------------------------------------

		elif aa.Type == "Build":

			if aa.Turns_left > 0:

				aa.Turns_left -= 1

				if aa.Turns_left != 0:
					continue

			var target_data = own_data.get(str(aa.tile_pos))

			if target_data != null:

				target_data["building"] = aa.Building
				target_data["scheduled"] = false

			completed.append(a)
			remove_action_icon(aa)


	for i in completed:
		schedule.erase(i)

	_refresh_protection_icons()


# --------------------------------------------------
# CANCEL ACTION
# --------------------------------------------------

func cancel_action(tile_pos):

	var key = str(tile_pos)

	if not schedule.has(key):
		return

	var action_data = schedule[key]
	var action_cost = int(action_data.get("ActionCost", 0))

	if action_data.Type == "Offensive" or action_data.Type == "Defensive":
		_release_source(action_data.From_building)

	var refund = 0

	if action_cost != 1:
		refund = int(action_cost / 2)

	_set_action_points(_get_action_points() + refund)

	if action_data.Type == "Build":

		var own_data = _own_grid_data()
		var target_data = own_data.get(key)

		if target_data != null:
			target_data["scheduled"] = false

	remove_action_icon(action_data)
	schedule.erase(key)


# --------------------------------------------------
# SCHEDULE OFFENSIVE ACTION
# --------------------------------------------------

func schedule_offensive(action, tile_pos):

	var offensive_data = Configs.offensive_actions.get(action)

	if offensive_data == null:
		return

	var key = str(tile_pos)

	if schedule.has(key):
		return

	var own_data = _own_grid_data()

	# Check required buildings.
	for required_building in offensive_data.Needed_buildings:

		var found = false

		for b in $GridContainer/BUILDINGS.get_children():

			if b.get_meta("Building", "") == required_building:
				found = true
				break

		if not found:
			return

	# Find an available source building.
	var building_origin = null
	var source_data = null

	for cell in own_data:

		var data = own_data[cell]

		if data.get("building", "") != offensive_data.Source_building:
			continue

		if data.get("action_scheduled_on", "") != "":
			continue

		building_origin = data.tile_pos
		source_data = data
		break

	if building_origin == null:
		return

	# Check action points.
	var action_cost = int(offensive_data.ActionCost)

	if action_cost > _get_action_points():

		$"../../Interactions".offensive = null
		return

	_set_action_points(_get_action_points() - action_cost)

	# Get the two grids.
	var own_grid: TileMapLayer = $GridContainer/grid
	var target_grid: TileMapLayer

	if player == 1:
		target_grid = $"../P2G/GridContainer/grid"
	else:
		target_grid = $"../P1G/GridContainer/grid"

	# Create the target icon.
	var missile_instance = null
	var missile_scene = load("res://Assets/Icons/missle.tscn")

	if missile_scene != null:

		missile_instance = missile_scene.instantiate()

		own_grid.add_child(missile_instance)

		var global_pos = target_grid.to_global(
			target_grid.map_to_local(tile_pos)
		)

		missile_instance.position = own_grid.to_local(global_pos)
		missile_instance.name = str(tile_pos)
		missile_instance.z_index = 1000

		icons.append(missile_instance)

	# Reserve the source building.
	source_data["action_scheduled_on"] = str(tile_pos)

	_set_source_animation(building_origin, "prep")

	# Launch animation.
	if offensive_data.Instance:

		var scene = load(offensive_data.Instance)

		if scene != null:

			var instance = scene.instantiate()
			own_grid.add_child(instance)

			var source_position = own_grid.map_to_local(building_origin)

			instance.position = source_position
			instance.name = str(building_origin, " instance")
			instance.z_index = 1000

			var tween = create_tween()

			tween.tween_property(
				instance,
				"position",
				Vector2(source_position.x, -2000),
				3
			)

			_register_turn_visual(instance, tween)

			tween.finished.connect(destroy.bind(instance))

			_play_sound("Launch")

	# Register the action.
	schedule[key] = {
		"Type": "Offensive",
		"Action": offensive_data.Name,
		"tile_pos": tile_pos,
		"icon_instance": missile_instance,
		"Turns_left": offensive_data.Travel_time,
		"From_building": building_origin,
		"ActionCost": action_cost,
	}


# --------------------------------------------------
# SCHEDULE DEFENSIVE ACTION
# --------------------------------------------------

func schedule_defensive(action, tile_pos):

	var defensive_data = Configs.defensive_actions.get(action)

	if defensive_data == null:
		return

	var key = str(tile_pos)

	if schedule.has(key):
		return

	var own_data = _own_grid_data()
	var target_data = own_data.get(key)

	if target_data == null:
		return

	# Check whether the target tile is valid.
	if defensive_data.Type == "Repair":

		if not target_data.get("broken", false):
			return

	elif defensive_data.Type == "Protect":

		if target_data.get("building", "") == "":
			return

		var existing_protection: Dictionary = target_data.get("protected", {})

		if existing_protection.get("isProtected", false):
			return

	# Check required buildings.
	for required_building in defensive_data.Needed_buildings:

		var found = false

		for b in $GridContainer/BUILDINGS.get_children():

			if b.get_meta("Building", "") == required_building:
				found = true
				break

		if not found:
			return

	# Find an available source building.
	var building_origin = null
	var source_data = null

	for cell in own_data:

		var data = own_data[cell]

		if data.get("building", "") != defensive_data.Source_building:
			continue

		if data.get("action_scheduled_on", "") != "":
			continue

		building_origin = data.tile_pos
		source_data = data
		break

	if building_origin == null:
		return

	# Check action points.
	var action_cost = int(defensive_data.ActionCost)

	if action_cost > _get_action_points():

		$"../../Interactions".defensive = null
		return

	# Create the hammer marker.
	var hammer_instance = _spawn_hammer_icon(tile_pos)

	if hammer_instance == null:
		return

	_set_action_points(_get_action_points() - action_cost)

	# Reserve the source building.
	source_data["action_scheduled_on"] = str(tile_pos)

	_set_source_animation(building_origin, "prep")

	# Register the defensive action.
	schedule[key] = {
		"Type": "Defensive",
		"Action": defensive_data.Name,
		"tile_pos": tile_pos,
		"icon_instance": hammer_instance,
		"Turns_left": defensive_data.Preparation,
		"From_building": building_origin,
		"ActionCost": action_cost,
	}


# --------------------------------------------------
# BUILD COST CALCULATION
# --------------------------------------------------

func cost_calc(building):

	var build_data = Configs.buildings[building]

	if str(build_data.ActionCost) == "Half":
		return ceili(float(MatchSettings.actionsPerTurnP2) / 2.0) + 1

	var cost = int(build_data.ActionCost)

	for i in $GridContainer/BUILDINGS.get_children():

		var data = Configs.buildings.get(i.get_meta("Building", ""))

		if data != null and data.Name == building:
			cost += int(build_data.CostIncrease)

	return cost


# --------------------------------------------------
# SCHEDULE BUILD
# --------------------------------------------------

func schedule_build(building, tile_pos):

	var build_data = Configs.buildings.get(building)

	if build_data == null:
		return

	var key = str(tile_pos)
	var own_data = _own_grid_data()
	var tile_data = own_data.get(key)

	if tile_data == null:
		return

	if not Configs.buildable_tiles.has(tile_data.get("tileType", "")):
		return

	if tile_data.get("building", "") != "":
		return

	if tile_data.get("scheduled", false):
		return

	if tile_data.get("broken", false):
		return

	var cost = cost_calc(build_data.Name)

	if cost > _get_action_points():

		$"../../Interactions".building = null
		$GridContainer/grid/HoverHighlight.build_mode = false
		return

	# Create hammer before charging the player.
	var hammer_instance = _spawn_hammer_icon(tile_pos)

	if hammer_instance == null:
		return

	_set_action_points(_get_action_points() - cost)

	if _get_action_points() == 0:

		$"../../Interactions".building = null
		$GridContainer/grid/HoverHighlight.build_mode = false
		$GridContainer/grid/HoverHighlight.queue_redraw()

	_play_sound("Hand_saw")

	tile_data["scheduled"] = true

	schedule[key] = {
		"Type": "Build",
		"Building": build_data.Name,
		"tile_pos": tile_pos,
		"icon_instance": hammer_instance,
		"Turns_left": build_data.BuildDuration,
		"ActionCost": cost,
	}
