extends Control
class_name マップGUI
@export var マップマネージャー: マップ撮影クラス   # 撮影マネージャー（MapManager）
@export var 全体制御:レベル制御クラス

@export var 仮テクスチャ: Texture2D # ロード中に表示する仮のテクスチャ

# --- 🔍 ズーム調整用の設定値 ---
@export var マップズーム値: float = 1.0       # 現在の倍率
@export var 最小ズーム値: float = 0.1     # 最小倍率
@export var 最大ズーム値: float = 4.0       # 最大倍率
@export var ズームスピード: float = 1.1     # ズームの速度


@export var 制限範囲の最小: Vector2 = Vector2(-87, -1374)
@export var 制限範囲の最大: Vector2 = Vector2(1146, -179)


const 最大チャンク = 32.0   
const チャンクあたりのピクセルサイズ = 356.0  

# 🖱️ マウスドラッグ・ズーム用の変数
@export var マップオフセット: Vector2 = Vector2.ZERO 
var ドラッグ中: bool = false          
var 演出済:bool


var 起動前マウス状態:Input.MouseMode
# 現在スレッドでロード処理を走らせているチャンクの追跡用
var 読み込み完了チャンク: Dictionary = {}

func _ready() -> void:
	非表示()


func _process(_delta: float) -> void:
	queue_redraw()

func _gui_input(イベント: InputEvent) -> void:
	# 1. ドラッグ操作
	if イベント is InputEventMouseButton and イベント.button_index == MOUSE_BUTTON_LEFT:
		ドラッグ中 = イベント.pressed
			
	elif イベント is InputEventMouseMotion and ドラッグ中:
		#マップオフセット.x = clampf(マップオフセット.x+イベント.relative.x,-100*マップズーム値,199*マップズーム値)
		#マップオフセット.y = clampf(マップオフセット.y+イベント.relative.y,-100*マップズーム値,199*マップズーム値)
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		マップオフセット += イベント.relative
		マップオフセット= limit_map_offset(マップオフセット, マップズーム値)
	# 2. 🔍 マウスの絶対位置を中心にしたホイールズーム
	elif イベント is InputEventMouseButton and イベント.pressed:
		var 現在マウス位置 = get_local_mouse_position()
		
		if イベント.button_index == MOUSE_BUTTON_WHEEL_UP:
			マウスズーム(ズームスピード, 現在マウス位置)
		elif イベント.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			マウスズーム(1.0 / ズームスピード, 現在マウス位置)
	elif イベント is InputEventMouseButton and イベント.button_index == MOUSE_BUTTON_MIDDLE:
		リセットプレイヤー()
	
	if !ドラッグ中:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		

func limit_map_offset(current_offset: Vector2, current_zoom: float) -> Vector2:
	if not 全体制御:
		return current_offset
		
	var プレイヤー: プレイヤークラス = 全体制御.プレイヤー取得()
	if not プレイヤー:
		return current_offset
		
	var プレイヤー位置: Vector2 = Vector2(プレイヤー.global_position.x, プレイヤー.global_position.z)
	
	# 1メートルあたりのピクセル数
	var ピクセル変換: float = (チャンクあたりのピクセルサイズ / 最大チャンク) * current_zoom
	
	# プレイヤーから見た指定範囲の端までのワールド距離
	var 最小世界距離_x = (制限範囲の最小.x - プレイヤー位置.x) * ピクセル変換
	var 最大世界距離_x = (制限範囲の最大.x - プレイヤー位置.x) * ピクセル変換
	var 最小世界距離_y = (制限範囲の最小.y - プレイヤー位置.y) * ピクセル変換
	var 最大世界距離_y = (制限範囲の最大.y - プレイヤー位置.y) * ピクセル変換
	
	var 半画面サイズ = size / 2.0
	
	var 最小制限_x = 最小世界距離_x + 半画面サイズ.x
	var 最大制限_x = 最大世界距離_x - 半画面サイズ.x
	var 最小制限_y = 最小世界距離_y + 半画面サイズ.y
	var 最大制限_y = 最大世界距離_y - 半画面サイズ.y
	
	# 範囲が画面より小さい場合の安全策
	if 最小制限_x > 最大制限_x:
		var center_x = (最小制限_x + 最大制限_x) / 2.0
		最小制限_x = center_x
		最大制限_x = center_x
	if 最小制限_y > 最大制限_y:
		var center_y = (最小制限_y + 最大制限_y) / 2.0
		最小制限_y = center_y
		最大制限_y = center_y

	var limited_x = clamp(current_offset.x, 最小制限_x, 最大制限_x)
	var limited_y = clamp(current_offset.y, 最小制限_y, 最大制限_y)
	
	return Vector2(limited_x, limited_y)



