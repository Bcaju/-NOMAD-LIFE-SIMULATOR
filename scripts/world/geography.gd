extends RefCounted

# Atlas.locate projection. Pixel pitch is 32 m for relief and 4 m for lines.
static var dem:=decode(preload("res://scripts/world/elevation.gd").PNG)
static var paths:=decode(preload("res://scripts/world/network.gd").PNG)

static func decode(encoded:String) -> Image:
    var image:=Image.new()
    var err:=image.load_png_from_buffer(Marshalls.base64_to_raw(encoded))
    assert(err==OK)
    return image

static func layer(x:float,z:float) -> int:
    if absf(x)>=8192 or absf(z)>=4096: return 0
    return paths.get_pixel(floori(x/4)+2048,floori(z/4)+1024).r8

static func playable(x:float,z:float) -> int:
    if absf(x)<130 or (absf(x)<560 and absf(z)<500): return 0
    return layer(x,z)

static func height(x:float,z:float,legacy:float) -> float:
    if absf(x)<130 or absf(x)>8100 or absf(z)>4000: return legacy
    var mix_in:=smoothstep(130,700,absf(x))*smoothstep(500,880,maxf(absf(x)*0.88,absf(z)))
    if mix_in==0: return legacy
    var u:=x/32+255.5
    var v:=z/32+127.5
    var i:=floori(u)
    var j:=floori(v)
    var a:=lerpf(dem.get_pixel(i,j).r8,dem.get_pixel(i+1,j).r8,u-i)
    var b:=lerpf(dem.get_pixel(i,j+1).r8,dem.get_pixel(i+1,j+1).r8,u-i)
    var meters:=lerpf(a,b,v-j)*16
    # Blend across NoData edges, keep the established valley and service yard.
    return lerpf(legacy,legacy*0.18+(meters-1300.0)*0.023,mix_in*smoothstep(0,650,meters))
