extends RefCounted

const Visual = preload("res://vehicles/fleet_visual.gd")
var pivots: Array[Node3D] = []
var flap: Node3D
var spin := 0.0

func _init(parent: Node3D, entry: Dictionary) -> void:
	var model := Visual.build(parent, entry.paint, entry.variant)
	for id in FormulaGTVehicle.WHEEL_IDS:
		pivots.append(model.get_node(id))
	flap = model.get_node("RearFlap")

# Kinematic AI uses distance. The player supplies the four integrated angles.
func present(distance_m: float, steer_rad: float, drs: bool, wheels: Array = []) -> void:
	spin = fposmod(spin - distance_m / Visual.RADIUS, TAU)
	for i in range(4):
		var yaw := -steer_rad if i < 2 else 0.0
		pivots[i].basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, spin if wheels.is_empty() else -float(wheels[i].angle))
	flap.rotation.x = -0.42 if drs else 0.0
