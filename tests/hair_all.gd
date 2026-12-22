extends Node
## Runs the hair kit checks back to back in ONE engine start (the engine queue is slow):
##   ... res://tests/hair_all.tscn -- --out=/tmp/dir [--only=look,grid,sway]
## look -> <out>/look_{front,side,back}.png and look2_* (other 4 styles); grid -> <out>/grid/<build>_{front,back}.png;
## sway -> <out>/sway_<style>/f_NN.png for braided_pigtails, long_waves, long_curls.
func _ready() -> void:
	var a := {}
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--"):
			var kv := x.substr(2).split("=", true, 1)
			a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var out := String(a.get("out", "/tmp/hair_all"))
	var only: PackedStringArray = String(a.get("only", "look,grid,sway")).split(",")
	var jobs: Array = []
	if "look" in only:
		var four := {"styles": "long_waves,braided_pigtails,shoulder_straight,long_curls", "kit_face": "1"}
		var short := {"styles": "tousled_crop,side_part,pixie,swept_undercut", "colors": "#d0702e,#2a2321,#a0472a,#e8c473", "kit_face": "1"}
		var other := {"styles": "swept_undercut,bob_fringe,messy_bun,curly_crop", "colors": "#b9b9c2,#4a2a1c,#b5482a,#2b1a14", "kit_face": "1"}
		for v in [["look", four, {}], ["look2", other, {}], ["look_int", four, {"light": "interior"}],
				["look_hats", four, {"hats": "ca_straw_hat,ca_beanie,ca_cap,ca_flower_crown"}],
				["look2_hats", other, {"hats": "ca_beanie,ca_straw_hat,ca_bear_hat,ca_cap"}],
				["look3", short, {}], ["look3_hats", short, {"hats": "ca_beanie,ca_cap,ca_bandana,ca_straw_hat"}]]:
			var d: Dictionary = (v[1] as Dictionary).duplicate()
			d.merge(v[2])
			d["out"] = out + "/" + String(v[0]) + ".png"
			jobs.append(["hair_look", d])
	if "sway" in only:
		for st in String(a.get("sway", "braided_pigtails,long_waves,long_curls")).split(","):
			jobs.append(["hair_sway", {"out": out + "/sway_" + st, "hair": st}])
	if "grid" in only:
		var g := {"out": out + "/grid", "kit_face": "1"}
		if a.has("builds"): g["builds"] = a.builds
		jobs.append(["hair_grid", g])
	for j in jobs:
		DirAccess.make_dir_recursive_absolute(String(j[1].out).get_base_dir() if String(j[1].out).ends_with(".png") else String(j[1].out))
		Engine.set_meta("hair_args", j[1])
		var n: Node = (load("res://tests/%s.tscn" % j[0]) as PackedScene).instantiate()
		add_child(n)
		await n.tree_exited
		print("HAIRALL finished ", j[0], " ", j[1])
		await get_tree().process_frame
	print("HAIRALL done")
	get_tree().quit()
