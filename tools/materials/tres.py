"""Writes a StandardMaterial3D preset <name>.tres next to the textures (res:// paths)."""
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))


def res_path(p):
    return "res://" + os.path.relpath(p, ROOT).replace(os.sep, "/")


def write_tres(d, name, spec):
    base = os.path.join(d, name)
    m = spec.get("m", 1.0)
    alb, nrm, rgh, ao = (res_path(f"{base}_{k}.png") for k in ("albedo", "normal", "rough", "ao"))
    s = 1.0 / m  # for world-triplanar use; mesh UVs in metres (Lookdev convention) -> uv1_scale = 1/tile_m
    metallic = spec.get("metallic", 0.0)
    alpha = spec.get("alpha", False)
    lines = [
        '[gd_resource type="StandardMaterial3D" load_steps=7 format=3]',
        "",
        f'[ext_resource type="Texture2D" path="{alb}" id="1"]',
        f'[ext_resource type="Texture2D" path="{nrm}" id="2"]',
        f'[ext_resource type="Texture2D" path="{rgh}" id="3"]',
        f'[ext_resource type="Texture2D" path="{ao}" id="4"]',
        "",
        "[resource]",
        f'resource_name = "{name}"',
    ]
    if alpha:
        lines += ["transparency = 2", "alpha_scissor_threshold = 0.5", "cull_mode = 2"]
    has_metal = os.path.exists(base + "_metal.png")
    has_emis = os.path.exists(base + "_emission.png")
    if has_metal:
        lines.insert(7, f'[ext_resource type="Texture2D" path="{res_path(base + "_metal.png")}" id="5"]')
    if has_emis:
        lines.insert(7, f'[ext_resource type="Texture2D" path="{res_path(base + "_emission.png")}" id="6"]')
    lines += [
        'albedo_texture = ExtResource("1")',
        f"metallic = {metallic if not has_metal else 1.0}",
        "metallic_specular = 0.35",
        "roughness = 1.0",
        'roughness_texture = ExtResource("3")',
        "roughness_texture_channel = 0",
        "normal_enabled = true",
        "normal_scale = 1.0",
        'normal_texture = ExtResource("2")',
        "ao_enabled = true",
        "ao_light_affect = 0.35",
        'ao_texture = ExtResource("4")',
        "ao_texture_channel = 0",
        "texture_filter = 5" if not alpha else "texture_filter = 3",
    ]
    if has_metal:
        lines += ['metallic_texture = ExtResource("5")', "metallic_texture_channel = 0"]
    if has_emis:
        lines += ["emission_enabled = true", "emission = Color(0, 0, 0, 1)", "emission_energy_multiplier = 2.0",
                  "emission_operator = 0", 'emission_texture = ExtResource("6")']
    if spec.get("triplanar"):
        lines += ["uv1_triplanar = true", "uv1_world_triplanar = true"]
    lines.append(f"uv1_scale = Vector3({s:.4f}, {s:.4f}, {s:.4f})")
    lines.append("")
    with open(base + ".tres", "w") as f:
        f.write("\n".join(lines))
