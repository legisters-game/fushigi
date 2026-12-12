extends CharacterBody3D
class_name エンティティ
@export_group("パラメータ関係")
@export var 最大体力:int
@export var スピード:float = 7.0
@export var 回転スピード: float = 10.0
@export_group("登録必須プロパティ")
@export var アニメツリー:AnimationTree
#@export var 顔:MeshInstance3D
#@export var 表情データ:表情オブジェクト
@export var モデル:モデルクラス
@export_group("エリア判定関係")
@export var 攻撃判定:Area3D
@export var 通常当たり判定:Array[CollisionShape3D]
@export var 座り用当たり判定:Array[CollisionShape3D]
@export var 寝用当たり判定:Array[CollisionShape3D]
@export_group("会話用顔ノード")
@export var 顔ノード:Node3D

@export_group("追従関係")
@export var ターゲットマーカー:Marker3D

@export var クロックアップ:bool

var アニメベクター:Vector2
var 指定回転:bool
var 目標回転:float

var 重力無効:bool

var 体力:int
var 防御力:float

var 座っている:bool
var 寝ている:bool

var 簡易目的地: Vector3 = Vector3.ZERO
var 簡易移動中: bool = false
var 簡易到着許容距離: float = 0.5
var 簡易中強制歩き:bool
var 移動ベクトル: Vector3 = Vector3.ZERO

@onready var カメラ基準:Marker3D=$"カメラ基準点"
@onready var アニメプレイヤー:AnimationPlayer=$AnimationPlayer

signal 簡易移動完了

#var input_dir: Vector2 = Vector2.ZERO

func _ready() -> void:
	if モデル:
		アニメプレイヤー=モデル.get_node("AnimationPlayer")
	体力=最大体力#体力を最大体力に初期化
	#簡易目的地へ移動(Vector3(100,20,200))


func _physics_process(デルタ: float):
	動き適応(デルタ)
	回転適応(デルタ)
	if not 座っている and not 寝ている:
		move_and_slide()
	アニメーション更新(移動ベクトル,デルタ)

##移動の計算
func 動き適応(デルタ:float)->void:
	
	if not is_on_floor() :#重力加速
		velocity.y -= 10 * デルタ
		
	if 簡易移動中:
		# 水平方向の距離を計算（高さYを無視する場合）
		var 現在位置:Vector3 = global_transform.origin
		var 目標位置:Vector3 = 簡易目的地
		目標位置.y = 現在位置.y # 高さは無視して平面で距離判定
		
		if 現在位置.distance_to(目標位置) > 簡易到着許容距離:
			# 目的地への方向ベクトルを計算
			移動ベクトル = (目標位置 - 現在位置).normalized()
		else:
			# 到着した場合
			簡易移動完了.emit()
			簡易移動停止()
	
	# 移動ベクトル（絶対座標系）に基づいて速度を設定
	if 簡易中強制歩き:#自動中の歩きオプション有効
		移動ベクトル = 移動ベクトル/2.0
	var 目標速度:Vector3 = 移動ベクトル * スピード*データロガー.エンティティ移動速度
	if クロックアップ:
		pass
		#これをするとクロックアップのようになる↓
		#目標速度=目標速度*delta*70
	velocity=Vector3(目標速度.x,velocity.y,目標速度.z)
	if 重力無効:
		velocity.y = 目標速度.y

## 回転の計算（進んでいる方向を向く）
func 回転適応(デルタ:float)->void:
	if ターゲットマーカー:
		var 距離:Vector3=ターゲットマーカー.global_position - global_position
		var 目標角度:float = atan2(距離.x, 距離.z)
		global_rotation.y = lerp_angle(global_rotation.y, 目標角度, 回転スピード * デルタ)
	elif  移動ベクトル.length() > 0.1:
		# 進みたい方向への角度を計算
		var 目標角度:float = atan2(移動ベクトル.x, 移動ベクトル.z)
		# 現在の回転を目標の回転へ補完（スムーズに回転させる）
		global_rotation.y = lerp_angle(global_rotation.y, 目標角度, 回転スピード * デルタ)
		指定回転=false
	elif 指定回転:
		global_rotation.y = lerp_angle(global_rotation.y, 目標回転, 回転スピード * デルタ*0.5)

		if abs(angle_difference(global_rotation.y,目標回転))<=0.01:
			#print(angle_difference(global_rotation.y,目標回転))
			global_rotation.y=目標回転
			指定回転=false

