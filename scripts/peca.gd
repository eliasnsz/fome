class_name Peca
extends CharacterBody3D
## Um personagem em jogo. indice 0 = fugitivo, 1 em diante = espectros.
## Quem controla: o proprio jogador (local), a rede (remoto) ou o servidor (robo, dono 0).

const ANDA := 3.6
const CORRE := 5.4
const FOLEGO := 4.0
const ESPECTRO := 4.2
const MEDO := 2.4

var jogo: Jogo
var idx := 0
var dono := 0
var yaw := 0.0
var pitch := 0.0
var lanterna := true
var correndo := false
var movendo := false
var folego := 1.0
var cansado := false
var investida := 0.0                   ## tempo restante da investida
var recarga := 0.0
var faro := 0.0
var recarga_faro := 0.0
var preso := 0.0                       ## parado (na cripta, no sal ou revistando) por tantos segundos
var motivo := ""                       ## "sal", "busca" ou "" (cripta)
var modelo: Node3D
var facho: SpotLight3D
var voz: AudioStreamPlayer3D
var olhos: StandardMaterial3D
var pano: ShaderMaterial
# robo
var cel: Vector2i
var prox: Vector2i
var volta := 0                         ## -1/1 enquanto atravessa o tunel
var alvo := Vector2i.ZERO
# rede
var _rede_pos := Vector3.ZERO
var _rede_yaw := 0.0
var _envio := 0.0
var _passada := 0.0
var _ant := Vector3.ZERO
var _fase := 0.0

func local() -> bool: return dono != 0 and dono == multiplayer.get_unique_id()
func robo() -> bool: return dono == 0
func fugitivo() -> bool: return idx == 0

func _ready() -> void:
	collision_layer = 0; collision_mask = 1; motion_mode = MOTION_MODE_GROUNDED
	var s := CollisionShape3D.new(); var k := CapsuleShape3D.new(); k.radius = .38; k.height = 1.75; s.shape = k; s.position.y = .88; add_child(s)
	modelo = Visual.modelo("fugitivo" if fugitivo() else "espectro")
	modelo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(modelo)
	if fugitivo():
		facho = Peca.novo_facho(); modelo.find_child("braco_d").add_child(facho); facho.position = Vector3(-.02, -.24, -.55)
	else:
		pano = Visual.manto(true); olhos = StandardMaterial3D.new()
		var c := Visual.CORES[idx - 1]; olhos.albedo_color = c; olhos.emission_enabled = true; olhos.emission = c; olhos.emission_energy_multiplier = 2.6
		for m in modelo.find_children("*", "MeshInstance3D", true, false):
			for i in m.mesh.get_surface_count():
				match m.mesh.surface_get_material(i).resource_name:
					"manto": m.set_surface_override_material(i, pano)
					"olhos": m.set_surface_override_material(i, olhos)
		var l := OmniLight3D.new(); l.light_color = c; l.light_energy = .35; l.omni_range = 2.2; l.position = Vector3(0, 1.75, -.55); l.light_volumetric_fog_energy = 2; modelo.add_child(l)
		voz = Som.laco3d(self, "espectro", 2, .8 + .13 * idx, 20)
	if local():
		modelo.visible = false
		if voz: voz.volume_db = -22

static func novo_facho() -> SpotLight3D:
	var l := SpotLight3D.new(); l.light_color = Color(1, .92, .78); l.light_energy = 9; l.spot_range = 19; l.spot_angle = 27; l.spot_angle_attenuation = .7; l.spot_attenuation = 1.1
	l.shadow_enabled = true; l.shadow_blur = 1.2; l.light_volumetric_fog_energy = 1.4; return l

func poe(c: Vector2i, olha := 0.0, desvio := Vector3.ZERO) -> void:      ## coloca numa celula sem deslizar
	cel = c; prox = c; volta = 0; velocity = Vector3.ZERO; motivo = ""
	global_position = Labirinto.mundo(c) + desvio; _rede_pos = global_position; _ant = global_position
	yaw = olha; _rede_yaw = olha; pitch = 0; rotation.y = yaw; reset_physics_interpolation()

func velocidade() -> float:
	if fugitivo(): return CORRE if correndo else ANDA
	if jogo.medo > 0: return MEDO
	var v := ESPECTRO + .7 * jogo.progresso()
	return v * 1.9 if investida > 0 else (v if local() else v - .25)

