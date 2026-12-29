extends RefCounted

# A short, replayable route on the existing valley terrain, not surveyed coordinates.
const CAMP:=Vector2(-457,110)
const FORD:=Vector2(-348.3,90)
enum Stage { PUMP, EAST, WATER, WEST, HOME, DONE }
var stage:=Stage.PUMP
var previous:Vector2
var driven:=0.0
var summary:=""
var leaving:=false
var w

func _init(world) -> void:
    w=world
    w.pasture.ford()
    w.life.unlimited=false
    w.life.cash=10000
    # A 240-second day. Depart in the evening and reach the west bank at night.
    w.life.clock=72.0
    w.household.s.heat=210.0
    w.household.s.power=90.0
    w.household.s.lamp=true
    if not w.vehicle.headlights: w.vehicle.vehicle_action("LIGHT")
    w.career.data.camp=true
    w.career.data.land=true
    w.career.data.fleet=2
    w.household.s.Barn=true
    var car=w.vehicle
    car.allow_load=false
    car.position=w.ground(w.career.SITES.Town)+Vector3.UP*0.75
    var direction:Vector2=w.career.SITES.Fuel-w.career.SITES.Town
    car.rotation.y=atan2(direction.x,direction.y)
    car.condition.fuel=12.0
    previous=position()
    guide()

func position() -> Vector2:
    var p:Vector3=w.vehicle.position
    return Vector2(p.x,p.z)

func at_pump() -> bool:
    return stage==Stage.PUMP and not w.rider.walking and w.career.data.model==1 and position().distance_to(w.career.SITES.Fuel)<10

var shop_view:=false
var old_view:=false

func foot_service() -> String:
    if not w.rider.walking or w.rider.mounted or w.rider.seated or w.household.inside: return ""
    var p:=Vector2(w.rider.position.x,w.rider.position.z)
    if absf(p.x-24)<3.4 and p.y< -106.2 and p.y> -109.7: return "Groceries"
    if p.distance_to(Vector2(58,-131.5))<2.8: return "Clinic"
    if stage==Stage.PUMP and w.vehicle.parked and position().distance_to(w.career.SITES.Fuel)<7 and w.career.data.model==1:
        for side in [-1,1]:
            if p.distance_to(w.career.SITES.Fuel+Vector2(2*side,0))<2.6: return "HandPump"
    return ""

func serve(action:String) -> void:
    var pack:=action=="FoodPack"
    if pack: action="Groceries"
    if action!=foot_service() or w.actor_speed()>=.5: return
    if action=="HandPump":
        buy(true)
        return
    var cost:=1500 if pack else 500
    if w.life.cash<cost+(w.household.fuel_price() if stage==Stage.PUMP else 0):
        w.tell("Шатахууны мөнгөө үлдээнэ үү" if stage==Stage.PUMP else "₮%d хэрэгтэй"%cost)
        return
    if action=="Groceries":
        var target:String=w.career.target
        var before:int=w.career.data.food
        var result:String=w.career.perform("FoodPack" if pack else "Shop",Vector2(w.rider.position.x,w.rider.position.z),0.,true)
        w.career.target=target
        w.tell("Хүнс +%d  •  ₮%d үлдлээ"%[w.career.data.food-before,w.life.cash] if w.career.data.food>before else result)
    elif action=="Clinic":
        if w.progress.d.health>=100:
            w.tell("Биеийн байдал хэвийн")
        elif w.career.pay(500):
            w.progress.d.health=100.
            w.tell("Эмчилгээ дууслаа  •  Эрүүл мэнд 100%")

func buy(on_foot:=false) -> void:
    if on_foot:
        if foot_service()!="HandPump": return
    elif not at_pump(): return
    var car=w.vehicle
    if car.motor.running or w.actor_speed()>=0.5:
        w.tell("Зогсоод хөдөлгүүрээ унтраана уу" if w.language=="mn" else "Stop and turn off the engine")
        return
    var before:float=car.condition.fuel
    w.career.pump_price=w.household.fuel_price()
    var result:String=w.career.perform("Fuel",position(),w.actor_speed(),false)
    if car.condition.fuel<=before:
        w.tell(result)
        return
    stage=Stage.EAST
    guide()
    w.tell("+%.1f L  •  −₮%d"%[car.condition.fuel-before,w.career.pump_price])

