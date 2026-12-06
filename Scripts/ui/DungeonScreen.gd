extends Control

const MAIN_MENU_SCENE_PATH := "res://scenes/ui/MainMenuScreen.tscn"
const LeaderboardSystemScript: GDScript = preload("res://Scripts/infrastructure/LeaderboardSystem.gd")

@onready var floor_label: Label = $MarginContainer/RootVBox/TopBar/FloorLabel
@onready var resources_label: Label = $MarginContainer/RootVBox/TopBar/ResourcesLabel
@onready var phase_label: Label = $MarginContainer/RootVBox/TopBar/PhaseLabel
@onready var map_view: RichTextLabel = $MarginContainer/RootVBox/CenterHBox/MapView
@onready var party_status_label: Label = $MarginContainer/RootVBox/CenterHBox/SidePanel/PartyStatusLabel
@onready var log_label: RichTextLabel = $MarginContainer/RootVBox/LogLabel

@onready var up_button: Button = $MarginContainer/RootVBox/CenterHBox/SidePanel/MoveGrid/UpButton
@onready var left_button: Button = $MarginContainer/RootVBox/CenterHBox/SidePanel/MoveGrid/LeftButton
@onready var down_button: Button = $MarginContainer/RootVBox/CenterHBox/SidePanel/MoveGrid/DownButton
@onready var right_button: Button = $MarginContainer/RootVBox/CenterHBox/SidePanel/MoveGrid/RightButton

@onready var attack_button: Button = $MarginContainer/RootVBox/CenterHBox/SidePanel/CombatBox/AttackButton
@onready var skill1_button: Button = $MarginContainer/RootVBox/CenterHBox/SidePanel/CombatBox/Skill1Button
@onready var skill2_button: Button = $MarginContainer/RootVBox/CenterHBox/SidePanel/CombatBox/Skill2Button
@onready var item_button: Button = $MarginContainer/RootVBox/CenterHBox/SidePanel/CombatBox/ItemButton
@onready var defend_button: Button = $MarginContainer/RootVBox/CenterHBox/SidePanel/CombatBox/DefendButton

@onready var end_run_overlay: Control = $EndRunOverlay
@onready var result_title_label: Label = $EndRunOverlay/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ResultTitleLabel
@onready var result_reason_label: Label = $EndRunOverlay/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ResultReason
@onready var retry_button: Button = $EndRunOverlay/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ButtonsHBox/RetryButton
@onready var menu_button: Button = $EndRunOverlay/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ButtonsHBox/MenuButton

var controller := RunController.new()
var _party_classes: Array[Actor.ClassId] = []

func _ready() -> void:
	for btn in [
		up_button, down_button, left_button, right_button,
		attack_button, skill1_button, skill2_button, item_button, defend_button,
		retry_button, menu_button
	]:
		btn.focus_mode = Control.FOCUS_NONE

	_party_classes = _extract_party_classes(RunSession.selected_party)

	controller.log_emitted.connect(_append_log)
	controller.phase_changed.connect(func(_p): _refresh_all())
	controller.floor_changed.connect(func(_d, _f): _refresh_all())
	controller.run_finished.connect(_on_run_finished)
	controller.combat.turn_changed.connect(func(_a, _i): _refresh_all())
	controller.combat.action_executed.connect(func(_s): _refresh_all())

	up_button.pressed.connect(func(): controller.move(Vector2i.UP))
	down_button.pressed.connect(func(): controller.move(Vector2i.DOWN))
	left_button.pressed.connect(func(): controller.move(Vector2i.LEFT))
	right_button.pressed.connect(func(): controller.move(Vector2i.RIGHT))

	attack_button.pressed.connect(_on_attack_pressed)
	skill1_button.pressed.connect(_on_skill1_pressed)
	skill2_button.pressed.connect(_on_skill2_pressed)
	item_button.pressed.connect(_on_item_pressed)
	defend_button.pressed.connect(_on_defend_pressed)

	retry_button.pressed.connect(_on_retry_pressed)
	menu_button.pressed.connect(_on_menu_pressed)

	_start_fresh_run()

func _start_fresh_run() -> void:
	end_run_overlay.visible = false
	log_label.clear()

	var fresh_party := _build_fresh_party(_party_classes)
	RunSession.selected_party = fresh_party
	controller.start_run(fresh_party, 1, RunSession.seed_value)
	_refresh_all()

