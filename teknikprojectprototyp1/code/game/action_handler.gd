extends Node2D
@onready var player = $GridContainer.get_meta("Player")
@onready var turnHandler = $".."
@onready var container
@export var sound_handler: AudioStreamPlayer

var icons = [
	
]
var schedule = {
	
}
var scheduled_recap = {
	
}

func _ready():
	turnHandler.turn_changed.connect(_turn_changed)
func _turn_changed(turn):
	if str(turn) != str(player):
		for i in icons:
			i.visible = false
	if str(turn) == "Prep":
		for i in icons:
			i.visible = false
	if str(turn) == str(player-1):
		recap_performed()
		for i in icons:
			i.visible = true

func remove_action_icon(action_data):
	var icon = action_data.get("icon_instance")
	if is_instance_valid(icon):
		icons.erase(icon)
		icon.queue_free()

func recap_performed():
	for recap in scheduled_recap:
		var data = scheduled_recap[recap]
		if data.Type == "Bomb":
			var offensive_data = Configs.offensive_actions[data.Action]
			var own_grid: TileMapLayer = $"./GridContainer/grid"
			if offensive_data.Instance:
				var scene = load(offensive_data.Instance)
				var instance = scene.instantiate()
				own_grid.add_child(instance)
				var global_pos = $"./GridContainer/grid".to_global($"./GridContainer/grid".map_to_local(data.Tile))
				instance.global_position = Vector2(global_pos.x, -1250)
				instance.rotation_degrees = 180
				instance.name = str(data.Tile, " instance")
				instance.z_index = 1000
				var tween = create_tween()
				tween.tween_property(instance, "global_position", Vector2(global_pos.x, global_pos.y), 1.5)
				tween.play()
				tween.finished.connect(missile_hit.bind(data, instance))

func missile_hit(data, instance):
	var explosion_scene = load("res://Assets/sprites/boomboom/explosion.tscn")
	var explosion_instance: AnimatedSprite2D = explosion_scene.instantiate()
	$"./GridContainer/grid".add_child(explosion_instance)
	var global_pos = $"./GridContainer/grid".to_global($"./GridContainer/grid".map_to_local(data.Tile))
	explosion_instance.global_position = global_pos
	explosion_instance.name = str(data.Tile)
	explosion_instance.animation_finished.connect(explosion_anim_finished.bind(explosion_instance, data.Tile))
	sound_handler.play_sound("Explosion")
	destroy(instance)
func explosion_anim_finished(instance, tile):
	instance.queue_free()
	scheduled_recap.erase(tile)
func destroy(instance):
	instance.queue_free()

