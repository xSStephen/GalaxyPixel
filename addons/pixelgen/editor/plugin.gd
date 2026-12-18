@tool
extends EditorPlugin
## Adds the PixelGen dock, and opens "*.pixelgen.tres" assets in it.

const DockPanel := preload("res://addons/pixelgen/editor/dock.gd")
const SelfTest := preload("res://addons/pixelgen/editor/selftest.gd")

var panel: Control
var _dock: Control


func _enter_tree() -> void:
	panel = DockPanel.new()
	if ClassDB.class_exists("EditorDock"):
		# Godot 4.6+: docks are EditorDock containers.
		_dock = ClassDB.instantiate("EditorDock")
		_dock.set("title", "PixelGen")
		_dock.set("layout_key", "PixelGen")
		_dock.set("default_slot", 4) # EditorDock.DOCK_SLOT_RIGHT_UL
		_dock.add_child(panel)
		call("add_dock", _dock)
	else:
		add_control_to_dock(DOCK_SLOT_RIGHT_UL, panel)
	if "--pixelgen-selftest" in OS.get_cmdline_user_args():
		var test := SelfTest.new()
		test.plugin = self
		panel.add_child(test)
		test.run.call_deferred()


func _exit_tree() -> void:
	if _dock:
		call("remove_dock", _dock)
		_dock.queue_free()
	else:
		remove_control_from_docks(panel)
		panel.queue_free()


func _handles(object: Object) -> bool:
	return object is PixelGenAsset


func _edit(object: Object) -> void:
	if object is PixelGenAsset:
		panel.load_asset(object)
		if _dock and _dock.has_method("make_visible"):
			_dock.call("make_visible")
