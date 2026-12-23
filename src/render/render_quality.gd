class_name RenderQuality
extends RefCounted
## Graphics quality presets (SPEC v26, Rendering & Lighting). Low / Medium / High / Ultra.
## Every effect of the lighting stack is listed here with its on/off state and quality per preset. RenderDirector (autoload)
## applies a preset to the RenderingServer, the root viewport and the world Environment; Settings > Video picks it.
## Budget rule: High must hold 60 fps at 1440p on an RTX 3060 Ti-class GPU. Each effect carries a conservative GPU-cost
## ESTIMATE in ms at 1440p on that class of GPU (public Godot 4 numbers, not measured here: the studio box has no GPU).
## The real per-effect costs come from the in-game benchmark (RenderDirector.run_benchmark, F10 or `-- --render-bench`),
## which writes measured GPU ms per effect into the perf log.
##
## "Path tracing" and "spectral rendering" are not available in Godot's real-time renderer. Their look comes from
## SDFGI/VoxelGI bounce light, screen-space indirect light (SSIL), reflection probes and screen-space reflections, and a
## small chromatic split in the water caustics.

enum { LOW, MEDIUM, HIGH, ULTRA }
const NAMES := ["Low", "Medium", "High", "Ultra"]
const AUTO := -1

## AA: "fxaa" | "smaa" | "taa" | "fsr2". scale_target_h: when the output is taller than this, render 3D at about this
## height and upscale (FSR 1 for fxaa/smaa presets, FSR 2 for taa presets); 0 = always native.
const PRESETS := {
	LOW: {
		"aa": "fxaa", "msaa": 0, "scale_target_h": 900, "sharpen": 0.25,
		"shadow_setting": 1, "penumbra_deg": 0.0, "shadow_distance": 60.0,
		"ssao": false, "ssao_q": 0, "ssao_half": true,
		"ssil": false, "ssil_q": 0, "ssil_half": true,
		"sdfgi": false, "sdfgi_cascades": 4, "sdfgi_rays": 0, "gi_half": true,
		"volumetric": false, "vol_size": 64, "vol_depth": 48,
		"ssr": "off", "ssr_steps": 0,
		"skin_sss": 0, "water_ssr": 0, "caustics": 1, "leaf_sss": 1.0, "cloth_sheen": 1.0,
		"interior_probe": false, "interior_voxelgi": false, "dust": false, "mist": true,
		"glow_bicubic": false, "adaptive_exposure": false, "lod_threshold": 2.0, "aniso": 1,
		"occlusion_culling": true, "lut": true,
	},
	MEDIUM: {
		"aa": "smaa", "msaa": 0, "scale_target_h": 1080, "sharpen": 0.2,
		"shadow_setting": 2, "penumbra_deg": 0.4, "shadow_distance": 75.0,
		"ssao": true, "ssao_q": 1, "ssao_half": true,
		"ssil": false, "ssil_q": 0, "ssil_half": true,
		"sdfgi": false, "sdfgi_cascades": 4, "sdfgi_rays": 0, "gi_half": true,
		"volumetric": false, "vol_size": 64, "vol_depth": 48,
		"ssr": "off", "ssr_steps": 0,
		"skin_sss": 1, "water_ssr": 8, "caustics": 1, "leaf_sss": 1.0, "cloth_sheen": 1.0,
		"interior_probe": true, "interior_voxelgi": false, "dust": true, "mist": true,
		"glow_bicubic": false, "adaptive_exposure": true, "lod_threshold": 1.5, "aniso": 2,
		"occlusion_culling": true, "lut": true,
	},
	HIGH: {
		"aa": "taa", "msaa": 0, "scale_target_h": 1100, "sharpen": 0.35,
		"shadow_setting": 2, "penumbra_deg": 0.6, "shadow_distance": 90.0,
		"ssao": true, "ssao_q": 2, "ssao_half": true,
		"ssil": true, "ssil_q": 1, "ssil_half": true,
		"sdfgi": true, "sdfgi_cascades": 4, "sdfgi_rays": 1, "gi_half": true,
		"volumetric": true, "vol_size": 96, "vol_depth": 64,
		"ssr": "off", "ssr_steps": 0,
		"skin_sss": 2, "water_ssr": 16, "caustics": 1, "leaf_sss": 1.0, "cloth_sheen": 1.0,
		"interior_probe": true, "interior_voxelgi": true, "dust": true, "mist": true,
		"glow_bicubic": true, "adaptive_exposure": true, "lod_threshold": 1.0, "aniso": 3,
		"occlusion_culling": true, "lut": true,
	},
	ULTRA: {
		"aa": "taa", "msaa": 0, "scale_target_h": 0, "sharpen": 0.3,
		"shadow_setting": 3, "penumbra_deg": 0.8, "shadow_distance": 110.0,
		"ssao": true, "ssao_q": 3, "ssao_half": false,
		"ssil": true, "ssil_q": 2, "ssil_half": false,
		"sdfgi": true, "sdfgi_cascades": 6, "sdfgi_rays": 2, "gi_half": false,
		"volumetric": true, "vol_size": 128, "vol_depth": 96,
		"ssr": "on", "ssr_steps": 64,
		"skin_sss": 3, "water_ssr": 24, "caustics": 1, "leaf_sss": 1.0, "cloth_sheen": 1.0,
		"interior_probe": true, "interior_voxelgi": true, "dust": true, "mist": true,
		"glow_bicubic": true, "adaptive_exposure": true, "lod_threshold": 1.0, "aniso": 4,
		"occlusion_culling": true, "lut": true,
	},
}

