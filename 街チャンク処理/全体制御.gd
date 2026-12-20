@icon("res://拡張リソース/アイコン/拡張ノード/レベル制御.png")
extends Node3D
class_name レベル制御クラス
var 都市プレイヤー座標:Vector3
#var 全体都市:Node3D
var ディメンション:String
var レベルルート:レベル基礎クラス
var ディメンション階層:int
var GUI使用中:bool=true
var ムービー予約中:bool

var 読み込み中チャンク:Array[String]
var 読み込みチャンクシグナル有効:bool

@onready var GUI:コントロールルート=$"Control"
@onready var 時間の太陽:時間太陽=$"時間太陽"

signal 読み込み完了シグナル
signal レベル読み込み完了シグナル
signal 移動完了

@export  var 実験:ミッションデータ
@export  var 実験2:ミッションデータ


enum 発生イベント{会話,ムービー}

func _ready() -> void:
	システム設定関係()
	
	#ミッション保存テスト
	データロガー.フラグ追加("キール出現")
	#データロガー.ミッションフラグ追加(実験)
	#データロガー.ミッションフラグ追加(実験2)
	データロガー.全保存()
	
	#セーブデータからディメンション情報を取得
	ディメンション=データロガー.プレイヤーステート取得(データロガー.プレイヤーデータ.ディメンション,"オープンワールド")
	ディメンション階層=データロガー.プレイヤーステート取得(データロガー.プレイヤーデータ.ディメンション階層,0)
	
	if ディメンション!="オープンワールド" and  ディメンション!="":
		#位置はセーブデータの位置でオーバーライドする。この関数でプレイヤー操作が有効になる
		レベル移動(ディメンション,0,ディメンション階層,true)
		
		await レベル読み込み完了シグナル
		プレイヤー取得().プレイヤーロード()
	else:
		var プレイヤー:プレイヤークラス=プレイヤー取得()
		#先行で位置を移動させ、チャンクを読み込ませる
		プレイヤー.global_position=データロガー.プレイヤーステート取得(データロガー.プレイヤーデータ.座標,Vector3.ZERO)
		#await get_tree().create_timer(0.1).timeout
		読み込みチャンクシグナル送信スタート()
		GUI.フェードGUI.フェードイン待機(self)
		await 読み込み完了シグナル
		プレイヤー.プレイヤーロード()
		プレイヤー.操作停止(false)
	
	if データロガー.プレイヤーステート取得(データロガー.プレイヤーデータ.ムービーシーン,"")!="":
		シナリオ演出実行(データロガー.プレイヤーステート取得(データロガー.プレイヤーデータ.ムービーシーン,""))
	
	#実験はここで行う↓
	await  get_tree().create_timer(2).timeout
	if !データロガー.フラグあるか("最初の演出完了"):
		シナリオ演出実行("res://シナリオ/シナリオシーン/プロローグ1目覚め/プロローグ1目覚め.tscn")
	
	#音楽.再生()
	
	#自動セーブ機能 データは更新せず、ストレージにファイルを保存するだけ
	while true:
		await get_tree().create_timer(50).timeout
		データロガー.全保存()

##順次追加予定
func システム設定関係()->void:
	#システム設定関係
	if データロガー.システム設定読み込み("軽量化"):
		get_world_3d().environment.sdfgi_enabled=false
		get_viewport().scaling_3d_scale=0.8
		get_viewport().mesh_lod_threshold=0.5
	if データロガー.システム設定読み込み("3D品質向上"):
		if データロガー.システム設定読み込み("軽量化"):
			get_viewport().msaa_3d=Viewport.MSAA_4X
			
		else:
			#元が美人ならすっぴんでいいんじゃない？
			#get_viewport().msaa_3d=Viewport.MSAA_4X
			pass
	
	if データロガー.システム設定読み込み("アンチエイリアス有効"):
		get_viewport().use_taa=true
	else:
		get_viewport().use_taa=false


##プレイヤーをレベルに移動させます。[br]
##レベル：レベル(レベル基礎)のシーンパス[br]
##番号:テレポート先の位置リスト番号[br]
##階層:何階を有効にするか[br]
##フェードアウトオフ:部屋移動など小規模移動時に使うかも？
func レベル移動(レベル:String, 番号:int=0,階層:int=0,フェードアウトオフ:bool=false)->void:
	var プレイヤー:プレイヤークラス=プレイヤー取得()
	#シーンの演出
	プレイヤー.操作停止()
	if not フェードアウトオフ:
		GUI.フェードGUI.フェードアウト()
	#街復帰時、この位置に移動させるため
	都市プレイヤー座標=プレイヤー.global_position
	#プレイヤーが建物内に入る演出用
	await get_tree().create_timer(1).timeout
	プレイヤー.簡易移動停止()
	
	if GUI.フェードGUI.消え中:
		await GUI.フェードGUI.画面消えた
	
	var レベルシーン:PackedScene=load(レベル)
	var レベルルートローカル:レベル基礎クラス=レベルシーン.instantiate()
	for i:Node in get_node("レベル").get_children():
		i.queue_free()
	get_node("レベル").add_child(レベルルートローカル)
	レベルルート=レベルルートローカル
	レベルルートローカル.階層有効(階層)
	#エレベーターの場合
	if レベルルートローカル is エレベーターレベルクラス:
		レベルルートローカル.初期化(番号)
		番号=0
		データロガー.ディメンションセーブロック=true
	else:
		データロガー.ディメンションセーブロック=false
	
	if has_node("都市3d仮"):
		var 全体都市:オープンワールド管理クラス=get_node("都市3d仮")
		remove_child(全体都市)
	単純ワープ(レベルルートローカル.テレポート先[番号])
	レベル読み込み完了シグナル.emit()
	ディメンション=レベル
	ディメンション階層=階層
	プレイヤー.プレイヤーセーブ()
	データロガー.全保存()
	if not ムービー予約中:
		GUI.フェードGUI.フェードイン()
	await get_tree().create_timer(2).timeout
	プレイヤー.操作ロック前位置=プレイヤー.global_position
	プレイヤー.操作停止(false)
	移動完了.emit()
	
