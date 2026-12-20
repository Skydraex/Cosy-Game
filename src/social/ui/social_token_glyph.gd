class_name SocialTokenGlyph
extends Control
## Drawn Hearth Token (copper-gold coin with a little heart) used until Art's hearth_token.png exists.

func _draw() -> void:
	var r: float = min(size.x, size.y) * 0.5
	var c := size * 0.5
	draw_circle(c + Vector2(0, r * 0.08), r, Color(0.42, 0.22, 0.1, 0.35))
	draw_circle(c, r, Color("e0954f"))
	draw_circle(c, r * 0.8, Color("f6c46a"))
	# heart
	var s := r * 0.32
	var hc := c + Vector2(0, s * 0.15)
	draw_circle(hc + Vector2(-s * 0.5, -s * 0.3), s * 0.55, Color("e2725b"))
	draw_circle(hc + Vector2(s * 0.5, -s * 0.3), s * 0.55, Color("e2725b"))
	draw_colored_polygon(PackedVector2Array([hc + Vector2(-s * 1.02, -s * 0.12), hc + Vector2(s * 1.02, -s * 0.12),
		hc + Vector2(0, s * 1.05)]), Color("e2725b"))