## GPU-cost ESTIMATES, ms at 1440p output on an RTX 3060 Ti-class GPU, per preset level (index LOW..ULTRA, 0 = off).
## Sources: public Godot 4.x Forward+ profiles at similar resolutions, scaled for the internal render size of each preset.
## Replace with the measured numbers from the benchmark rows (kind "render_bench") once the owner has run one.
const EST_MS := {
	"aa":            [0.15, 0.45, 0.9, 0.8],    # FXAA / SMAA / FSR2 1100p->1440p / TAA native
	"shadows":       [0.6, 1.2, 1.4, 2.4],      # directional map size + soft filter + PCSS penumbra
	"ssao":          [0.0, 0.35, 0.6, 1.1],
	"ssil":          [0.0, 0.0, 0.8, 1.8],
	"sdfgi":         [0.0, 0.0, 1.9, 3.6],
	"volumetric":    [0.0, 0.0, 0.6, 1.3],
	"ssr":           [0.0, 0.0, 0.0, 1.4],      # engine SSR on opaque glossy surfaces (metal, glass); water has its own
	"skin_sss":      [0.0, 0.1, 0.15, 0.25],    # screen-space pass, only covers skin pixels
	"water_ssr":     [0.0, 0.15, 0.3, 0.45],    # ray march inside the water shader, water pixels only
	"glow":          [0.3, 0.3, 0.4, 0.4],
	"lut_grade":     [0.15, 0.15, 0.15, 0.2],   # final grade pass: LUTs, sharpen, vignette
	"interior_gi":   [0.0, 0.1, 0.6, 0.9],      # probes (Medium+), VoxelGI in the building you are in (High+)
}

static func preset_name(p: int) -> String:
	return NAMES[clampi(p, 0, 3)]

static func get_preset(p: int) -> Dictionary:
	return PRESETS[clampi(p, LOW, ULTRA)]

## Default preset from the GPU name and type. Conservative: when unsure, one step lower.
static func detect_default(gpu_name := "", gpu_type := -1) -> int:
	if gpu_name == "":
		gpu_name = RenderingServer.get_video_adapter_name()
	if gpu_type < 0:
		gpu_type = RenderingServer.get_video_adapter_type()
	var n := gpu_name.to_lower()
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		return LOW
	if gpu_type == RenderingDevice.DEVICE_TYPE_CPU or "llvmpipe" in n or "lavapipe" in n or "swiftshader" in n:
		return LOW
	if gpu_type == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		return LOW
	for k in ["rtx 4090", "rtx 4080", "rtx 5080", "rtx 5090", "rtx 3090", "rtx 3080", "rx 7900", "rx 6950", "rx 6900", "rx 6800 xt", "rtx 4070 ti", "rtx 5070 ti"]:
		if k in n: return ULTRA
	for k in ["rtx 4070", "rtx 5070", "rtx 3070", "rtx 3060 ti", "rtx 2080", "rx 6800", "rx 6750", "rx 6700", "rx 7800", "rx 7700", "rx 9070", "arc a770", "arc b580"]:
		if k in n: return HIGH
	for k in ["rtx 3060", "rtx 4060", "rtx 5060", "rtx 3050", "rtx 2070", "rtx 2060", "gtx 1080", "gtx 1070", "gtx 1660", "rx 6600", "rx 7600", "rx 5700", "rx 5600", "arc a750", "arc a580"]:
		if k in n: return MEDIUM
	if "rtx" in n or "radeon rx" in n: return MEDIUM
	return LOW

