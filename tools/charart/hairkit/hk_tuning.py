"""Per-style sway tuning for the in-game hair spring (kits/hair/hair_spring.gd). Written into hair_kit.json by hk_index.py
(no rebuild needed: edit here, run hk_index.py).

stiffness      pull back to the styled shape (higher = snappier, less lag)
drag           velocity lost per 1/60 s step, 0..1 (higher = settles sooner, less overshoot)
gravity        m/s^2 extra pull down
radius         collision radius of the chain points (m)
max_angle_deg  hard cap on how far a segment may swing away from its styled direction
*_scale        per bone root->tip multipliers; a soft, lightly damped last bone gives the tip lag + overshoot
hang           per bone 0..1: 0 = follows every head tilt rigidly, 1 = keeps hanging straight down when the head/body tilts
inertia        0..1 share of the body's travel the hair feels (run/jump trail); turns and head motion are always felt fully
max_bend_deg   optional: most a segment may bend away from the one above it (default 28; stops kinks)
max_out        m per segment a point may flare outward from the head axis beyond its styled place (far-side lift cap)
"""
SPRING_TUNING = {
    "long_waves":        {"stiffness": 1.5, "drag": 0.40, "gravity": 2.0, "radius": 0.025, "max_angle_deg": 30,
                          "stiffness_scale": [1.0, 0.65, 0.40], "drag_scale": [1.0, 0.8, 0.6],
                          "hang": [0.1, 0.25, 0.4], "inertia": 0.13, "max_out": 0.022},
    "long_curls":        {"stiffness": 1.2, "drag": 0.34, "gravity": 2.2, "radius": 0.03, "max_angle_deg": 30,
                          "stiffness_scale": [1.0, 0.6, 0.30], "drag_scale": [1.0, 0.75, 0.5],
                          "hang": [0.1, 0.25, 0.4], "inertia": 0.13, "max_out": 0.018},
    "braided_pigtails":  {"stiffness": 1.0, "drag": 0.28, "gravity": 1.6, "radius": 0.018, "max_angle_deg": 42, "max_bend_deg": 22,
                          "stiffness_scale": [1.0, 0.65, 0.42], "drag_scale": [1.0, 0.8, 0.62],
                          "hang": [0.3, 0.6, 0.75], "inertia": 0.25, "max_out": 0.06},
    "shoulder_straight": {"stiffness": 2.4, "drag": 0.52, "gravity": 0.8, "radius": 0.022, "max_angle_deg": 18,
                          "stiffness_scale": [1.0, 0.8, 0.6], "drag_scale": [1.0, 0.9, 0.8],
                          "hang": [0.1, 0.25, 0.4], "inertia": 0.10, "max_out": 0.012},
    "messy_bun":         {"stiffness": 2.0, "drag": 0.46, "gravity": 0.9, "radius": 0.01, "max_angle_deg": 26,
                          "stiffness_scale": [1.0, 0.75, 0.5], "drag_scale": [1.0, 0.9, 0.75],
                          "hang": [0.1, 0.25, 0.4], "inertia": 0.14, "max_out": 0.015},
}