func perform_scheduled_actions():
	var completed = []
	for a in schedule:
		var aa = schedule[a]
		if aa.Type == "Offensive":
			var source_has_building = false
			if player == 1:
				if aa == null:
					continue
				var config = Configs.offensive_actions[aa.Action]
				var source_data = MatchSettings.grid_data_p1[str(aa.From_building)]
				if source_data.building == config.Source_building:
					source_has_building = true
			elif player == 2:
				if aa == null:
					continue
				var config = Configs.offensive_actions[aa.Action]
				var source_data = MatchSettings.grid_data_p2[str(aa.From_building)]
				if source_data.building == config.Source_building:
					source_has_building = true
			if source_has_building == false:
				completed.append(a)
				for o in icons:
					if o.name == str(aa.tile_pos):
						o.queue_free()
						icons.erase(o)
				continue
			if aa.Turns_left > 0:
				aa.Turns_left -= 1
				if aa.Turns_left != 0:
					continue
			var target_grid
			if player == 1:
				target_grid = $"../P2G/GridContainer/grid"
				var recap = target_grid.get_parent().get_parent().scheduled_recap
				recap[aa.tile_pos] = {
					"Type": "Bomb",
					"Action": aa.Action,
					"Tile": aa.tile_pos,
				}
				
				if MatchSettings.grid_data_p2[str(aa.tile_pos)].building != "":
					# hit
					MatchSettings.scoreP1 += Configs.buildings[MatchSettings.grid_data_p2[str(aa.tile_pos)].building].PointsOnDestroy
					MatchSettings.grid_data_p2_p1_perspective[str(aa.tile_pos)].marked = "correct"
					MatchSettings.grid_data_p2[str(aa.tile_pos)].broken = true
					MatchSettings.grid_data_p2[str(aa.tile_pos)].building = ""
				else:
					# miss
					MatchSettings.grid_data_p2_p1_perspective[str(aa.tile_pos)].marked = "incorrect"
			else:
				target_grid = $"../P1G/GridContainer/grid"
				var recap = target_grid.get_parent().get_parent().scheduled_recap
				recap[aa.tile_pos] = {
					"Type": "Bomb",
					"Action": aa.Action,
					"Tile": aa.tile_pos,
				}
				
				if MatchSettings.grid_data_p1[str(aa.tile_pos)].building != "":
					# hit
					MatchSettings.scoreP2 += Configs.buildings[MatchSettings.grid_data_p1[str(aa.tile_pos)].building].PointsOnDestroy
					MatchSettings.grid_data_p1_p2_perspective[str(aa.tile_pos)].marked = "correct"
					MatchSettings.grid_data_p1[str(aa.tile_pos)].broken = true
					MatchSettings.grid_data_p1[str(aa.tile_pos)].building = ""
				else:
					# miss
					MatchSettings.grid_data_p1_p2_perspective[str(aa.tile_pos)].marked = "incorrect"
			
			if player == 1:
				MatchSettings.grid_data_p1[str(aa.From_building)].action_scheduled_on = ""
			elif player == 2:
				MatchSettings.grid_data_p2[str(aa.From_building)].action_scheduled_on = ""
			
			completed.append(a)
			remove_action_icon(aa)
		if aa.Type == "Build":
			if aa.Turns_left > 0:
				aa.Turns_left -= 1
				if aa.Turns_left != 0:
					continue
			if player == 1:
				MatchSettings.grid_data_p1[str(aa.tile_pos)].building = aa.Building
				MatchSettings.grid_data_p1[str(aa.tile_pos)].scheduled = false
				completed.append(a)
			elif player == 2:
				MatchSettings.grid_data_p2[str(aa.tile_pos)].building = aa.Building
				MatchSettings.grid_data_p2[str(aa.tile_pos)].scheduled = false
				completed.append(a)
			for i in icons:
				if i.name == str(aa.tile_pos):
					i.queue_free()
					icons.erase(i)
	for i in completed:
		schedule.erase(i)

func cancel_action(tile_pos):
	var key = str(tile_pos)

	if not schedule.has(key):
		return
	var action_data = schedule[key]
	var action_cost = 0
	if action_data.Type == "Build":
		var building_data = Configs.buildings[action_data.Building]
		action_cost = building_data.ActionCost
	elif action_data.Type == "Offensive":
		var offensive_data = Configs.offensive_actions[action_data.Action]
		action_cost = offensive_data.ActionCost
	else:
		return
	if player == 1:
		if action_data.Type == "Offensive":
			var config = Configs.offensive_actions[action_data.Action]
			var source_data = MatchSettings.grid_data_p1[str(action_data.From_building)]
			if source_data.building == config.Source_building:
				source_data.action_scheduled_on = ""
				var building_instance
				
				for b in $GridContainer/BUILDINGS.get_children():
					if b.name == str(action_data.From_building):
						building_instance = b
				if building_instance is AnimatedSprite2D:
					building_instance.play("default")
		
		if action_cost == 1:
			MatchSettings.actionsLeftP1 += 0
		else:
			MatchSettings.actionsLeftP1 += action_cost/2
		$"../../CenterContainer/UI/PActions".text = str(MatchSettings.actionsLeftP1)
	elif player == 2:
		if action_data.Type == "Offensive":
			var config = Configs.offensive_actions[action_data.Action]
			var source_data = MatchSettings.grid_data_p2[str(action_data.From_building)]
			if source_data.building == config.Source_building:
				source_data.action_scheduled_on = ""
		if action_cost == 1:
			MatchSettings.actionsLeft2 += 0
		else:
			MatchSettings.actionsLeftP2 += action_cost/2
		$"../../CenterContainer/UI/PActions".text = str(MatchSettings.actionsLeftP2)
	if action_data.Type == "Build":
		if player == 1:
			MatchSettings.grid_data_p1[key].scheduled = false
		elif player == 2:
			MatchSettings.grid_data_p2[key].scheduled = false
	var icon_instance = action_data.get("icon_instance")
	
	remove_action_icon(schedule[key])
	schedule.erase(key)

