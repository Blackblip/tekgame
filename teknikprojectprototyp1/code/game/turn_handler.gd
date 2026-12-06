
extends Node
class_name TurnHandler

@onready var UI = $"../CenterContainer/UI"
@onready var endButton = $"../CenterContainer/UI/EndTurn"
@onready var startButton = $"../CenterContainer/UI/StartTurn"
@onready var turnsLeftUI = $"../CenterContainer/UI/TurnsLeft"
@onready var actionsUI = $"../CenterContainer/UI/PActions"

# These are assigned when the grids have actually spawned.
var p1Node: Node2D
var player1Name: Label
var p2Node: Node2D
var player2Name: Label

var p1Grid: TileMapLayer
var p2Grid: TileMapLayer

@onready var templateID = $TileIDS/TemplateID
@onready var tileIDS = $TileIDS

enum Turn { PLAYER1, PLAYER2 }

var current_turn: Turn = Turn.PLAYER1
var isPrep: bool = true
var turns_left: int = 0

signal turn_changed(new_turn)

var gameGoing: bool = false
var loop_count: int = 1
var starting_game: bool = false
var game_ended: bool = false


# --------------------------------------------------
# WAIT FOR GRIDS
# --------------------------------------------------

func _wait_for_grids() -> bool:

	for attempt in range(600):

		p1Node = get_node_or_null("P1G") as Node2D
		p2Node = get_node_or_null("P2G") as Node2D

		if is_instance_valid(p1Node):

			player1Name = p1Node.get_node_or_null("pName") as Label

			p1Grid = p1Node.get_node_or_null(
				"GridContainer/grid"
			) as TileMapLayer

		if is_instance_valid(p2Node):

			player2Name = p2Node.get_node_or_null("pName") as Label

			p2Grid = p2Node.get_node_or_null(
				"GridContainer/grid"
			) as TileMapLayer

		if is_instance_valid(p1Grid) and is_instance_valid(p2Grid):

			print("Both grids successfully loaded.")
			return true

		await get_tree().process_frame

	push_error(
		"TurnHandler: Timed out waiting for P1G and P2G grids. "
		+ "Check their node paths and spawning code."
	)

	return false


# --------------------------------------------------
# PREPARE GRID DATA
# --------------------------------------------------

func prepare_grid_data():

	if not is_instance_valid(p1Grid) or not is_instance_valid(p2Grid):

		push_error("Cannot prepare grid data: grids are not ready.")
		return

	MatchSettings.grid_data_p1.clear()
	MatchSettings.grid_data_p2.clear()

	MatchSettings.grid_data_p1_p2_perspective.clear()
	MatchSettings.grid_data_p2_p1_perspective.clear()

	for cell in p1Grid.get_used_cells():

		var tile_data = p1Grid.get_cell_tile_data(cell)

		if tile_data == null:
			continue

		var tile_type = tile_data.get_custom_data("tileType")

		MatchSettings.grid_data_p1[str(cell)] = {
			"building": "",
			"connectedBuildings": {},
			"tileType": tile_type,
			"tile_pos": cell,
			"tile_id": str(cell.x) + "_" + str(cell.y),
			"scheduled": false,
			"broken": false,
			"protected": {
				"isProtected": false,
				"protectedFor": 0,
			},
			"action_scheduled_on": "",
		}

		MatchSettings.grid_data_p1_p2_perspective[str(cell)] = {
			"hidden": true,
			"building": false,
			"tile_pos": cell,
			"marked": "",
		}

		_add_tile_id(
			p1Grid,
			cell,
			MatchSettings.grid_data_p1[str(cell)].tile_id
		)

	for cell in p2Grid.get_used_cells():

		var tile_data = p2Grid.get_cell_tile_data(cell)

		if tile_data == null:
			continue

		var tile_type = tile_data.get_custom_data("tileType")

		MatchSettings.grid_data_p2[str(cell)] = {
			"building": "",
			"connectedBuildings": {},
			"tileType": tile_type,
			"tile_pos": cell,
			"tile_id": str(cell.x) + "_" + str(cell.y),
			"scheduled": false,
			"broken": false,
			"protected": {
				"isProtected": false,
				"protectedFor": 0,
			},
			"action_scheduled_on": "",
		}

		MatchSettings.grid_data_p2_p1_perspective[str(cell)] = {
			"hidden": true,
			"building": false,
			"tile_pos": cell,
			"marked": "",
		}

		_add_tile_id(
			p2Grid,
			cell,
			MatchSettings.grid_data_p2[str(cell)].tile_id
		)


