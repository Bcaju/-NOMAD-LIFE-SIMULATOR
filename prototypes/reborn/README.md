# NOMAD LIFE SIMULATOR — REBORN 1.8

An independent Godot environment prototype, set in a fictional world inspired by Mongolia's landscape. No real town, exact geographic coordinates, external elevation dataset or mapped road network is required. The previous project and its history remain unchanged.

Install Pillow and run:
    python3 prototypes/reborn/tools/prepare_assets.py

This fetches 1K CC0 ground photographs from Poly Haven, verifies source size and checksum, records provenance in generated/manifest.json and caches the textures. The game does not fetch resources from the network. If the materials are absent, procedural materials are used.

Run with Godot 4.5.1 or newer:
    godot --path prototypes/reborn
    godot --headless --path prototypes/reborn --script res://tests/check_world.gd -- --require-assets

WASD moves the camera, arrows/right mouse button look, Space switches viewpoint height. Escape releases mouse. The authored 680 x 1120 m valley is surrounded by a 4.8 km fictional mountain backdrop. Both inner and outer terrain use consistent edge vertex counts. The backdrop is a visual extension only, not a playable map expansion. The screenshot CI captures overview and ground-level images.

Credits: Poly Haven CC0 https://polyhaven.com. No real-world reconstruction, vehicle or APK in this milestone. Evaluate actual Godot visuals and measure Chromebook/Android performance before adding simulation systems.
## 0.4 detail pass
Five narrow blades per grass clump, wind vertex shader, exact mesh-surface placement, textured irregular stones, varied gravel wear. Up to 9600 grass instances and 320 stones. Optional `-- --quality-shadows` enables nearby sun shadows; default remains off for Compatibility devices. CI captures overview, road and river bank. No real location or geographical download. Device FPS has not been measured.

## 0.5 woodland pass
Seeded fictional groves, sparse river shrubs and slope outcrops. Two shared original larch-like meshes (not scanned trees), max 260 trees/420 shrubs/110 outcrops, shared MultiMesh batches. Triplanar rock photo sampling reduces cliff stretching. Water uses a sky-tinted Fresnel approximation, not real scene reflections. Added forest camera capture and placement/budget checks. No device FPS claims or APK yet. Still only environment development.

## 0.6 lighting pass
A single 512x512 R8 static contact shadow map for vegetation and large rock bases, with local directional shadow stamps. This is a baked visual approximation, not full global illumination. Near-only procedural micro-normal perturbation on terrain and soft solar sky glow. Real-time shadows remain opt-in. No new map size, gameplay or device performance claims. Existing four screenshot views retained for comparison.

## 0.7 terrain pass
Fictional domain-warped drainage-like channels, bounded five-pass thermal slope relaxation, protected road/river and boundary samples, gently crowned road, perpendicular track-distance mapping, varied track spacing, damp bank shading and elevation-dependent vegetation. Tests check conservation, displacement bounds, unchanged protected samples and all previous placement checks. Same terrain triangle count and four camera captures; no real geographic data or device FPS measurements. Thermal relaxation is not hydraulic erosion simulation.

## 0.8 meadow vegetation pass
Moisture-dependent grass height, dry/green tint variation, original small pale and violet flower meshes in seeded clusters, seed heads, more irregular larch branch sprays and width variation. Up to 520 flowers and 680 seed heads in three shared MultiMesh batches. Not scanned vegetation or a botanical species inventory. Existing camera captures and tests retained, plus grounding, clearance and instance-budget checks. No FPS claims, vehicle, APK or merge.

## 0.9 river pass
A 512 by 16 subdivided river mesh with exact rendered-bed depth samples, animated downhill ripple normals, depth-dependent gravel-bed approximation, Fresnel sky tint, sun glints, restrained shore foam and height-aware damp bank shading. Opaque shader uses an approximation of transmission and reflection; not true transparent refraction, fluid simulation or ray tracing. Five camera captures and depth/grade/mesh tests. No measured Chromebook/Android FPS, APK or vehicle.

## 1.0 world foundation
A fictional 24-hour clock (one in-game hour per real minute), dawn/day/sunset/night presets (1/2/3/4), T pause, unified solar direction and sky, ambient light, fog and water glints, stylised clouds, stars and moon. Contact shading is direction-independent. No geographic or astronomical accuracy claim. CI adds dawn/sunset/night captures, clock and lighting regression checks, and a 16-frame software-render wall-time sample (not Chromebook/phone FPS). This remains a visual foundation, not a release-ready game; no vehicle, APK or merge. Use -- --freeze-clock for comparisons.

## 1.1 vegetation refinement
Original 256x128 alpha-cutout needle-spray texture, layered branch cards with separate trunk geometry, 64m shared tree batches with near/far meshes at 110m; up to 18000 grass attempts in 24m batches, hidden beyond 85m. Tests validate geometry budgets, grounding, batching and renderer readback. Tree variants now share spatial cells, with identical near/far bounds and complete instance coverage. Eight existing views and software CI timing remain. These are procedural approximations, not scanned botanical models. Device FPS and visual improvement require verification. Draft only, no merge.

## 1.2 natural lighting refinement
Separate indirect sky light from direct solar energy, brighter twilight ambient fill, warm directional horizon, cool opposing horizon, cloud edge tint and continuous periodic cloud drift, modest night water reflection. Dawn/sunset cameras face the solar azimuth. Clock, bounds and day/night contrast regression tests retained and expanded. This is an artistic lighting approximation, not photorealistic atmospheric scattering. No new gameplay, APK or measured device FPS. Draft only.

