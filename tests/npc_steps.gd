extends RefCounted
## NPC team screenshot steps. Run:
##   tools/godot.sh --shot /tmp/n.png 8 --script=res://tests/npc_steps.gd [--npcout=/tmp/npc]
static func run(tree: SceneTree) -> void:
	var out := "/tmp/npc"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--npcout="): out = a.substr(9)
	var npcs = tree.root.get_node_or_null("Main/WorldRoot/NPCs")
	var smoke = tree.root.get_node("SmokeTest") if tree.root.has_node("SmokeTest") else null
	print("[npc] manager: ", npcs, " ids=", npcs.npc_ids() if npcs else [])
	for id in npcs.npc_ids():
		var v = npcs.get_npc(id)
		print("[npc] ", id, " at ", v.global_position, " state=", v.state, " do=", v.activity(), " anim=", v.net_anim)