func 単純ワープ(ワープ先マーカー:Marker3D,フェードアウト:bool=false)->void:
	var プレイヤー:プレイヤークラス=プレイヤー取得()
	if フェードアウト:
		GUI.フェードGUI.フェードアウト()
		プレイヤー.移動操作ロック=true
		await get_tree().create_timer(1).timeout
		
	プレイヤー.global_position=ワープ先マーカー.global_position
	プレイヤー.簡易移動停止()
	if フェードアウト:
		GUI.フェードGUI.フェードイン()
		await get_tree().create_timer(1).timeout
		プレイヤー.移動操作ロック=false

##マーカを付けたときだけその位置で都市に戻る
func 都市戻り(プレイヤー座標マーカー:Marker3D=null)->void:
	var プレイヤー:プレイヤークラス=プレイヤー取得()
	GUI.フェードGUI.フェードアウト(true)
	プレイヤー.操作停止()
	await get_tree().create_timer(1).timeout
	プレイヤー.簡易移動停止()
	if プレイヤー座標マーカー:
		都市プレイヤー座標=プレイヤー座標マーカー.global_position
	for レベルノード:Node in get_node("レベル").get_children():
		レベルノード.queue_free()
	var 街シーン:PackedScene=load("res://街チャンク処理/都市3d仮.tscn")
	var オープンワールドルート:オープンワールド管理クラス=街シーン.instantiate()
	add_child(オープンワールドルート)
	オープンワールドルート.position.y=-50
	プレイヤー.global_position=都市プレイヤー座標
	ディメンション="オープンワールド"
	プレイヤー.プレイヤーセーブ()
	データロガー.全保存()
	読み込みチャンクシグナル送信スタート()
	GUI.フェードGUI.フェードイン待機(self)
	await get_tree().create_timer(0.1).timeout
	プレイヤー.global_position=都市プレイヤー座標
	await get_tree().create_timer(1.5).timeout
	プレイヤー.操作停止(false)
	GUI.ミッションGUI.ミッション更新()
	移動完了.emit()
	

func 移動後実行予約(イベントオブジェクト:イベント実行用オブジェクト)->void:
	if not イベントオブジェクト or not イベントオブジェクト.動作保障():return
	if イベントオブジェクト.イベント発生後ミッション:
		データロガー.ミッションフラグ追加(イベントオブジェクト.イベント発生後ミッション,true)
	if イベントオブジェクト is イベント実行ムービー:
		ムービー予約中=true
	await 移動完了
	if イベントオブジェクト is イベント実行会話相手:
		var プレイヤー:プレイヤークラス=プレイヤー取得()
		プレイヤー.操作停止(true)
		if イベントオブジェクト.キャラ指定有効:
			var NPC:NPCクラス=NPC制御返し().NPC取得(イベントオブジェクト.キャラ)
			カメラ返し().ターゲットオーバーライド(NPC.ターゲッター返し(),イベントオブジェクト.カメラ上書き)
			GUI.メッセージボックス.表示(NPC.名前返し(),イベントオブジェクト.会話)
		else:
			GUI.メッセージボックス.表示(イベントオブジェクト.相手名前,イベントオブジェクト.会話)
		await GUI.メッセージボックス.会話終了
		カメラ返し().ターゲットオーバーライド()
		プレイヤー.操作停止(false)
	elif イベントオブジェクト is イベント実行会話:
		var プレイヤー:プレイヤークラス=プレイヤー取得()
		var セリフ配列:Array[セリフオブジェクト]
		for データ in イベントオブジェクト.会話:
			if データ is セリフオブジェクト:
				セリフ配列.append(データ)
		if セリフ配列.is_empty():
			return
		プレイヤー.操作停止(true)
		GUI.メッセージボックス.表示("レクレイス",セリフ配列)
		await GUI.メッセージボックス.会話終了
		プレイヤー.操作停止(false)
	elif イベントオブジェクト is イベント実行ムービー:
		var ムービー:String
		ムービー=イベントオブジェクト.ムービーシーン
		if not ムービー:return
		シナリオ演出実行(ムービー)
		var 演出ルート=get_node("演出ルート")
		if not 演出ルート.get_children().is_empty() and 演出ルート.get_children()[0]:
			var 演出ノード:演出基盤クラス
			if 演出ルート.get_children()[0] is 演出基盤クラス:
				演出ノード=演出ルート.get_children()[0]
				
				await 演出ノード.演出完了通知
				ムービー予約中=false
				
			else:return
		else:return
		
	if イベントオブジェクト.イベント発生後ミッション:
		#データロガー.ミッションフラグ追加(イベントオブジェクト.イベント発生後ミッション)
		GUI.ミッションGUI.ミッション更新()