func _add_tile_id(source_grid: TileMapLayer, cell: Vector2i, tile_id: String):

	var tile_id_label = templateID.duplicate()

	tileIDS.add_child(tile_id_label)

	var global_pos = source_grid.to_global(
		source_grid.map_to_local(cell)
	)

	var local_pos = (
		tileIDS.get_global_transform_with_canvas().affine_inverse()
		* global_pos
	)

	tile_id_label.position = local_pos - tile_id_label.size / 2.0
	tile_id_label.visible = true
	tile_id_label.text = tile_id


# --------------------------------------------------
# NORMAL GRID VISUALS
# --------------------------------------------------

func update_grid_visuals():

	if not is_instance_valid(p1Grid) or not is_instance_valid(p2Grid):

		push_error("Cannot update grid visuals: grids are not ready.")
		return

	p1Grid.visible = true
	p2Grid.visible = true

	for icon in $P2G/GridContainer/IconsTile.get_children():
		icon.queue_free()

	for icon in $P1G/GridContainer/IconsTile.get_children():
		icon.queue_free()

	if current_turn == Turn.PLAYER1:

		# Player 1's own grid.
		for cell in p1Grid.get_used_cells():

			var tile_type = MatchSettings.grid_data_p1[str(cell)].tileType

			if Configs.tile_types.has(tile_type):

				var tile = Configs.tile_types[tile_type]
				p1Grid.set_cell(cell, tile[0], tile[1])

			if MatchSettings.grid_data_p1[str(cell)].get("broken", false):
				_spawn_ruin($P1G/GridContainer/IconsTile, p1Grid, cell)

		# Player 2's visible grid from Player 1's perspective.
		for cell in p2Grid.get_used_cells():

			var perspective = MatchSettings.grid_data_p2_p1_perspective[str(cell)]

			if perspective.building:

				$P2G/GridContainer/BUILDINGS.spawn_building(
					MatchSettings.grid_data_p2[str(cell)]
				)

			if perspective.marked == "correct":

				var hit_tile = Configs.tile_types["HitMark"]
				p2Grid.set_cell(cell, hit_tile[0], hit_tile[1])

			elif perspective.marked == "incorrect":

				var fail_tile = Configs.tile_types["FailMark"]
				p2Grid.set_cell(cell, fail_tile[0], fail_tile[1])

			elif perspective.hidden:

				p2Grid.set_cell(cell, 4, Vector2i(0, 0))

			else:

				var tile_type = MatchSettings.grid_data_p2[str(cell)].tileType

				if Configs.tile_types.has(tile_type):

					var tile = Configs.tile_types[tile_type]
					p2Grid.set_cell(cell, tile[0], tile[1])

	else:

		# Player 2's own grid.
		for cell in p2Grid.get_used_cells():

			var tile_type = MatchSettings.grid_data_p2[str(cell)].tileType

			if Configs.tile_types.has(tile_type):

				var tile = Configs.tile_types[tile_type]
				p2Grid.set_cell(cell, tile[0], tile[1])

			if MatchSettings.grid_data_p2[str(cell)].get("broken", false):
				_spawn_ruin($P2G/GridContainer/IconsTile, p2Grid, cell)

		# Player 1's visible grid from Player 2's perspective.
		for cell in p1Grid.get_used_cells():

			var perspective = MatchSettings.grid_data_p1_p2_perspective[str(cell)]

			if perspective.building:

				$P1G/GridContainer/BUILDINGS.spawn_building(
					MatchSettings.grid_data_p1[str(cell)]
				)

			if perspective.marked == "correct":

				var hit_tile = Configs.tile_types["HitMark"]
				p1Grid.set_cell(cell, hit_tile[0], hit_tile[1])

			elif perspective.marked == "incorrect":

				var fail_tile = Configs.tile_types["FailMark"]
				p1Grid.set_cell(cell, fail_tile[0], fail_tile[1])

			elif perspective.hidden:

				p1Grid.set_cell(cell, 4, Vector2i(0, 0))

			else:

				var tile_type = MatchSettings.grid_data_p1[str(cell)].tileType

				if Configs.tile_types.has(tile_type):

					var tile = Configs.tile_types[tile_type]
					p1Grid.set_cell(cell, tile[0], tile[1])