func _unhandled_input(e: InputEvent) -> void:
	if not local() or not jogo.controla(): return
	if e is InputEventMouseMotion:
		yaw = wrapf(yaw - e.relative.x * .0022 * jogo.ui.sensibilidade, -PI, PI); pitch = clampf(pitch - e.relative.y * .0022 * jogo.ui.sensibilidade, -1.35, 1.35)
	elif e.is_action_pressed("habilidade"):
		if fugitivo():
			if jogo.escondido < 0: lanterna = not lanterna; Som.toca(self, "clique")
		elif recarga_faro <= 0: faro = 3.0; recarga_faro = 20.0; Som.toca(self, "coracao", 4)
	elif e.is_action_pressed("correr") and not fugitivo() and recarga <= 0 and jogo.medo <= 0 and preso <= 0:
		investida = .8; recarga = 7.0; Som.toca3d(self, global_position, "investida", 4)
	elif e.is_action_pressed("interagir"): jogo.faz("armario")
	elif fugitivo() and e.is_action_pressed("isca"): jogo.faz("isca")
	elif fugitivo() and e.is_action_pressed("sal"): jogo.faz("sal")

func _physics_process(dt: float) -> void:
	preso = maxf(preso - dt, 0); investida = maxf(investida - dt, 0); recarga = maxf(recarga - dt, 0); faro = maxf(faro - dt, 0); recarga_faro = maxf(recarga_faro - dt, 0)
	if not jogo.rodando: velocity = Vector3.ZERO; return
	if local(): _anda_local(dt)
	elif robo() and multiplayer.is_server(): _anda_robo(dt)
	else: _anda_remoto(dt); return
	rotation.y = yaw
	_envio += dt
	if _envio >= .05: _envio = 0; jogo.envia(self)

func _anda_local(dt: float) -> void:
	var olhar := Input.get_vector("olhar_e", "olhar_d", "olhar_c", "olhar_b") * dt * 2.8 * jogo.ui.sensibilidade
	var v := Vector2.ZERO
	if jogo.controla() and preso <= 0:
		yaw = wrapf(yaw - olhar.x, -PI, PI); pitch = clampf(pitch - olhar.y, -1.35, 1.35)
		v = Input.get_vector("esquerda", "direita", "frente", "tras")
	if fugitivo() and jogo.escondido >= 0:                            # no armario so da para espiar pela fresta
		var d: Vector2i = jogo.fase.armarios[jogo.escondido].dir; var frente := atan2(d.x, d.y)
		yaw = frente + clampf(wrapf(yaw - frente, -PI, PI), -.75, .75); pitch = clampf(pitch, -.35, .3)
		velocity = Vector3.ZERO; correndo = false; movendo = false; folego = minf(folego + dt / 7.0, 1); return
	if fugitivo():
		correndo = v.length() > .1 and Input.is_action_pressed("correr") and not cansado
		folego = clampf(folego + (-dt / FOLEGO if correndo else dt / 7.0), 0, 1)
		if folego <= 0: cansado = true
		elif folego > .35: cansado = false
	var dir := Basis(Vector3.UP, yaw) * Vector3(v.x, 0, v.y)
	if investida > 0 and v == Vector2.ZERO: dir = Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var alvo_v := dir * velocidade()
	velocity = velocity.move_toward(alvo_v, dt * 34); velocity.y = 0
	move_and_slide(); global_position.y = 0
	movendo = velocity.length() > .6
	atravessa_tunel()

func atravessa_tunel() -> bool:
	var larg := Labirinto.W * Labirinto.TAM
	var d := larg if global_position.x < -1.5 else (-larg if global_position.x > larg - 1.5 else 0.0)
	if d == 0: return false
	global_position.x += d; reset_physics_interpolation(); return true

func _anda_remoto(dt: float) -> void:
	if global_position.distance_to(_rede_pos) > 6: global_position = _rede_pos; rotation.y = _rede_yaw; reset_physics_interpolation()
	global_position = global_position.lerp(_rede_pos, 1 - exp(-14 * dt)); yaw = lerp_angle(yaw, _rede_yaw, 1 - exp(-14 * dt)); rotation.y = yaw

func recebe(p: Vector3, y: float, pi: float, bits: int) -> void:
	if fugitivo() and jogo.escondido >= 0: _rede_yaw = y; return          # pacotes atrasados nao o tiram do armario
	_rede_pos = p; _rede_yaw = y; pitch = pi; lanterna = bits & 1; correndo = bits & 2; movendo = bits & 4
	if multiplayer.is_server(): cel = Labirinto.celula(p)
func bits() -> int: return int(lanterna) | int(correndo) << 1 | int(movendo) << 2