func schedule_offensive(action, tile_pos):
	var offensive_data = Configs.offensive_actions[action]
	
	var foundBuildings = true
	var amountOfSource = 0
	var amountAlreadyScheduled = 0
	if schedule.has(str(tile_pos)):
		return
	for i in schedule:
		var data = schedule[i]
		if data.Type == "Offensive":
			if data.Action == offensive_data.Name:
				amountAlreadyScheduled += 1
	for b in offensive_data.Needed_buildings:
		var found = false
		for i in $"./GridContainer/BUILDINGS".get_children():
			if i.get_meta("Building") == b:
				found = true
				break
		if !found:
			print("couldnt find")
			foundBuildings = false
			break
	for i in $"./GridContainer/BUILDINGS".get_children():
			if i.get_meta("Building") == offensive_data.Source_building:
				amountOfSource += 1
	if foundBuildings != true:
		return
	if amountAlreadyScheduled >= amountOfSource:
		return
	if player == 1:
		if offensive_data.ActionCost > MatchSettings.actionsLeftP1:
			$"../../Interactions".offensive = null
			return
		else:
			MatchSettings.actionsLeftP1 -= offensive_data.ActionCost
			$"../../CenterContainer/UI/PActions".text = str(MatchSettings.actionsLeftP1)
	elif player == 2:
		if offensive_data.ActionCost > MatchSettings.actionsLeftP2:
			$"../../Interactions".offensive = null
			return
		else:
			MatchSettings.actionsLeftP2 -= offensive_data.ActionCost
			$"../../CenterContainer/UI/PActions".text = str(MatchSettings.actionsLeftP2)
	
	var own_grid: TileMapLayer = $"./GridContainer/grid"
	var target_grid: TileMapLayer
	if player == 1:
		target_grid = $"../P2G/GridContainer/grid"
	else:
		target_grid = $"../P1G/GridContainer/grid"
	var missile_scene = load("res://Assets/Icons/missle.tscn")
	var missile_instance = missile_scene.instantiate()
	own_grid.add_child(missile_instance)
	var global_pos = target_grid.to_global(
		target_grid.map_to_local(tile_pos)
	)
	missile_instance.position = own_grid.to_local(global_pos)
	missile_instance.name = str(tile_pos)
	missile_instance.z_index = 1000
	icons.append(missile_instance)
	
	var building_origin
	if player == 1:
		for i in MatchSettings.grid_data_p1:
			if building_origin != null:
				continue
			var data = MatchSettings.grid_data_p1[i]
			if str(data.action_scheduled_on) != "":
				continue
			if data.building == offensive_data.Source_building:
				building_origin = data.tile_pos
				data.action_scheduled_on = tile_pos
				var building_instance
				for b in $GridContainer/BUILDINGS.get_children():
					if b.name == str(building_origin):
						building_instance = b
				if building_instance is AnimatedSprite2D:
					building_instance.play("prep")
	elif player == 2:
		for i in MatchSettings.grid_data_p2:
			if building_origin != null:
				continue
			var data = MatchSettings.grid_data_p2[i]
			if str(data.action_scheduled_on) != "":
				continue
			if data.building == offensive_data.Source_building:
				building_origin = data.tile_pos
				data.action_scheduled_on = tile_pos
				var building_instance
				for b in $GridContainer/BUILDINGS.get_children():
					if b.name == str(building_origin):
						building_instance = b
				if building_instance is AnimatedSprite2D:
					building_instance.play("prep")
	
	if offensive_data.Instance:
		var scene = load(offensive_data.Instance)
		var instance = scene.instantiate()
		own_grid.add_child(instance)
		var global_posi = own_grid.to_global(
			own_grid.map_to_local(building_origin)
		)
		instance.position = own_grid.to_local(global_posi)
		instance.name = str(building_origin, " instance")
		instance.z_index = 1000
		
		var tween = create_tween()
		tween.tween_property(instance, "position", Vector2(global_posi.x, -2000), 3)
		tween.play()
		tween.finished.connect(destroy.bind(instance))
		sound_handler.play_sound("Launch")
	
	schedule[str(tile_pos)] = {
		"Type": "Offensive",
		"Action": offensive_data.Name,
		"tile_pos": tile_pos,
		"icon_instance": missile_instance,
		"Turns_left": offensive_data.Travel_time,
		"From_building": building_origin,
	}

