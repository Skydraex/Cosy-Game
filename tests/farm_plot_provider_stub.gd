extends Node3D
## Test stand-in for the SPEC v12 home-plot system: four ordinary plots plus two far-away instanced ones.
func plot_count() -> int: return 6
func plot_center(pid: int) -> Vector3:
	return Layout.plot_center(pid) if pid < 4 else Vector3(5000, 0, 2000 + (pid - 5) * 200)
