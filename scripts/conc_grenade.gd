class_name ConcGrenade
extends RigidBody3D

@export var fuse_time: float = 4.0
@export var blast_radius: float = 12.0
@export var blast_force: float = 38.0
@export var upward_bias: float = 0.55

var time_remaining: float = 0.0
var is_held: bool = true
var player_ref: Player = null

@onready var timer_label: Label3D = $TimerLabel
@onready var collision_shape: CollisionShape3D = $CollisionShape3D

func _ready() -> void:
	freeze = true
	if time_remaining <= 0.0:
		time_remaining = fuse_time

func init_primed(player: Player) -> void:
	player_ref = player
	time_remaining = fuse_time
	is_held = true
	freeze = true
	top_level = true
	if collision_shape:
		collision_shape.disabled = true
	if player_ref:
		add_collision_exception_with(player_ref)

func _physics_process(delta: float) -> void:
	time_remaining -= delta
	if timer_label:
		timer_label.text = "%.1f" % max(time_remaining, 0.0)

	if is_held and player_ref and is_instance_valid(player_ref):
		global_position = player_ref.projectile_spawn.global_position

	if time_remaining <= 0.0:
		detonate()

func throw_grenade(direction: Vector3, throw_speed: float) -> void:
	is_held = false
	freeze = false
	if collision_shape:
		collision_shape.disabled = false
	var inherit := Vector3.ZERO
	if player_ref and is_instance_valid(player_ref):
		inherit = player_ref.velocity * 0.5
	linear_velocity = (direction.normalized() * throw_speed) + inherit

func detonate() -> void:
	if player_ref and is_instance_valid(player_ref):
		var blast_origin := player_ref.global_position if is_held else global_position
		player_ref.apply_explosion_impulse(blast_origin, blast_force, blast_radius, upward_bias)
		player_ref.clear_primed_conc(self)

	queue_free()
