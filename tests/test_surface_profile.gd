extends SceneTree

const Profile = preload("res://scripts/world/surfaces/surface_profile.gd")

func _initialize() -> void:
    var failures := 0
    var seen := {}
    for z in range(-480, 481, 10):
        var center := sin(z * 0.005) * 40.0 + sin(z * 0.012) * 12.0
        if Profile.classify(center, z) != 0:
            failures += 1
        if z >= -120 and z <= 230:
            var branch := center + 65.0 * sin((z + 120.0) * 0.009)
            if Profile.classify(branch, z) != 0:
                failures += 1
        for x in range(-480, 481, 10):
            var kind := Profile.classify(x, z)
            seen[kind] = true
            if kind < 0 or kind >= Profile.NAMES.size():
                failures += 1
    if seen.size() != 5:
        failures += 1
    if Profile.GRIP[4] >= Profile.GRIP[0]:
        failures += 1
    print("Surface profile failures: ", failures)
    quit(1 if failures else 0)
