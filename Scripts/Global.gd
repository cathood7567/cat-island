extends Node

# --- Game State Variables ---
var Weather = "Sunny"
var season = "Spring"
var Time_Of_Day = "Morning"
var current_hour = 0
var current_minute = 0
var player_cursor = null
var player_can_move = true
var player_pick_up_marker = null

# --- Weather API Configuration ---
# You can change these coordinates to target any specific city
const LAT: String = "39.14"
const LON: String = "-77.71"
const WEATHER_URL: String = "https://api.open-meteo.com/v1/forecast?latitude=" + LAT + "&longitude=" + LON + "&current=weather_code"

# Remove or replace the @onready line with this:
var weather_http_request: HTTPRequest

func _ready() -> void:
	# 1. Create the HTTPRequest node dynamically
	weather_http_request = HTTPRequest.new()
	
	# 2. Add it into the scene tree as a child of this node
	add_child(weather_http_request)
	
	# 3. Safe to connect the signal now!
	weather_http_request.request_completed.connect(_on_weather_request_completed)
	
	# Initial updates
	update_game_time()
	fetch_real_weather()

func _process(_delta: float) -> void:
	# Keep time updated every frame
	update_game_time()

func update_game_time() -> void:
	var dict = Time.get_datetime_dict_from_system()
	var hour = dict.hour
	var minute = dict.minute
	var month = dict.month

	current_hour = hour
	current_minute = minute

	# Update Season based on month
	if month >= 3 and month <= 5:
		season = "Spring"
	elif month >= 6 and month <= 8:
		season = "Summer"
	elif month >= 9 and month <= 11:
		season = "Fall"
	elif month == 12 or month == 1 or month == 2:
		season = "Winter"

	# Update Time_Of_Day
	if hour >= 6 and hour < 12:
		Time_Of_Day = "Morning"
	elif hour >= 12 and hour < 17:
		Time_Of_Day = "Afternoon"
	elif hour >= 17 and hour < 19:
		Time_Of_Day = "Evening"
	elif hour >= 19 or hour < 6:
		Time_Of_Day = "Night"

func get_time_with_ampm() -> String:
	var hour = current_hour
	var ampm = "AM"

	if hour >= 12:
		ampm = "PM"
		if hour > 12:
			hour = hour - 12
	elif hour == 0:
		hour = 12

	return "Time: %02d:%02d %s" % [hour, current_minute, ampm]

# --- Real Weather Integration ---

func fetch_real_weather() -> void:
	var error = weather_http_request.request(WEATHER_URL)
	if error != OK:
		print("An error occurred while initiating the weather HTTP request.")

func _on_weather_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		print("Failed to fetch weather data. Status code: ", response_code)
		return

	# Parse the JSON response
	var json = JSON.new()
	var parse_err = json.parse(body.get_string_from_utf8())
	
	if parse_err == OK:
		var response = json.get_data()
		if response.has("current") and response["current"].has("weather_code"):
			var code = response["current"]["weather_code"]
			interpret_weather_code(code)
	else:
		print("Failed to parse weather JSON response.")

func interpret_weather_code(code: int) -> void:
	# Open-Meteo uses WMO Weather Interpretation Codes
	# https://open-meteo.com/en/docs
	match code:
		0:
			Weather = "Sunny" # Clear sky
		1, 2, 3:
			Weather = "Cloudy" # Mainly clear, partly cloudy, and overcast
		45, 48:
			Weather = "Foggy" # Fog and depositing rime fog
		51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82:
			Weather = "Rainy" # Drizzle, Rain, and Rain showers
		71, 73, 75, 77, 85, 86:
			Weather = "Snowy" # Snow fall and Snow showers
		95, 96, 99:
			Weather = "Thunderstorm" # Thunderstorm slight/moderate/hail
		_:
			Weather = "Sunny" # Default fallback
			
	print("Weather updated to: ", Weather)