func ディメンション返し()->String:
	return ディメンション

func ディメンション階層返し()->int:
	return ディメンション階層

func カメラ返し()->追尾カメラクラス:
	return $"カメラ制御"

func NPC制御返し()->スケジュール管理クラス:
	return $"NPC制御"

func 演出中()->bool:
	return !$"演出ルート".get_children().is_empty()

func 読み込みチャンクシグナル送信スタート()->void:
	読み込み中チャンク=[]
	読み込みチャンクシグナル有効=true

func 読み込み追加(チャンク:String)->void:
	if 読み込み中チャンク.has(チャンク) or not 読み込みチャンクシグナル有効:
		return
	読み込み中チャンク.append(チャンク)
	#await get_tree().create_timer(1).timeout
	#読み込み完了(チャンク)

func 読み込み完了(チャンク:String)->void:
	if 読み込み中チャンク.has(チャンク) and 読み込みチャンクシグナル有効:
		読み込み中チャンク.erase(チャンク)
		if 読み込み中チャンク.is_empty():
			読み込み完了シグナル.emit()

func シナリオ演出実行(演出パス: String)->演出基盤クラス:
	var 演出リソース: = load(演出パス)
	if not 演出リソース:
		return null
	
	var 演出インスタンス:Node = 演出リソース.instantiate()
	
	# 型チェック（演出基盤クラスを継承しているか）
	if 演出インスタンス is 演出基盤クラス:
		if not get_tree().get_first_node_in_group("UI").get_node("画面フェード").消え中 and not ムービー予約中:
			get_tree().get_first_node_in_group("UI").get_node("画面フェード").フェードアウト()
		
		if has_node("都市3d仮"):
			演出インスタンス.都市ルート=get_node("都市3d仮")
			
		# プレイヤーを止める（Regiさんのプレイヤーノードに合わせて調整）
		get_tree().get_first_node_in_group("プレイヤー").移動操作ロック=true
		get_tree().get_first_node_in_group("プレイヤー").移動ベクトル=Vector3.ZERO
		

		get_node("演出ルート").add_child(演出インスタンス)
			
		# 演出完了時の後処理を接続
		演出インスタンス.演出完了通知.connect(_演出終了後の後処理.bind(演出インスタンス))
		
		
		if has_node("都市3d仮") and not 演出インスタンス.表示リスト.is_empty():
			#await get_tree().create_timer(0.1).timeout
			#await get_tree().process_frame
			#await get_tree().process_frame
			#await get_tree().process_frame
			if not 読み込み中チャンク.is_empty():
				get_tree().get_first_node_in_group("UI").get_node("画面フェード").フェードイン待機(self)
				await 読み込み完了シグナル
		elif has_node("都市3d仮") and 演出インスタンス.表示リスト.is_empty():
			await get_tree().create_timer(1).timeout
			get_tree().get_first_node_in_group("UI").get_node("画面フェード").フェードイン()
		else:
			await get_tree().create_timer(1.2).timeout
			get_tree().get_first_node_in_group("UI").get_node("画面フェード").フェードイン()
		# 実行！
		#await get_tree().create_timer(0.1).timeout
		get_tree().get_first_node_in_group("UI").ムービー中非表示()
		get_node("NPC制御").hide()
		get_tree().get_first_node_in_group("プレイヤー").hide()
		演出インスタンス.演出開始()
	return 演出インスタンス


func _演出終了後の後処理(インスタンス: 演出基盤クラス)->void:
	var プレイヤー:プレイヤークラス=プレイヤー取得()
	プレイヤー.移動操作ロック=false
	インスタンス.queue_free()
	$"演出ルート".remove_child(インスタンス)
	get_node("NPC制御").show()
	プレイヤー.show()
	GUI.ムービー終了表示()
	if インスタンス.再生後発生ミッション and !インスタンス.再生後発生ミッション.is_empty():
		for i:ミッションデータ in インスタンス.再生後発生ミッション:
			データロガー.ミッションフラグ追加(i)
			
		GUI.ミッションGUI.ミッション更新()
	#仮置き↓
	await get_tree().create_timer(1).timeout
	移動完了.emit()
	# プレイヤーのカメラをメインに戻す処理などをここに書く


##プレイヤーを返す、再利用性のため
func プレイヤー取得()->プレイヤークラス:
	var 基本プレイヤー:プレイヤークラス=get_node_or_null("プレイヤー位置/プレイヤー")
	if 基本プレイヤー:
		return 基本プレイヤー
	return get_tree().get_first_node_in_group("プレイヤー")
