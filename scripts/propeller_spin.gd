extends Node3D

## Spins Petr's propeller cap. Speed in turns per second.
@export var speed: float = 1.6


func _process(delta: float) -> void:
	rotate_y(TAU * speed * delta)
