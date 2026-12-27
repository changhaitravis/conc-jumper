class_name ConcGrenade
extends RigidBody3D

@export var fuse_time: float = 4.0
@export var blast_radius: float = 12.0
@export var blast_force: float = 38.0
@export var upward_bias: float = 0.55

const BEEP_THRESHOLDS: Array[float] = [3.0, 2.0, 1.0, 0.5]
const BEEP_FREQUENCIES: Array[float] = [660.0, 820.0, 1020.0, 1320.0]
const AUDIO_SAMPLE_RATE: int = 22050

var time_remaining: float
var is_held: bool = true
var player_ref: Player = null
var _beep_player: AudioStreamPlayer3D = null
var _next_beep_index: int = 0

@onready var timer_label: Label3D = $TimerLabel
@onready var collision_shape: CollisionShape3D = $CollisionShape3D

func _ready() -> void:
	freeze = true
	_beep_player = AudioStreamPlayer3D.new()
	_beep_player.unit_size = 6.0
	_beep_player.max_distance = 40.0
	_beep_player.volume_db = -4.0
	add_child(_beep_player)

func init_primed(player: Player) -> void:
	player_ref = player
	time_remaining = fuse_time
	is_held = true
	freeze = true
	top_level = true
	_next_beep_index = 0
	if collision_shape:
		collision_shape.disabled = true
	if player_ref:
		add_collision_exception_with(player_ref)

func _physics_process(delta: float) -> void:
	time_remaining -= delta
	if timer_label:
		timer_label.text = "%.1f" % maxf(time_remaining, 0.0)

	if is_held and player_ref and is_instance_valid(player_ref):
		global_position = player_ref.projectile_spawn.global_position

	if time_remaining > 0.0 and _next_beep_index < BEEP_THRESHOLDS.size() and time_remaining <= BEEP_THRESHOLDS[_next_beep_index]:
		_play_beep(BEEP_FREQUENCIES[_next_beep_index])
		_next_beep_index += 1

	if time_remaining <= 0.0:
		detonate()

func throw_grenade(direction: Vector3, throw_speed: float) -> void:
	is_held = false
	freeze = false
	if collision_shape:
		collision_shape.disabled = false
	var inherit: Vector3 = Vector3.ZERO
	if player_ref and is_instance_valid(player_ref):
		inherit = player_ref.velocity * 0.5
	linear_velocity = (direction * throw_speed) + inherit

func detonate() -> void:
	var blast_origin: Vector3 = global_position
	if player_ref and is_instance_valid(player_ref):
		blast_origin = player_ref.global_position if is_held else global_position
		player_ref.apply_explosion_impulse(blast_origin, blast_force, blast_radius, upward_bias, true)
		player_ref.clear_primed_conc(self)

	_play_detonation_sound(blast_origin)
	queue_free()

func _play_beep(frequency: float) -> void:
	if _beep_player == null:
		return
	_beep_player.stream = _create_tone_wav(frequency, 0.09, 0.32)
	_beep_player.play()

func _play_detonation_sound(origin: Vector3) -> void:
	var parent: Node = get_tree().current_scene
	if parent == null:
		parent = get_tree().root
	var one_shot: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	one_shot.stream = _create_detonation_wav(0.28, 0.55)
	one_shot.unit_size = 10.0
	one_shot.max_distance = 60.0
	one_shot.volume_db = 0.0
	parent.add_child(one_shot)
	one_shot.global_position = origin
	one_shot.finished.connect(one_shot.queue_free)
	one_shot.play()

func _create_tone_wav(frequency: float, duration: float, volume: float) -> AudioStreamWAV:
	var sample_count: int = int(AUDIO_SAMPLE_RATE * duration)
	var data: PackedByteArray = PackedByteArray()
	data.resize(sample_count * 2)
	var inv_count: float = 1.0 / float(max(sample_count, 1))
	for i: int in range(sample_count):
		var t: float = float(i) / float(AUDIO_SAMPLE_RATE)
		var attack: float = clampf(t / 0.005, 0.0, 1.0)
		var decay: float = 1.0 - float(i) * inv_count
		var sample: float = sin(TAU * frequency * t) * attack * decay * volume
		var pcm: int = clampi(int(sample * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, pcm)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = AUDIO_SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

func _create_detonation_wav(duration: float, volume: float) -> AudioStreamWAV:
	var sample_count: int = int(AUDIO_SAMPLE_RATE * duration)
	var data: PackedByteArray = PackedByteArray()
	data.resize(sample_count * 2)
	var phase: float = 0.0
	var inv_count: float = 1.0 / float(max(sample_count, 1))
	for i: int in range(sample_count):
		var progress: float = float(i) * inv_count
		var freq: float = lerpf(220.0, 55.0, progress)
		phase += TAU * freq / float(AUDIO_SAMPLE_RATE)
		var env: float = pow(1.0 - progress, 1.6)
		var body: float = sin(phase) * 0.65
		var pop: float = randf_range(-1.0, 1.0) * 0.35 * pow(1.0 - progress, 2.5)
		var sample: float = (body + pop) * env * volume
		var pcm: int = clampi(int(sample * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, pcm)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = AUDIO_SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