# ------------------------------------------------------------------ robos (so no servidor)
func _anda_robo(dt: float) -> void:
	movendo = preso <= 0
	if preso > 0: return
	if fugitivo() and jogo.escondido >= 0:                            # espera os espectros se afastarem
		movendo = false; correndo = false; folego = minf(folego + dt / 7.0, 1)
		if jogo.ar < Jogo.AR - 3 and _mais_perto_de_mim() > 13: jogo.age(self, "armario")
		return
	var falta := velocidade() * dt
	while falta > 0:
		var destino := Labirinto.mundo(cel + Vector2i(volta, 0)) if volta else Labirinto.mundo(prox)
		var d := global_position.distance_to(destino)
		if d > falta:
			global_position = global_position.move_toward(destino, falta); falta = 0
			var dir := destino - global_position; if dir.length() > .05: yaw = lerp_angle(yaw, atan2(-dir.x, -dir.z), 1 - exp(-9 * dt))
			if volta and atravessa_tunel(): volta = 0
		else:
			global_position = destino; falta -= maxf(d, .001)
			var veio := cel; cel = prox
			prox = _foge(veio) if fugitivo() else _caca(veio)
			volta = 0 if absi(prox.x - cel.x) <= 1 else (-1 if cel.x == 0 else 1)
			if prox == cel: break

func _mais_perto_de_mim() -> float:
	var m := 99.0
	for e: Peca in jogo.pecas.slice(1):
		if e.preso <= 0: m = minf(m, e.global_position.distance_to(global_position))
	return m

func _caca(veio: Vector2i) -> Vector2i:
	var arm := jogo.fase.armario_na(cel)                              # viu entrar: vai direto; sem rastro: as vezes abre o que esta no caminho
	if arm >= 0 and jogo.medo <= 0 and (arm == jogo.suspeito or (jogo.pista_idade > 3 and jogo.pista_idade < 20 and randf() < .06)):
		jogo.age(self, "armario")
		if not jogo.rodando: return cel
	var l := jogo.lab; var op := l.vizinhos(cel)
	if op.size() > 1 and not l.na_cripta(cel): op.erase(veio)
	op = op.filter(func(c: Vector2i) -> bool: return not l.na_cripta(c) or l.na_cripta(cel))   # saiu da cripta, nao volta
	if op.is_empty(): return veio
	if jogo.medo > 0:
		var df := l.distancias(l.mais_perto(jogo.pista)); op.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return df.get(a, 0) > df.get(b, 0))
		return op[0] if randf() < .7 else op.pick_random()
	var dist := l.distancias(l.mais_perto(_alvo_espectro()))
	op.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return dist.get(a, 999) < dist.get(b, 999))
	return op[0]

func _alvo_espectro() -> Vector2i:
	const CANTOS: Array[Vector2i] = [Vector2i(17, 1), Vector2i(1, 1), Vector2i(17, 17), Vector2i(1, 17)]
	if fmod(jogo.tempo, 26.0) < 6.0: return CANTOS[(idx - 1) % 4]         # respiro: cada um vai para o seu canto
	var p := jogo.pista
	if jogo.suspeito >= 0: return jogo.fase.armarios[jogo.suspeito].cel
	if jogo.pista_idade > 3.0:                                        # perdeu o rastro: ronda perto do ultimo ponto
		if cel == alvo or alvo == Vector2i.ZERO or randf() < .08: alvo = jogo.lab.mais_perto(p + Vector2i(randi_range(-7, 7), randi_range(-7, 7)))
		return alvo
	alvo = Vector2i.ZERO
	match idx:
		2: var f := Basis(Vector3.UP, jogo.pecas[0].yaw) * Vector3.FORWARD; return p + Vector2i(roundi(f.x * 4), roundi(f.z * 4))   # corta caminho
		3: return p * 2 - jogo.pecas[1].cel                          # cerca pelo lado oposto ao do primeiro
		4: return p if jogo.lab.distancias(p).get(cel, 99) > 5 else CANTOS[3]   # medroso
		5: var t := Basis(Vector3.UP, jogo.pecas[0].yaw) * Vector3.BACK; return p + Vector2i(roundi(t.x * 4), roundi(t.z * 4))   # fecha a retaguarda
	return p                                                          # persegue direto

