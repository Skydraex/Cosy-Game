// Hides a surface that the face layer replaces (kit FacePaint / catch-light decals, body eye shine, body brow strip).
// A ShaderMaterial on purpose: CharacterModel's role tinting only recolours BaseMaterial3D overrides, so it leaves this alone.
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
void fragment() { discard; }
