extends CharacterBody3D

@onready var animation: AnimationPlayer = $Cat/AnimationPlayer
@onready var Head: MeshInstance3D = $Cat/Armature/Skeleton3D/Sphere
@onready var Body: MeshInstance3D = $Cat/Armature/Skeleton3D/Cube
@onready var paw_1: MeshInstance3D = $Cat/Armature/Skeleton3D/Cube_001
@onready var paw_2: MeshInstance3D = $Cat/Armature/Skeleton3D/Cube_002
@onready var paw_3: MeshInstance3D = $Cat/Armature/Skeleton3D/Cube_003
@onready var paw_4: MeshInstance3D = $Cat/Armature/Skeleton3D/Cube_004
@onready var tail: MeshInstance3D = $Cat/Armature/Skeleton3D/Cube_005

var pet_area_entered = false
var last_mouse_pos: Vector2 = Vector2.ZERO
var body_parts: Array[MeshInstance3D] = []
var type = "None"
var cat_name = "Unnamed"

const SPEED = 2.0 
const JUMP_VELOCITY = 5.5

# --- Wandering System Variables ---
enum CatState { IDLE, WANDERING, PICKED_UP }
var current_state: CatState = CatState.IDLE

var state_timer: float = 0.0
var wander_direction: Vector3 = Vector3.ZERO

# --- Wall Evasion Variables ---
var jump_count: int = 0
var jump_cooldown: float = 0.0
var last_wall_normal: Vector3 = Vector3.ZERO

func _ready() -> void:
	$MenuCatInfo/VBoxContainer/LineEdit.grab_focus()
	body_parts = [paw_1, paw_2, paw_3, paw_4, Body, tail]
	
	var cat_types = ["Black", "Orange", "Grey", "Calico", "Tuxedo", "Ragdoll", "GreyWhite", "Tortiseshell", "White"]
	type = cat_types[randi() % cat_types.size()]
	
	_apply_cat_materials()
	pick_next_state()

func _physics_process(delta: float) -> void:
	# Decrement jump cooldown if active
	if jump_cooldown > 0.0:
		jump_cooldown -= delta

	# Add gravity
	if not is_on_floor():
		velocity += get_gravity() * delta
	else:
		# Reset jump counts if we successfully landed away from a wall
		if not is_on_wall() and jump_cooldown <= 0.0:
			jump_count = 0
			last_wall_normal = Vector3.ZERO

	# --- Handle Interaction & Pick up ---
	var is_being_held = pet_area_entered and Input.is_action_pressed("Left_Click") and Global.player_can_move

	if is_being_held:
		current_state = CatState.PICKED_UP
		animation.play("Picked Up")
		self.global_rotation = Global.player_pick_up_marker.global_rotation
		self.global_position = Global.player_pick_up_marker.global_position
		velocity = Vector3.ZERO
		jump_count = 0
	else:
		if current_state == CatState.PICKED_UP:
			current_state = CatState.IDLE
			pick_next_state()
		
		handle_wandering_logic(delta)

	move_and_slide()
	
	# --- Right Click Petting ---
	if pet_area_entered and Input.is_action_just_pressed("Right_Click"):
		show_pet_effect()

	# --- UI Button Visibility ---
	$Button.visible = pet_area_entered

	# --- Name Tag ---
	cat_name = $MenuCatInfo/VBoxContainer/LineEdit.text
	$Label3D.text = cat_name

	# --- Menu Toggle ---
	if pet_area_entered:
		if Input.is_action_just_pressed("Middle_Mouse_Button") and $MenuCatInfo.visible == false:
			Global.player_cursor.visible = false
			$MenuCatInfo.visible = true
			Global.player_can_move = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif Input.is_action_just_pressed("Middle_Mouse_Button"):
			Global.player_cursor.visible = true
			$MenuCatInfo.visible = false
			Global.player_can_move = true
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func handle_wandering_logic(delta: float) -> void:
	if $MenuCatInfo.visible:
		velocity.x = 0
		velocity.z = 0
		animation.play("Idle")
		return

	state_timer -= delta
	if state_timer <= 0.0:
		pick_next_state()

	match current_state:
		CatState.IDLE:
			velocity.x = move_toward(velocity.x, 0, SPEED)
			velocity.z = move_toward(velocity.z, 0, SPEED)
			animation.play("Idle")
			
		CatState.WANDERING:
			velocity.x = wander_direction.x * SPEED
			velocity.z = wander_direction.z * SPEED
			
			if animation.has_animation("Walk"):
				animation.play("Walk")
			else:
				animation.play("Idle")
			
			# --- Wall Detection & Smart Jumping ---
			if is_on_wall() and is_on_floor() and jump_cooldown <= 0.0:
				var wall_normal = get_wall_normal()
				
				# Check if we are still stuck at the same barrier orientation
				if last_wall_normal.dot(wall_normal) > 0.9:
					jump_count += 1
				else:
					jump_count = 1
					last_wall_normal = wall_normal
				
				if jump_count <= 3:
					# Try to clear it
					velocity.y = JUMP_VELOCITY
					jump_cooldown = 0.5 # Wait half a second before allowing another jump
				else:
					# Giving up after 3 tries: Give up on this path, reset tracking, and turn around
					jump_count = 0
					last_wall_normal = Vector3.ZERO
					current_state = CatState.IDLE
					state_timer = randf_range(1.5, 3.0) # Take a brief break
					return
			
			# --- Smooth Rotation Logic with Scale Protection ---
			if wander_direction.length_squared() > 0.001:
				var current_scale = global_transform.basis.get_scale()
				var target_basis = Basis.looking_at(wander_direction, Vector3.UP)
				var target_quaternion = target_basis.get_rotation_quaternion()
				
				var turn_speed = 6.0 
				var next_quaternion = global_transform.basis.get_rotation_quaternion().slerp(target_quaternion, turn_speed * delta)
				
				global_transform.basis = Basis(next_quaternion).scaled(current_scale)

