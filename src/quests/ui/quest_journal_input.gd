class_name QuestJournalInput
extends Node
## Handles the J key (and Esc while our fallback journal is open). Lives under the HUD when the
## HUD has no panel registry, so it sees keys before the HUD's own _input.

var manager: QuestManager

func _input(e: InputEvent) -> void:
	if manager == null or not (e is InputEventKey) or not e.is_pressed() or e.is_echo(): return
	var fo := get_viewport().gui_get_focus_owner()
	if fo is LineEdit or fo is TextEdit: return
	var hud: Node = manager._hud
	if hud and "chat" in hud and hud.chat and "typing" in hud.chat and hud.chat.typing: return
	if hud and hud.has_method("_build_mode_active") and hud._build_mode_active(): return
	if not manager.external_open.is_empty(): return
	var open := manager.is_journal_open()
	if e.is_action_pressed("journal"):
		if not open and hud and hud.has_method("is_panel_open") and hud.is_panel_open() and not hud.has_method("register_panel"):
			return   # another panel is open: let the HUD own the screen
		manager.toggle_journal()
		get_viewport().set_input_as_handled()
	elif open and not (hud and hud.has_method("register_panel")):
		# fallback journal open: Esc closes it, other panel keys are swallowed
		if e.keycode == KEY_ESCAPE or e.is_action_pressed("pause"):
			manager.close_journal()
			get_viewport().set_input_as_handled()
			return
		for a in ["inventory", "skills_menu", "build_mode", "chat"]:
			if InputMap.has_action(a) and e.is_action_pressed(a):
				get_viewport().set_input_as_handled()
				return
