class_name RunController
extends RefCounted

enum RunPhase {
	IDLE,
	EXPLORING,
	COMBAT,
	VICTORY,
	GAME_OVER
}

signal run_started(depth: int)
signal floor_changed(depth: int, floor_data: Floor)
signal phase_changed(new_phase: RunPhase)
signal log_emitted(message: String)
signal run_finished(victory: bool, reason: String)

var party: Array[Hero] = []
var current_depth: int = 1
var phase: RunPhase = RunPhase.IDLE

var generator: DungeonGenerator = DungeonGenerator.new()
var exploration: ExplorationSystem = ExplorationSystem.new()
var resources: ResourceSystem = ResourceSystem.new()
var combat: CombatSystem = CombatSystem.new()

var network_client: NetworkClient = null
var player_guid: String = ""
var player_nickname: String = "Игрок"

var _pending_enemy_pos: Vector2i = Vector2i(-1, -1)
var _run_start_msec: int = 0
var _restored_elapsed_seconds: int = 0
var last_time_seconds: int = 0
var last_score: int = 0

func _init() -> void:
	exploration.attach_resource_system(resources)
	exploration.moved.connect(_on_player_moved)
	exploration.encounter_started.connect(_on_encounter_started)
	exploration.object_interacted.connect(_on_object_interacted)
	exploration.exit_reached.connect(_on_exit_reached)
	exploration.action_blocked.connect(_on_action_blocked)

	resources.light_depleted.connect(_on_light_depleted)
	resources.supplies_depleted.connect(_on_supplies_depleted)

	combat.action_executed.connect(_on_combat_action_executed)
	combat.combat_ended.connect(_on_combat_ended)

func attach_rating_client(p_network_client: NetworkClient, p_guid: String = "", p_nickname: String = "Игрок") -> void:
	network_client = p_network_client
	if not p_guid.strip_edges().is_empty():
		player_guid = p_guid.strip_edges()
	if not p_nickname.strip_edges().is_empty():
		player_nickname = p_nickname.strip_edges()

func get_elapsed_seconds() -> int:
	if _run_start_msec <= 0:
		return maxi(0, _restored_elapsed_seconds)
	var session_sec := maxi(0, int((Time.get_ticks_msec() - _run_start_msec) / 1000.0))
	return maxi(0, _restored_elapsed_seconds) + session_sec

func start_run(p_party: Array[Hero], start_depth: int = 1, seed_value: int = 0) -> void:
	_run_start_msec = Time.get_ticks_msec()
	_restored_elapsed_seconds = 0
	last_time_seconds = 0
	last_score = 0
	party = p_party.duplicate()
	exploration.attach_party(party)
	for h in party:
		if h.item_slot == null:
			h.item_slot = Item.new("heal_potion", "Зелье лечения", 2, Effect.new(0, 25))

	generator = DungeonGenerator.new(seed_value)
	resources = ResourceSystem.new()
	exploration.attach_resource_system(resources)
	resources.light_depleted.connect(_on_light_depleted)
	resources.supplies_depleted.connect(_on_supplies_depleted)

	current_depth = maxi(1, start_depth)
	_load_depth(current_depth)
	_set_phase(RunPhase.EXPLORING)
	RunSaveService.save_run_state(self)
	log_emitted.emit("Забег начат! Этаж %d." % current_depth)
	run_started.emit(current_depth)

func resume_saved_run() -> bool:
	var state: Dictionary = RunSaveService.load_run_state()
	if state.is_empty():
		return false
	var loaded_party: Array[Hero] = state.get("party", [])
	if loaded_party.is_empty():
		return false

	_run_start_msec = Time.get_ticks_msec()
	_restored_elapsed_seconds = maxi(0, int(state.get("elapsed_seconds", 0)))
	last_time_seconds = 0
	last_score = 0
	party = loaded_party.duplicate()
	exploration.attach_party(party)

	var seed_val: int = int(state.get("seed", 0))
	generator = DungeonGenerator.new(seed_val)
	resources = ResourceSystem.new()
	resources.light = maxi(0, int(state.get("light", resources.light)))
	resources.supplies = maxi(0, int(state.get("supplies", resources.supplies)))
	exploration.attach_resource_system(resources)
	resources.light_depleted.connect(_on_light_depleted)
	resources.supplies_depleted.connect(_on_supplies_depleted)

	current_depth = maxi(1, int(state.get("depth", 1)))
	_load_depth(current_depth)
	_set_phase(RunPhase.EXPLORING)
	RunSaveService.save_run_state(self)
	log_emitted.emit("Забег восстановлен! Этаж %d." % current_depth)
	run_started.emit(current_depth)
	return true

func move(dir: Vector2i) -> void:
	if phase != RunPhase.EXPLORING:
		return
	exploration.move_step(dir)
	_check_party_alive("Отряд пал от истощения во тьме.")

