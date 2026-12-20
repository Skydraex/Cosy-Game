extends Node3D
## Test stand-in for the SPEC v12 home-plot system: the four Layout plots plus two far-away instanced ones.
func plot_count() -> int: return 6
func plot_center(pid: int) -> Vector3:
	return Layout.PLOTS[pid] if pid < Layout.PLOTS.size() else Vector3(5000, 0, 2000 + (pid - 5) * 200)