# --------------------------------------------------
# FINAL GRID DISPLAY
# --------------------------------------------------

func _show_final_grids():

	if not is_instance_valid(p1Grid) or not is_instance_valid(p2Grid):

		push_error("Cannot show final grids: grids are not ready.")
		return

	# Make both player grids visible.
	p1Node.visible = true
	p2Node.visible = true

	p1Grid.visible = true
	p2Grid.visible = true

	# Clear previous building visuals.
	for building in $P1G/GridContainer/BUILDINGS.get_children():
		building.queue_free()

	for building in $P2G/GridContainer/BUILDINGS.get_children():
		building.queue_free()

	# Clear previous tile icons.
	for icon in $P1G/GridContainer/IconsTile.get_children():
		icon.queue_free()

	for icon in $P2G/GridContainer/IconsTile.get_children():
		icon.queue_free()

	# Reveal Player 1's entire grid.
	for cell in p1Grid.get_used_cells():

		var key = str(cell)
		var data = MatchSettings.grid_data_p1.get(key)

		if data == null:
			continue

		# Restore original terrain.
		var tile_type = data.get("tileType", "")

		if Configs.tile_types.has(tile_type):

			var tile = Configs.tile_types[tile_type]
			p1Grid.set_cell(cell, tile[0], tile[1])

		# Show every building.
		if data.get("building", "") != "":

			$P1G/GridContainer/BUILDINGS.spawn_building(data)

		# Show ruins.
		if data.get("broken", false):

			_spawn_ruin(
				$P1G/GridContainer/IconsTile,
				p1Grid,
				cell
			)

	# Reveal Player 2's entire grid.
	for cell in p2Grid.get_used_cells():

		var key = str(cell)
		var data = MatchSettings.grid_data_p2.get(key)

		if data == null:
			continue

		# Restore original terrain.
		var tile_type = data.get("tileType", "")

		if Configs.tile_types.has(tile_type):

			var tile = Configs.tile_types[tile_type]
			p2Grid.set_cell(cell, tile[0], tile[1])

		# Show every building.
		if data.get("building", "") != "":

			$P2G/GridContainer/BUILDINGS.spawn_building(data)

		# Show ruins.
		if data.get("broken", false):

			_spawn_ruin(
				$P2G/GridContainer/IconsTile,
				p2Grid,
				cell
			)


# --------------------------------------------------
# RUIN VISUALS
# --------------------------------------------------

func _spawn_ruin(folder: Node, grid: TileMapLayer, cell: Vector2i):

	var ruin_scene = load("res://Assets/Icons/ruin.tscn")

	if ruin_scene == null:

		push_error("Could not load res://Assets/Icons/ruin.tscn")
		return

	var ruin_instance = ruin_scene.instantiate()

	folder.add_child(ruin_instance)

	ruin_instance.global_position = grid.to_global(
		grid.map_to_local(cell)
	)

	ruin_instance.name = str(cell)


# --------------------------------------------------
# INITIALIZATION
# --------------------------------------------------

func _ready():

	tileIDS.visible = false

	UI.visible = false
	endButton.visible = false
	startButton.visible = false

	MatchSettings.actionsPerTurnP1 = MatchSettings.starting_actions
	MatchSettings.actionsPerTurnP2 = MatchSettings.starting_actions

	turns_left = MatchSettings.total_turns
	turnsLeftUI.text = str(turns_left)

	startButton.pressed.connect(_start_turn_pressed)
	endButton.pressed.connect(_end_turn_pressed)


# --------------------------------------------------
# START GAME
# --------------------------------------------------