func 回転指定(目標:float)->void:
	var ステートマシーン:AnimationNodeStateMachinePlayback=アニメツリー.get("parameters/playback")
	if ステートマシーン.get_current_node() =="特殊" :return
	指定回転=true
	目標回転=目標

func 視点固定ターゲット指定(ターゲット:Marker3D=null)->void:
	if ターゲット:
		ターゲットマーカー=ターゲット
	else:
		ターゲットマーカー=null

func アニメーション更新(方向: Vector3,デルタ:float)->void:
	var ローカル方向:Vector3 = global_transform.basis.inverse() * 方向*スピード*2
	var X割合:float = ローカル方向.x / (スピード)
	var Y割合:float = ローカル方向.z / (スピード)
	var ブレンド位置:Vector2 = Vector2(X割合, Y割合)
	アニメベクター=lerp(アニメベクター,ブレンド位置,デルタ*11)
	アニメツリー.set("parameters/動き/blend_position", アニメベクター)

func 表情切り替え(切り替え表情:表情オブジェクト.表情)->void:
	if モデル:
		モデル.表情切り替え(切り替え表情)

func 攻撃する()->void:
	if 攻撃判定:
		攻撃判定.monitoring=true
		for i:Node in 攻撃判定.get_overlapping_bodies():
			if i is エンティティ:
				var _対象:エンティティ=i

func 攻撃ヒット(被対象:エンティティ,ダメージ数:int)->void:
	if 被対象:
		被対象.ダメージ(ダメージ数)

func ダメージ(ダメージ数:int)->void:
	体力-=int(ダメージ数-(防御力*ダメージ数)/100)
	if 体力<=0:
		死亡()

func 死亡()->void:
	queue_free()

#注意！一応エンティティでもセーブを実装するように枠組みだけは残しておく
func プレイヤーセーブ()->void:
	データロガー.プレイヤーステート保存(データロガー.プレイヤーデータ.体力,体力)
	データロガー.プレイヤーステート保存(データロガー.プレイヤーデータ.最大体力,最大体力)
	データロガー.プレイヤーステート保存(データロガー.プレイヤーデータ.攻撃力,0)
	データロガー.プレイヤーステート保存(データロガー.プレイヤーデータ.防御力,0)
	データロガー.プレイヤーステート保存(データロガー.プレイヤーデータ.座標,global_position)
	データロガー.プレイヤーステート保存(データロガー.プレイヤーデータ.回転座標,global_rotation_degrees)

#注意！一応エンティティでもセーブを実装するように枠組みだけは残しておく
func プレイヤーロード()->void:
	体力=データロガー.プレイヤーステート取得(データロガー.プレイヤーデータ.体力)
	最大体力=データロガー.プレイヤーステート取得(データロガー.プレイヤーデータ.最大体力)
	global_position=データロガー.プレイヤーステート取得(データロガー.プレイヤーデータ.座標,Vector3.ZERO)
	global_rotation_degrees=データロガー.プレイヤーステート取得(データロガー.プレイヤーデータ.回転座標,Vector3.ZERO)

func 簡易目的地へ移動(目標地点: Vector3,歩き:bool=false) -> void:
	簡易中強制歩き=歩き
	簡易目的地 = 目標地点
	簡易移動中 = true

func 簡易移動停止() -> void:
	簡易移動中 = false
	簡易中強制歩き=false
	移動ベクトル = Vector3.ZERO
	
func アニメーション中に付き重力無効(する:bool=true)->void:
	重力無効=する

