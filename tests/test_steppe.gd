extends SceneTree

var failures := 0

func check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL ", label)

func _initialize() -> void:
    var life = preload("res://scripts/world/herder.gd").new()
    var motor = preload("res://scripts/vehicles/vehicle_condition.gd").new()
    check(motor.power_factor() == 1.0, "normal power")
    motor.temperature = 120
    check(motor.power_factor() < 0.6, "overheat")
    motor.health = 0
    check(motor.power_factor() == 0, "broken engine")
    life.interact(Vector2.ZERO, 0, "Job")
    life.interact(life.target(), 1, "Job")
    check(life.stage == 0, "distance and speed")
    for i in range(3):
        life.interact(life.target(), 0, "Job")
        check(life.stage == i + 1 and life.cash == 5000, "job progression")
    var config := ConfigFile.new()
    life.save(config)
    var restored = preload("res://scripts/world/herder.gd").new()
    restored.restore(config)
    check(restored.stage == 3 and restored.energy == 70, "save state")
    var market: Vector2 = restored.target()
    for i in range(2):
        restored.interact(market, 0, "Job")
    check(restored.cash == 8000 and restored.deliveries == 1, "one payout")
    for i in range(2):
        restored.interact(restored.target(), 0, "Buy sheep")
    check(restored.herd == 4 and restored.cash == 0, "purchase funds")
    restored.tick(3500)
    restored.interact(restored.target(), 0, "Job")
    check(restored.stage == 0, "fatigue")
    restored.interact(restored.target(), 0, "Rest")
    check(restored.energy == 100, "rest")
    config.set_value("steppe", "stage", 99)
    restored.restore(config)
    check(restored.stage == 3, "bad save bounds")
    life.tick(60)
    check(life.weather() == 1, "rain")
    life.tick(2100)
    check(life.season() == 3 and life.weather() == 3, "winter snow")
    life.tick(720)
    check(life.season() == 0, "new year")
    print("Steppe failures: ", failures)
    quit(failures)
