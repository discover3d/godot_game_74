extends CharacterBody2D

@export var speed = 100.0

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D

var is_attacking = false

func attack():
	if Input.is_action_just_pressed("attack"):
		is_attacking = true
		anim_sprite.play("attack_melee")
		
func get_input():
	var move_direction =  Input.get_vector("left", "right", "up", "down")
	velocity = move_direction * speed
	
	attack()

func update_animation():
	if is_attacking: return
	
	if velocity.x > 0:
		anim_sprite.flip_h = false
	elif velocity.x < 0:
		anim_sprite.flip_h = true
	
	if velocity != Vector2.ZERO:
		anim_sprite.play("walk")
	else:
		anim_sprite.play("idle")
		

func _physics_process(_delta):
	get_input()
	move_and_slide()
	update_animation()

func _on_animated_sprite_2d_animation_finished():
	is_attacking = false
