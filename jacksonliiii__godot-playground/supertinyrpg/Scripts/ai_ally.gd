extends CharacterBody2D

@export var speed = 50.0
@export var follow_distance = 20.0

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var main_unit = get_parent()  # Assuming the main unit (player) is the parent of the pet

# Function to update animation based on movement
func update_animation():
	if velocity.x > 0:
		anim_sprite.flip_h = false
	elif velocity.x < 0:
		anim_sprite.flip_h = true
	
	if velocity != Vector2.ZERO:
		anim_sprite.play("walk")
	else:
		anim_sprite.play("idle")

# Smoothly move towards a target point
func move_towards(current: Vector2, target: Vector2) -> Vector2:
	var direction = (target - current).normalized()
	return direction * speed

func _physics_process(_delta):
	# Get distance to main unit (player)
	var from_unit = position.distance_to(main_unit.position)
	var player_velocity = main_unit.velocity
	
	#if player_velocity != Vector2.ZERO:
		## Normalize player's velocity to get the direction
		#var player_direction = player_velocity.normalized()
		#
		## Calculate the position behind the player
		#var behind_position = main_unit.position - player_direction * follow_distance
		#
		## Move the pet towards the calculated behind position
		#velocity = move_towards(position, behind_position)
	#else:
		## Stop moving when the player is not moving
		#velocity = Vector2.ZERO
		
	if from_unit > follow_distance + 2:
		velocity = move_towards(position, main_unit.position)
	elif from_unit < follow_distance - 2:
		velocity = move_towards(position, main_unit.position) * -1
	else:
		# Stop moving when within follow distance
		velocity = Vector2.ZERO
	
	move_and_slide()
	update_animation()
