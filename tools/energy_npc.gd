extends StaticBody3D
# A stand-in civilian for energy_check.gd.
var alive := true
var hurt := 0

func civilian_hurt(amount: int, _origin: Vector3, _head := false) -> void:
	hurt += amount
