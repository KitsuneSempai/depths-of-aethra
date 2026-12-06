extends Control

@onready var party_list_label: Label = $MarginContainer/MainVBox/PartyListLabel
@onready var confirm_button: Button = $MarginContainer/MainVBox/ActionsHBox/ConfirmButton

var party_builder := PartyBuilder.new()

func _ready() -> void:
	_refresh_ui()

func _on_add_tank_button_pressed() -> void:
	party_builder.add_hero_by_class(Actor.ClassId.TANK)
	_refresh_ui()

func _on_add_dps_button_pressed() -> void:
	party_builder.add_hero_by_class(Actor.ClassId.DPS)
	_refresh_ui()

func _on_add_healer_button_pressed() -> void:
	party_builder.add_hero_by_class(Actor.ClassId.HEALER)
	_refresh_ui()

func _on_add_mage_button_pressed() -> void:
	party_builder.add_hero_by_class(Actor.ClassId.MAGE)
	_refresh_ui()

func _on_clear_button_pressed() -> void:
	party_builder.clear_party()
	_refresh_ui()

func _on_back_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/MainMenuScreen.tscn")

func _on_confirm_button_pressed() -> void:
	if not party_builder.can_confirm():
		return
	RunSession.selected_party = party_builder.get_party()
	get_tree().change_scene_to_file("res://scenes/ui/DungeonScreen.tscn")
	var party := party_builder.get_party()
	print("[PartyBuilder] Отряд подтверждён (", party.size(), " героев):")
	for hero in party:
		print(" - ", hero.display_name, " | HP:", hero.max_hp, " MP:", hero.max_mana)
	# На следующих шагах здесь будем передавать собранный отряд в RunController

func _refresh_ui() -> void:
	var party := party_builder.get_party()
	if party.is_empty():
		party_list_label.text = "Отряд пуст (0/4)"
	else:
		var lines: PackedStringArray = []
		for i in range(party.size()):
			var h := party[i]
			lines.append("%d. %s (HP %d, MP %d)" % [i + 1, h.display_name, h.max_hp, h.max_mana])
		party_list_label.text = "Состав (%d/4):\n%s" % [party.size(), "\n".join(lines)]

	confirm_button.disabled = not party_builder.can_confirm()
	
