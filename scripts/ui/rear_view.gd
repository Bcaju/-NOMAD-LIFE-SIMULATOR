extends TextureRect

var route:Label
var world
var feed:SubViewport
var lens:Camera3D
var elapsed:=0.0

func _init(scene,info:Label) -> void:
    route=info
    world=scene
    name="RearMirror"
    mouse_filter=MOUSE_FILTER_IGNORE
    expand_mode=EXPAND_IGNORE_SIZE
    flip_h=true
    hide()

func _process(dt:float) -> void:
    var car=world.vehicle
    var view=car.get_node("Camera")
    var side:=absf(view.yaw)>0.55
    visible=Settings.values.rear_view and not Settings.values.performance_mode and view.current and view.mode==1 and world.career.data.model!=5 and absf(view.yaw)<1.95 and get_parent().is_visible_in_tree()
    if not visible:
        if feed and (Settings.values.performance_mode or not Settings.values.rear_view):
            texture=null
            feed.queue_free()
            feed=null
        return
    if not feed:
        feed=SubViewport.new()
        feed.size=Vector2i(320,80)
        feed.render_target_update_mode=SubViewport.UPDATE_DISABLED
        add_child(feed)
        lens=Camera3D.new()
        lens.keep_aspect=Camera3D.KEEP_WIDTH
        lens.fov=85
        lens.far=115
        feed.add_child(lens)
        texture=feed.get_texture()
    var screen:=get_viewport_rect().size.x
    var left:=route.position.x+route.size.x+12 if route.visible else 187.0
    var right:=screen-342.0
    var width:=minf(256,screen*0.20)
    if right-left<width:
        position=Vector2((screen-width)/2,82)
    else:
        position=Vector2(clampf((screen-width)/2,left,right-width),15)
    if side:
        width=minf(width,182)
        position=Vector2(18 if view.yaw>0 else screen-width-18,get_viewport_rect().size.y*0.34)
    if size.x!=width:
        size=Vector2(width,width/4)
        queue_redraw()
    elapsed+=dt
    if elapsed<1.0/(10 if Settings.values.quality<2 else 20): return
    elapsed=0
    lens.global_transform=car.global_transform*Transform3D(Basis(Vector3.RIGHT,-0.089),Vector3(0,1.38,-2.66))
    if side:
        var sign_x:float=-signf(view.yaw)
        lens.global_transform=car.global_transform*Transform3D(Basis(Vector3.UP,-sign_x*0.21)*Basis(Vector3.RIGHT,-0.13),Vector3(sign_x*1.35,1.24,0.95))
    feed.render_target_update_mode=SubViewport.UPDATE_ONCE

func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO,size),Color("#151c22"),false,7,true)
    draw_line(Vector2(0,size.y),size,Color("#555f67"),1.5,true)
