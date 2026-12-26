extends RefCounted

const ACCENT := Color("#70baff")
const SURFACE := Color("#101723ed")
const EDGE := Color("#d0e5ff38")

static func card(fill:Color, edge:Color, radius:=12) -> StyleBoxFlat:
    var skin := StyleBoxFlat.new()
    skin.bg_color = fill
    skin.border_color = edge
    skin.set_border_width_all(1)
    skin.set_corner_radius_all(radius)
    skin.content_margin_left = 12
    skin.content_margin_right = 12
    return skin

static func apply(button:Button, primary:=false) -> void:
    var fill := Color("#1766ed") if primary else SURFACE
    button.add_theme_stylebox_override("normal",card(fill,EDGE))
    button.add_theme_stylebox_override("hover",card(fill.lightened(0.12),ACCENT))
    button.add_theme_stylebox_override("pressed",card(Color("#1858bd"),ACCENT))
    button.add_theme_stylebox_override("disabled",card(Color("#12192799"),Color.TRANSPARENT))
    button.add_theme_stylebox_override("focus",card(Color.TRANSPARENT,ACCENT))
    button.add_theme_color_override("font_color",Color("#f2f6ff"))
    button.add_theme_color_override("font_disabled_color",Color("#8393ac"))

static func reveal(node:Control) -> void:
    node.modulate.a = 0.25
    node.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(node,"modulate:a",1.0,0.16)
