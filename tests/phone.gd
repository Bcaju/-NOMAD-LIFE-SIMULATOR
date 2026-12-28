extends Node
var failures:=0

func check(ok:bool,label:String) -> void:
    print("PASS: " if ok else "FAIL: ",label)
    if not ok: failures+=1

func _ready() -> void:
    if OS.get_environment("NOMAD_TEST")!="1":
        get_tree().quit(1)
        return
    var w=preload("res://scenes/world/open_world_v7.tscn").instantiate()
    add_child(w)
    var v=w.vehicle
    var ui=w.drive_hud
    var phone=ui.handset
    var n=phone.net
    var s=n.s
    var sites=w.career.SITES
    v.freeze=true
    v.motor.stop_engine()
    v.linear_velocity=Vector3.ZERO
    w.life.cash=30000
    w.online.team_event({"kind":"call","leader":"other","partner":w.online.account})
    check(w.online.team.kind=="call" and w.online.talk.text.contains("Дуудлага"),"call state and push to talk")
    w.online.end_team()
    check(w.online.team.is_empty() and not w.online.voice.mic.playing,"hang up stops microphone")
    check(n.cell(sites.Town)==4 and n.cell(sites.Town+Vector2(75,0))==1,"approach town from fringe")
    check(n.cell(sites.Aimag)==4 and n.cell(sites.Capital)==4,"aimag and city coverage")
    check(n.cell(sites.Pass)>0,"mountain pass service")
    check(n.cell(sites.Plot)==0 and n.cell(sites.Ger)==0,"remote homes off grid")
    v.position=w.ground(sites.Lake)+Vector3.UP*190
    check(not n.connected(),"airtime does not grant service")
    ui.perform("Phone")
    phone.act("Банк")
    phone.act("loan")
    check(w.life.cash==30000 and w.career.data.debt==0,"bank blocked offline")
    phone.act("Газрын зураг")
    check(w.map.expanded and w.map.atlas.visible and not phone.visible,"map available offline")
    w.map.open_map(false)
    n.link("buy")
    check(not s.kit and w.life.cash==30000,"no remote purchase")
    ui.perform("Phone")
    phone.act("sat")
    phone.act("gps")
    check(w.gps and w.career.target=="Aimag","store navigation")
    v.position=w.ground(sites.Aimag)
    w.life.cash=5
    n.link("buy")
    check(not s.kit and w.life.cash==5,"no overdraft")
    w.life.cash=30000
    n.link("buy")
    n.link("buy")
    n.link("pay")
    n.link("pay")
    check(s.kit and w.life.cash==16500 and s.until==7200,"one kit and one prepaid month")
    n.link("car")
    v.position=w.ground(sites.Lake)
    check(n.wifi() and n.connected(),"roof dish works off grid")
    w.career.data.model=6
    check(not n.wifi(),"kit stays on original vehicle")
    w.career.data.model=0
    w.rider.walking=true
    w.rider.position=v.position+Vector3.RIGHT*45
    n.link("pack")
    check(not n.wifi() and s.mount==n.CAR,"no remote unmount or Wi-Fi out of range")
    w.rider.walking=false
    w.life.clock=100.0
    n.tick()
    check(is_equal_approx(s.auto_power,82),"parked car battery draw")
    n.link("switch")
    w.life.clock+=30
    n.tick()
    check(not n.wifi() and is_equal_approx(s.auto_power,82),"manual shutdown saves battery")
    n.link("pack")
    w.career.data.camp=true
    w.career.data.land=true
    v.position=w.ground(sites.Plot)
    n.link("home")
    check(s.mount==n.HOME and not n.wifi(),"flat home ACC")
    s.Solar=true
    w.life.clock=240
    n.tick()
    w.household.tick(1.0)
    check(n.wifi(),"solar restores service")
    w.household.inside=true
    w.rider.walking=true
    w.rider.position=w.interior.position
    check(n.wifi() and n.cell(n.point())==0,"ger uses outdoor position")
    w.household.inside=false
    w.rider.walking=false
    s.power=99.0
    var cfg:=ConfigFile.new()
    w.household.save(cfg)
    w.household.restore(ConfigFile.new())
    check(not s.kit and not n.wifi(),"legacy save starts without kit")
    w.household.restore(cfg)
    check(n.wifi() and s.mount==n.HOME and s.until==7200,"restore paid household")
    w.life.clock+=500
    n.tick()
    check(not n.wifi() and s.power==0,"discharge while away")
    w.life.clock=7200
    n.tick()
    s.power=100.0
    n.link("pay")
    check(not n.wifi() and w.life.cash==16500,"expired plan, no offline billing")
    v.position=w.ground(sites.Town)
    n.link("pay")
    v.position=w.ground(sites.Plot)
    check(n.wifi() and w.life.cash==15000,"renew from coverage")
    v.position=w.ground(sites.Town)
    phone.show_page("Банк")
    phone.act("Deposit")
    check(w.career.data.savings==1000 and w.life.cash==14000,"deposit moves cash into savings")
    var bank_snapshot := ConfigFile.new()
    w.career.save(bank_snapshot)
    phone.act("Withdraw")
    phone.act("Withdraw")
    check(w.career.data.savings==0 and w.life.cash==15000,"no savings overdraft")
    w.career.restore(bank_snapshot)
    check(w.career.data.savings==1000,"saved bank balance")
    phone.show_page("Зар")
    phone.act("previous_item")
    check(phone.info.text.contains("Тэмээ"),"browse livestock listings")
    phone.show_page("Цаг агаар")
    check(phone.info.text.split("\n").size()==8,"weekly forecast")
    w.life.clock=2160
    s.auto_power=1
    w.household.tick(10)
    check(s.auto_power==0,"winter battery drain")
    w.choose("Jump start")
    w.choose("Cover")
    w.household.tick(10)
    check(s.covered and s.auto_power==35,"cover protects charged battery")
    v.position=w.ground(sites.Fuel)
    w.life.cash=40000
    phone.act("Fuel station")
    check(s.station_day==w.household.day() and w.life.cash==5000,"station purchase")
    w.life.clock+=240
    phone.act("Fuel station")
    phone.act("Fuel station")
    check(w.life.cash==7800,"net after payroll paid only once")
    if not v.headlights: v.vehicle_action("LIGHT")
    var charge:float=s.auto_power
    w.household.tick(1)
    check(s.auto_power<charge and v.cold_output<1,"headlights drain parked car and cold engine limits output")
    v.motor.start_engine()
    w.household.tick(30)
    check(is_equal_approx(v.cold_output,1.0),"winter idle warms engine")
    phone.act("collar")
    var lead:Vector3=w.sheep[0].position
    check(w.find_sheep and w.map.expanded and w.map.atlas.center==Vector2(lead.x,lead.z),"collar maps flock leader")
    w.map.open_map(false)
    w.queue_free()
    for i in 4: await get_tree().process_frame
    get_tree().quit(failures)
