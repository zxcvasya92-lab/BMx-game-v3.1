extends "res://scripts/bike.gd"
# Очки и комбо: названия трюков, множители, банк комбо.

# =====================================================================
# ОЧКИ
# =====================================================================
func show_toast(text: String, good: bool) -> void:
	toast_text = text
	toast_good = good
	toast_t = 1.5

func add_trick(trick_name: String, pts: float) -> void:
	combo_items.append(trick_name)
	combo_pts += pts
	combo_idle = 0.0

func combo_mult() -> float:
	var u := {}
	for it in combo_items:
		u[it] = true
	return 1.0 + 0.25 * float(u.size() - 1)

func reset_combo() -> void:
	combo_items = []
	combo_pts = 0.0
	combo_idle = 0.0
	has_manual = false
	has_nose = false
	has_rocket = false
	has_hang5 = false

func unlock_skin(i: int) -> void:
	if not skin_locked(i):
		return
	skin_unlocked[i] = true
	settings_dirty = true
	show_toast("Открыт секретный скин: %s!" % String(CHAR_NAMES[i]), true)

func bank_combo() -> void:
	if combo_items.is_empty():
		return
	var total := int(roundf(combo_pts * combo_mult()))
	score += total
	if total >= SECRET_COMBO_PTS:
		unlock_skin(4)
	show_toast("+%d · %s" % [total, " + ".join(PackedStringArray(combo_items))], true)
	reset_combo()

func spin_name(n: int) -> String:
	var d := n * 180
	if d == 360:
		return "360 · треха"
	return str(d)

func spin_pts(n: int) -> float:
	var arr := [0.0, 150.0, 400.0, 800.0, 1400.0, 2200.0, 3200.0]
	var v: float = arr[mini(n, 6)]
	return v * (2.0 if n > 6 else 1.0)

func add_air_trick(nm: String, pts: float) -> void:
	if takeoff_fakie:
		add_trick("Свитч " + nm, pts * 1.15)
	else:
		add_trick(nm, pts)
