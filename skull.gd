class_name Skull
extends Node3D
# THE SKULL. Three headshot kills in a row grant it; it floats over whoever
# holds it, drops where they fall, and can be claimed off the ground. While it
# is held, that fighter's headshots bite half again as hard — but everyone can
# see the skull, and the extra frag for dropping them is the hunt.

const CARRY_HEIGHT := 2.45
const CLAIM_RANGE := 1.7

var game
var holder := 0
var drop_at := Vector3.INF      # where it lies when no one holds it
var drop_cooldown := 0.0        # nobody picks it up in the first moments of a drop
var spin := 0.0
var piece: Node3D

func _ready() -> void:
	piece = Node3D.new()
	add_child(piece)
	var dome := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.16
	ball.height = 0.32
	dome.mesh = ball
	dome.position.y = 0.04
	piece.add_child(dome)
	var bone := StandardMaterial3D.new()
	bone.albedo_color = Color(0.92, 0.9, 0.82)
	bone.roughness = 0.55
	dome.material_override = bone
	var jaw := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.16, 0.09, 0.13)
	jaw.mesh = box
	jaw.position = Vector3(0, -0.14, 0.0)
	jaw.material_override = bone
	piece.add_child(jaw)
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var socket := SphereMesh.new()
		socket.radius = 0.045
		socket.height = 0.09
		eye.mesh = socket
		eye.position = Vector3(0.065 * side, 0.06, -0.12)
		var coal := StandardMaterial3D.new()
		coal.albedo_color = Color(0.02, 0.01, 0.02)
		coal.emission_enabled = true
		coal.emission = Color(1.0, 0.2, 0.1)
		coal.emission_energy_multiplier = 2.0
		eye.material_override = coal
		piece.add_child(eye)
	# A sickly glow so the holder is found in a crowd.
	var halo := OmniLight3D.new()
	halo.light_color = Color(1.0, 0.55, 0.25)
	halo.light_energy = 1.2
	halo.omni_range = 5.0
	add_child(halo)

func _process(delta: float) -> void:
	if piece == null:
		return
	spin += delta * 2.2
	piece.rotation.y = spin
	if holder != 0:
		var body = game.mp.body_of(holder)
		if body and body.position.y > game.mp.GONE.y * 0.5:
			global_position = body.global_position + Vector3.UP * (CARRY_HEIGHT * clampf(1.0, 1.0, 1.0))
			visible = true
		else:
			visible = false
	elif drop_at != Vector3.INF:
		global_position = drop_at + Vector3(0, 0.9 + sin(spin * 2.0) * 0.12, 0)
		visible = true
	else:
		visible = false

# Polled by game.gd: a fallen skull is claimed by the next body over it.
func tick_claim(delta: float) -> void:
	drop_cooldown = maxf(0.0, drop_cooldown - delta)
	if holder != 0 or drop_at == Vector3.INF or drop_cooldown > 0.0:
		return
	for id in game.mp.fighters():
		var body = game.mp.body_of(id)
		if body and body.global_position.distance_to(drop_at) < CLAIM_RANGE:
			game.claim_skull(id, true)
			return
