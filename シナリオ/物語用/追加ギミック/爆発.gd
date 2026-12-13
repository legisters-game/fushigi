@tool
extends Node3D

@export var 花火:GPUParticles3D
@export var 炎:GPUParticles3D
@export var 黒煙:GPUParticles3D
@export var 光:OmniLight3D
@export var 瞬時爆破:bool
@export var 速度:float=1
@export_tool_button("発火") var 再生=爆発


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	光.light_energy=0
	if 瞬時爆破:
		花火.restart()
		炎.restart()
		await get_tree().create_timer(0.1).timeout
		黒煙.restart()
		

func 爆発()->void:
	花火.restart()
	炎.restart()
	光.light_energy=1
	await get_tree().create_timer(0.1).timeout
	黒煙.restart()
	#var アニメーション:Tween=get_tree().create_tween()
	#アニメーション.tween_property(光,"light_energy",0,1)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	花火.speed_scale=速度
	炎.speed_scale=速度
	黒煙.speed_scale=速度


func _on_炎_finished() -> void:
	var アニメーション:Tween=get_tree().create_tween()
	アニメーション.tween_property(光,"light_energy",0,1)
