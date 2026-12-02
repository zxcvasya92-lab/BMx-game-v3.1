extends "res://scripts/util.gd"
# Мир: рельеф, высоты, постройка карты города, текстуры props, рейлы.

# =====================================================================
# РЕЛЬЕФ
# =====================================================================
func ramp_profile(r: Ramp, t: float) -> float:
	if r.quarter:
		var tt := minf(t, 0.97)
		var k := 1.0 - sqrt(1.0 - tt * tt)
		var km := 1.0 - sqrt(1.0 - 0.97 * 0.97)
		return r.H * minf(1.0, k / km)
	return r.H * pow(t, r.pw)

func terrain_h(x: float, z: float) -> float:
	if hf_ok:
		return map_h(x, z)
	var h := 0.0
	for b in boxes:
		if x >= b.x0 and x <= b.x1 and z >= b.z0 and z <= b.z1 and b.h > h:
			h = b.h
	for r in ramps:
		var dx := x - r.cx
		var dz := z - r.cz
		var lx := dx * r.c - dz * r.s
		var lz := dx * r.s + dz * r.c
		if absf(lz) <= r.w * 0.5 and lx >= -r.L * 0.5 and lx <= r.L * 0.5:
			var v := ramp_profile(r, (lx + r.L * 0.5) / r.L)
			if v > h:
				h = v
	return h

# true, если в окне +-0,5 м по ходу есть ступенька: один шаг даёт >60% подъёма, а весь подъём <= 0,45 м.
# Плавные пандусы (равномерный уклон) и высокие четверти (подъём > 0,45 м) под это не попадают.
func is_low_step(x: float, z: float, f: Vector2) -> bool:
	var hs: Array[float] = []
	for i in range(5):
		var o := -0.5 + 0.25 * float(i)
		hs.append(terrain_h(x + f.x * o, z + f.y * o))
	var tot := absf(hs[4] - hs[0])
	if tot < 0.1 or tot > 0.45:
		return false
	var mx := 0.0
	for i in range(4):
		mx = maxf(mx, absf(hs[i + 1] - hs[i]))
	return mx > 0.6 * tot

func slope_along(x: float, z: float, b: float) -> float:
	var fx := cos(b) * 0.5
	var fz := -sin(b) * 0.5
	return terrain_h(x + fx, z + fz) - terrain_h(x - fx, z - fz)

func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	# Godot: лицевая сторона — по часовой стрелке. Порядок подбираем под нужную нормаль.
	if (b - a).cross(c - a).dot(n) > 0.0:
		var tmp := b
		b = c
		c = tmp
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_normal(n)
	st.add_vertex(c)

func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	tri(st, a, b, c, n)
	tri(st, a, c, d, n)

func ramp_mesh(r: Ramp) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 22
	var hw := r.w * 0.5
	var L := r.L
	for i in range(n):
		var t0 := float(i) / float(n)
		var t1 := float(i + 1) / float(n)
		var x0 := -L * 0.5 + t0 * L
		var x1 := -L * 0.5 + t1 * L
		var h0 := ramp_profile(r, t0)
		var h1 := ramp_profile(r, t1)
		var nrm := Vector3(-(h1 - h0), x1 - x0, 0.0).normalized()
		quad(st, Vector3(x0, h0, -hw), Vector3(x1, h1, -hw), Vector3(x1, h1, hw), Vector3(x0, h0, hw), nrm)
		quad(st, Vector3(x0, 0, hw), Vector3(x1, 0, hw), Vector3(x1, h1, hw), Vector3(x0, h0, hw), Vector3(0, 0, 1))
		quad(st, Vector3(x0, 0, -hw), Vector3(x1, 0, -hw), Vector3(x1, h1, -hw), Vector3(x0, h0, -hw), Vector3(0, 0, -1))
	var hb := ramp_profile(r, 1.0)
	quad(st, Vector3(L * 0.5, 0, -hw), Vector3(L * 0.5, 0, hw), Vector3(L * 0.5, hb, hw), Vector3(L * 0.5, hb, -hw), Vector3(1, 0, 0))
	return st.commit()