func _foge(veio: Vector2i) -> Vector2i:             ## fugitivo automatico
	var l := jogo.lab; var d0 := l.distancias(cel); var meta := cel; var m := 9999
	if jogo.aberto_portao: meta = Labirinto.SAIDA
	else:
		for i in jogo.fase.brasas.size():
			if not jogo.fase.comida.has(i) and d0.get(jogo.fase.brasas[i], 9999) < m: m = d0[jogo.fase.brasas[i]]; meta = jogo.fase.brasas[i]
	var perigo := {}; var perto := 99    # passos ate o espectro solto mais proximo
	for k in range(1, jogo.pecas.size()):
		var e := jogo.pecas[k]
		if e.preso <= 0 and jogo.medo < 1:
			var de := l.distancias(l.mais_perto(e.cel)); perto = mini(perto, de.get(cel, 99))
			for c: Vector2i in de: perigo[c] = maxf(perigo.get(c, 0.0), 60.0 / (1 + de[c]) if de[c] < 7 else 0.0)
	if perigo.get(cel, 0.0) > 0 and jogo.medo <= 0:                   # cercado: vale mais correr para uma candeia
		m = 9
		for i in jogo.fase.poderes.size():
			if jogo.fase.no_poder[i].visible and d0.get(jogo.fase.poderes[i], 99) < m: m = d0[jogo.fase.poderes[i]]; meta = jogo.fase.poderes[i]
	var dm := l.distancias(meta); var melhor := cel; var nota := 1e9; correndo = false
	for c in l.vizinhos(cel):
		var n: float = dm.get(c, 99) + perigo.get(c, 0.0) * 2 + (1.5 if c == veio else 0.0)
		if n < nota: nota = n; melhor = c
	if perigo.get(cel, 0.0) > 11 and folego > 0: correndo = true
	folego = clampf(folego + (-.14 if correndo else .10), 0, 1)
	if perto <= 3 and jogo.bolsa[1] > 0: jogo.age(self, "sal")
	elif perto <= 6 and jogo.bolsa[0] > 0:
		var outro := l.vizinhos(cel).filter(func(c: Vector2i) -> bool: return c != melhor and absi(c.x - cel.x) <= 1)
		if outro: jogo.age(self, "isca", outro.pick_random() - cel)
	elif perto >= 3 and perto <= 6 and jogo.fase.armario_na(cel) >= 0 and not jogo.pecas.slice(1).any(func(e: Peca) -> bool: return jogo.ve(e, self)):
		jogo.age(self, "armario")
		if jogo.escondido >= 0: return cel
	return melhor

# ------------------------------------------------------------------ aparencia
func _process(dt: float) -> void:
	if jogo.pecas.is_empty(): return      # partida desmontada neste quadro
	var v := global_position.distance_to(_ant) / maxf(dt, .001); _ant = global_position
	if v > 30: v = 0
	_fase += dt * clampf(v, 0, 7) * 2.1
	if fugitivo():
		facho.visible = lanterna and not local(); if not local(): modelo.visible = jogo.escondido < 0
		if modelo.visible:
			var a := sin(_fase) * clampf(v / 4, 0, 1) * .7
			modelo.get_node("fugitivo/perna_e").rotation.x = a; modelo.get_node("fugitivo/perna_d").rotation.x = -a; modelo.get_node("fugitivo/braco_e").rotation.x = -a * .7
			modelo.get_node("fugitivo/braco_d").rotation.x = clampf(pitch, -.7, .7); modelo.position.y = absf(sin(_fase)) * .04
		if movendo and jogo.rodando:
			_passada += dt * (3.1 if correndo else 1.9)
			if _passada >= 1: _passada = 0; Som.toca3d(self, global_position, "passo%d" % randi_range(1, 4), 2 if correndo else -8, randf_range(.9, 1.1), 26 if correndo else 12)
	else:
		var t := Time.get_ticks_msec() * .001 + idx * 2
		modelo.position.y = .06 + sin(t * 1.6) * .05; modelo.rotation.x = -clampf(v, 0, 6) * .025
		var perto := clampf(1 - global_position.distance_to(jogo.pecas[0].global_position) / 7, 0, 1) if jogo.medo <= 0 else 0.0
		modelo.get_node("espectro/braco_e").rotation.x = lerpf(-.35, .55, perto) + sin(t * 1.3) * .07; modelo.get_node("espectro/braco_d").rotation.x = lerpf(-.35, .55, perto) + sin(t * 1.1 + 1) * .07
		var m := 0.0 if jogo.medo <= 0 else (1.0 if jogo.medo > 2.5 or fmod(jogo.medo, .4) > .2 else .15)
		pano.set_shader_parameter("medo", m)
		if voz and not local(): voz.volume_db = 2 if jogo.medo <= 0 else -10