func _start_game():

	if gameGoing or starting_game:
		return

	starting_game = true
	game_ended = false

	# Wait until both grids have actually spawned.
	var grids_loaded = await _wait_for_grids()

	if not grids_loaded:

		starting_game = false
		return

	# Set player names only after their nodes exist.
	if is_instance_valid(player1Name):
		player1Name.text = str(MatchSettings.p1_name)

	if is_instance_valid(player2Name):
		player2Name.text = str(MatchSettings.p2_name)

	prepare_grid_data()

	p1Node.visible = true
	p2Node.visible = true

	p1Grid.visible = true
	p2Grid.visible = true

	UI.visible = true

	gameGoing = true
	isPrep = true

	starting_game = false

	prepare_turn()


# --------------------------------------------------
# BUTTONS
# --------------------------------------------------

func _start_turn_pressed():

	start_turn()


func game_end():

	if game_ended:
		return

	game_ended = true
	gameGoing = false
	isPrep = true

	# Stop normal turn interaction.
	$"../Interactions".showorhide(false)

	startButton.visible = false
	endButton.visible = false

	# Reveal both complete grids.
	_show_final_grids()

	# Display final scores.
	var p1Score = MatchSettings.scoreP1
	var p2Score = MatchSettings.scoreP2

	var scoreUIp1 = $P1G/pScore
	var scoreUIp2 = $P2G/pScore

	scoreUIp1.visible = true
	scoreUIp2.visible = true

	scoreUIp1.text = str(p1Score)
	scoreUIp2.text = str(p2Score)

	if p1Score > p2Score:

		print("p1 wins")

	elif p2Score > p1Score:

		print("p2 wins")

	else:

		print("draw")


func _end_turn_pressed():

	if game_ended:
		return

	if turns_left >= 1:
		next_turn()

	if turns_left <= 0:
		game_end()


# --------------------------------------------------
# PREPARATION PHASE
# --------------------------------------------------

func prepare_turn():

	if not gameGoing:
		return

	$"../Interactions".showorhide(false)

	isPrep = true

	# Hide and pause player-owned temporary visuals.
	turn_changed.emit("Prep")

	for cell in p2Grid.get_used_cells():
		p2Grid.set_cell(cell, 4, Vector2i(0, 0))

	for cell in p1Grid.get_used_cells():
		p1Grid.set_cell(cell, 4, Vector2i(0, 0))

	actionsUI.text = "?"

	startButton.visible = true
	endButton.visible = false


# --------------------------------------------------
# NEXT TURN
# --------------------------------------------------

func next_turn():

	if not gameGoing:
		return

	loop_count += 1

	if loop_count >= 3:

		$P1G.perform_scheduled_actions()
		$P2G.perform_scheduled_actions()

		turns_left = max(turns_left - 1, 0)

		MatchSettings.turns_left = turns_left

		loop_count = 1

	turnsLeftUI.text = str(turns_left)

	match current_turn:

		Turn.PLAYER1:
			current_turn = Turn.PLAYER2

		Turn.PLAYER2:
			current_turn = Turn.PLAYER1

	prepare_turn()


# --------------------------------------------------
# START ACTIVE TURN
# --------------------------------------------------

func start_turn():

	if not gameGoing:
		return

	if not is_instance_valid(p1Grid) or not is_instance_valid(p2Grid):

		push_error("Cannot start turn: grids are not ready.")
		return

	isPrep = false

	# Tell action handlers which player's visuals should be active.
	turn_changed.emit(current_turn)

	$P1G.queue_redraw()
	$P2G.queue_redraw()

	$"../Interactions".update_scroll(null)
	$"../Interactions".showorhide(true)
	$"../Interactions"._return_to_main()

	match current_turn:

		Turn.PLAYER1:

			MatchSettings.actionsLeftP1 = MatchSettings.actionsPerTurnP1
			actionsUI.text = str(MatchSettings.actionsLeftP1)

			endButton.visible = true
			startButton.visible = false

			update_grid_visuals()

		Turn.PLAYER2:

			MatchSettings.actionsLeftP2 = MatchSettings.actionsPerTurnP2
			actionsUI.text = str(MatchSettings.actionsLeftP2)

			startButton.visible = false
			endButton.visible = true

			update_grid_visuals()
