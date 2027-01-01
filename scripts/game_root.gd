extends Node

@onready var active_scene_container: Node = $ActiveScene
@onready var toast_label: Label = $ToastLayer/ToastPanel/ToastLabel
@onready var toast_panel: PanelContainer = $ToastLayer/ToastPanel

var _toast_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	toast_panel.visible = false
	GameRouter.attach_root(active_scene_container)
	GameRouter.toast_requested.connect(_on_toast_requested)
	GameRouter.reset_run_stats()

	if not GameCatalog.is_loaded:
		_on_toast_requested("Catalog boot error — check console output.")
	call_deferred("_boot_to_title")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		SaveManager.write_save()


func _boot_to_title() -> void:
	GameRouter.go_to_title()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_panel.visible = false


func _on_toast_requested(message: String) -> void:
	toast_label.text = message
	toast_panel.visible = true
	_toast_timer = 3.5