func lines_mesh(pts: PackedVector3Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	for p in pts:
		st.add_vertex(p)
	return st.commit()

func add_lines(pts: PackedVector3Array, pos: Vector3, rot_y: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = lines_mesh(pts)
	mi.material_override = m_edge
	mi.position = pos
	mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func add_box(cx: float, cz: float, sx: float, sz: float, h: float) -> void:
	var b := Box.new()
	b.x0 = cx - sx * 0.5
	b.x1 = cx + sx * 0.5
	b.z0 = cz - sz * 0.5
	b.z1 = cz + sz * 0.5
	b.h = h
	boxes.append(b)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(sx, h, sz)
	mi.mesh = bm
	mi.material_override = m_ledge
	mi.position = Vector3(cx, h * 0.5, cz)
	add_child(mi)
	var a := Vector3(-sx * 0.5, -h * 0.5, -sz * 0.5)
	var c := Vector3(sx * 0.5, h * 0.5, sz * 0.5)
	var pts := PackedVector3Array()
	for y in [a.y, c.y]:
		pts.append_array(PackedVector3Array([Vector3(a.x, y, a.z), Vector3(c.x, y, a.z), Vector3(c.x, y, a.z), Vector3(c.x, y, c.z),
			Vector3(c.x, y, c.z), Vector3(a.x, y, c.z), Vector3(a.x, y, c.z), Vector3(a.x, y, a.z)]))
	for xz in [Vector2(a.x, a.z), Vector2(c.x, a.z), Vector2(c.x, c.z), Vector2(a.x, c.z)]:
		pts.append_array(PackedVector3Array([Vector3(xz.x, a.y, xz.y), Vector3(xz.x, c.y, xz.y)]))
	add_lines(pts, mi.position, 0.0)

func add_ramp(cx: float, cz: float, rot: float, L: float, w: float, hh: float, kind: String = "curve", pw: float = 1.8) -> void:
	var r := Ramp.new()
	r.cx = cx
	r.cz = cz
	r.rot = rot
	r.L = L
	r.w = w
	r.H = hh
	r.quarter = (kind == "quarter")
	r.pw = pw
	r.c = cos(rot)
	r.s = sin(rot)
	ramps.append(r)
	var mi := MeshInstance3D.new()
	mi.mesh = ramp_mesh(r)
	mi.material_override = m_ramp
	mi.position = Vector3(cx, 0, cz)
	mi.rotation.y = rot
	add_child(mi)
	var pts := PackedVector3Array()
	var n := 22
	var hw := w * 0.5
	for i in range(n):
		var t0 := float(i) / float(n)
		var t1 := float(i + 1) / float(n)
		var p0 := Vector3(-L * 0.5 + t0 * L, ramp_profile(r, t0), 0)
		var p1 := Vector3(-L * 0.5 + t1 * L, ramp_profile(r, t1), 0)
		for zz in [-hw, hw]:
			pts.append(Vector3(p0.x, p0.y, zz))
			pts.append(Vector3(p1.x, p1.y, zz))
	var hb := ramp_profile(r, 1.0)
	pts.append_array(PackedVector3Array([Vector3(L * 0.5, 0, -hw), Vector3(L * 0.5, hb, -hw), Vector3(L * 0.5, 0, hw), Vector3(L * 0.5, hb, hw),
		Vector3(L * 0.5, hb, -hw), Vector3(L * 0.5, hb, hw), Vector3(-L * 0.5, 0, -hw), Vector3(-L * 0.5, 0, hw)]))
	add_lines(pts, mi.position, rot)

func build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("9bc5d9")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfdbe4")
	env.ambient_light_energy = 0.85
	env.fog_enabled = true
	env.fog_light_color = Color("9bc5d9")
	env.fog_density = 0.0025
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)
	sun.look_at_from_position(Vector3(-14, 26, 10), Vector3.ZERO, Vector3.UP)
	cam = Camera3D.new()
	cam.far = 400.0
	cam.fov = 62.0
	add_child(cam)
	cam.make_current()

func build_ground() -> void:
	var img := Image.create(256, 256, true, Image.FORMAT_RGBA8)
	img.fill(Color("7b858c"))
	for i in range(1600):
		var c := Color(1, 1, 1, 1) if randf() < 0.5 else Color(0.3, 0.33, 0.36, 1)
		var base := Color("7b858c")
		var col := base.lerp(c, 0.12)
		var x := randi() % 255
		var y := randi() % 255
		img.set_pixel(x, y, col)
		img.set_pixel(x + 1, y, col)
		img.set_pixel(x, y + 1, col)
		img.set_pixel(x + 1, y + 1, col)
	var line := Color("5c666d")
	img.fill_rect(Rect2i(0, 0, 256, 3), line)
	img.fill_rect(Rect2i(0, 253, 256, 3), line)
	img.fill_rect(Rect2i(0, 0, 3, 256), line)
	img.fill_rect(Rect2i(253, 0, 3, 256), line)
	var thin := Color("6c777e")
	img.fill_rect(Rect2i(128, 0, 1, 256), thin)
	img.fill_rect(Rect2i(0, 128, 256, 1), thin)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var gm := StandardMaterial3D.new()
	gm.albedo_texture = tex
	gm.uv1_scale = Vector3(60, 60, 1)
	gm.roughness = 0.9
	gm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var pm := PlaneMesh.new()
	pm.size = Vector2(240, 240)
	var fl := MeshInstance3D.new()
	fl.mesh = pm
	fl.material_override = gm
	add_child(fl)
	# дальние дома для ориентации
	var bms := [mat("55616b"), mat("6d7983"), mat("4a545c")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in range(26):
		var a := float(i) / 26.0 * TAU
		var r := 100.0 + rng.randf() * 14.0
		var hh := 8.0 + rng.randf() * 22.0
		var ww := 8.0 + rng.randf() * 10.0
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(ww, hh, ww)
		mi.mesh = bm
		mi.material_override = bms[i % 3]
		mi.position = Vector3(cos(a) * r, hh * 0.5, sin(a) * r)
		add_child(mi)

func rail_h(r: Rail, t: float) -> float:
	return r.ay + (r.by - r.ay) * clampf(t / r.rlen, 0.0, 1.0)

func rail_wall(x: float, z: float) -> float:
	for r in rails:
		if r.ledge:
			continue
		var rx := x - r.ax
		var rz := z - r.az
		var t := rx * r.dx + rz * r.dz
		var lat := rx * r.dz - rz * r.dx
		if t >= -0.05 and t <= r.rlen + 0.05 and absf(lat) < 0.12:
			return rail_h(r, t)
	return 0.0

func dot_tex() -> ImageTexture:
	if dot_cache != null:
		return dot_cache
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	for yy in range(48):
		for xx in range(48):
			var d := Vector2(float(xx) - 23.5, float(yy) - 23.5).length()
			img.set_pixel(xx, yy, Color(0.95, 0.95, 0.95, clampf(23.0 - d, 0.0, 1.0)))
	dot_cache = ImageTexture.create_from_image(img)
	return dot_cache

func map_h(x: float, z: float) -> float:
	var ix := int(floor((x - HF_X0) / HF_CELL))
	var iz := int(floor((z - HF_Z0) / HF_CELL))
	if ix < 0 or ix >= HF_W or iz < 0 or iz >= HF_H:
		return 60.0
	var v := hf_data.decode_u16((iz * HF_W + ix) * 2)
	return HF_BASE + float(v - 1) * HF_SCALE

func add_rail_data(ax: float, ay: float, az: float, bx: float, by: float, bz: float) -> void:
	var r := Rail.new()
	r.ax = ax
	r.ay = ay
	r.az = az
	r.by = by
	var hl := Vector2(bx - ax, bz - az)
	r.rlen = hl.length()
	var dn := hl / r.rlen
	r.dx = dn.x
	r.dz = dn.y
	rails.append(r)

func build_map() -> bool:
	# если функция оборвётся по ошибке в середине, эта строка останется и покажется в меню
	map_err = "ошибка при построении города (см. вывод Godot)"
	var sc = load(CITY_SCENE)
	if not (sc is PackedScene):
		push_warning("Не найдена карта " + CITY_SCENE)
		map_err = "не загрузился city_map.glb (проверьте импорт)"
		return false
	var bytes := FileAccess.get_file_as_bytes(CITY_HF)
	if bytes.size() != HF_W * HF_H * 2:
		push_warning("Карта высот не загрузилась, байт: " + str(bytes.size()))
		map_err = "city_height.bin: %d байт вместо %d" % [bytes.size(), HF_W * HF_H * 2]
		return false
	city_inst = (sc as PackedScene).instantiate()
	add_child(city_inst)
	# физика движка не нужна: рельеф и стены берём из карты высот
	for co in city_inst.find_children("*", "CollisionObject3D", true, false):
		co.queue_free()
	# дальние кварталы скрываем по расстоянию (рекомендация к карте)
	for blk in city_inst.find_children("Block_*", "Node3D", true, false):
		if blk is MeshInstance3D:
			(blk as MeshInstance3D).visibility_range_end = 230.0
		for mi in blk.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).visibility_range_end = 230.0
			
	# текстуры для props и props_dd (в карте они без текстур: белый материал × цвет вершин)
	var tex_p := make_props_tex(0)
	var tex_l := make_props_tex(1)
	
	for mi in city_inst.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		for si in range(m3.mesh.get_surface_count()):
			# get_active_material надежнее, так как учитывает Override-материалы на ноде
			var sm := m3.get_active_material(si)
			if sm == null:
				continue
			
			var mat_name := sm.resource_name
			# Используем begins_with на случай импортных суффиксов (.001, .002 и т.д.)
			# ВАЖНО: сначала проверяем "props_dd", так как оно начинается с "props"
			if mat_name.begins_with("props_dd"):
				m3.set_surface_override_material(si, make_prop_material(sm, tex_l, true))
			elif mat_name.begins_with("props"):
				m3.set_surface_override_material(si, make_prop_material(sm, tex_p, false))
			elif mat_name.begins_with("sidewalk") and sm is BaseMaterial3D:
				# тротуары темнее: множитель на цвет текстуры (0.55 = на 45% темнее)
				var sw := (sm as BaseMaterial3D).duplicate() as BaseMaterial3D
				sw.albedo_color = sw.albedo_color * SIDEWALK_DARK
				m3.set_surface_override_material(si, sw)
				
	hf_data = bytes
	hf_ok = true
	# 9 рейлов карты (найдены в её коллизиях): плоский на площади и 8 на лестницах
	add_rail_data(5.750, 3.310, -0.248, 10.750, 3.549, -0.252)
	add_rail_data(-94.752, 1.216, 13.520, -94.748, 1.810, 14.800)
	add_rail_data(-54.335, 4.100, -24.000, -54.331, 4.844, -22.400)
	add_rail_data(-44.252, 6.682, -102.480, -44.248, 7.276, -101.200)
	add_rail_data(-44.252, 0.422, 68.880, -44.248, 1.316, 70.800)
	add_rail_data(-7.500, 1.645, 117.252, -5.580, 2.539, 117.248)
	add_rail_data(-0.721, 7.887, -128.595, -0.717, 8.631, -126.995)
	add_rail_data(21.055, 4.137, 56.775, 21.059, 4.881, 58.375)
	add_rail_data(67.248, 4.602, 69.520, 67.252, 5.196, 70.800)
	map_err = ""
	return true

func make_props_tex(kind: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + kind
	var img := Image.create(256, 256, true, Image.FORMAT_RGBA8)
	for y in range(256):
		for x in range(256):
			var n := rng.randf()
			var v := 0.8
			if kind == 0:
				# крашеный металл и дерево: зерно, штрихи, редкие тёмные пятна и швы
				v = 0.78 + 0.12 * n + 0.05 * sin(float(y) * 0.8 + float(x) * 0.02)
				if rng.randf() < 0.012:
					v *= 0.55
				if (x % 64) < 2 or (y % 64) < 2:
					v *= 0.85
			else:
				# листва: диагональные жилки и зерно
				v = 0.8 + 0.15 * n
				var d := absf(fposmod(float(x) - float(y) * 0.5, 32.0) - 16.0)
				if d < 1.3:
					v *= 0.62
				if rng.randf() < 0.01:
					v *= 0.7
			v = clampf(v, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func make_prop_material(src: Material, tex: Texture2D, leaves: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var sm := src as BaseMaterial3D
	if sm != null:
		m.albedo_color = sm.albedo_color
	# цвета props лежат в вершинах (COLOR_0): включаем всегда, иначе материал остаётся белым
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.8, 0.8, 0.8)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if leaves:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.85
	else:
		m.roughness = 0.65
		m.metallic = 0.15
	return m