## 1.3 dynamic weather
Four presets (5 clear, 6 overcast, 7 rain, 8 fog) with gradual transitions independent of time of day; Y toggles an optional deterministic 90-second weather cycle. Rain is a camera-local, capped 640-instance shader-driven visual field, not physical precipitation. Cloud cover, fog, wind, water ripple normals, and gradual soil wetting/drying use the same weather state. No real weather data, storms, sound, physical mud or device FPS claim. Three new CI captures and weather regression checks; existing eight views retained. Draft only.

## 1.4 seasonal world
F1/F2/F3/F4 select spring/summer/autumn/winter; authored representative temperature, vegetation tint, gradual snow coverage, reduced grass height, winter flower hiding, winter larch twig atlas, visual river ice and temperature-dependent snow/rain in the same bounded precipitation batch. Road tracks retain partial exposed ground. Season interpolation is visual, not a calendar, temperature forecast, snow-depth or ice collision simulation. Summer remains default. Four additional screenshot captures and seasonal regression checks. No measured device FPS, APK or merge.


## 1.5 road & landscape
The same 98,304-triangle terrain budget now includes a sheared, road-aligned cross section with approximately 0.33 m transverse spacing within 8 m of the road center. Smoothly returns to the original uniform grid at valley ends; exact triangle interpolation uses the same diagonal and cached vertex coordinates. Road profile includes variable width, crown, shallow rut depressions, shoulder variation and gradual grade changes. Lowland swales, patchy dry vegetation, denser road-edge grass, gravel versus packed soil, irregular rainwater staining and visual rut pools. Existing time, seasons, weather, river, woodland and source-texture workflows retained. Road shape is actual rendered geometry; wetness/pools are material effects, not fluid, vehicle tire deformation, grip or collision simulation. Tests check grid monotonicity, boundary seams, submeter sampling, rendered rut depth, and triangle interpolation as well as previous regressions. Three dedicated road captures added. No device FPS, vehicle, APK or merge.

## 1.6 Vegetation Pro
Original 512x256 procedural alpha foliage and bare twig atlases, layered asymmetric larch-like branch cards, segmented trunks with root flare and modeled lower branches, rounded broadleaf shrub cards with seasonal leaf loss. Tree count capped at 260 and shrubs at 420; shared tree near/far cells retained. Road verges, river meadows and woodland floor use up to 30,000 grass attempts; exact terrain grounding and identical 28m near/far cell bounds, 24 versus 8 triangles per tuft, 38m LOD transition and 100m culling. Shared wind and season shader state applies to both grass LODs. Added density, LOD coverage, alpha coverage and seasonal material tests plus four detail captures. These models are original procedural approximations, not scanned vegetation or species-accurate botany. No new vehicle, APK, physical wind or measured device FPS; draft only.

## 1.7 Lighting & Shadow Pro
A reusable 1024×1024 R8 mipmapped visual occlusion texture projects scaled larch, shrub and outcrop canopies along the current sun vector onto the rendered terrain. The projection is bounded to 36 m and refreshed only when the sun direction or leaf cover crosses a threshold. Terrain and grass share the same texture and cool indirect-light color approximation. At night or under cloud the projected shade fades. A shared seamless 256² cloud texture drives the sky layer and sun-projected cloud shade on terrain, grass and water. The revised sky uses layered angular glow, illuminated cloud edges and lower clear-air fog, with weather and seasons preserved. Press L or start with -- --quality-shadows to select the optional 2048 directional shadow path (near tree, shrub and rock geometry, 72 m reach; terrain receives shadows but does not cast to avoid self-shadow artefacts), avoiding simultaneous projected canopy shadows. Grass casting stays disabled. Neither mode is global illumination, volumetric raymarching, or meteorological simulation. Default remains the low-cost projected method; actual Chromebook/Android FPS not measured. New regression checks and matched morning/afternoon/noon captures, plus a quality-mode capture. No vehicle, APK, or merge.

## 1.8 Terrain & Textures Pro
The existing licensed CC0 diffuse assets now have a packed 512×512 linear material texture per surface: RG stores tangent-space normal XY and B stores roughness. The optional Poly Haven source normal/roughness downloads are checked against upstream size and checksum and recorded in the manifest. If a source map is unavailable, the offline preparation produces an explicitly labeled luma-derived approximation instead. Run `python3 prototypes/reborn/tools/prepare_assets.py --cached-detail` with a previously prepared diffuse cache to generate local fallback detail without network. Maps are cached and shared between terrain and stone materials; near normal response fades by 58 m (no extra samples on the backdrop). Rocky talus, dry grass/soil patches, and bounded analytic ribs add landscape variation, keeping river/road corridors and valley boundary samples unchanged from the previous analytic surface. Original uneven, closed 48-triangle rock meshes replace spheres, their bases aligned to the tangent of the actual terrain and large outcrops embedded on slopes; 20-triangle embedded pebbles are distributed in road-verge and shore clusters, capped at 2,400 in 28 m cells culled at 56 m. No pebble shadow-map casting or collision; wetness and snow use existing weather state. These are material and geometry visual approximations, not photogrammetric rock models, physical terrain deformation or vehicle grip. Existing 98,304 terrain triangles and all lighting/weather/vegetation regressions retained, with four new close captures. No APK, device FPS measurement or merge.