## 3D render scale for this preset at an output height (FSR-style upscaling above the preset's target height).
## user_scale (Settings > Render scale, 0.5..1.0) multiplies on top.
static func render_scale_for(p: int, out_h: int, user_scale := 1.0) -> float:
	var pr := get_preset(p)
	var s := 1.0
	var tgt := int(pr.scale_target_h)
	if tgt > 0 and out_h > tgt + 60:
		s = clampf(float(tgt) / float(out_h), 0.67, 1.0)
	return clampf(snappedf(s * user_scale, 0.01), 0.5, 1.0)

## Per-effect state for the perf log: {effect: {on, level, est_ms}}.
static func effects(p: int, out_h := 1440) -> Dictionary:
	var pr := get_preset(p)
	var out := {}
	var i := clampi(p, 0, 3)
	out["preset"] = preset_name(p)
	out["aa"] = {"on": true, "mode": pr.aa, "scale": render_scale_for(p, out_h), "est_ms": EST_MS.aa[i]}
	out["shadows"] = {"on": true, "setting": pr.shadow_setting, "penumbra_deg": pr.penumbra_deg, "distance": pr.shadow_distance, "est_ms": EST_MS.shadows[i]}
	out["ssao"] = {"on": pr.ssao, "q": pr.ssao_q, "half": pr.ssao_half, "est_ms": EST_MS.ssao[i]}
	out["ssil"] = {"on": pr.ssil, "q": pr.ssil_q, "half": pr.ssil_half, "est_ms": EST_MS.ssil[i]}
	out["sdfgi"] = {"on": pr.sdfgi, "cascades": pr.sdfgi_cascades, "rays": pr.sdfgi_rays, "half": pr.gi_half, "est_ms": EST_MS.sdfgi[i]}
	out["volumetric"] = {"on": pr.volumetric, "size": pr.vol_size, "depth": pr.vol_depth, "est_ms": EST_MS.volumetric[i]}
	out["ssr"] = {"on": pr.ssr != "off", "mode": pr.ssr, "steps": pr.ssr_steps, "est_ms": EST_MS.ssr[i]}
	out["skin_sss"] = {"on": int(pr.skin_sss) > 0, "q": pr.skin_sss, "est_ms": EST_MS.skin_sss[i]}
	out["water_ssr"] = {"on": int(pr.water_ssr) > 0, "steps": pr.water_ssr, "est_ms": EST_MS.water_ssr[i]}
	out["glow"] = {"on": true, "bicubic": pr.glow_bicubic, "est_ms": EST_MS.glow[i]}
	out["lut_grade"] = {"on": pr.lut, "est_ms": EST_MS.lut_grade[i]}
	out["interior_gi"] = {"on": pr.interior_probe, "voxelgi": pr.interior_voxelgi, "est_ms": EST_MS.interior_gi[i]}
	out["caustics"] = {"on": int(pr.caustics) > 0}
	out["leaf_sss"] = {"on": float(pr.leaf_sss) > 0.0}
	out["dust"] = {"on": pr.dust}
	out["mist"] = {"on": pr.mist}
	out["adaptive_exposure"] = {"on": pr.adaptive_exposure}
	out["occlusion_culling"] = {"on": pr.occlusion_culling}
	var total := 0.0
	for k in EST_MS: total += float(EST_MS[k][i])
	out["est_total_ms"] = snappedf(total, 0.05)
	return out
