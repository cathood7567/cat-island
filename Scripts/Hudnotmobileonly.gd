extends Control


func _process(delta: float) -> void:
	$VBoxContainer/Label.text = Global.get_time_with_ampm()
	
	$VBoxContainer/Label2.text = "Season: %s" %Global.season
	
	$VBoxContainer/Label3.text = "Weather: %s" %Global.Weather
