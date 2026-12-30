class_name Fase
extends Node3D
## Constroi o cenario 3D de um labirinto: paredes, luzes, brasas e portao.

var lab: Labirinto
var brasas: Array[Vector2i] = []       ## indice -> celula
var poderes: Array[Vector2i] = []
var comida := {}                       ## indices de brasas ja comidas
var no_poder: Array[Node3D] = []
var grade: Node3D
var trava: CollisionShape3D
var luz_saida: OmniLight3D
var armarios: Array[Dictionary] = []   ## cel, dir (parede), no, porta, resta (segundos ate poder usar de novo)
var itens: Array[Dictionary] = []      ## tipo (0 isca, 1 sal), cel, no (some quando alguem pega)
var sais := {}                         ## celula -> circulo de sal no chao
var isca: Node3D                       ## a isca que esta andando
var _passo_isca := 0.0
var _pecas := {}
var _mm_brasa: MultiMesh
var _lampadas: Array[Dictionary] = []
var _t := 0.0

func _init(l: Labirinto, espectros := 4) -> void: lab = l; poderes = candeias(espectros)

## 8 candeias para 4 espectros e mais 2 por espectro extra. Todas em celulas que existem em qualquer mapa.
static func candeias(espectros: int) -> Array[Vector2i]:
	const LUGARES: Array[Vector2i] = [Vector2i(1, 3), Vector2i(17, 3), Vector2i(1, 15), Vector2i(17, 15), Vector2i(5, 5), Vector2i(13, 5), Vector2i(5, 13), Vector2i(13, 13), Vector2i(3, 9), Vector2i(15, 9), Vector2i(7, 1), Vector2i(11, 1)]
	return LUGARES.slice(0, clampi(espectros * 2, 8, LUGARES.size()))

func _ready() -> void:
	var cena := (load("res://assets/models/cenario.glb") as PackedScene).instantiate()
	for m in cena.find_children("*", "MeshInstance3D", true, false): _pecas[String(m.name)] = m.mesh
	cena.free()
	_sorteia(); _casca(); _paredes(); _comida(); _luzes(); _portao(); _truques()

# ------------------------------------------------------------------ truques do fugitivo
const ARMARIOS := 7
const ITENS := 4                       ## de cada tipo
func _espalha(r: RandomNumberGenerator, cand: Array[Vector2i], n: int, longe: int, evita: Array[Vector2i]) -> Array[Vector2i]:
	var s: Array[Vector2i] = []
	for k in 900:
		if s.size() >= n: break
		var c := cand[r.randi() % cand.size()]
		if not c in evita and s.all(func(u: Vector2i) -> bool: return absi(u.x - c.x) + absi(u.y - c.y) >= longe - k / 150): s.append(c)
	return s

func _parede_de(c: Vector2i) -> Array[Vector2i]:       ## lados da celula com parede de verdade
	return Labirinto.DIRS.filter(func(d: Vector2i) -> bool: return not lab.aberto.has(c + d) and c + d != Labirinto.SAIDA)

func _sorteia() -> void:               ## so usa a semente do mapa: todos os PCs chegam ao mesmo lugar
	var r := RandomNumberGenerator.new(); r.seed = lab.rng.seed + 3
	var cand: Array[Vector2i] = []
	for c: Vector2i in lab.aberto:
		if c.x > 0 and c.x < Labirinto.W - 1 and not lab.na_cripta(c) and c != Labirinto.NASCE and not poderes.has(c): cand.append(c)
	var com_parede: Array[Vector2i] = cand.filter(func(c: Vector2i) -> bool: return not _parede_de(c).is_empty() and (absi(c.x - 9) > 2 or absi(c.y - 9) > 2))   # longe da porta da cripta
	for c in _espalha(r, com_parede, ARMARIOS, 6, []):
		var p := _parede_de(c); armarios.append({cel = c, dir = p[r.randi() % p.size()], resta = 0.0})
	var usadas: Array[Vector2i] = []
	for a in armarios: usadas.append(a.cel)
	for c in _espalha(r, cand, ITENS * 2, 5, usadas): itens.append({tipo = itens.size() % 2, cel = c})

func _malha(nome: String, pai: Node3D) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = _pecas[nome]; pai.add_child(m)
	for i in m.mesh.get_surface_count(): m.set_surface_override_material(i, Visual.mat(m.mesh.surface_get_material(i).resource_name))
	return m