func 座る(座標:Vector3=Vector3.ZERO)->void:
	var ステートマシーン:AnimationNodeStateMachinePlayback=アニメツリー.get("parameters/playback")
	if 座標==Vector3.ZERO:#降りる処理
		#当たり判定の切り替え
		for シェイプ:CollisionShape3D in 通常当たり判定:
			if シェイプ: シェイプ.disabled=false
		for シェイプ:CollisionShape3D in 座り用当たり判定:
			if シェイプ: シェイプ.disabled=true
		
		ステートマシーン.travel("動き")
		set_collision_mask_value(1, true)
		重力無効=false
		await RenderingServer.frame_pre_draw
		座っている=false
		#移動操作ロック=false
	else:#座る処理
		set_collision_mask_value(1, false)
		重力無効=true
		var マイマーカーの座標: Vector3 = $ケツ.global_position
		
		#「ターゲットの座標」と「自分のマーカー座標」の間のズレ（ベクトル）を計算
		var ズレ: Vector3 = 座標 - マイマーカーの座標
		
		# 親（自分自身）のグローバル座標に、そのズレを足して位置を補正する
		global_position += ズレ
		#当たり判定の切り替え
		for シェイプ:CollisionShape3D in 通常当たり判定:
			if シェイプ: シェイプ.disabled=true
		for シェイプ:CollisionShape3D in 座り用当たり判定:
			if シェイプ: シェイプ.disabled=false
			
		ステートマシーン.travel("座る")
		座っている=true
		await get_tree().create_timer(0.03).timeout #なぜ0.03待って位を再指定している？
		マイマーカーの座標= $ケツ.global_position
		#「ターゲットの座標」と「自分のマーカー座標」の間のズレ（ベクトル）を計算
		ズレ= 座標 - マイマーカーの座標
		# 親（自分自身）のグローバル座標に、そのズレを足して位置を補正する
		global_position += ズレ

func 寝る(座標:Vector3=Vector3.ZERO)->void:
	var ステートマシーン:AnimationNodeStateMachinePlayback=アニメツリー.get("parameters/playback")
	if 座標==Vector3.ZERO:#降りる処理
		for シェイプ:CollisionShape3D in 通常当たり判定:
			if シェイプ: シェイプ.disabled=false
		for シェイプ:CollisionShape3D in 寝用当たり判定:
			if シェイプ: シェイプ.disabled=true
		ステートマシーン.travel("動き")
		set_collision_mask_value(1, true)
		重力無効=false
		scale=Vector3.ONE
		寝ている=false
		#移動操作ロック=false
	else:#寝る処理
		set_collision_mask_value(1, false)
		重力無効=true
		scale=Vector3.ONE*0.9

		for i:CollisionShape3D in 通常当たり判定:
			if i: i.disabled=true
		for i:CollisionShape3D in 寝用当たり判定:
			if i: i.disabled=false
		ステートマシーン.travel("寝る")
		寝ている=true
		await get_tree().create_timer(0.03).timeout

		global_position =座標

func 特殊アニメ再生(アニメオブジェクト:特殊アニメオブジェクト=null)->void:
	var ステートマシーン:AnimationNodeStateMachinePlayback=アニメツリー.get("parameters/playback")
	if アニメオブジェクト:
		var アニメパス:String=アニメオブジェクト.アニメーションパス
		var ライブラリ:AnimationLibrary=アニメプレイヤー.get_animation_library("")
		if ライブラリ.has_animation("特殊"):
			if ライブラリ.get_animation("特殊").resource_path==アニメパス:
				return #同じアニメーションが再生されていたらスキップする。
			ライブラリ.remove_animation("特殊")

		ライブラリ.add_animation("特殊",load(アニメパス))
		ライブラリ.get_animation("特殊").loop_mode=Animation.LOOP_LINEAR
		ステートマシーン.travel("特殊")
		rotation_degrees=アニメオブジェクト.回転座標