# ─── 📐 【完全修正】マウスの指先を完全に固定するズーム数式 ───
func マウスズーム(ズーム倍率: float, マウス位置: Vector2) -> void:
	var 古いズーム: float = マップズーム値
	マップズーム値 = clamp(マップズーム値 * ズーム倍率, 最小ズーム値, 最大ズーム値)
	
	if 古いズーム != マップズーム値:
		var 論理値: float = マップズーム値 / 古いズーム
		var 中央オフセット: Vector2 = size / 2.0
		
		# マウス位置を中心にしてオフセットをスケーリング補正
		var 新しいオフセット = マウス位置 - 中央オフセット - ((マウス位置 - 中央オフセット - マップオフセット) * 論理値)
		
		# ズーム変更後のオフセットに対し、必ず現在のズームに応じた移動制限をかける
		マップオフセット = limit_map_offset(新しいオフセット, マップズーム値)

func _draw() -> void:
	if not マップマネージャー or not 全体制御 or not visible:
		return
	if 演出済:
		背景表示()
	var プレイヤー:プレイヤークラス=全体制御.プレイヤー取得()
	if not プレイヤー:
		return

	var 中央オフセット:Vector2 = size / 2.0
	var プレイヤー位置:Vector2 = Vector2(プレイヤー.global_position.x, プレイヤー.global_position.z)
	
	# 1メートルあたりのピクセル数（ズーム倍率を反映）
	var ピクセル変換:float = (チャンクあたりのピクセルサイズ / 最大チャンク) * マップズーム値
	var 現在チャンクサイズ:float  = チャンクあたりのピクセルサイズ * マップズーム値
	
	var グリッド開始:Vector2  = マップマネージャー.GRID_START
	var グリッド終了:Vector2 = マップマネージャー.GRID_END
	var 見えてるチャンク: Array[Vector2i] = []
	
	# マップ全体の格子（グリッド）ループ
	for グリッドX:float in range(グリッド開始.x, グリッド終了.x + 1):
		for グリッドY:float in range(グリッド開始.y, グリッド終了.y + 1):
			var チャンク位置:Vector2i = Vector2i(int(グリッドX), int(グリッドY))
			
			var チャンク世界位置:Vector2 = Vector2(グリッドX * 最大チャンク, グリッドY * 最大チャンク)
			var 相対位置:Vector2 = チャンク世界位置 - プレイヤー位置
			
			# ─── 📐 【描画位置の修正】 ───
			# map_offset がマウス位置からのズレを全て管理しているため、
			# ベースの相対配置（relative_pos * meters_to_pixels）に足し算するだけで完璧に連動します。
			var 描く位置:Vector2 = 相対位置 * ピクセル変換 + 中央オフセット + マップオフセット
			
			# 👁️ 現在のサイズに合わせて画面内判定（カリング）
			var 映っている:bool = (描く位置.x >= -現在チャンクサイズ and 描く位置.x <= size.x and \
							  描く位置.y >= -現在チャンクサイズ and 描く位置.y <= size.y)
							
			if 映っている and 演出済:
				
				見えてるチャンク.append(チャンク位置)
				# メモリにない場合は仮テクスチャを貼ってスレッドロード
				if not マップマネージャー.map_tiles_cache.has(チャンク位置):
					マップマネージャー.map_tiles_cache[チャンク位置] = null
					画像読み込みリクエスト(チャンク位置)
				else:
					var テクスチャ:Texture = マップマネージャー.map_tiles_cache[チャンク位置]
					if テクスチャ:
						var チャンク描画サイズ:Rect2 = Rect2(描く位置, Vector2(現在チャンクサイズ, 現在チャンクサイズ))
						draw_texture_rect(テクスチャ, チャンク描画サイズ, false)
	
	# 🗑️ 画面外のメモリ解放
	var キャッシュ画像:Array = マップマネージャー.map_tiles_cache.keys().duplicate()
	for 描く位置:Vector2i in キャッシュ画像:
		if not 描く位置 in 見えてるチャンク:
			マップマネージャー.map_tiles_cache.erase(描く位置)
			if 読み込み完了チャンク.has(描く位置):
				読み込み完了チャンク.erase(描く位置)
				
	# 🔴 プレイヤーマーカーの描画位置（ドラッグとズームに完全追従）
	var プレイヤーマーカー位置:Vector2 = 中央オフセット + マップオフセット
	if プレイヤーマーカー位置.x >= 0 and プレイヤーマーカー位置.x <= size.x and \
	   プレイヤーマーカー位置.y >= 0 and プレイヤーマーカー位置.y <= size.y:
		draw_circle(プレイヤーマーカー位置, 6.0, Color.RED)