func _extract_party_classes(existing_party: Array[Hero]) -> Array[Actor.ClassId]:
	var result: Array[Actor.ClassId] = []
	for h in existing_party:
		if h is Hero:
			result.append(h.class_id)
	if result.is_empty():
		result = [
			Actor.ClassId.TANK,
			Actor.ClassId.DPS,
			Actor.ClassId.HEALER,
			Actor.ClassId.MAGE
		]
	return result

func _build_fresh_party(classes: Array[Actor.ClassId]) -> Array[Hero]:
	var built: Array[Hero] = []
	for i in range(classes.size()):
		built.append(PartyBuilder.create_hero(classes[i], i + 1))
	return built

func _on_run_finished(victory: bool, reason: String) -> void:
	_refresh_all()

	var elapsed_sec: int = int(controller.last_time_seconds) if "last_time_seconds" in controller else 0
	var final_score: int = int(controller.last_score) if "last_score" in controller else (maxi(1, controller.current_depth) * 1000 - elapsed_sec)
	var nick: String = str(ProfileManager.player_nickname) if "player_nickname" in ProfileManager and not str(ProfileManager.player_nickname).is_empty() else "Игрок"
	var guid: String = str(ProfileManager.player_guid) if "player_guid" in ProfileManager else ""

	var submitted: Dictionary = LeaderboardSystemScript.submit_score(guid, nick, controller.current_depth, elapsed_sec)
	final_score = int(submitted.get("score", final_score))
	nick = str(submitted.get("nickname", nick))

	result_title_label.text = "ПОБЕДА!" if victory else "ПОРАЖЕНИЕ"
	result_reason_label.text = "%s\nИгрок: %s | Этаж: %d | Время: %d сек | Очки: %d" % [
		reason,
		nick,
		controller.current_depth,
		elapsed_sec,
		final_score
	]
	end_run_overlay.visible = true

func _on_retry_pressed() -> void:
	print("RETRY CLICKED")
	_start_fresh_run()

func _on_menu_pressed() -> void:
	print("MENU CLICKED")
	end_run_overlay.visible = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)

func _unhandled_input(event: InputEvent) -> void:
	if end_run_overlay.visible:
		return
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	if controller.phase == RunController.RunPhase.EXPLORING:
		var dir := Vector2i.ZERO
		if key_event.is_action("ui_up") or key_event.keycode == KEY_W:
			dir = Vector2i.UP
		elif key_event.is_action("ui_down") or key_event.keycode == KEY_S:
			dir = Vector2i.DOWN
		elif key_event.is_action("ui_left") or key_event.keycode == KEY_A:
			dir = Vector2i.LEFT
		elif key_event.is_action("ui_right") or key_event.keycode == KEY_D:
			dir = Vector2i.RIGHT

		if dir != Vector2i.ZERO:
			controller.move(dir)
			_refresh_all()
			get_viewport().set_input_as_handled()
		return

	var current_actor := controller.combat.get_current_actor()
	if controller.phase == RunController.RunPhase.COMBAT and (current_actor is Hero):
		if key_event.is_action("ui_accept") or key_event.keycode == KEY_SPACE:
			_on_attack_pressed()
			get_viewport().set_input_as_handled()
		elif key_event.keycode == KEY_1:
			_on_skill1_pressed()
			get_viewport().set_input_as_handled()
		elif key_event.keycode == KEY_2:
			_on_skill2_pressed()
			get_viewport().set_input_as_handled()
		elif key_event.keycode == KEY_3:
			_on_item_pressed()
			get_viewport().set_input_as_handled()
		elif key_event.keycode == KEY_4 or key_event.keycode == KEY_H:
			_on_defend_pressed()
			get_viewport().set_input_as_handled()

func _on_attack_pressed() -> void:
	var target := _first_alive_enemy()
	if target != null:
		controller.combat.perform_basic_attack(target)
	_refresh_all()

func _on_skill1_pressed() -> void:
	_use_skill_at_index(0)

func _on_skill2_pressed() -> void:
	_use_skill_at_index(1)

func _use_skill_at_index(skill_index: int) -> void:
	var actor := controller.combat.get_current_actor()
	if not (actor is Hero) or skill_index < 0 or skill_index >= actor.skills.size():
		return
	var skill: Skill = actor.skills[skill_index]
	var target: Actor = null
	if skill.effect != null and skill.effect.heal_amount > 0 and skill.effect.damage == 0:
		target = _best_heal_target(actor)
	else:
		target = _first_alive_enemy()
	if target != null:
		controller.combat.perform_skill(skill, target)
	_refresh_all()