func _load_depth(depth: int) -> void:
	current_depth = maxi(1, depth)
	var floor_data := generator.generate_floor(current_depth)
	exploration.start_floor(floor_data, resources.get_vision_radius())
	floor_changed.emit(current_depth, floor_data)

func _set_phase(new_phase: RunPhase) -> void:
	if phase == new_phase:
		return
	phase = new_phase
	phase_changed.emit(phase)

func _on_player_moved(new_pos: Vector2i) -> void:
	log_emitted.emit("Позиция: (%d, %d) | Свет: %d | Провизия: %d" % [
		new_pos.x, new_pos.y, resources.light, resources.supplies
	])

func _on_action_blocked(reason: String) -> void:
	log_emitted.emit(reason)

func _on_encounter_started(enemy: Enemy, pos: Vector2i) -> void:
	_pending_enemy_pos = pos
	_set_phase(RunPhase.COMBAT)
	log_emitted.emit("Бой! Противник: %s (HP %d)" % [enemy.display_name, enemy.hp])
	combat.start_combat(party, [enemy])

func _on_object_interacted(obj_type: Floor.ObjectType, pos: Vector2i) -> void:
	match obj_type:
		Floor.ObjectType.CHEST:
			resources.restore_light(20)
			resources.restore_supplies(20)
			for h in party:
				if h.is_alive():
					h.heal(15)
			log_emitted.emit("На сундуке в (%d, %d): +20 света, +20 провизии, +15 HP живым!" % [pos.x, pos.y])
		Floor.ObjectType.TRAP:
			for h in party:
				if h.is_alive():
					var dmg := h.take_damage(10)
					log_emitted.emit("Ловушка в (%d, %d)! %s получает %d урона." % [pos.x, pos.y, h.display_name, dmg])
			_check_party_alive("Отряд погиб от ловушки.")

func _on_exit_reached(depth: int) -> void:
	var next_depth := maxi(1, depth) + 1
	resources.restore_light(15)
	resources.restore_supplies(10)
	_load_depth(next_depth)
	RunSaveService.save_run_state(self)
	log_emitted.emit("Спуск на этаж %d!" % next_depth)

func _on_light_depleted() -> void:
	log_emitted.emit("Свет погас! Обзор сужен до минимума.")

func _on_supplies_depleted(starvation_damage: int) -> void:
	log_emitted.emit("Провизия закончилась! Герои теряют %d HP." % starvation_damage)

func _on_combat_action_executed(summary: String) -> void:
	log_emitted.emit(summary)

func _on_combat_ended(victory: bool, reason: String) -> void:
	if victory:
		if _pending_enemy_pos != Vector2i(-1, -1):
			var defeated_enemy: Variant = exploration.current_floor.enemies.get(_pending_enemy_pos, null) if exploration.current_floor != null else null
			exploration.clear_enemy_at(_pending_enemy_pos)
			_pending_enemy_pos = Vector2i(-1, -1)
			if defeated_enemy is Enemy and defeated_enemy.enemy_type == Actor.EnemyType.BOSS:
				_set_phase(RunPhase.EXPLORING)
				log_emitted.emit("Босс этажа повержен! Выход открыт.")
				return
		_set_phase(RunPhase.EXPLORING)
		log_emitted.emit("Победа в бою! Продолжаем исследование.")
	else:
		_pending_enemy_pos = Vector2i(-1, -1)
		_set_phase(RunPhase.GAME_OVER)
		RunSaveService.clear_save()
		_finalize_run_score()
		log_emitted.emit("Поражение: %s" % reason)
		run_finished.emit(false, reason)

func _finalize_run_score() -> void:
	last_time_seconds = get_elapsed_seconds()
	last_score = LeaderboardSystem.calculate_score(current_depth, last_time_seconds)
	_submit_final_score()

func _submit_final_score() -> void:
	var guid_to_use := player_guid
	if guid_to_use.is_empty() and Engine.has_singleton("ProfileManager"):
		var pm := Engine.get_singleton("ProfileManager")
		if "player_guid" in pm:
			guid_to_use = str(pm.player_guid)
	if network_client != null and network_client.has_method("submit_result"):
		network_client.submit_result(guid_to_use, player_nickname, last_score, current_depth, last_time_seconds)
	else:
		var local_res: Dictionary = LeaderboardSystem.submit_score(guid_to_use, player_nickname, current_depth, last_time_seconds)
		if local_res.has("entries"):
			LeaderboardCache.save_leaderboard(local_res["entries"], -1)

func _check_party_alive(fail_reason: String) -> void:
	if phase == RunPhase.GAME_OVER or phase == RunPhase.VICTORY:
		return
	for h in party:
		if h.is_alive():
			return
	_set_phase(RunPhase.GAME_OVER)
	RunSaveService.clear_save()
	_finalize_run_score()
	log_emitted.emit(fail_reason)
	run_finished.emit(false, fail_reason)
