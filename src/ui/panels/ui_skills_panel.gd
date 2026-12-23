class_name UiSkillsPanel
extends UiInventoryPanel
## K: the CHARACTER SCREEN (SPEC v18) opened on its Skills section. Skills are always fully visible on the
## character screen (Tab); K is a shortcut that opens the same screen with the Skills block highlighted.

func _init() -> void:
	super()
	section = "skills"

func open(p_data: Dictionary) -> void:
	var d := p_data.duplicate()
	if not d.has("section"): d["section"] = "skills"
	super.open(d)