func _truques() -> void:
	var corpo := StaticBody3D.new(); add_child(corpo)
	for a in armarios:
		var d := Vector3(a.dir.x, 0, a.dir.y); var n := Node3D.new(); n.position = Labirinto.mundo(a.cel) + d * 1.5; n.rotation.y = atan2(-d.x, -d.z); add_child(n)
		_malha("armario", n); a.no = n; a.porta = _malha("armario_porta", n); a.porta.position = Vector3(-.46, 0, .62)
		_colisor(corpo, n.position - d * .31 + Vector3.UP * 1.05, Vector3(.62, 2.1, .94) if a.dir.x else Vector3(.94, 2.1, .62))
	for t in itens:
		var n := Node3D.new(); n.position = Labirinto.mundo(t.cel); add_child(n); t.no = n; _malha(["isca", "saco"][t.tipo], n).scale = Vector3.ONE * [1.6, 1.25][t.tipo]
		var l := OmniLight3D.new(); l.light_color = Color(.65, .85, 1); l.light_energy = .7; l.omni_range = 2.2; l.position.y = .6; n.add_child(l)

func armario_em(p: Vector3) -> int:    ## armario ao alcance da mao de quem esta em p, ou -1
	for i in armarios.size():
		if p.distance_to(dentro(i)) < 1.75: return i
	return -1
func armario_na(c: Vector2i) -> int:
	for i in armarios.size():
		if armarios[i].cel == c: return i
	return -1
func dentro(i: int) -> Vector3: return Labirinto.mundo(armarios[i].cel) + Vector3(armarios[i].dir.x, 0, armarios[i].dir.y) * 1.16

func bate_porta(i: int) -> void:
	var p: Node3D = armarios[i].porta; Som.toca3d(self, p.global_position, "armario", 2, randf_range(.92, 1.06), 26)
	var t := create_tween(); t.tween_property(p, "rotation:y", -1.75, .22).set_ease(Tween.EASE_OUT); t.tween_property(p, "rotation:y", 0.0, .38).set_ease(Tween.EASE_IN)

func solta_isca(de: Vector3, c: Vector2i) -> void:
	tira_isca(); var n := Node3D.new(); n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(n); isca = n; _malha("isca", n).scale = Vector3.ONE * 1.6; n.position = de; _passo_isca = -1.7
	n.rotation.y = randf() * TAU; var ate := Labirinto.mundo(c)
	n.create_tween().tween_method(func(x: float) -> void: n.position = de.lerp(ate, x) + Vector3.UP * sin(x * PI) * .8, 0.0, 1.0, .55)
func tira_isca() -> void:
	if isca: isca.queue_free(); isca = null

func poe_sal(c: Vector2i) -> void:
	var n := Node3D.new(); n.position = Labirinto.mundo(c) + Vector3.UP * .004; n.rotation.y = c.x * 1.7 + c.y; add_child(n); sais[c] = n
	_malha("sal", n).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; Som.toca3d(self, n.position, "sal", -2, 1, 14)
func gasta_sal(c: Vector2i) -> void:
	if not sais.has(c): return
	var n: Node3D = sais[c]; sais.erase(c); Som.toca3d(self, n.position, "sal", 5, .7, 30)
	var l := OmniLight3D.new(); l.light_color = Color(.8, .9, 1); l.light_energy = 5; l.omni_range = 5; l.position.y = .5; n.add_child(l)
	var t := create_tween(); t.tween_property(l, "light_energy", 0.0, .7); t.parallel().tween_property(n, "scale", Vector3(1.25, .01, 1.25), .7); t.tween_callback(n.queue_free)

func _multi(peca: String, tr: Array[Transform3D], sombra := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	var malha: Mesh = _pecas[peca].duplicate()
	for i in malha.get_surface_count(): malha.surface_set_material(i, Visual.mat(_pecas[peca].surface_get_material(i).resource_name))
	mm.mesh = malha; mm.instance_count = tr.size()
	for i in tr.size(): mm.set_instance_transform(i, tr[i])
	var n := MultiMeshInstance3D.new(); n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n); return n

func _casca() -> void:
	for teto in [false, true]:
		var p := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(66, 66)
		var m: StandardMaterial3D = Visual.mat("concreto" if teto else "piso").duplicate(); m.uv1_scale = Vector3(22, 22, 1) if teto else Vector3(11, 11, 1)
		q.material = m; p.mesh = q; p.position = Vector3(27, 3.0 if teto else 0.0, 27)
		if teto: p.rotation.x = PI
		add_child(p)

func _colisor(corpo: StaticBody3D, pos: Vector3, tam: Vector3) -> CollisionShape3D:
	var s := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = tam; s.shape = b; s.position = pos; corpo.add_child(s); return s

