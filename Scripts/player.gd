extends CharacterBody3D

@onready var camera_3d: Camera3D = $Camera3D

var SPEED = null
const JUMP_VELOCITY = 5.2
const MOUSE_SENSITIVITY = 0.004
const WALK_SPEED = 5.0
const SPRINT_SPEED = 8.0

# --- Controller Camera Settings ---
const CONTROLLER_SENSITIVITY = 4.5 # Adjust this to change look speed
var camera_x_rotation = 0.0

func _ready() -> void:
	Global.weather_http_request = $"../WeatherHTTPRequest"
	Global.player_cursor = $CanvasLayer/Control/Cursor
	Global.player_pick_up_marker = $Node3D
	Engine.max_fps = 60
	SPEED = WALK_SPEED
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
	# Add gravity
	if not is_on_floor():
		velocity += get_gravity() * delta
	
	# Handle jump
	if Input.is_action_just_pressed("Jump") and is_on_floor() and Global.player_can_move:
		velocity.y = JUMP_VELOCITY
	
	# Get movement input
	var input_dir := Input.get_vector("Move_Left", "Move_Right", "Move_Forward", "Move_Backward")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	
	if direction and Global.player_can_move:
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.z = move_toward(velocity.z, 0, SPEED)
	
	move_and_slide()

	if Input.is_action_pressed("Sprint"):
		SPEED = SPRINT_SPEED
	else:
		SPEED = WALK_SPEED

	# --- Handle Controller Camera Look ---
	handle_controller_look(delta)

func _input(event: InputEvent) -> void:
	# Handle mouse look
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mouse_event = event as InputEventMouseMotion
		
		# Rotate player horizontally
		rotate_y(-mouse_event.relative.x * MOUSE_SENSITIVITY)
		
		# Rotate camera vertically (clamped)
		camera_x_rotation -= mouse_event.relative.y * MOUSE_SENSITIVITY
		camera_x_rotation = clamp(camera_x_rotation, -PI/2, PI/2)
		camera_3d.rotation.x = camera_x_rotation

func handle_controller_look(delta: float) -> void:
	# Get vector from the right analog stick
	# Ensure "Look_Left", "Look_Right", "Look_Up", "Look_Down" are mapped in your Project Settings -> Input Map
	var look_dir := Input.get_vector("Look_Left", "Look_Right", "Look_Up", "Look_Down")
	
	if look_dir.length() > 0.0:
		# Rotate player horizontally
		rotate_y(-look_dir.x * CONTROLLER_SENSITIVITY * delta)
		
		# Rotate camera vertically (clamped)
		camera_x_rotation -= look_dir.y * CONTROLLER_SENSITIVITY * delta
		camera_x_rotation = clamp(camera_x_rotation, -PI/2, PI/2)
		camera_3d.rotation.x = camera_x_rotation

func _on_area_3d_area_entered(area: Area3D) -> void:
	$CanvasLayer/Control/Cursor.scale.y = 0.7
	$CanvasLayer/Control/Cursor.scale.x = 0.7
	$CanvasLayer/Control/Cursor.position = Vector2(21.0, 38.0)
	$CanvasLayer/Control/Cursor.texture = preload("res://Textures/HandCursor.png")

func _on_area_3d_area_exited(area: Area3D) -> void:
	$CanvasLayer/Control/Cursor.scale.x = 0.3
	$CanvasLayer/Control/Cursor.scale.y = 0.3
	$CanvasLayer/Control/Cursor.position = Vector2(21.0, 45.0)
	$CanvasLayer/Control/Cursor.texture = preload("res://Textures/Cursor.png")
