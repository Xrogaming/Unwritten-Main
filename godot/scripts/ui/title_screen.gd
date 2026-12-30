extends Control

@onready var continue_btn: Button = $Center/Panel/Margin/VBox/ContinueBtn
@onready var new_game_btn: Button = $Center/Panel/Margin/VBox/NewGameBtn
@onready var settings_btn: Button = $Center/Panel/Margin/VBox/SettingsBtn
@onready var status_label: Label = $Center/Panel/Margin/VBox/StatusLabel

@onready var settings_panel: PanelContainer = $SettingsPanel
@onready var music_slider: HSlider = $SettingsPanel/Margin/VBox/MusicRow/MusicSlider
@onready var sfx_slider: HSlider = $SettingsPanel/Margin/VBox/SfxRow/SfxSlider
@onready var parry_slider: HSlider = $SettingsPanel/Margin/VBox/ParryRow/ParrySlider
@onready var vibration_check: CheckButton = $SettingsPanel/Margin/VBox/VibrationCheck
@onready var quality_option: OptionButton = $SettingsPanel/Margin/VBox/QualityRow/QualityOption
@onready var close_settings_btn: Button = $SettingsPanel/Margin/VBox/CloseSettingsBtn

@onready var confirm_panel: PanelContainer = $ConfirmNewGamePanel
@onready var confirm_yes_btn: Button = $ConfirmNewGamePanel/Margin/VBox/BtnRow/ConfirmYesBtn
@onready var confirm_no_btn: Button = $ConfirmNewGamePanel/Margin/VBox/BtnRow/ConfirmNoBtn


func _ready() -> void:
	get_tree().paused = false
	AudioManager.set_track("title")

	var has_save: bool = GameState.has_save_file()
	if has_save:
		GameState.load_game()
		continue_btn.disabled = false
		var arc_num: int = GameState.get_current_arc_number()
		var chapter_lbl: String = "Completed" if GameState.game_completed else ("Arc %d" % arc_num)
		var q_data: Dictionary = DataRegistry.get_quest(GameState.active_quest_id)
		var q_title: String = String(q_data.get("title", GameState.active_quest_id))
		status_label.text = "Saved: %s — %s" % [chapter_lbl, q_title]
	else:
		continue_btn.disabled = true
		status_label.text = "No save found. Begin Arc 1: The Gravedigger."

	continue_btn.pressed.connect(_on_continue_pressed)
	new_game_btn.pressed.connect(_on_new_game_pressed)
	settings_btn.pressed.connect(_on_open_settings)
	close_settings_btn.pressed.connect(_on_close_settings)
	confirm_yes_btn.pressed.connect(_start_fresh_game)
	confirm_no_btn.pressed.connect(func(): confirm_panel.visible = false)

	quality_option.clear()
	quality_option.add_item("Low (30 FPS)", 0)
	quality_option.add_item("Balanced (45 FPS)", 1)
	quality_option.add_item("High (60 FPS)", 2)

	music_slider.value = GameState.music_volume
	sfx_slider.value = GameState.sfx_volume
	parry_slider.value = GameState.parry_window_bonus
	vibration_check.button_pressed = GameState.vibration_enabled
	quality_option.selected = int(GameState.active_quality)

	music_slider.value_changed.connect(func(v: float):
		GameState.music_volume = v
		AudioManager.apply_volumes()
		GameState.save_settings()
	)
	sfx_slider.value_changed.connect(func(v: float):
		GameState.sfx_volume = v
		AudioManager.apply_volumes()
		GameState.save_settings()
	)
	parry_slider.value_changed.connect(func(v: float):
		GameState.parry_window_bonus = v
		GameState.save_settings()
	)
	vibration_check.toggled.connect(func(on: bool):
		GameState.vibration_enabled = on
		GameState.save_settings()
		if on:
			AudioManager.vibrate(35)
	)
	quality_option.item_selected.connect(func(idx: int):
		GameState.apply_quality_preset(idx)
		GameState.save_settings()
	)


func _on_continue_pressed() -> void:
	AudioManager.play_sfx("ui")
	if not GameState.has_save_file():
		return
	GameState.load_game()
	var target: String = GameState.active_scene_path
	if not GameState.is_valid_scene_path(target):
		target = GameState.ARC1_SCENE_PATH
	get_tree().change_scene_to_file(target)


func _on_new_game_pressed() -> void:
	AudioManager.play_sfx("ui")
	if GameState.has_save_file():
		confirm_panel.visible = true
	else:
		_start_fresh_game()


func _start_fresh_game() -> void:
	AudioManager.play_sfx("ui")
	confirm_panel.visible = false
	GameState.reset_new_game()
	get_tree().change_scene_to_file(GameState.ARC1_SCENE_PATH)


func _on_open_settings() -> void:
	AudioManager.play_sfx("ui")
	settings_panel.visible = true


func _on_close_settings() -> void:
	AudioManager.play_sfx("ui")
	settings_panel.visible = false