func _paredes() -> void:
	var pa: Array[Transform3D] = []; var pb: Array[Transform3D] = []; var pil: Array[Transform3D] = []; var vig: Array[Transform3D] = []; var cano: Array[Transform3D] = []
	var ent: Array = [[] as Array[Transform3D], [] as Array[Transform3D], [] as Array[Transform3D]]
	var corpo := StaticBody3D.new(); add_child(corpo)
	_colisor(corpo, Vector3(27, -.5, 27), Vector3(80, 1, 80))
	var r := RandomNumberGenerator.new(); r.seed = lab.rng.seed + 1
	var linha_cano := {}
	for i in range(-1, 20): linha_cano[i] = r.randf() < .4
	for y in range(-1, Labirinto.H + 1):
		for x in range(-1, Labirinto.W + 1):
			var c := Vector2i(x, y); var o := Labirinto.mundo(c)
			if lab.aberto.has(c) or c == Labirinto.SAIDA:
				for d in Labirinto.DIRS:
					var n := c + d
					if lab.aberto.has(n) or n == Labirinto.SAIDA:
						if (d.x + d.y) > 0 and not (lab.na_cripta(c) and lab.na_cripta(n)):
							vig.append(Transform3D(Basis(Vector3.UP, 0.0 if d.y else PI / 2), o + Vector3(d.x, 0, d.y) * 1.5))
						continue
					if c == Labirinto.SAIDA and d == Vector2i(0, -1): continue     # alem do portao: noite
					if n.x < 0 or n.x >= Labirinto.W: continue                      # bocas do tunel
					var t := Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), o + Vector3(d.x, 0, d.y) * 1.5)
					(pa if (x + y) % 2 == 0 else pb).append(t)
					if linha_cano[y if d.y else x] and d.x + d.y < 0: cano.append(t)
				if r.randf() < .22:
					var lado := Vector3(r.randf_range(-1.1, 1.1), 0, r.randf_range(-1.1, 1.1)); if absf(lado.x) < .9 and absf(lado.z) < .9: lado.x = signf(lado.x) * 1.1
					var e := Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(.5, 1.0)), o + lado); var tipo := r.randi() % 3
					if armario_na(c) < 0: ent[tipo].append(e)          # entulho nao atravessa armario
			elif x < 0 or x >= Labirinto.W:
				if y == Labirinto.TUNEL_Y: _colisor(corpo, o + Vector3(signf(x) * 1.0, 1.5, 0), Vector3(3, 3, 3))
			else: _colisor(corpo, o + Vector3(0, 1.5, 0), Vector3(3, 3, 3))
	# pilares nas quinas (onde nem tudo em volta esta aberto, nem tudo fechado)
	for y in range(0, Labirinto.H - 1):
		for x in range(0, Labirinto.W - 1):
			var q := 0
			for k in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]: q += int(lab.aberto.has(Vector2i(x, y) + k))
			if q == 2 and lab.aberto.has(Vector2i(x, y)) == lab.aberto.has(Vector2i(x + 1, y + 1)) or q == 3: pil.append(Transform3D(Basis(), Labirinto.mundo(Vector2i(x, y)) + Vector3(1.5, 0, 1.5)))
	_multi("parede_a", pa); _multi("parede_b", pb); _multi("pilar", pil); _multi("viga", vig); _multi("cano", cano)
	for k in 3: _multi("entulho%d" % k, ent[k], false)
	# breu nas bocas do tunel: quem entra sai do outro lado
	for x in [-1.95, Labirinto.W * 3 - 1.05]:
		var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(.5, 3, 3); bm.material = Visual.mat("vazio"); b.mesh = bm; b.position = Vector3(x, 1.5, Labirinto.TUNEL_Y * 3); add_child(b)

func _comida() -> void:
	for p in poderes:
		var n := Node3D.new(); n.position = Labirinto.mundo(p) + Vector3(0, .75, 0)
		for k in ["candeia", "chama"]:
			var m := MeshInstance3D.new(); m.mesh = _pecas[k]
			for i in m.mesh.get_surface_count(): m.set_surface_override_material(i, Visual.mat(m.mesh.surface_get_material(i).resource_name))
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(m)
		var l := OmniLight3D.new(); l.light_color = Color(1, .5, .16); l.light_energy = 2.2; l.omni_range = 6; l.position.y = .3; n.add_child(l)
		add_child(n); no_poder.append(n)
	var tr: Array[Transform3D] = []
	for y in Labirinto.H:
		for x in range(1, Labirinto.W - 1):
			var c := Vector2i(x, y)
			if lab.aberto.has(c) and not lab.na_cripta(c) and c != Labirinto.NASCE and not poderes.has(c):
				brasas.append(c); tr.append(Transform3D(Basis(Vector3(x, 1, y).normalized(), x * 3.1), Labirinto.mundo(c) + Vector3(0, .85, 0)))
	_mm_brasa = _multi("brasa", tr, false).multimesh

func come(i: int) -> void:
	if comida.has(i): return
	comida[i] = true
	_mm_brasa.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -5, 0)))

