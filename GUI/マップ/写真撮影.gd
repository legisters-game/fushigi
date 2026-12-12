extends Node
class_name マップ撮影クラス
# --- 設定値（あなたのゲームに合わせて調整してください） ---
const CHUNK_SIZE_WORLD = 32.0  # 1チャンクのゲーム内サイズ（メートル）
const CHUNK_RES_PIXELS = 256   # 1チャンクあたりの撮影解像度（ピクセル）
const GRID_START = Vector2i(-7, -18) # 撮影開始チャンク座標（左上）
const GRID_END = Vector2i(31, 20)     # 撮影終了チャンク座標（右下）

@onready var viewport: SubViewport = $SubViewport
@onready var camera: Camera3D = $SubViewport/Camera3D # 2Dの場合はCamera2D

# チャンクごとのテクスチャをバラバラに保存する辞書
# 構造: { Vector2i(x, y): ImageTexture }
var map_tiles_cache: Dictionary = {}

func _ready() -> void:
	# フォルダが存在しない場合は作成
	var dir = DirAccess.open("user://")
	if not dir.dir_exists("map_cache"):
		dir.make_dir("map_cache")
		
	# キャッシュの有無を確認して読み込み or 新規撮影
	await load_or_capture_map()

# キャッシュがあれば読み込み、なければ撮影する関数
func load_or_capture_map() -> void:
	var sample_path = "user://map_cache/chunk_%d_%d.webp" % [GRID_START.x, GRID_START.y]
	
	if FileAccess.file_exists(sample_path):
		print("[MapManager] キャッシュを発見。ローカルから読み込みます。")
		pass
	else:
		print("[MapManager] キャッシュがありません。新規撮影を開始します。")
		await capture_all_chunks_to_cache()

# 【初回のみ】カメラを巡回させて撮影し、ローカルにPNG保存する関数
func capture_all_chunks_to_cache() -> void:
	var プレイヤー:プレイヤークラス=get_tree().get_first_node_in_group("プレイヤー")
	var 全体制御:レベル制御クラス=get_tree().get_first_node_in_group("全体制御")
	if not プレイヤー:
		printerr("プレイヤーがいません")
		return
	elif not 全体制御:
		printerr("全体制御がありません")
		return
	プレイヤー.操作停止(true)
	var 最初のチャンクルート:チャンク管理クラス
	var シェイプ:Shape3D
	var サイズ:Vector3
	if get_tree().get_first_node_in_group("チャンクルート") is オープンワールド管理クラス:
		for 子ノード:Node in get_tree().get_first_node_in_group("チャンクルート").get_children():
			if 子ノード is チャンク管理クラス:
				最初のチャンクルート=子ノード
				break
	if 最初のチャンクルート and 最初のチャンクルート.get_children()[0].get_children()[0]is CollisionShape3D:
		if 最初のチャンクルート.get_children()[0].get_children()[0].shape:シェイプ=最初のチャンクルート.get_children()[0].get_children()[0].shape
		if シェイプ:
			サイズ=シェイプ.size
			シェイプ.size=Vector3(シェイプ.size.x*1.1,シェイプ.size.y*1.1,シェイプ.size.z*1.1)
	
	for gx in range(GRID_START.x, GRID_END.x + 1):
		for gy in range(GRID_START.y, GRID_END.y + 1):
			var chunk_coord = Vector2i(gx, gy)
			
			# 1. カメラを該当チャンクの真上に移動 (Y軸は上空)
			var world_x = gx * CHUNK_SIZE_WORLD + (CHUNK_SIZE_WORLD / 2.0)
			var world_z = gy * CHUNK_SIZE_WORLD + (CHUNK_SIZE_WORLD / 2.0)
			camera.global_position = Vector3(world_x, 155.0, world_z)
			プレイヤー.global_position=Vector3(world_x, 1, world_z)
			await RenderingServer.frame_post_draw
			#await get_tree().create_timer(0.).timeout
			if not 全体制御.読み込み中チャンク.is_empty():
				await 全体制御.読み込み完了シグナル
				
			
			# 2. 描画が確定するまで1フレーム待つ
			await RenderingServer.frame_post_draw
			
			# ─── 🛑 【ここから追加：一時停止デバッグロジック】 ───
			# 現在カメラに映っている最新の映像をTextureRectに強制的に反映させます
			var debug_img = viewport.get_texture().get_image()
			$"../TextureRect".texture = ImageTexture.create_from_image(debug_img)
			
			#print("★チャンク [%d, %d] の撮影直前で一時停止中。 [スペースキー] を押すと撮影して次に進みます。" % [gx, gy])
			
			# スペースキーが押されるまで、この関数の処理をここで完全にストップさせます
			#while true:
				# 1フレームごとにキー入力をチェック
			#	await get_tree().process_frame
			#	if Input.is_action_just_pressed("ui_accept"): # ui_acceptは標準でスペース/エンターキー
			#		break
			# ─── 🛑 【ここまで】 ───
			
			# 3. Viewportから画像を取得してテクスチャ化
			var chunk_img = viewport.get_texture().get_image()
			var tile_texture = ImageTexture.create_from_image(chunk_img)
			
			# 4. メモリ（辞書）とローカル（user://）の両方に保存
			map_tiles_cache[chunk_coord] = tile_texture
			var file_path = "user://map_cache/chunk_%d_%d.webp" % [gx, gy]
			$"../TextureRect".texture=tile_texture
			if chunk_img.save_webp(file_path,false,0)!=OK:
				print("エラー")
			
	print("[MapManager] 全チャンクの撮影とキャッシュ保存が完了しました。")
	プレイヤー.操作停止(false)
	シェイプ.size=サイズ
# 【2回目以降】ローカルから高速ロードする関数