func cost_calc(building):
	if str(Configs.buildings[building].ActionCost) == "Half":
		if player == 1:
			return ceili(float(MatchSettings.actionsPerTurnP2) / 2.0) + 1
		elif player == 2:
			return ceili(float(MatchSettings.actionsPerTurnP2) / 2.0) + 1
	
	var cost = Configs.buildings[building].ActionCost
	for i in $"./GridContainer/BUILDINGS".get_children():
		var data = Configs.buildings[i.get_meta("Building")]
		if data.Name == building:
			cost += Configs.buildings[building].CostIncrease
	return cost

func schedule_build(building, tile_pos):
	var build_data = Configs.buildings[building]
	if player == 1:
		if !Configs.buildable_tiles.has(MatchSettings.grid_data_p1[str(tile_pos)].tileType):
			return
		if MatchSettings.grid_data_p1[str(tile_pos)].building != "":
			return
		if MatchSettings.grid_data_p1[str(tile_pos)].scheduled == true:
			return
		if MatchSettings.grid_data_p1[str(tile_pos)].broken == true:
			return
		
		if cost_calc(build_data.Name) > MatchSettings.actionsLeftP1:
			$"../../Interactions".building = null
			$GridContainer/grid/HoverHighlight.build_mode = false
			return
		else:
			MatchSettings.actionsLeftP1 -= cost_calc(build_data.Name)
			$"../../CenterContainer/UI/PActions".text = str(MatchSettings.actionsLeftP1)
			if MatchSettings.actionsLeftP1 == 0:
				$"../../Interactions".building = null
				$GridContainer/grid/HoverHighlight.build_mode = false
				$GridContainer/grid/HoverHighlight.queue_redraw()
	elif player == 2:
		if !Configs.buildable_tiles.has(MatchSettings.grid_data_p2[str(tile_pos)].tileType):
			return
		if MatchSettings.grid_data_p2[str(tile_pos)].building != "":
			return
		if MatchSettings.grid_data_p2[str(tile_pos)].scheduled == true:
			return
		if MatchSettings.grid_data_p2[str(tile_pos)].broken == true:
			return
		if cost_calc(build_data.Name) > MatchSettings.actionsLeftP2:
			$"../../Interactions".building = null
			$GridContainer/grid/HoverHighlight.build_mode = false
			return
		else:
			MatchSettings.actionsLeftP2 -= cost_calc(build_data.Name)
			$"../../CenterContainer/UI/PActions".text = str(MatchSettings.actionsLeftP2)
			if MatchSettings.actionsLeftP2 == 0:
				$"../../Interactions".building = null
				$GridContainer/grid/HoverHighlight.build_mode = false
				$GridContainer/grid/HoverHighlight.queue_redraw()
	
	if player == 0:
		sound_handler = $"../../SoundsP1"
		sound_handler.play_sound("Hand_saw")
	if player == 1:
		sound_handler = $"../../SoundsP2"
		sound_handler.play_sound("Hand_saw")
	
	var hammer_scene = load("res://Assets/Icons/hammer.tscn")
	var hammer_instance = hammer_scene.instantiate()
	$"./GridContainer/grid".add_child(hammer_instance)
	var global_pos = $"./GridContainer/grid".to_global($"./GridContainer/grid".map_to_local(tile_pos))
	hammer_instance.global_position = global_pos
	hammer_instance.name = str(tile_pos)
	icons.append(hammer_instance)
	
	if player == 1:
		MatchSettings.grid_data_p1[str(tile_pos)].scheduled = true
	elif player == 2:
		MatchSettings.grid_data_p2[str(tile_pos)].scheduled = true
	
	schedule[str(tile_pos)] = {
		"Type": "Build",
		"Building": build_data.Name,
		"tile_pos": tile_pos,
		"icon_instance": hammer_instance,
		"Turns_left": build_data.BuildDuration
	}
