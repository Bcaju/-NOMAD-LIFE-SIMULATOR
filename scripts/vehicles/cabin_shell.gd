extends RefCounted

# Driver's eye coordinates. The exterior models have solid glass volumes.
# Use a separate open window surround for interior views, in one draw call.
const Forms=preload("res://scripts/steppe/forms.gd")
const DARK:=Color("#161a22")
const SEAM:=Color("#b4bac1")
const LINES:=Color("#48505a")
const UPHOLSTERY:=[0x444939ff,0x574238ff,0x72533eff,0x3c464eff,0x3b4348ff,0,0x354253ff]
const ACCENTS:=[0x828765ff,0xc58b52ff,0xe2b57dff,0x82d1caff,0x85cbdcff,0,0x91b5d4ff]
var f:=Forms.new()

func seat(x:float,z:float,trim:Color,piping:Color,front:bool) -> void:
    var width:=0.55 if front else 0.51
    f.box(Vector3(x,-0.62,z-0.19),Vector3(width,0.21,0.54),DARK)
    f.oval(Vector3(x,-0.517,z-0.19),Vector3(width+0.05,0.16,0.62),trim)
    f.part("box",Vector3(x,-0.25,z),Vector3(width,0.60,0.115),trim,Vector3(0.12,0,0))
    for s in [-1,1]:
        f.oval(Vector3(x+s*width*0.43,-0.26,z-0.067),Vector3(0.118,0.57,0.16),trim.darkened(0.15))
        f.part("box",Vector3(x+s*width*0.322,-0.26,z-0.068),Vector3(0.005,0.49,0.008),piping,Vector3(0.12,0,0))
        f.part("tube",Vector3(x+s*0.074,0.07,z+0.043),Vector3(0.013,0.12,0.013),SEAM)
    for row in 5:
        f.box(Vector3(x,-0.41+row*0.078,z-0.082+row*0.0094),Vector3(0.32,0.007,0.016),trim.darkened(0.28))
    f.oval(Vector3(x,0.164,z+0.043),Vector3(0.34,0.235,0.17),trim)
    f.box(Vector3(x,0.16,z+0.043),Vector3(0.28,0.135,0.125),trim)

func build(parent:Node3D,idx:int,style:=0) -> void:
    var trim:=Color.hex(UPHOLSTERY[idx])
    var piping:=Color.hex(ACCENTS[idx])
    if idx==1:
        trim=[Color("#997352"),Color("#252329"),Color("#51583e")][style]
        piping=[Color("#ddbc92"),Color("#cc9868"),Color("#a59c70")][style]
    var truck:=idx==6
    var hybrid:=idx in [3,4]
    var rear:=0.52 if truck else (1.65 if hybrid else 2.12)
    var height:=0.48 if truck else (0.345 if hybrid else 0.41)
    var length:=rear+1.19
    var mid:=(rear-1.19)*0.5
    var center:=0.18
    var liner:=Color("#373d43") if idx!=2 else Color("#5c554c")
    f.box(Vector3(center,height+0.04,mid),Vector3(2.13,0.08,length),liner)
    f.box(Vector3(center,height-0.028,-0.91),Vector3(2.13,0.102,0.28),DARK)
    f.box(Vector3(center,height-0.085,-0.93),Vector3(1.95,0.013,0.052),LINES)
    f.box(Vector3(center,-0.98,mid),Vector3(2.12,0.11,length),DARK)
    f.box(Vector3(center,-0.75,-1.08),Vector3(2.08,0.52,0.14),DARK)
    # Sealed lower tailgate, upper header and an open rear window.
    f.box(Vector3(center,-0.60,rear),Vector3(2.1,0.84,0.12),trim)
    f.box(Vector3(center,-0.18,rear),Vector3(2.08,0.052,0.23),DARK)
    f.box(Vector3(center,height-0.045,rear),Vector3(2.1,0.15,0.13),DARK)
    for sign_ in [-1,1]:
        var side:float=sign_
        var x:=center+side*0.976
        f.box(Vector3(x,-0.60,mid),Vector3(0.158,0.90,length),DARK)
        f.box(Vector3(x,height-0.045,mid),Vector3(0.18,0.13,length),liner)
        f.box(Vector3(x,-0.164,mid),Vector3(0.18,0.035,length),LINES)
        f.box(Vector3(x,0.07,0.31),Vector3(0.148,height+0.44,0.123),DARK)
        f.box(Vector3(x-side*0.054,0.04,rear-0.09),Vector3(0.29,height+0.48,0.29),liner)
        f.box(Vector3(x-side*0.085,0.02,0.309),Vector3(0.025,0.49,0.048),LINES)
        f.box(Vector3(x-side*0.106,0.135,0.306),Vector3(0.04,0.064,0.087),SEAM)
        if not truck:
            f.box(Vector3(x,0.06,rear*0.68),Vector3(0.15,height+0.35,0.107),DARK)
        for door in (1 if truck else 2):
            var z:float=-0.32+door*1.11
            f.box(Vector3(x-side*0.095,-0.416,z),Vector3(0.067,0.36,0.978),trim)
            f.box(Vector3(x-side*0.14,-0.269,z),Vector3(0.026,0.012,0.925),piping)
            f.box(Vector3(x-side*0.172,-0.44,z),Vector3(0.145,0.073,0.57),DARK)
            f.box(Vector3(x-side*0.141,-0.342,z-0.145),Vector3(0.045,0.034,0.16),SEAM)
        f.box(Vector3(center+side*0.435,height-0.065,-0.756),Vector3(0.51,0.052,0.197),liner)
        f.box(Vector3(center+side*0.435,height-0.094,-0.756),Vector3(0.31,0.009,0.112),DARK)
    # Passenger seat and armrest. Leave space behind the driver's eye to look back.
    seat(0.552,0.216,trim,piping,true)
    f.box(Vector3(0.187,-0.65,-0.175),Vector3(0.238,0.55,0.79),DARK)
    f.oval(Vector3(0.187,-0.378,-0.075),Vector3(0.249,0.101,0.47),trim)
    if truck:
        # Bed walls visible through the cab's rear window.
        for side in [-1,1]:
            f.box(Vector3(center+side*0.93,-0.63,1.76),Vector3(0.084,0.56,2.36),SEAM)
        f.box(Vector3(center,-0.902,1.76),Vector3(1.93,0.08,2.36),LINES)
        f.box(Vector3(center,-0.63,2.93),Vector3(1.93,0.56,0.084),SEAM)
    else:
        var row:=rear-0.46
        for side in [-1,1]: seat(center+side*0.485,row,trim,piping,false)
        f.box(Vector3(center,-0.275,row),Vector3(0.51,0.56,0.146),trim)
        f.box(Vector3(center,-0.6,row-0.18),Vector3(0.53,0.218,0.59),trim)
        f.box(Vector3(center,-0.398,rear-0.23),Vector3(1.89,0.055,0.46),DARK)
    var mesh:=f.finish(parent,"cabin")
    mesh.name="CabinShell"
    mesh.material_override.emission_enabled=true
    mesh.material_override.emission=Color("#0c0d10")
    mesh.material_override.emission_energy_multiplier=0.42
