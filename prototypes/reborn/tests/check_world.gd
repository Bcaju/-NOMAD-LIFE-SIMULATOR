extends SceneTree
const WORLD = preload("res://world.tscn")
var failures := 0

func check(condition: bool, message: String) -> void:
    if not condition:
        failures += 1
        push_error(message)

func _initialize() -> void:
    call_deferred("run")

func run() -> void:
    var world = WORLD.instantiate()
    root.add_child(world)
    await process_frame
    var startup_profile: int=world.graphics_profile
    check(startup_profile==(0 if "--low-graphics" in OS.get_cmdline_user_args() else (2 if "--high-graphics" in OS.get_cmdline_user_args() else 1)),"Graphics startup profile")
    world.set_graphics_profile(1)
    check(world.terrain_mesh != null,"Missing terrain mesh")
    if world.terrain_mesh != null:
        var arrays = world.terrain_mesh.surface_get_arrays(0)
        check(arrays[Mesh.ARRAY_VERTEX].size() == (world.NX+1)*(world.NZ+1),"Vertex count")
        check(arrays[Mesh.ARRAY_INDEX].size() == world.NX*world.NZ*6,"Index count")
        var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
        check(normals[normals.size()/2].y > 0.0,"Normals must face up")
    for z in [-400.0,-150.0,0.0,150.0,400.0]:
        check(world.height_at(world.river_x(z),z)<world.water_y(z),"River channel must be underwater")
        check(world.height_at(world.road_x(z),z)>world.water_y(z),"Road must be above river")
    check(is_instance_valid(world.river_mesh),"River mesh missing")
    if is_instance_valid(world.river_mesh):
        var water_arrays = world.river_mesh.surface_get_arrays(0)
        var water_vertices: PackedVector3Array = water_arrays[Mesh.ARRAY_VERTEX]
        var water_uv: PackedVector2Array = water_arrays[Mesh.ARRAY_TEX_UV]
        var water_normals: PackedVector3Array = water_arrays[Mesh.ARRAY_NORMAL]
        check(water_vertices.size()==(world.RIVER_ROWS+1)*(world.RIVER_COLS+1),"Water vertex budget")
        check(water_arrays[Mesh.ARRAY_INDEX].size()==world.RIVER_ROWS*world.RIVER_COLS*6,"Water index budget")
        check(water_uv.size()==water_vertices.size(),"Water depth attribute")
        check(world.river_depth_samples.size()==water_vertices.size(),"Water depth cache")
        check(water_normals[water_normals.size()/2].y>0.99,"Water normals")
        var deepest := 0.0
        var dry_count := 0
        for k in range(water_vertices.size()):
            var p := water_vertices[k]
            var expected: float = p.y-world.surface_height(p.x,p.z)
            check(absf(water_uv[k].x-expected)<0.002,"Signed water depth follows rendered bed")
            check(absf(water_uv[k].x-world.river_depth_samples[k])<0.002,"Signed depth cache agreement")
            deepest=maxf(deepest,water_uv[k].x)
            if water_uv[k].x<0.001:
                dry_count+=1
        check(deepest>0.5 and deepest<2.0,"River depth range")
        check(dry_count>100,"Water extends under banks")
        for row in range(0,world.RIVER_ROWS,16):
            var a: int = row*(world.RIVER_COLS+1)
            var b: int = (row+1)*(world.RIVER_COLS+1)
            check(water_vertices[b].y>water_vertices[a].y,"Consistent downhill river grade")
    for z in [-180.0,-60.0,0.0,38.0,64.0,160.0]:
        for side in [-1.0,1.0]:
            var shore: float=world.river_shore_x(z,side)
            check(absf(world.surface_height(shore,z)-(world.water_y(z)+0.012))<0.015,"Exact rendered shoreline intersection")
    check(is_instance_valid(world.river_detail),"River detail module")
    if is_instance_valid(world.river_detail):
        var stream=world.river_detail
        check(stream.origins.size()>=140 and stream.origins.size()<=stream.MAX_STONES,"Stream stone budget")
        check(stream.origins.size()==stream.bounds.size() and stream.bounds.size()==stream.radii.size(),"Stream metadata agreement")
        check(stream.wake_count>=30 and stream.wake_count<stream.origins.size(),"Both protruding and submerged stones")
        var counted := 0
        for node in stream.batches:
            counted+=node.multimesh.instance_count
            check(node.visibility_range_end==stream.CULL_DISTANCE,"Stone cell culling")
            check(node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"No stream shadow burden")
            check(node.multimesh.custom_aabb.size.y>0.0,"Valid stream cell bounds")
        check(counted==stream.origins.size() and stream.batches.size()<=85,"Stream draw budget")
        for i in range(stream.origins.size()):
            var p: Vector3=stream.origins[i]
            var depth: float=world.water_y(p.z)+0.012-p.y
            check(depth>0.035 and depth<1.15,"Stream stone in shallow water")
            check(absf(world.surface_height(p.x,p.z)-p.y)<0.001,"Stream stone grounds on exact triangles")
            check(stream.radii[i]>=0.24 and stream.radii[i]<=0.64,"Stream size")
        check(stream.field.get_width()==128 and stream.field.get_height()==1024 and stream.field.get_format()==Image.FORMAT_RG8,"Compact two-channel bed and wake field")
        var max_bed := 0.0
        var max_wake := 0.0
        for y in range(stream.FIELD_HEIGHT):
            for x in range(stream.FIELD_WIDTH):
                var pixel: Color=stream.field.get_pixel(x,y)
                max_bed=maxf(max_bed,pixel.r)
                max_wake=maxf(max_wake,pixel.g)
        check(max_bed>0.75 and max_wake>0.5,"Bed and wake masks non-empty")
        check(world.river_material.get_shader_parameter("stream_features")==stream.feature_texture,"Shared wake texture bound")
    check(world.grass_count>=20000 and world.grass_count<=world.MAX_GRASS,"Grass budget")
    check(world.rock_count>100 and world.rock_count<=320,"Rock budget")
    check(world.rock_triangles==48,"Angular boulder triangle budget")
    check(world.rock_origins.size()==world.rock_count,"Rock placement origins")
    for p in world.rock_origins:
        check(absf(world.surface_height(p.x,p.z)-p.y)<0.001,"Angular rock grounds on actual terrain")
        check(absf(world.surface_normal(p.x,p.z).length()-1.0)<0.001,"Normalized local surface tangent")
    check(is_instance_valid(world.terrain_detail),"Gravel detail group")
    if is_instance_valid(world.terrain_detail):
        var detail=world.terrain_detail
        check(detail.origins.size()>=1800 and detail.origins.size()<=detail.MAX_PEBBLES,"Gravel instance budget")
        check(detail.pebble_triangles==20,"Pebble mesh triangle budget")
        check(detail.origins.size()==detail.radii.size() and detail.radii.size()==detail.categories.size(),"Pebble metadata matches geometry")
        var total_pebbles := 0
        for node in detail.batches:
            total_pebbles+=node.multimesh.instance_count
            check(node.visibility_range_end==detail.CULL_DISTANCE,"Pebble local culling distance")
            check(node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Pebbles do not burden shadow maps")
            check(node.multimesh.custom_aabb.size.x>0.0,"Valid pebble culling bounds")
        check(total_pebbles==detail.origins.size() and detail.batches.size()<=80,"Batched coverage and draw budget")
        var road_count := 0
        var bank_count := 0
        for i in range(detail.origins.size()):
            var p: Vector3=detail.origins[i]
            var radius: float=detail.radii[i]
            check(radius>=0.024 and radius<=0.121,"Pebble scale range")
            check(absf(world.surface_height(p.x,p.z)-p.y)<0.001,"Pebbles grounded on exact triangles")
            check(p.y>=world.water_y(p.z)+0.10,"No submerged shore pebbles")
            if detail.categories[i]==0:
                var d: float=absf(world.road_distance(p.x,p.z))
                check(d<=0.471 or (d>=1.819 and d<=4.401),"Pebbles avoid main wheel ruts")
                road_count+=1
            else:
                bank_count+=1
        check(road_count>=1000 and bank_count>=300,"Road and bank gravel regions represented")
        print("REBORN gravel coverage: road=",road_count," bank=",bank_count)

    check(world.grass_max_height<=0.40,"Steppe grass height")
    check(world.terrain_heights.size()==(world.NX+1)*(world.NZ+1),"Cached terrain heights")
    check(world.erosion_moved>0.0,"Slope relaxation active")
    check(world.erosion_peak_delta<=4.61,"Bounded terrain modification")
    var total_delta := 0.0
    for iz in range(world.NZ+1):
        var z: float = lerpf(-world.HALF_Z,world.HALF_Z,float(iz)/world.NZ)
        for ix in range(world.NX+1):
            var x: float = world.grid_x(ix,z)
            var change: float = world.terrain_heights[iz*(world.NX+1)+ix]-world.height_at(x,z)
            total_delta += change
            if not world.erosion_allowed(ix,iz):
                check(absf(change)<0.001,"Protected corridor or boundary changed")
    check(absf(total_delta)<0.5,"Conservative slope material transfer")
    if world.terrain_mesh != null:
        var vertices: PackedVector3Array = world.terrain_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
        for i in [0,world.NX,world.NX+1,vertices.size()/2,vertices.size()-1]:
            var p := vertices[int(i)]
            check(absf(world.surface_height(p.x,p.z)-p.y)<0.001,"Surface interpolation vertex")
    check(world.terrain_x_samples.size()==world.terrain_heights.size(),"Adaptive road grid cache")
    var rut_sum := 0.0
    var rut_rows := 0
    for iz in range(world.NZ+1):
        var z: float = lerpf(-world.HALF_Z,world.HALF_Z,float(iz)/world.NZ)
        for ix in range(world.NX):
            check(world.grid_x(ix+1,z)>world.grid_x(ix,z),"Non-overlapping adaptive grid")
        if iz==0 or iz==world.NZ:
            for ix in range(world.NX+1):
                check(absf(world.grid_x(ix,z)-lerpf(-world.HALF_X,world.HALF_X,float(ix)/world.NX))<0.001,"Backdrop seam preserved")
        if absf(z)<460.0:
            var center: float = world.road_x(z)
            var spacing: float = world.road_spacing(z)
            var y: float = world.surface_height(center,z)
            var lhs: float = world.surface_height(center-spacing,z)
            var rhs: float = world.surface_height(center+spacing,z)
            rut_sum += y-(lhs+rhs)*0.5
            rut_rows += 1
            check(absf(world.grid_x(world.ROAD_GRID_CENTER+1,z)-center)<0.35,"Road grid resolves submeter details")
    check(rut_rows>100 and rut_sum/rut_rows>0.10,"Rendered wheel ruts below crown")
    if world.terrain_mesh != null:
        # Interpolator must agree with non-vertex samples on both triangle orientations.
        var verts: PackedVector3Array = world.terrain_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
        var indices: PackedInt32Array = world.terrain_mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
        for i in range(0,indices.size(),1134):
            for j in [0,3]:
                var q := verts[indices[i+j]]*0.23+verts[indices[i+j+1]]*0.31+verts[indices[i+j+2]]*0.46
                check(absf(world.surface_height(q.x,q.z)-q.y)<0.004,"Interpolated sheared triangle surface")
    print("REBORN road average crown above ruts: ",rut_sum/maxi(1,rut_rows)," m")
    check(world.has_node("MeadowGrass"),"Grass group")
    check(world.grass_origins.size()==world.grass_count,"Grass origin count")
    check(world.grass_batches.size()>1 and world.grass_batches.size()<=200,"Grass batch budget")
    check(world.grass_far_batches.size()==world.grass_batches.size(),"Every grass cell has a far LOD")
    check(world.grass_near_triangles==24 and world.grass_far_triangles==8,"Grass LOD reduces triangles")
    var total_grass := 0
    var total_far := 0
    for batch_index in range(world.grass_batches.size()):
        var node: MultiMeshInstance3D = world.grass_batches[batch_index]
        var multi: MultiMesh = node.multimesh
        var origins: PackedVector3Array = world.grass_batch_origins[batch_index]
        check(origins.size()==multi.instance_count,"Grass batch origin count")
        var far: MultiMeshInstance3D = world.grass_far_batches[batch_index]
        check(node.visibility_range_end==world.GRASS_NEAR_END,"Grass near culling distance")
        check(far.visibility_range_begin==world.GRASS_NEAR_END and far.visibility_range_end==world.GRASS_FAR_END,"Grass far culling distance")
        check(far.multimesh.instance_count==multi.instance_count,"Far cell retains all grass")
        check(far.multimesh.custom_aabb==multi.custom_aabb and far.position==node.position,"Matching LOD culling bounds")
        total_far+=far.multimesh.instance_count
        total_grass += multi.instance_count
        for i in range(0,multi.instance_count,31):
            var p := origins[i]
            check(absf(world.surface_height(p.x,p.z)-p.y)<0.03,"Grounded grass")
            check(absf(p.x-world.road_x(p.z))>=2.24,"Clear wheel tracks")
            if DisplayServer.get_name()!="headless":
                check((multi.get_instance_transform(i).origin+node.position).distance_to(p)<0.001,"Rendered grass placement")
                check((far.multimesh.get_instance_transform(i).origin+far.position).distance_to(p)<0.001,"Far grass placement")
    check(total_grass==world.grass_count and total_far==world.grass_count,"Both grass LODs cover all instances")
    var riparian := 0
    var grove := 0
    for p in world.grass_origins:
        check(p.y>world.water_y(p.z)+0.30,"Grass above water")
        if absf(p.x-world.river_x(p.z))<30.0:
            riparian+=1
        if p.x<-76.0 and p.z>-25.0 and p.z<71.0:
            grove+=1
    check(riparian>3500 and grove>1500,"River meadow and woodland grass coverage")
    check(is_instance_valid(world.camera),"Camera missing")
    check(is_instance_valid(world.wild_meadow),"Wild meadow missing")
    if is_instance_valid(world.wild_meadow):
        check(world.wild_meadow.flower_origins.size()>=150 and world.wild_meadow.flower_origins.size()<=520,"Flower budget")
        check(world.wild_meadow.seed_origins.size()>=200 and world.wild_meadow.seed_origins.size()<=680,"Seed head budget")
        for p in world.wild_meadow.flower_origins:
            check(absf(p.y-world.surface_height(p.x,p.z))<0.001,"Flower grounding")
            check(absf(p.x-world.road_x(p.z))>=3.4,"Flower road clearance")
            check(p.y>world.water_y(p.z)+0.4,"Flower above water")
        for p in world.wild_meadow.seed_origins:
            check(absf(p.y-world.surface_height(p.x,p.z))<0.001,"Seed grounding")
            check(absf(p.x-world.road_x(p.z))>=2.99,"Seed road clearance")
    check(is_instance_valid(world.contact_shadow_texture),"Contact shadow texture")
    if is_instance_valid(world.contact_shadow_texture):
        var shadow_map: Image = world.contact_shadow_texture.get_image()
        if DisplayServer.get_name()!="headless":
            check(shadow_map.get_width()==512 and shadow_map.get_height()==512,"Shadow map budget")
            var min_shade := 1.0
            for y in range(512):
                for x in range(512):
                    min_shade = minf(min_shade,shadow_map.get_pixel(x,y).r)
            check(min_shade>=0.56 and min_shade<0.94,"Contact shade contrast")
    # New low-end projected shadows are generated from the same real transforms.
    check(world.projected_shadows.image.get_width()==1024 and world.projected_shadows.image.get_height()==1024,"Projected shade texture budget")
    check(world.projected_shadows.caster_count==world.woodland.tree_origins.size()+world.woodland.shrub_origins.size()+world.woodland.outcrop_origins.size(),"Every canopy, shrub and outcrop represented")
    check(world.projected_shadows.build_ms>=0.0,"Measured shadow refresh duration")
    check(world.cloud_noise_texture.get_width()==256,"Cloud texture budget")
    world.set_world_hour(8.0)
    world.refresh_projected_shadows(true)
    var east_map: PackedByteArray=world.projected_shadows.image.get_data()
    var east_direction: Vector3=world.solar_direction
    var caster: Vector3=world.woodland.tree_origins[0]+Vector3.UP*4.0
    var east_projection: Vector2=world.projected_shadows.project(world,caster,east_direction)
    check(east_projection.x<caster.x,"Morning casts to the west")
    var shade_pixels := 0
    for i in range(0,1024*1024,13):
        if east_map[i]<200:
            shade_pixels+=1
    check(shade_pixels>100 and shade_pixels<8000,"Localized shadow coverage")
    var before_count: int=world.projected_shadows.rebuild_count
    world.refresh_projected_shadows()
    check(world.projected_shadows.rebuild_count==before_count,"Unchanged solar angle avoids texture rebuild")
    world.set_world_hour(16.0)
    world.refresh_projected_shadows()
    var west_map: PackedByteArray=world.projected_shadows.image.get_data()
    var west_projection: Vector2=world.projected_shadows.project(world,caster,world.solar_direction)
    check(west_projection.x>caster.x,"Afternoon casts to the east")
    check(east_map!=west_map,"Solar direction changes rendered shade map")
    world.set_season(3,true)
    world.refresh_projected_shadows()
    check(world.projected_shadows.last_leaf_cover<0.35,"Fewer needles reduce winter canopy shadow")
    world.set_season(1,true)
    world.refresh_projected_shadows()
    var sun_cloud: float=world.cloud_shadow_strength
    world.set_weather(1,true)
    check(world.cloud_shadow_strength<sun_cloud,"Overcast reduces direct cloud-shadow contrast")
    world.set_weather(0,true)
    world.set_quality_shadows(true)
    check(world.sun_light.shadow_enabled,"Opt-in hardware shadow mode")
    check(float(world.terrain_material.get_shader_parameter("solar_shadow_strength"))==0.0,"No double projected and hardware shadows")
    world.set_quality_shadows(false)
    check(not world.sun_light.shadow_enabled,"Default uses projected shadows")
    world.set_world_hour(0.0)
    check(world.cloud_shadow_strength<0.001,"No solar cloud shade at night")
    check(float(world.grass_material.get_shader_parameter("solar_shadow_strength"))<0.001,"No solar canopy shade at night")
    world.set_world_hour(12.75)
    world.refresh_projected_shadows()
    print("REBORN projected shadows: ",world.projected_shadows.caster_count," casters, 1024x1024 R8, last refresh ",world.projected_shadows.build_ms," ms")
    check(is_instance_valid(world.sun_light),"Sun missing")
    world.clock_running = false
    world.set_world_hour(6.25)
    check(world.solar_direction.x>0.0,"Sunrise east")
    var dawn_energy: float = world.sun_light.light_energy
    check(world.scene_environment.ambient_light_energy>0.38,"Readable dawn ambient light")
    check(world.daylight>0.5,"Sky illuminates before full sun")
    world.set_world_hour(12.75)
    var day_energy: float = world.sun_light.light_energy
    check(day_energy>dawn_energy and day_energy>1.0,"Daylight energy")
    check(absf(world.solar_direction.length()-1.0)<0.001,"Solar direction unit length")
    check(world.sun_light.global_transform.basis.z.normalized().dot(world.solar_direction)>0.999,"Sun and sky direction agree")
    world.set_world_hour(17.75)
    check(world.solar_direction.x<0.0,"Sunset west")
    check(world.scene_environment.ambient_light_energy>0.38,"Readable sunset ambient light")
    world.set_world_hour(24.0)
    check(absf(world.world_hour)<0.001,"Clock wraps midnight")
    check(world.sun_light.light_energy<0.01 and world.daylight<0.01,"Night light energy")
    check(world.scene_environment.ambient_light_energy<0.18,"Night remains dark")
    for i in range(97):
        world.set_world_hour(float(i)*0.25)
        check(world.daylight>=0.0 and world.daylight<=1.0,"Daylight bounded")
        check(world.scene_environment.ambient_light_energy>=0.12 and world.scene_environment.ambient_light_energy<=0.66,"Ambient bounded")
    world.set_world_hour(-1.0)
    check(absf(world.world_hour-23.0)<0.001,"Negative hour wraps")
    world.set_world_hour(12.0)
    world.clock_running = true
    world.advance_clock(0.5)
    check(absf(world.world_hour-(12.0+0.5/60.0))<0.001,"Clock advances")
    world.clock_running = false
    world.advance_clock(1.0)
    check(absf(world.world_hour-(12.0+0.5/60.0))<0.001,"Clock pauses")
    world.set_world_hour(12.75)
    check(is_instance_valid(world.rain_field),"Rain field exists")
    var clear_sun: float = world.sun_light.light_energy
    var clear_fog: float = world.scene_environment.fog_density
    world.set_weather(1,true)
    check(world.sun_light.light_energy<clear_sun,"Cloud cover reduces direct light")
    world.set_weather(2,true)
    check(world.ground_wetness>0.8,"Rain wets ground")
    check(float(world.river_material.get_shader_parameter("rain_amount"))>0.80,"Rain drives ripple rings")
    check(world.rain_field.drops.visible,"Rain batch enabled")
    check(world.rain_field.drops.multimesh.visible_instance_count<=640,"Rain instance budget")
    world.set_weather(0)
    world.advance_weather(0.5)
    check(world.weather_state.y>0.0 and world.weather_state.y<0.9,"Smooth rain transition")
    check(world.ground_wetness>world.weather_state.y,"Ground dries gradually")
    world.set_weather(3,true)
    check(world.scene_environment.fog_density>clear_fog*8.0,"Fog density increases")
    check(not world.rain_field.drops.visible,"Fog has no rain")
    world.set_weather(0,true)
    check(world.ground_wetness==0.0 and world.weather_state.y==0.0,"Clear preset restores dry ground")
    check(absf(world.sun_light.light_energy-clear_sun)<0.001,"Clear lighting restored")
    world.set_season(3,true)
    check(world.season_state.w<0.0 and world.snow_cover>0.8,"Winter snow and temperature")
    check(world.season_state.z>0.8,"Winter river ice")
    check(float(world.river_material.get_shader_parameter("ice_cover"))>0.80,"Ice drives river shader")
    check(not world.wild_meadow.visible,"Winter flowers hidden")
    world.set_weather(2,true)
    check(world.rain_field.active_snow>0.99,"Winter precipitation is snow")
    check(world.ground_wetness<0.01,"Snow not liquid rain")
    world.set_weather(0,true)
    world.set_season(1)
    world.advance_season(0.5)
    check(world.snow_cover>0.0 and world.snow_cover<0.92,"Snow melts gradually")
    world.set_season(2,true)
    check(world.season_state.x>0.7 and world.snow_cover==0.0,"Autumn dry vegetation")
    world.set_season(0,true)
    check(world.snow_cover>0.0 and world.snow_cover<0.3,"Spring remnant snow")
    world.set_season(1,true)
    check(world.snow_cover==0.0 and world.season_state.z==0.0 and world.wild_meadow.visible,"Summer restored")
    check(is_instance_valid(world.woodland),"Woodland missing")
    if is_instance_valid(world.woodland):
        check(world.woodland.tree_origins.size()>=300 and world.woodland.tree_origins.size()<=world.woodland.MAX_TREES,"Tree budget")
        check(is_instance_valid(world.woodland.foliage_atlas),"Foliage atlas")
        check(world.woodland.foliage_coverage>0.40 and world.woodland.foliage_coverage<0.70,"Dense but perforated summer foliage")
        check(world.woodland.bare_coverage<world.woodland.foliage_coverage*0.50,"Winter branches lose needles")
        check(world.woodland.shrub_coverage>0.40 and world.woodland.shrub_coverage<0.70,"Dense shrub leaf atlas")
        check(world.woodland.shrub_triangles==66,"Shrub geometry budget")
        world.set_season(3,true)
        check(world.woodland.shrub_material.albedo_texture==world.woodland.shrub_bare_atlas,"Shrubs lose leaves in winter")
        for material in world.woodland.foliage_materials:
            check(material.albedo_texture==world.woodland.bare_atlas,"Winter larch texture")
        world.set_season(1,true)
        check(world.woodland.shrub_material.albedo_texture==world.woodland.shrub_atlas,"Summer shrub foliage restored")
        for material in world.woodland.foliage_materials:
            check(material.albedo_texture==world.woodland.foliage_atlas,"Summer larch foliage restored")
        check(world.woodland.foliage_batches>2 and world.woodland.foliage_batches<=100,"Tree LOD batch budget")
        check(world.woodland.foliage_near_instances==world.woodland.tree_origins.size(),"Near LOD keeps every tree")
        check(world.woodland.foliage_far_instances==world.woodland.tree_origins.size(),"Far LOD keeps every tree")
        check(world.woodland.foliage_near_triangles>world.woodland.foliage_far_triangles,"Far tree has fewer triangles")
        check(world.woodland.foliage_near_triangles<=820,"Near tree geometry budget")
        check(world.woodland.foliage_far_triangles<=130,"Far tree geometry budget")
        check(world.woodland.outcrop_triangles==80,"Detailed outcrop mesh budget")
        check(is_instance_valid(world.woodland.bark_atlas) and world.woodland.bark_atlas.get_width()==256 and world.woodland.bark_atlas.get_height()==512,"Shared bark texture")
        check(world.woodland.tree_near_batches.size()==world.woodland.tree_far_batches.size(),"Matched tree LOD cells")
        check(world.woodland.shrub_origins.size()>=100 and world.woodland.shrub_origins.size()<=420,"Shrub budget")
        check(world.woodland.outcrop_origins.size()>=40 and world.woodland.outcrop_origins.size()<=110,"Outcrop budget")
        for p in world.woodland.tree_origins:
            check(absf(p.y-world.surface_height(p.x,p.z))<0.001,"Tree grounding")
            check(absf(p.x-world.road_x(p.z))>=16.0,"Trees keep road clear")
            check(absf(p.x-world.river_x(p.z))>=16.0,"Trees keep river clear")
        for i in range(world.woodland.outcrop_origins.size()):
            var p: Vector3=world.woodland.outcrop_origins[i]
            var tr: Transform3D=world.woodland.shadow_rocks[i]
            check(tr.origin.y<p.y and tr.origin.y>p.y-0.65,"Outcrop base embedded in hillside")
            check(tr.basis.y.normalized().dot(world.surface_normal(p.x,p.z))>0.93,"Outcrop follows local slope")
        for p in world.woodland.shrub_origins:
            check(absf(p.y-world.surface_height(p.x,p.z))<0.001,"Shrub grounding")
            check(absf(p.x-world.road_x(p.z))>=4.0,"Shrubs keep road clear")
            check(p.y>world.water_y(p.z)+0.34,"Shrubs above water")
    # The analytic mountain pass cannot touch protected corridor or seam samples.
    var min_relief:=0.0
    var max_relief:=0.0
    for z in range(-540,541,15):
        check(absf(world.mountain_relief(world.road_x(float(z)),float(z)))<0.00001,"Mountain relief leaves road intact")
        check(absf(world.mountain_relief(world.river_x(float(z)),float(z)))<0.00001,"Mountain relief leaves river intact")
        check(absf(world.mountain_relief(-world.HALF_X,float(z)))<0.00001,"Mountain relief leaves boundary intact")
        for x in range(-320,321,12):
            var value: float=world.mountain_relief(float(x),float(z))
            min_relief=minf(min_relief,value)
            max_relief=maxf(max_relief,value)
    check(min_relief < -4.0 and max_relief>4.0 and min_relief>=-35.0 and max_relief<=30.0,"Bounded varied mountain relief")
    print("REBORN mountain detail: ",min_relief,"..",max_relief," m")
    check(is_instance_valid(world.alpine_detail),"Alpine detail group")
    if is_instance_valid(world.alpine_detail):
        var scree=world.alpine_detail
        check(scree.origins.size()>=600 and scree.origins.size()<=scree.MAX_STONES,"Scree stone budget")
        check(scree.origins.size()==scree.radii.size() and scree.mesh_triangles==20,"Scree mesh and metadata")
        var count:=0
        for node in scree.batches:
            count+=node.multimesh.instance_count
            check(node.visibility_range_end==scree.DEFAULT_RANGE,"Balanced scree culling")
            check(node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"No scree shadow cost")
            check(node.multimesh.custom_aabb.size.x>0.0,"Valid scree bounds")
        check(count==scree.origins.size() and scree.batches.size()<=95,"Scree spatial batching")
        for p in scree.origins:
            check(absf(world.surface_height(p.x,p.z)-p.y)<0.001,"Scree grounds on rendered terrain")
            check(absf(world.road_distance(p.x,p.z))>=16.0 and absf(p.x-world.river_x(p.z))>=20.0,"Scree avoids road and river")
    var balanced_grass:=0
    for node in world.grass_batches:
        balanced_grass+=node.multimesh.visible_instance_count
    check(balanced_grass==world.grass_count,"Balanced profile maintains all grass")
    var old_terrain: ArrayMesh=world.terrain_mesh
    for mode in [0,1,2,1]:
        world.set_graphics_profile(mode)
        var preset: Array=world.GRAPHICS_PRESETS[mode]
        var visible_total:=0
        for i in range(world.grass_batches.size()):
            var near: MultiMeshInstance3D=world.grass_batches[i]
            var far: MultiMeshInstance3D=world.grass_far_batches[i]
            check(near.visibility_range_end==float(preset[0]) and far.visibility_range_begin==float(preset[0]) and far.visibility_range_end==float(preset[1]),"Matched grass profile ranges")
            check(near.multimesh.visible_instance_count==far.multimesh.visible_instance_count,"Matched grass density")
            visible_total+=near.multimesh.visible_instance_count
        for i in range(world.woodland.tree_near_batches.size()):
            check(world.woodland.tree_near_batches[i].visibility_range_end==float(preset[2]) and world.woodland.tree_far_batches[i].visibility_range_begin==float(preset[2]) and world.woodland.tree_far_batches[i].visibility_range_end==float(preset[3]),"Matched tree profile ranges")
        for node in world.terrain_detail.batches:
            check(node.visibility_range_end==float(preset[4]),"Gravel profile range")
        for node in world.river_detail.batches:
            check(node.visibility_range_end==float(preset[5]),"Stream profile range")
        for node in world.alpine_detail.batches:
            check(node.visibility_range_end==float(preset[6]),"Scree profile range")
        check(float(world.terrain_material.get_shader_parameter("detail_range"))==float(preset[8]),"Profile terrain material range")
        check(bool(world.river_material.get_shader_parameter("fine_water"))==(mode>0),"Profile water detail")
        check(world.terrain_mesh==old_terrain and world.grass_count==balanced_grass,"Profile does not rebuild the world")
        if mode==0:
            check(visible_total<balanced_grass*0.61 and visible_total>balanced_grass*0.57,"Low density reduction")
        else:
            check(visible_total==balanced_grass,"Full density profile")
        print("REBORN profile ",world.GRAPHICS_NAMES[mode],": ",visible_total," visible-instance budget")
    check(world.backdrop_triangles==4*(world.NX+world.NZ)*16,"Backdrop geometry budget")
    check(world.has_node("MountainBackdrop"),"Backdrop not built")
    if world.has_node("MountainBackdrop"):
        var arr = world.get_node("MountainBackdrop").mesh.surface_get_arrays(0)
        var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
        check(normals[normals.size()/2].y>0.0,"Backdrop normals must face up")
    if "--require-assets" in OS.get_cmdline_user_args():
        check(world.photo_ready,"Licensed photo materials missing")
        check(world.material_detail_ready,"Packed surface detail missing")
        check(world.detail_textures.size()==3 and world.diffuse_textures.size()==3,"Material texture cache shared by mesh instances")
        for role in ["grass","road","rock"]:
            var detail_map: ImageTexture=world.detail_texture(role)
            check(is_instance_valid(detail_map) and detail_map.get_width()==512 and detail_map.get_height()==512,"Packed surface map size")
            var info: Dictionary=world.material_detail_sources.get(role,{})
            var path: String = "res://generated/"+str(role)+"_detail.png"
            check(info.get("packed_sha256","")==FileAccess.get_sha256(path),"Packed map integrity")
            var img := Image.load_from_file(path)
            var min_r := 1.0
            var max_r := 0.0
            var min_b := 1.0
            var max_b := 0.0
            for y in range(0,512,17):
                for x in range(0,512,17):
                    var c := img.get_pixel(x,y)
                    min_r=minf(min_r,c.r)
                    max_r=maxf(max_r,c.r)
                    min_b=minf(min_b,c.b)
                    max_b=maxf(max_b,c.b)
            check(max_r-min_r>0.025,"Non-flat normal channel")
            # A genuine source roughness map may be constant (e.g. a uniformly matte surface).
            check(min_b>=0.0 and max_b<=1.0 and max_b>=min_b,"Valid source roughness channel")
            if info.get("roughness","")=="luma_derived":
                check(max_b-min_b>0.01,"Inferred roughness retains luma variation")
            check(info.get("normal","") in ["nor_gl","normal_gl","nor_dx","normal_dx","luma_derived"],"Normal provenance")
            check(info.get("roughness","") in ["rough","roughness","luma_derived"],"Roughness provenance")
            print("REBORN surface asset: ",role," normal=",info.get("normal")," roughness=",info.get("roughness"))
        world.set_weather(2,true)
        check(float(world.stone_material.get_shader_parameter("weather_wetness"))>0.80,"Rock wetness follows rain")
        world.set_weather(0,true)
        world.set_season(3,true)
        check(float(world.stone_material.get_shader_parameter("snow_cover"))>0.80,"Rock snow follows winter")
        world.set_season(1,true)

    if "--capture" in OS.get_cmdline_user_args() and failures==0:
        for i in range(12):
            await process_frame
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        check(image.get_width()>0 and image.get_height()>0,"Empty render")
        if failures==0:
            check(image.save_png("user://reborn-preview.png")==OK,"Screenshot save")
            print("SCREENSHOT: ",ProjectSettings.globalize_path("user://reborn-preview.png"))
            world.height_offset = 1.75
            world.yaw = 0.08
            world.pitch = -0.035
            world.camera.position = Vector3(world.road_x(70.0),world.surface_height(world.road_x(70.0),70.0)+1.75,70.0)
            for i in range(12):
                await process_frame
            await RenderingServer.frame_post_draw
            var road_image := root.get_texture().get_image()
            check(road_image.save_png("user://reborn-ground.png")==OK,"Ground-level screenshot save")
            var z := 38.0
            var x: float = world.river_x(z)+13.0
            world.height_offset = 3.0
            world.yaw = 0.58
            world.pitch = -0.10
            world.camera.position = Vector3(x,world.surface_height(x,z)+3.0,z)
            for i in range(12):
                await process_frame
            await RenderingServer.frame_post_draw
            var river_image := root.get_texture().get_image()
            check(river_image.save_png("user://reborn-river.png")==OK,"River bank screenshot save")
            world.height_offset = 2.8
            world.yaw = 0.7
            world.pitch = -0.03
            world.camera.position = Vector3(-85.0,world.surface_height(-85.0,5.0)+2.8,5.0)
            for i in range(12):
                await process_frame
            await RenderingServer.frame_post_draw
            var grove_image := root.get_texture().get_image()
            check(grove_image.save_png("user://reborn-forest.png")==OK,"Woodland screenshot save")
            # Close bank viewpoint for inspecting the new shallow-water effect.
            world.height_offset = 1.65
            world.yaw = 1.22
            world.pitch = -0.26
            var close_z := 64.0
            var close_x: float = world.river_x(close_z)+11.0
            world.camera.position = Vector3(close_x,world.surface_height(close_x,close_z)+1.65,close_z)
            for i in range(12):
                await process_frame
            await RenderingServer.frame_post_draw
            var close_image := root.get_texture().get_image()
            check(close_image.save_png("user://reborn-water-close.png")==OK,"Close water screenshot save")
            world.height_offset = 5.5
            var view_z := 95.0
            var view_x: float = world.road_x(view_z)-1.0
            world.camera.position = Vector3(view_x,world.surface_height(view_x,view_z)+5.5,view_z)
            for mode in [[6.25,-1.15,"dawn"],[17.75,1.15,"sunset"],[0.0,0.36,"night"]]:
                world.set_world_hour(float(mode[0]))
                # Face the actual solar azimuth for both twilight captures.
                world.yaw = atan2(-world.solar_direction.x,-world.solar_direction.z) if str(mode[2])!="night" else float(mode[1])
                world.pitch = -0.025
                for frame in range(12):
                    await process_frame
                await RenderingServer.frame_post_draw
                var picture := root.get_texture().get_image()
                check(picture.save_png("user://reborn-"+str(mode[2])+".png")==OK,"Time of day capture")
            world.set_world_hour(12.75)
            world.yaw = 0.36
            world.pitch = -0.065
            for weather in [[1,"overcast"],[2,"rain"],[3,"fog"]]:
                world.set_weather(int(weather[0]),true)
                for frame in range(12):
                    await process_frame
                await RenderingServer.frame_post_draw
                var weather_image := root.get_texture().get_image()
                check(weather_image.save_png("user://reborn-"+str(weather[1])+".png")==OK,"Weather screenshot")
            world.set_weather(0,true)
            for season in [[0,"spring"],[2,"autumn"],[3,"winter"]]:
                world.set_season(int(season[0]),true)
                for frame in range(12):
                    await process_frame
                await RenderingServer.frame_post_draw
                var season_image := root.get_texture().get_image()
                check(season_image.save_png("user://reborn-"+str(season[1])+".png")==OK,"Season screenshot")
            world.set_weather(2,true)
            for frame in range(12):
                await process_frame
            await RenderingServer.frame_post_draw
            var snowfall_image := root.get_texture().get_image()
            check(snowfall_image.save_png("user://reborn-snowfall.png")==OK,"Snowfall screenshot")
            world.set_season(1,true)
            world.set_weather(0,true)
            # Road-specific captures: eye-level detail, a bend from above, and wet ruts.
            for view in [[70.0,0.12,1.05,0.20,-0.28,"road-close",0],
                         [15.0,3.5,4.2,0.12,-0.16,"road-bend",0],
                         [70.0,0.12,1.05,0.20,-0.28,"road-wet",2]]:
                var vz := float(view[0])
                var vx: float = world.road_x(vz)+float(view[1])
                world.height_offset=float(view[2])
                world.yaw=float(view[3])
                world.pitch=float(view[4])
                world.camera.position=Vector3(vx,world.surface_height(vx,vz)+world.height_offset,vz)
                world.set_weather(int(view[6]),true)
                for frame in range(12):
                    await process_frame
                await RenderingServer.frame_post_draw
                var road_view := root.get_texture().get_image()
                check(road_view.save_png("user://reborn-"+str(view[5])+".png")==OK,"Road detail capture")
            world.set_weather(0,true)
            # Detail captures from within the real road verge, grove and river meadow.
            var mz := 71.0
            var mx: float = world.road_x(mz)+5.1
            world.height_offset=0.72
            world.yaw=0.10
            world.pitch=-0.30
            world.camera.position=Vector3(mx,world.surface_height(mx,mz)+world.height_offset,mz)
            for frame in range(12):
                await process_frame
            await RenderingServer.frame_post_draw
            var meadow_view := root.get_texture().get_image()
            check(meadow_view.save_png("user://reborn-meadow-close.png")==OK,"Meadow detail")
            var target_tree: Vector3 = world.woodland.tree_origins[0]
            var desired := Vector3(-94.0,0.0,-18.0)
            var best := INF
            for p in world.woodland.tree_origins:
                var distance: float = Vector2(p.x-desired.x,p.z-desired.z).length_squared()
                if distance<best:
                    best=distance
                    target_tree=p
            var tx := target_tree.x+3.9
            var tz := target_tree.z+6.5
            world.height_offset=1.8
            world.yaw=atan2(tx-target_tree.x,tz-target_tree.z)
            world.pitch=0.17
            world.camera.position=Vector3(tx,world.surface_height(tx,tz)+world.height_offset,tz)
            for season_view in [[1,"tree-close"],[3,"tree-winter"]]:
                world.set_season(int(season_view[0]),true)
                for frame in range(12):
                    await process_frame
                await RenderingServer.frame_post_draw
                var tree_view := root.get_texture().get_image()
                check(tree_view.save_png("user://reborn-"+str(season_view[1])+".png")==OK,"Tree season close")
            world.set_season(1,true)
            var target_shrub: Vector3 = world.woodland.shrub_origins[0]
            best=INF
            for p in world.woodland.shrub_origins:
                var distance: float = Vector2(p.x-(world.river_x(48.0)+16.0),p.z-48.0).length_squared()
                if distance<best:
                    best=distance
                    target_shrub=p
            var sx := target_shrub.x+2.0
            var sz := target_shrub.z+2.8
            world.height_offset=0.98
            world.yaw=atan2(sx-target_shrub.x,sz-target_shrub.z)
            world.pitch=-0.15
            world.camera.position=Vector3(sx,world.surface_height(sx,sz)+world.height_offset,sz)
            for frame in range(12):
                await process_frame
            await RenderingServer.frame_post_draw
            var shrub_view := root.get_texture().get_image()
            check(shrub_view.save_png("user://reborn-shrub-close.png")==OK,"River shrub detail")
            # Identical grove viewpoint under morning and afternoon sunlight for comparison.
            var light_x := -85.0
            var light_z := 5.0
            world.height_offset=3.0
            world.yaw=0.70
            world.pitch=-0.14
            world.camera.position=Vector3(light_x,world.surface_height(light_x,light_z)+world.height_offset,light_z)
            for light_view in [[8.0,"morning-shadow"],[16.0,"afternoon-shadow"],[12.75,"noon-shadow"]]:
                world.set_world_hour(float(light_view[0]))
                world.refresh_projected_shadows(true)
                for frame in range(12):
                    await process_frame
                await RenderingServer.frame_post_draw
                var light_image := root.get_texture().get_image()
                check(light_image.save_png("user://reborn-"+str(light_view[1])+".png")==OK,"Projected sunlight capture")
            # Actual Godot directional shadow path; not the default Chromebook mode.
            world.set_quality_shadows(true)
            world.set_world_hour(8.0)
            for frame in range(16):
                await process_frame
            await RenderingServer.frame_post_draw
            var quality_image := root.get_texture().get_image()
            check(quality_image.save_png("user://reborn-quality-shadow.png")==OK,"Quality shadow capture")
            world.set_quality_shadows(false)
            # Near-ground comparison captures: actual clustered geometry and surface normals.
            world.set_world_hour(12.75)
            var road_target:=Vector3.ZERO
            var bank_target:=Vector3.ZERO
            var best_road:=INF
            var best_bank:=INF
            for i in range(world.terrain_detail.origins.size()):
                var p: Vector3=world.terrain_detail.origins[i]
                if world.terrain_detail.categories[i]==0 and absf(world.road_distance(p.x,p.z))>1.82:
                    var d:=Vector2(p.x-(world.road_x(70.0)+2.5),p.z-70.0).length_squared()
                    if d<best_road:
                        road_target=p
                        best_road=d
                elif world.terrain_detail.categories[i]==1:
                    var d:=Vector2(p.x-(world.river_x(60.0)+11.5),p.z-60.0).length_squared()
                    if d<best_bank:
                        bank_target=p
                        best_bank=d
            world.height_offset=1.05
            world.yaw=0.13
            world.pitch=-0.33
            var near_x:=road_target.x+0.20
            var near_z:=road_target.z+2.35
            world.camera.position=Vector3(near_x,world.surface_height(near_x,near_z)+world.height_offset,near_z)
            for gravel_view in [[0,"gravel-dry"],[2,"gravel-wet"]]:
                world.set_weather(int(gravel_view[0]),true)
                for frame in range(12):
                    await process_frame
                await RenderingServer.frame_post_draw
                check(root.get_texture().get_image().save_png("user://reborn-"+str(gravel_view[1])+".png")==OK,"Gravel material capture")
            world.set_weather(0,true)
            world.height_offset=1.25
            world.yaw=0.36
            world.pitch=-0.34
            near_x=bank_target.x+0.75
            near_z=bank_target.z+2.0
            world.camera.position=Vector3(near_x,world.surface_height(near_x,near_z)+world.height_offset,near_z)
            for frame in range(12):
                await process_frame
            await RenderingServer.frame_post_draw
            check(root.get_texture().get_image().save_png("user://reborn-bank-gravel.png")==OK,"Bank gravel capture")
            var target_outcrop: Vector3=world.woodland.outcrop_origins[0]
            var score:=INF
            for i in range(world.woodland.outcrop_origins.size()):
                var p: Vector3=world.woodland.outcrop_origins[i]
                var tr: Transform3D=world.woodland.shadow_rocks[i]
                var d:=Vector2(p.x+150.0,p.z+85.0).length_squared()/maxf(tr.basis.get_scale().x,0.1)
                if d<score:
                    score=d
                    target_outcrop=p
            var cam_x:=target_outcrop.x+(-5.4 if target_outcrop.x<0.0 else 5.4)
            var cam_z:=target_outcrop.z+5.4
            world.height_offset=2.3
            var cam_y: float=world.surface_height(cam_x,cam_z)+world.height_offset
            world.yaw=atan2(cam_x-target_outcrop.x,cam_z-target_outcrop.z)
            world.pitch=clampf(atan2(target_outcrop.y+0.60-cam_y,Vector2(cam_x-target_outcrop.x,cam_z-target_outcrop.z).length()),-0.70,0.55)
            world.camera.position=Vector3(cam_x,cam_y,cam_z)
            for frame in range(12):
                await process_frame
            await RenderingServer.frame_post_draw
            check(root.get_texture().get_image().save_png("user://reborn-rock-outcrop.png")==OK,"Rock relief capture")
            # Actual water-specific camera views. No image postprocessing or alternate scene.
            world.set_season(1,true)
            world.set_weather(0,true)
            world.set_world_hour(12.75)
            for view in [
                [38.0,7.0,7.0,0.60,-0.17,"river-vista"],
                [64.0,0.9,1.70,1.25,-0.56,"river-shallows"],
                [72.0,0.20,1.6,1.60,-0.78,"river-bed"],
                [50.0,0.35,1.35,0.25,-0.10,"river-reflection"]
            ]:
                var rz := float(view[0])
                var rx: float=world.river_shore_x(rz,1.0)+float(view[1])
                world.height_offset=float(view[2])
                world.yaw=float(view[3])
                world.pitch=float(view[4])
                world.camera.position=Vector3(rx,world.surface_height(rx,rz)+world.height_offset,rz)
                for frame in range(6):
                    await process_frame
                await RenderingServer.frame_post_draw
                check(root.get_texture().get_image().save_png("user://reborn-"+str(view[5])+".png")==OK,"River view")
            # Focus on one actual protruding stone near the east shore.
            var anchor:=Vector3.ZERO
            var nearest:=INF
            for i in range(world.river_detail.origins.size()):
                var p: Vector3=world.river_detail.origins[i]
                if world.river_detail.bounds[i]>0.08 and p.x>world.river_x(p.z):
                    var score19:=absf(p.z-64.0)+absf(p.x-world.river_shore_x(p.z,1.0))*2.5
                    if score19<nearest:
                        nearest=score19
                        anchor=p
            var az:=anchor.z+1.7
            var ax: float=world.river_shore_x(az,1.0)+0.50
            world.height_offset=1.24
            var ay: float=world.surface_height(ax,az)+world.height_offset
            world.yaw=atan2(ax-anchor.x,az-anchor.z)
            world.pitch=clampf(atan2(world.water_y(anchor.z)-ay,Vector2(ax-anchor.x,az-anchor.z).length()),-0.82,-0.12)
            world.camera.position=Vector3(ax,ay,az)
            for frame in range(6):
                await process_frame
            await RenderingServer.frame_post_draw
            check(root.get_texture().get_image().save_png("user://reborn-stream-stones.png")==OK,"Stream obstacles")
            # Matched camera for rain, late-day lighting and winter ice.
            var rz19:=45.0
            var rx19: float=world.river_shore_x(rz19,1.0)+1.35
            world.height_offset=2.2
            world.yaw=0.78
            world.pitch=-0.25
            world.camera.position=Vector3(rx19,world.surface_height(rx19,rz19)+world.height_offset,rz19)
            for state in [[2,1,12.75,"river-rain"],[0,1,17.75,"river-sunset"],[0,3,12.75,"river-ice"]]:
                world.set_season(int(state[1]),true)
                world.set_weather(int(state[0]),true)
                world.set_world_hour(float(state[2]))
                for frame in range(8):
                    await process_frame
                await RenderingServer.frame_post_draw
                check(root.get_texture().get_image().save_png("user://reborn-"+str(state[3])+".png")==OK,"River weather/season")
            world.set_season(1,true)
            world.set_weather(0,true)
            world.set_world_hour(12.75)
            # Dedicated World Overhaul viewpoints; use exact same camera for High/Low.
            world.set_season(1,true)
            world.set_weather(0,true)
            world.set_world_hour(12.75)
            var ovx:=102.0
            var ovz:=105.0
            world.height_offset=8.0
            world.yaw=1.07
            world.pitch=-0.12
            world.camera.position=Vector3(ovx,world.surface_height(ovx,ovz)+world.height_offset,ovz)
            for profile_view in [[2,"world-high"],[0,"world-low"]]:
                world.set_graphics_profile(int(profile_view[0]))
                for frame in range(7):
                    await process_frame
                await RenderingServer.frame_post_draw
                check(root.get_texture().get_image().save_png("user://reborn-"+str(profile_view[1])+".png")==OK,"Matched quality comparison")
            world.set_graphics_profile(2)
            for view in [
                [-117.0,27.0,4.1,1.48,0.09,"world-mountain"],
                [-103.0,43.0,1.85,0.88,0.035,"world-forest"],
                [104.0,105.0,8.0,1.07,-0.12,"world-winter"]
            ]:
                var px:=float(view[0])
                var pz:=float(view[1])
                world.set_season(3 if str(view[5])=="world-winter" else 1,true)
                world.height_offset=float(view[2])
                world.yaw=float(view[3])
                world.pitch=float(view[4])
                world.camera.position=Vector3(px,world.surface_height(px,pz)+world.height_offset,pz)
                for frame in range(7):
                    await process_frame
                await RenderingServer.frame_post_draw
                check(root.get_texture().get_image().save_png("user://reborn-"+str(view[5])+".png")==OK,"World overview")
            world.set_season(1,true)
            var bark_target: Vector3=world.woodland.tree_origins[0]
            var bark_distance:=INF
            for p in world.woodland.tree_origins:
                var d:=Vector2(p.x+105.0,p.z-40.0).length_squared()
                if d<bark_distance:
                    bark_distance=d
                    bark_target=p
            var bx:=bark_target.x+2.1
            var bz:=bark_target.z+3.0
            world.height_offset=1.65
            var by: float=world.surface_height(bx,bz)+world.height_offset
            world.yaw=atan2(bx-bark_target.x,bz-bark_target.z)
            world.pitch=clampf(atan2(bark_target.y+2.0-by,Vector2(bx-bark_target.x,bz-bark_target.z).length()),-0.38,0.45)
            world.camera.position=Vector3(bx,by,bz)
            for frame in range(7):
                await process_frame
            await RenderingServer.frame_post_draw
            check(root.get_texture().get_image().save_png("user://reborn-world-bark.png")==OK,"Bark detail")
            var scree_target: Vector3=world.alpine_detail.origins[0]
            var scree_score:=INF
            for i in range(world.alpine_detail.origins.size()):
                var p: Vector3=world.alpine_detail.origins[i]
                var d:=Vector2(p.x+116.0,p.z-13.0).length_squared()/maxf(world.alpine_detail.radii[i],0.08)
                if d<scree_score:
                    scree_score=d
                    scree_target=p
            var cx20:=scree_target.x+1.6
            var cz20:=scree_target.z+2.2
            world.height_offset=1.05
            var cy20: float=world.surface_height(cx20,cz20)+world.height_offset
            world.yaw=atan2(cx20-scree_target.x,cz20-scree_target.z)
            world.pitch=clampf(atan2(scree_target.y+0.10-cy20,Vector2(cx20-scree_target.x,cz20-scree_target.z).length()),-0.75,-0.15)
            world.camera.position=Vector3(cx20,cy20,cz20)
            for frame in range(7):
                await process_frame
            await RenderingServer.frame_post_draw
            check(root.get_texture().get_image().save_png("user://reborn-world-scree.png")==OK,"Alpine scree detail")
            var grass_target:=Vector3.ZERO
            var grass_score:=INF
            for p in world.grass_origins:
                if absf(p.x)>85.0 and absf(p.x)<150.0:
                    var d:=Vector2(p.x+107.0,p.z-25.0).length_squared()
                    if d<grass_score:
                        grass_score=d
                        grass_target=p
            var gx20:=grass_target.x+0.35
            var gz20:=grass_target.z+1.35
            world.height_offset=0.62
            var gy20: float=world.surface_height(gx20,gz20)+world.height_offset
            world.yaw=atan2(gx20-grass_target.x,gz20-grass_target.z)
            world.pitch=clampf(atan2(grass_target.y+0.16-gy20,Vector2(gx20-grass_target.x,gz20-grass_target.z).length()),-0.65,-0.10)
            world.camera.position=Vector3(gx20,gy20,gz20)
            for frame in range(7):
                await process_frame
            await RenderingServer.frame_post_draw
            check(root.get_texture().get_image().save_png("user://reborn-world-grass.png")==OK,"Foothill grass detail")
            world.set_graphics_profile(1)
            # Wall time includes render, readback, and scheduling; not device gameplay FPS.
            var start_us := Time.get_ticks_usec()
            for frame in range(16):
                await process_frame
                await RenderingServer.frame_post_draw
            var mean_ms := float(Time.get_ticks_usec()-start_us)/16000.0
            print("REBORN software CI render sample: ",mean_ms," ms/frame (16 frames; not device FPS)")
    print("REBORN checks: ", "PASS" if failures==0 else "FAIL")
    quit(0 if failures==0 else 1)