func _on_item_pressed() -> void:
	var actor := controller.combat.get_current_actor()
	if actor is Hero:
		controller.combat.perform_use_item(actor)
	_refresh_all()

func _on_defend_pressed() -> void:
	controller.combat.perform_defend()
	_refresh_all()

func _first_alive_enemy() -> Enemy:
	for e in controller.combat.enemies:
		if e is Enemy and e.is_alive():
			return e
	return null
func _best_heal_target(caster: Hero) -> Actor:
	var best: Actor = caster
	var missing_hp := -1
	for h in controller.party:
		if h is Hero and h.is_alive():
			var diff := h.max_hp - h.hp
			if diff > missing_hp:
				missing_hp = diff
				best = h
	return best

func _append_log(msg: String) -> void:
	log_label.append_text(msg + "\n")

func _refresh_all() -> void:
	floor_label.text = "Этаж: %d" % controller.current_depth
	resources_label.text = "Свет: %d/%d | Провизия: %d/%d" % [
		controller.resources.light,
		controller.resources.max_light,
		controller.resources.supplies,
		controller.resources.max_supplies
	]
	phase_label.text = "Состояние: %s" % _phase_name(controller.phase)

	var is_exploring := controller.phase == RunController.RunPhase.EXPLORING and not end_run_overlay.visible
	up_button.disabled = not is_exploring
	down_button.disabled = not is_exploring
	left_button.disabled = not is_exploring
	right_button.disabled = not is_exploring

	var current_actor := controller.combat.get_current_actor()
	var can_combat := controller.phase == RunController.RunPhase.COMBAT and (current_actor is Hero) and not end_run_overlay.visible
	attack_button.disabled = not can_combat
	skill1_button.disabled = not can_combat
	skill2_button.disabled = not can_combat
	if current_actor is Hero:
		skill1_button.text = current_actor.skills[0].skill_name if current_actor.skills.size() > 0 else "Умение 1"
		skill2_button.text = current_actor.skills[1].skill_name if current_actor.skills.size() > 1 else "Умение 2"
	else:
		skill1_button.text = "Умение 1"
		skill2_button.text = "Умение 2"
	item_button.disabled = not can_combat
	defend_button.disabled = not can_combat

	_render_party_status(current_actor)
	_render_map()

func _render_party_status(current_actor: Actor) -> void:
	var lines: PackedStringArray = ["[Отряд]"]
	for h in controller.party:
		var mark := " ◀ Ход" if h == current_actor else ""
		var charges := h.item_slot.charges if h.item_slot != null else 0
		lines.append("%s: HP %d/%d | MP %d/%d | Зелий:%d%s" % [
			h.display_name, h.hp, h.max_hp, h.mana, h.max_mana, charges, mark
		])

	if controller.phase == RunController.RunPhase.COMBAT:
		lines.append("")
		lines.append("[Враги]")
		for e in controller.combat.enemies:
			lines.append("%s: HP %d/%d" % [e.display_name, e.hp, e.max_hp])

	party_status_label.text = "\n".join(lines)

func _render_map() -> void:
	var f := controller.exploration.current_floor
	if f == null:
		map_view.text = "Карта не загружена"
		return

	var p_pos := controller.exploration.player_pos
	var rows: PackedStringArray = []
	for y in range(f.height):
		var line := ""
		for x in range(f.width):
			var pos := Vector2i(x, y)
			if not f.is_explored(pos):
				line += "  "
				continue
			if pos == p_pos:
				line += "@ "
			elif f.enemies.has(pos):
				var enemy: Enemy = f.enemies[pos]
				line += "B " if enemy.enemy_type == Actor.EnemyType.BOSS else "E "
			elif f.objects.has(pos):
				line += "C " if f.objects[pos] == Floor.ObjectType.CHEST else "T "
			else:
				match f.get_tile(pos):
					Floor.TileType.WALL:
						line += "# "
					Floor.TileType.FLOOR:
						line += ". "
					Floor.TileType.CORRIDOR:
						line += "+ "
					Floor.TileType.EXIT:
						line += "> "
		rows.append(line)

	map_view.text = "[code]" + "\n".join(rows) + "[/code]"

func _phase_name(p: RunController.RunPhase) -> String:
	match p:
		RunController.RunPhase.EXPLORING:
			return "Исследование"
		RunController.RunPhase.COMBAT:
			return "Бой"
		RunController.RunPhase.VICTORY:
			return "Победа!"
		RunController.RunPhase.GAME_OVER:
			return "Поражение"
		_:
			return "Ожидание"
