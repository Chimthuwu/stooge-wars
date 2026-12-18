extends SceneTree
const Day = preload("res://dustbowl_sky.gd")
func _initialize() -> void:
 var day = Day.new()
 var a = day.look_at_time(0.0)
 var b = day.look_at_time(1200.0)
 assert(a.sun == b.sun)
 assert(day.look_at_time(1200.0 * 250.0 / 420.0).night == 1.0)
 assert(day.look_at_time(1200.0 * 125.0 / 420.0).night == 0.5)
 day.cycle_seconds = 600.0
 assert(day.look_at_time(600.0 * 250.0 / 420.0).night == 1.0)
 day.free()
 print("RESULT dustbowl_clock passed=4 failed=0")
 quit()
