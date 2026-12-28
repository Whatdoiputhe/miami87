class_name Player
extends CharacterBody3D
## Third-person walker. Reads input actions, so keyboard and touch share one path.

const WALK_SPEED := 2.6
const RUN_SPEED := 6.0
const ACCELERATION := 18.0
const JUMP_VELOCITY := 4.6
const TURN_SPEED := 12.0

var _yaw := 0.0
var _pitch := -0.22
var _stride := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var _body: Node3D = $Body
@onready var _arm: SpringArm3D = $CameraArm


func _ready() -> void:
	_arm.add_excluded_object(get_rid())
	look(Vector2.ZERO)


## Turn the camera by an amount in radians.
func look(amount: Vector2) -> void:
	_yaw = wrapf(_yaw - amount.x, -PI, PI)
	_pitch = clampf(_pitch - amount.y, -1.1, 0.25)
	_arm.rotation = Vector3(_pitch, _yaw, 0.0)


func _physics_process(delta: float) -> void:
	var stick := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := Vector3(stick.x, 0.0, stick.y).rotated(Vector3.UP, _yaw)
	var top_speed := RUN_SPEED if Input.is_action_pressed("run") else WALK_SPEED
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	flat = flat.move_toward(direction * top_speed, ACCELERATION * delta)

	velocity.x = flat.x
	velocity.z = flat.z
	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY
	move_and_slide()

	if direction.length() > 0.05:
		var facing := atan2(-direction.x, -direction.z)
		_body.rotation.y = lerp_angle(_body.rotation.y, facing, 1.0 - exp(-TURN_SPEED * delta))
	_animate(delta)


func _animate(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	_stride = wrapf(_stride + (3.0 + speed * 1.8) * delta, 0.0, TAU)
	var swing := sin(_stride) * clampf(speed / RUN_SPEED * 1.3, 0.0, 0.95)
	$Body/LegL.rotation.x = swing
	$Body/LegR.rotation.x = -swing
	$Body/ArmL.rotation.x = -swing
	$Body/ArmR.rotation.x = swing
