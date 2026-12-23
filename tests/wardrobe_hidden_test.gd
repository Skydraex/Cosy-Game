extends SceneTree
const Wardrobe := preload("res://assets/custom/characters/v2/wardrobe.gd")
## Hidden-piece flag (Producer, AD r84): a piece under redesign is not offered in the creator, a saved look that uses it
## still loads and is drawn as its fallback, and review tests can show it with Wardrobe.show_hidden.
##   tools/godot.sh --headless -s res://tests/wardrobe_hidden_test.gd   -> "HIDDEN ok" / "HIDDEN FAIL"
func _init() -> void:
	var fails := 0
	var hid: Dictionary = Wardrobe.data().get("hidden", {})
	for k in hid:
		var cat := String(k).split("/")[0]
		var id := "ca_" + String(k).split("/")[1]
		var fb := String(hid[k])
		var listed: Array = Wardrobe.creator_list(cat, [{"id": id, "label": "x", "path": ""}, {"id": "ca_" + fb, "label": "y", "path": ""}])
		for e in listed:
			if String(e.id) == id:
				print("HIDDEN FAIL offered in creator: ", id); fails += 1
		for b in ["slim", "sturdy_m", "elder"]:
			var p: String = Wardrobe.path_for(cat, id, b)
			if not p.ends_with("/" + fb + ".glb"):
				print("HIDDEN FAIL not drawn as fallback: ", id, " ", b, " -> ", p); fails += 1
		Wardrobe.show_hidden = true
		if not Wardrobe.path_for(cat, id, "slim").ends_with("/" + String(k).split("/")[1] + ".glb"):
			print("HIDDEN FAIL show_hidden does not show ", id); fails += 1
		Wardrobe.show_hidden = false
		var ap := CharacterModel.sanitize({cat if cat != "bottom" else "legs": id})
		if String(ap.get(cat if cat != "bottom" else "legs", "")) != id:
			print("HIDDEN FAIL a saved look loses ", id, " (got ", ap.get(cat), ")"); fails += 1
		for b in ["slim", "sturdy_m"]:          # the model's own lookup (what is actually drawn)
			var mp: String = CharacterModel._v2_part_path(cat if cat != "bottom" else "legs", id, b)
			if not mp.ends_with("/" + fb + ".glb"):
				print("HIDDEN FAIL model draws ", mp, " for ", id, " on ", b); fails += 1
		print("HIDDEN ", k, " -> ", fb)
	print("HIDDEN ok" if fails == 0 else "HIDDEN FAIL")
	quit(1 if fails else 0)
