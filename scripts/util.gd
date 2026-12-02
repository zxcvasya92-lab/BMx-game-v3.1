extends "res://scripts/state.gd"
# Утилиты: математика и масштаб экрана.

# =====================================================================
# УТИЛИТЫ
# =====================================================================
func damp(a: float, b: float, k: float, dt: float) -> float:
	return a + (b - a) * (1.0 - exp(-k * dt))

func wrap_half(a: float) -> float:
	return a - roundf(a / PI) * PI

func dir_of(a: float) -> Vector2:
	return Vector2(cos(a), -sin(a))

func deadzone(v: Vector2, d: float = 0.14) -> Vector2:
	var m := v.length()
	if m < d:
		return Vector2.ZERO
	return v * ((m - d) / (1.0 - d) / m)

func vp_size() -> Vector2:
	return get_viewport().get_visible_rect().size

func mat(color: String, rough: float = 0.75, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.roughness = rough
	m.metallic = metal
	return m

func is_dev_nick() -> bool:
	return nick.strip_edges().to_lower() == DEV_NICK

func skin_locked(i: int) -> bool:
	if is_dev_nick():
		return false
	return SECRET_HINTS.has(i) and not skin_unlocked.has(i)
