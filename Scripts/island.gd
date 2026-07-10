extends Node3D


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if Global.Time_Of_Day == "Morning":
		$DirectionalLight3D.light_energy = 1.8
		$DirectionalLight3D.light_color = "ffffe5"
	elif Global.Time_Of_Day == "Afternoon":
		$DirectionalLight3D.light_energy = 2.5
		$DirectionalLight3D.light_color = "ffffff"
	elif Global.Time_Of_Day == "Evening":
		$DirectionalLight3D.light_energy = 2.0
		$DirectionalLight3D.light_color = "ff8a00"
	elif Global.Time_Of_Day == "Night":
		$DirectionalLight3D.light_energy = 1.0
		$DirectionalLight3D.light_color = "0b0c0a"

	if Global.season == "Spring":
		$Island/Cube.material_override = preload("res://Materials/SpringGrass.tres")
	elif Global.season == "Summer":
		$Island/Cube.material_override = preload("res://Materials/SummerGrass.tres")
	elif Global.season == "Fall":
		$Island/Cube.material_override = preload("res://Materials/FallGrass.tres")
	elif Global.season == "Winter":
		$Island/Cube.material_override = preload("res://Materials/WinterGrass.tres")

	if Global.Weather == "Sunny":
		$WorldEnvironment.environment = preload("res://Enviroments/Sunny.tres")
	elif Global.Weather == "Cloudy":
		$WorldEnvironment.environment = preload("res://Enviroments/Cloudy.tres")
	elif Global.Weather == "Foggy":
		$WorldEnvironment.environment = preload("res://Enviroments/Foggy.tres")
