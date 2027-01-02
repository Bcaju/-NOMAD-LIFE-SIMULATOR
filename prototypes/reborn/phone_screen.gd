extends "res://mobile_controls.gd"
# Renders the exact existing apps into a small off-screen texture. All
# state-changing actions remain solely on the main HUD controller.
var source: Control
func setup_mirror(owner: Node3D,main_ui: Control) -> void:
    world=owner
    source=main_ui
    phone_device.setup(self,owner)
    phone_apps.setup(self,owner)
    phone_map=source.phone_map
    strong_overlay=true
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    set_process_input(false)
    set_process_unhandled_input(false)
func logical_size() -> Vector2: return Vector2(320,524)
func update_mirror() -> void:
    if not is_instance_valid(source): return
    phone_page=source.phone_page
    phone_device.skin=source.phone_device.skin
    phone_apps.amount=source.phone_apps.amount
    phone_apps.to_savings=source.phone_apps.to_savings
    queue_redraw()
func _draw() -> void:
    if not is_instance_valid(source) or not is_instance_valid(world.field_phone): return
    draw_set_transform(Vector2(-12,-12))
    phone_device.draw()
    draw_set_transform(Vector2.ZERO)
