extends Control

var world
var destination := Vector2.ZERO
var title := "Job"

func _draw() -> void:
    var center := Vector2(92, 88)
    var p: Vector3 = world.actor().position
    var pos := Vector2(p.x, p.z)
    draw_circle(center, 80, Color("#112932df"))
    draw_arc(center, 80, 0, TAU, 64, Color.SKY_BLUE, 2)
    for z in range(-310, 310, 10):
        var point := Vector2(world.terrain.road_center(p.z + z) - p.x, z) * 0.24
        if point.length() < 76:
            draw_circle(center + point, 2, Color.LIGHT_GRAY)
    for site in world.career.SITES.values():
        var offset: Vector2 = (site - pos) * 0.24
        if offset.length() < 75:
            draw_circle(center + offset, 3, Color.AQUAMARINE)
    var forward: Vector3 = world.actor_basis().z
    draw_line(center, center + Vector2(forward.x, forward.z) * 16, Color.WHITE, 4)
    draw_circle(center, 4, Color.WHITE)
    var diff := destination - pos
    draw_circle(center + (diff * 0.24).limit_length(74), 5, Color.GOLD)
    draw_string(ThemeDB.fallback_font, Vector2(85, 25), "N")
    draw_string(ThemeDB.fallback_font, Vector2(6, 187), "%s • %dm" % [title, diff.length()], HORIZONTAL_ALIGNMENT_CENTER, 172, 16, Color.GOLD)
