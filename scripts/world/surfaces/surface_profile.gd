extends RefCounted

const NAMES := ["DIRT", "GRASS", "ROCK", "SAND", "MUD"]
const GRIP := [1.0, 0.78, 0.94, 0.55, 0.38]
const RESISTANCE := [0.015, 0.03, 0.035, 0.065, 0.085]

static func classify(x: float, z: float) -> int:
    var center := sin(z * 0.005) * 40.0 + sin(z * 0.012) * 12.0
    if absf(x - center) <= 3.0:
        return 0
    var field := sin(x * 0.025) * cos(z * 0.025)
    if field > 0.75:
        return 2
    if field < -0.75:
        return 3
    if sin(x * 0.017 + z * 0.023) > 0.93:
        return 4
    return 1