# --- 🧵 スレッドプールによる非同期ロード制御 ---
func 画像読み込みリクエスト(描く位置: Vector2i) -> void:
	if 読み込み完了チャンク.has(描く位置):
		return
	読み込み完了チャンク[描く位置] = true
	
	WorkerThreadPool.add_task(
		func():
			if !演出済:return
			var ファイルパス:String = "user://map_cache/chunk_%d_%d.webp" % [描く位置.x, 描く位置.y]
			if FileAccess.file_exists(ファイルパス):
				var イメージ:Image = Image.load_from_file(ファイルパス)
				if イメージ and not イメージ.is_empty():
					call_deferred("読み込んだ画像をマップに反映する",描く位置, イメージ)
			else:
				call_deferred("ロードしたチャンクが空でした", 描く位置)
	)

func 読み込んだ画像をマップに反映する(描く位置: Vector2i, イメージ: Image) -> void:
	if not マップマネージャー.map_tiles_cache.has(描く位置):
		return
	var 本当画像:ImageTexture = ImageTexture.create_from_image(イメージ)
	マップマネージャー.map_tiles_cache[描く位置] = 本当画像
	読み込み完了チャンク.erase(描く位置)

func ロードしたチャンクが空でした(描く位置: Vector2i) -> void:
	if not マップマネージャー.map_tiles_cache.has(描く位置):
		return
	マップマネージャー.map_tiles_cache[描く位置] = null
	読み込み完了チャンク.erase(描く位置)

func リセットプレイヤー() -> void:
	マップオフセット = Vector2.ZERO
	#マップズーム値 = 1.0


func _unhandled_input(_event: InputEvent) -> void:
	if Input.is_action_pressed("マップ") and visible and !ドラッグ中:
		非表示()

func 背景表示()->void:
	draw_texture_rect(仮テクスチャ, Rect2(Vector2.ZERO,size), false)


func 表示()->void:
	show()
	$"オーディオ".play()
	起動前マウス状態=Input.mouse_mode
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	var レベル:レベル制御クラス=get_tree().get_first_node_in_group("全体制御")
	if レベル:
		レベル.GUI使用中=true
	演出処理()


func 演出処理()->void:
	$"演出用テクスチャ".show()
	$"演出用テクスチャ".offset_transform_scale=Vector2.ZERO
	$"演出用テクスチャ".modulate.a=0
	var アニメ:Tween=get_tree().create_tween()
	アニメ.tween_property($"演出用テクスチャ","offset_transform_scale",Vector2.ONE,0.4)
	アニメ.parallel().tween_property($"演出用テクスチャ","modulate",Color(1.0, 1.0, 1.0, 1.0),0.3)
	アニメ.set_ease(Tween.EASE_OUT)
	await  アニメ.finished
	#print($"演出用テクスチャ".offset_transform_scale)
	演出済=true
	queue_redraw()
	await RenderingServer.frame_pre_draw
	await RenderingServer.frame_post_draw
	$"演出用テクスチャ".hide()
	
func 非表示()->void:
	await RenderingServer.frame_pre_draw
	hide()
	if マップマネージャー:
		マップマネージャー.map_tiles_cache={}
	Input.mouse_mode=起動前マウス状態
	var レベル:レベル制御クラス=get_tree().get_first_node_in_group("全体制御")
	if レベル:
		レベル.GUI使用中=false
	演出済=false