func pick_next_state() -> void:
	if randf() > 0.5:
		current_state = CatState.IDLE
		state_timer = randf_range(2.0, 5.0)
	else:
		current_state = CatState.WANDERING
		state_timer = randf_range(3.0, 6.0)
		
		var angle = randf_range(0, 2 * PI)
		wander_direction = Vector3(cos(angle), 0, sin(angle)).normalized()

func show_pet_effect() -> void:
	$Sprite3D/AnimationPlayer.play("new_animation")

func _apply_cat_materials() -> void:
	var body_mat: Material
	var face_mat: Material
	if type == "Black":
		body_mat = preload("res://Materials/Black_cat.tres")
		face_mat = preload("res://Materials/Black_cat_face.tres")
	elif type == "Orange":
		body_mat = preload("res://Materials/Orange_cat.tres")
		face_mat = preload("res://Materials/Orange_cat_face.tres")
	elif type == "Grey":
		body_mat = preload("res://Materials/Grey_cat.tres")
		face_mat = preload("res://Materials/Grey_cat_face.tres")
	elif type == "Calico":
		body_mat = preload("res://Materials/Calico_cat.tres")
		face_mat = preload("res://Materials/Calico_cat_face.tres")
	elif type == "Tuxedo":
		body_mat = preload("res://Materials/Tuxedo_cat.tres")
		face_mat = preload("res://Materials/Tuxedo_cat_face.tres")
	elif type == "Ragdoll":
		body_mat = preload("res://Materials/Ragdoll_cat.tres")
		face_mat = preload("res://Materials/Ragdoll_cat_face.tres")
	elif type == "GreyWhite":
		body_mat = preload("res://Materials/GreyWhite_cat.tres")
		face_mat = preload("res://Materials/GreyWhite_cat_face.tres")
	elif type == "Tortiseshell":
		body_mat = preload("res://Materials/Tortiseshell_cat.tres")
		face_mat = preload("res://Materials/Tortiseshell_cat_face.tres")
	elif type == "White":
		body_mat = preload("res://Materials/White_cat.tres")
		face_mat = preload("res://Materials/White_cat_face.tres")
	for part in body_parts:
		part.material_override = body_mat
	Head.material_override = face_mat

func _on_area_3d_area_entered(area: Area3D) -> void:
	pet_area_entered = true

func _on_area_3d_area_exited(area: Area3D) -> void:
	pet_area_entered = false

func _on_button_pressed() -> void:
	if $MenuCatInfo.visible == false:
		Global.player_can_move = false
		$Button.visible = true
		$MenuCatInfo.visible = true
	else:
		$Button.visible = false
		Global.player_can_move = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		$MenuCatInfo.visible = false


func _on_area_3d_2_area_entered(area: Area3D) -> void:
	self.position = Vector3(0.0, 30.0, 0.0)