func guide() -> void:
    if stage==Stage.DONE:
        w.gps=false
        w.map.announce("home","Малчин айлд хүрлээ")
        var heading:="Ихтамир  /  Малчин айлд хүрлээ" if w.language=="mn" else "Ikhtamir  /  Camp reached"
        var details:="%d м явсан   •   %.1f л үлдсэн   •   ₮%d" if w.language=="mn" else "%d m driven   •   %.1f L left   •   ₮%d"
        summary=heading+"\n"+details%[roundi(driven),w.vehicle.condition.fuel,w.life.cash]
        w.drive_hud.show_page("Trip")
        w.tell("Малчин айлд хүрлээ" if w.language=="mn" else "Herders' camp reached")
        return
    w.map.announce("ford"+str(stage),["Шатахуун түгээх станц руу явна уу","Зүүн эрэг рүү явна уу","Голыг удаан гатлаарай","Баруун эрэг рүү гарна уу","Айлд очиж зогсоно уу"][stage])
    var key:String=["Fuel","Ford","Ford","Ford","Plot"][stage]
    if key=="Ford":
        w.career.SITES.Ford=destination()
    w.career.target=key
    w.gps=true
    w.map.title=key
    w.map.destination=w.career.SITES[key]
    w.map.queue_redraw()

func destination() -> Vector2:
    if stage==Stage.PUMP: return w.career.SITES.Fuel
    if stage>=Stage.HOME: return CAMP
    return FORD+Vector2([0,12,0,-12][stage],0)

func hint() -> String:
    if w.career.data.model!=1: return "LC 80"
    var unit:="м" if w.language=="mn" else "m"
    if stage==Stage.DONE:
        return ("Аялал дууслаа" if w.language=="mn" else "Trip complete")+" • %d %s"%[roundi(driven),unit]
    var remaining:=position().distance_to(destination())
    var suffix:=" • %d %s"%[ceili(remaining),unit]
    if w.language=="mn":
        return ["ШТС • 20 л авах","Гарам • Зүүн эрэг","Гол гатлах","Баруун эрэг","Айлд очиж зогсох"][stage]+suffix
    return ["Fuel • Buy 20 L","Ford • East bank","Cross the river","West bank","Park at camp"][stage]+suffix

func tick() -> void:
    var inside:bool=w.rider.walking and not w.rider.mounted and absf(w.rider.position.x-24)<5. and absf(w.rider.position.z+109)<3.6
    if inside!=shop_view:
        if inside: old_view=w.rider.first_person
        w.rider.set_view(true if inside else old_view)
        shop_view=inside
    if stage==Stage.DONE: return
    var p:=position()
    var old:=stage
    var driving:bool=not w.rider.walking and w.career.data.model==1
    var distance:=p.distance_to(previous)
    if driving and distance<=10: driven+=distance
    if stage in [Stage.WATER,Stage.WEST] and (not driving or distance>10 or absf(p.y-FORD.y)>10):
        stage=Stage.EAST
    previous=p
    if not driving:
        if stage!=old: guide()
        return
    match stage:
        Stage.EAST:
            if p.distance_to(FORD+Vector2(12,0))<7: stage=Stage.WATER
        Stage.WATER:
            if p.distance_to(FORD)<5 and w.vehicle.water_depth>0.05: stage=Stage.WEST
            elif p.x<FORD.x-5: stage=Stage.EAST
        Stage.WEST:
            if p.x>FORD.x+5: stage=Stage.EAST
            elif p.x<FORD.x-6 and w.vehicle.water_depth<0.05: stage=Stage.HOME
        Stage.HOME:
            if p.distance_to(CAMP)<16 and w.actor_speed()<0.5: stage=Stage.DONE
    if stage!=old: guide()

func leave(replay:bool) -> void:
    if leaving: return
    leaving=true
    var tree:SceneTree=w.get_tree()
    if replay:
        tree.set_meta("showroom_launch",{"kind":"ikhtamir","model":1,"place":"Town"})
    var result:=tree.reload_current_scene() if replay else tree.change_scene_to_file("res://scenes/start.tscn")
    if result!=OK:
        if replay: tree.remove_meta("showroom_launch")
        leaving=false
        w.tell("Ачаалж чадсангүй" if w.language=="mn" else "Unable to load")
