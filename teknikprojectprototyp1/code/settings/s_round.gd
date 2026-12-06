
extends Button

@export var focus_target: Marker2D
@export var zoom_amount: float = 4.0
@export var animation_duration: float = 1.5

var transitioning := false

func _ready() -> void:
	grab_focus()
	pressed.connect(_button_pressed)


func _button_pressed() -> void:
	if transitioning:
		return

	transitioning = true
	disabled = true

	visible = false
	$"../BLACK".visible = true

	var camera: Camera2D = get_viewport().get_camera_2d()

	if camera == null or focus_target == null:
		push_error("Camera2D or TVFocus marker is missing!")
		return

	# Disable camera movement effects
	camera.position_smoothing_enabled = false
	camera.drag_horizontal_enabled = false
	camera.drag_vertical_enabled = false
	camera.offset = Vector2.ZERO
	camera.rotation = 0.0
	camera.reset_smoothing()

	# Smooth, stable zoom
	var tween = create_tween()
	tween.set_parallel(true)

	tween.tween_property(
		camera,
		"global_position",
		focus_target.global_position,
		animation_duration
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(
		camera,
		"zoom",
		Vector2.ONE * zoom_amount,
		animation_duration
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

	await tween.finished

	get_tree().change_scene_to_file("res://scenes/game.tscn")
