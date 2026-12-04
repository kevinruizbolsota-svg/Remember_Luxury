extends SceneTree
func _initialize():
	print("SMOKE_START")
	call_deferred("_finish")
func _finish():
	print("SMOKE_DONE")
	quit()