func _luzes() -> void:
	var r := RandomNumberGenerator.new(); r.seed = lab.rng.seed + 2
	var usadas: Array[Vector2i] = [Labirinto.NASCE]
	var cand: Array[Vector2i] = []
	for c: Vector2i in lab.aberto:
		if c.x % 2 == 1 and c.y % 2 == 1 and not lab.na_cripta(c): cand.append(c)
	for k in 200:
		if usadas.size() >= 13: break
		var c := cand[r.randi() % cand.size()]
		if usadas.all(func(u: Vector2i) -> bool: return absi(u.x - c.x) + absi(u.y - c.y) >= 6): usadas.append(c)
	var tr: Array[Transform3D] = []
	for c in usadas:
		var o := Labirinto.mundo(c) + Vector3(0, 3, 0); tr.append(Transform3D(Basis(), o))
		var l := SpotLight3D.new(); l.position = o + Vector3(0, -.42, 0); l.rotation.x = -PI / 2; l.spot_angle = 68; l.spot_range = 5.5; l.spot_attenuation = .8
		l.light_color = Color(1, .66, .36); l.light_energy = 5; l.shadow_enabled = true; l.shadow_blur = 1.5; l.light_volumetric_fog_energy = 1.5
		l.distance_fade_enabled = true; l.distance_fade_begin = 26; l.distance_fade_shadow = 18; l.distance_fade_length = 6; add_child(l)
		var b := MeshInstance3D.new(); b.mesh = _pecas["bulbo"]; var m: StandardMaterial3D = Visual.mat("bulbo").duplicate(); b.material_override = m; b.position = o; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(b)
		Som.laco3d(l, "lampada", -26, r.randf_range(.9, 1.1), 7)
		_lampadas.append({luz = l, mat = m, falha = 0.0 if c == Labirinto.NASCE else r.randf_range(.1, 1.0), fase = r.randf() * 99})
	_multi("lampada", tr, false)
	var v := OmniLight3D.new(); v.position = Labirinto.mundo(Labirinto.CRIPTA) + Vector3(0, 2.2, 0); v.light_color = Color(.9, .06, .03); v.light_energy = 1.6; v.omni_range = 8; add_child(v)

func _portao() -> void:
	var o := Labirinto.mundo(Labirinto.SAIDA) + Vector3(0, 0, 1.3)
	for k in ["portao_moldura", "portao_grade"]:
		var m := MeshInstance3D.new(); m.mesh = _pecas[k]; m.position = o
		for i in m.mesh.get_surface_count(): m.set_surface_override_material(i, Visual.mat(m.mesh.surface_get_material(i).resource_name))
		add_child(m)
		if k == "portao_grade": grade = m
	var corpo := StaticBody3D.new(); add_child(corpo); trava = _colisor(corpo, o + Vector3(0, 1.5, 0), Vector3(3, 3, .3))
	_colisor(corpo, o + Vector3(0, 1.5, -4.4), Vector3(3, 3, .3))
	luz_saida = OmniLight3D.new(); luz_saida.position = o + Vector3(0, 1.8, -2.2); luz_saida.light_color = Color(.45, .65, 1); luz_saida.light_energy = .7; luz_saida.omni_range = 7; luz_saida.shadow_enabled = true; add_child(luz_saida)

func abre_portao() -> void:
	trava.set_deferred("disabled", true)
	Som.toca3d(self, grade.global_position, "portao", 6, 1, 90)
	var t := create_tween(); t.tween_property(grade, "position:y", 2.5, 2.7); t.parallel().tween_property(luz_saida, "light_energy", 5.0, 2.7); t.parallel().tween_property(luz_saida, "omni_range", 14.0, 2.7)

func _process(dt: float) -> void:
	_t += dt
	for l in _lampadas:
		var x: float = _t * 3.0 + l.fase; var e := 1.0
		if sin(x * .37) * sin(x * .23 + 2) > .55 - l.falha * .5: e = .12 if fmod(x * 7.3, 1.0) * sin(x * 13) > .1 else .85
		l.luz.light_energy = 5 * e; l.mat.emission_energy_multiplier = 6 * e
	for i in no_poder.size():
		if no_poder[i].visible: no_poder[i].rotation.y = _t * .8; no_poder[i].position.y = .75 + sin(_t * 2 + i) * .06
	if isca:                            # as botinas imitam os passos de quem corre
		_passo_isca += dt * 3.1; isca.get_child(0).position.y = absf(sin(_passo_isca * PI)) * .05 if _passo_isca > 0 else 0.0
		if _passo_isca >= 1: _passo_isca -= 1; Som.toca3d(self, isca.position, "passo%d" % randi_range(1, 4), 2, randf_range(.9, 1.1), 26)
