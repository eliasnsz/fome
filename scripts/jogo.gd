class_name Jogo
extends Node3D
## Sala, regras e rede. O servidor (quem criou a sala) decide tudo que importa: brasas, capturas, vitoria.

const PORTA := 24565
const VERSAO := 4                       ## mude quando a rede mudar: versoes diferentes nao entram na mesma sala
const MAX_JOGADORES := 7                ## 1 fugitivo e ate 6 espectros
const MIN_PECAS := 5                    ## com menos gente, robos completam ate aqui
const VIDAS := 3
const PARTE_BRASAS := .6               ## fracao das brasas que abre o portao
const DURACAO_MEDO := 8.0
const AR := 12.0                       ## segundos que da para ficar dentro de um armario
const DESCANSO := 20.0                 ## depois disso o mesmo armario serve de novo
const DURACAO_ISCA := 8.0
const SAL_PRENDE := 5.0
const REVISTA := 2.0                   ## tempo que um espectro perde abrindo um armario vazio
const MAX_ITEM := 2                    ## de cada tipo, no bolso

var ui: Interface
var camera: Camera3D
var mao: Node3D
var facho: SpotLight3D
var brilho: OmniLight3D                ## visao dos espectros
var ambiente: Environment
var lab: Labirinto
var fase: Fase
var pecas: Array[Peca] = []
var jogadores := {}                    ## id -> nome
var placar := {}                       ## id -> pontos
var fila: Array = []                   ## ordem de quem sera o fugitivo
var lider := 1                         ## quem comeca as rodadas: o anfitriao ou, no servidor dedicado, quem chegou primeiro
var dedicado := false                  ## este processo so hospeda, nao joga
var em_partida := false
var rodando := false
var medo := 0.0
var vidas := VIDAS
var tempo := 0.0
var aberto_portao := false
var pista := Vector2i.ZERO
var pista_idade := 0.0
var meta := 1
var escondido := -1                    ## armario em que o fugitivo esta, ou -1
var ar := 0.0
var bolsa: Array[int] = [1, 1]         ## iscas e sais do fugitivo
var isca_tempo := 0.0
var isca_cel := Vector2i.ZERO
var suspeito := -1                     ## servidor: armario em que um espectro viu o fugitivo entrar
var _dentro := -1                      ## armario invisivel para quem olha de dentro dele
var _batida := 0.0
var _balanco := 0.0
var _tremor := 0.0
var _cena_menu: Fase
var _atraso := Vector2.ZERO
var _susto: Node3D
var _fim_bom := false
var _fim_motivo := ""
var _rodada := 0                       ## invalida temporizadores de rodadas antigas

func _ready() -> void:
	Som.prepara(); _teclas(); _mundo()
	ui = Interface.new(); ui.jogo = self; add_child(ui)
	multiplayer.peer_disconnected.connect(_saiu)
	multiplayer.peer_connected.connect(_chegou)
	multiplayer.connected_to_server.connect(func() -> void: entra.rpc_id(1, ui.nome(), VERSAO))
	multiplayer.connection_failed.connect(func() -> void: sai("Não consegui conectar. Confira o IP e se a sala está aberta."))
	multiplayer.server_disconnected.connect(func() -> void: sai("O anfitrião encerrou a sala."))
	var a := AudioStreamPlayer.new(); a.stream = Som.fluxo("ambiente", true); a.volume_db = -9; add_child(a); a.play()
	_mostra_menu_3d()
	if "--servidor" in OS.get_cmdline_user_args(): hospeda()

func _teclas() -> void:
	var t := {frente = [KEY_W, KEY_UP], tras = [KEY_S, KEY_DOWN], esquerda = [KEY_A, KEY_LEFT], direita = [KEY_D, KEY_RIGHT], correr = [KEY_SHIFT], habilidade = [KEY_F], interagir = [KEY_E], isca = [KEY_Q], sal = [KEY_R], mapa = [KEY_TAB, KEY_M]}
	var eixo := {esquerda = [0, -1], direita = [0, 1], frente = [1, -1], tras = [1, 1], olhar_e = [2, -1], olhar_d = [2, 1], olhar_c = [3, -1], olhar_b = [3, 1], correr = [5, 1]}
	var bot := {interagir = JOY_BUTTON_A, isca = JOY_BUTTON_LEFT_SHOULDER, sal = JOY_BUTTON_RIGHT_SHOULDER, habilidade = JOY_BUTTON_X, mapa = JOY_BUTTON_Y, correr = JOY_BUTTON_LEFT_STICK}
	for a: String in ["frente", "tras", "esquerda", "direita", "correr", "habilidade", "interagir", "isca", "sal", "mapa", "olhar_e", "olhar_d", "olhar_c", "olhar_b"]:
		InputMap.add_action(a, .2)
		for k: int in t.get(a, []): var e := InputEventKey.new(); e.physical_keycode = k as Key; InputMap.action_add_event(a, e)
		if eixo.has(a): var e := InputEventJoypadMotion.new(); e.axis = eixo[a][0]; e.axis_value = eixo[a][1]; InputMap.action_add_event(a, e)
		if bot.has(a): var e := InputEventJoypadButton.new(); e.button_index = bot[a]; InputMap.action_add_event(a, e)
	var r := InputEventMouseButton.new(); r.button_index = MOUSE_BUTTON_RIGHT; InputMap.action_add_event("habilidade", r)

func _mundo() -> void:
	ambiente = Environment.new(); var e := ambiente
	e.background_mode = Environment.BG_COLOR; e.background_color = Color.BLACK
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(.45, .55, .8); e.ambient_light_energy = .05
	e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.tonemap_exposure = 1.15
	e.glow_enabled = true; e.glow_intensity = .7; e.glow_bloom = .04; e.glow_hdr_threshold = 1.1
	e.volumetric_fog_enabled = true; e.volumetric_fog_density = .035; e.volumetric_fog_albedo = Color(.75, .78, .8); e.volumetric_fog_length = 32; e.volumetric_fog_ambient_inject = .1
	e.ssao_enabled = true; e.ssao_radius = .8; e.ssao_intensity = 2.5
	e.ssr_enabled = true; e.ssr_max_steps = 32; e.ssr_fade_in = .1
	var w := WorldEnvironment.new(); w.environment = e; add_child(w)
	camera = Camera3D.new(); camera.fov = 74; camera.near = .03; camera.far = 70; camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(camera); camera.make_current()
	mao = Visual.modelo("mao"); mao.position = Vector3(.19, -.20, -.36); mao.visible = false; camera.add_child(mao)
	for m in mao.find_children("*", "MeshInstance3D", true, false): m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	facho = Peca.novo_facho(); facho.position = Vector3(.12, -.12, -.3); facho.visible = false; camera.add_child(facho)
	brilho = OmniLight3D.new(); brilho.light_color = Color(1, .25, .18); brilho.light_energy = .8; brilho.omni_range = 9; brilho.visible = false; brilho.light_volumetric_fog_energy = 0; camera.add_child(brilho)

func qualidade(alta: bool) -> void:
	ambiente.volumetric_fog_enabled = alta; ambiente.ssr_enabled = alta; ambiente.ssao_enabled = alta
	ambiente.fog_enabled = not alta; ambiente.fog_light_color = Color.BLACK; ambiente.fog_density = .05
	get_viewport().scaling_3d_scale = 1.0 if alta else .7

# ------------------------------------------------------------------ sala
func _zera() -> void:
	jogadores.clear(); placar.clear(); fila.clear(); lider = 1
func solo(como_espectro: bool) -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new(); _zera()
	jogadores[1] = ui.nome(); placar[1] = 0; _solo_espectro = como_espectro; inicia()
var _solo_espectro := false

func cria_sala() -> void:
	var p := ENetMultiplayerPeer.new()
	if p.create_server(PORTA, MAX_JOGADORES - 1) != OK: ui.aviso("Não consegui abrir a sala: a porta %d já está em uso." % PORTA); return
	multiplayer.multiplayer_peer = p; _zera(); _solo_espectro = false
	jogadores[1] = ui.nome(); placar[1] = 0; fila = [1]; ui.sala()

func hospeda() -> void:                ## godot --headless --path . -- --servidor
	var p := ENetMultiplayerPeer.new()
	if p.create_server(PORTA, MAX_JOGADORES) != OK: printerr("Não consegui abrir a porta UDP %d. Já há outro servidor rodando?" % PORTA); get_tree().quit(1); return
	multiplayer.multiplayer_peer = p; dedicado = true; _zera(); lider = 0; Engine.max_fps = 60; AudioServer.set_bus_mute(0, true)
	print("Servidor do FOME aberto na porta UDP %d, versão %d." % [PORTA, VERSAO])

func manda() -> bool: return lider == multiplayer.get_unique_id()
func nova_rodada() -> void:            ## botao de quem manda na sala
	if multiplayer.is_server(): inicia()
	else: pede_rodada.rpc_id(1)

@rpc("any_peer", "reliable")
func pede_rodada() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == lider and not em_partida: inicia()

func entra_sala(endereco: String) -> void:   ## IP ou nome, com :porta opcional
	var p := ENetMultiplayerPeer.new(); var ip := endereco.strip_edges(); var porta := PORTA
	if ip.count(":") == 1: porta = ip.get_slice(":", 1).to_int(); ip = ip.get_slice(":", 0)
	if ip == "" or porta < 1 or porta > 65535 or p.create_client(ip, porta) != OK: ui.aviso("Endereço inválido."); return
	multiplayer.multiplayer_peer = p; _zera(); ui.conectando()

@rpc("any_peer", "reliable")
func entra(nome: String, versao := 0) -> void:
	if not multiplayer.is_server(): return
	var id := multiplayer.get_remote_sender_id()
	if jogadores.has(id): return
	if versao != VERSAO: recusa.rpc_id(id, "Sua versão do jogo é diferente da do servidor. Atualizem o FOME."); return
	jogadores[id] = nome.strip_edges().substr(0, 16) if nome.strip_edges() else "Jogador"; placar[id] = 0; fila.append(id)
	if lider == 0: lider = id
	if dedicado: print("Entrou: %s (%d na sala)" % [jogadores[id], jogadores.size()])
	lista.rpc(jogadores, placar, em_partida, lider)

@rpc("authority", "reliable")
func recusa(motivo: String) -> void: sai(motivo)

@rpc("authority", "call_local", "reliable")
func lista(j: Dictionary, p: Dictionary, jogando: bool, quem_manda: int) -> void:
	var trocou := lider != quem_manda; jogadores = j; placar = p; lider = quem_manda
	if pecas.is_empty(): ui.sala(jogando and not multiplayer.is_server())
	elif trocou and not em_partida: ui.fim(_fim_bom, _fim_motivo)   # o lider saiu na tela de fim: o novo precisa do botao

func _chegou(id: int) -> void:        ## quem conecta e nao se apresenta (outra versao, curioso) nao segura a vaga
	if not multiplayer.is_server(): return
	await get_tree().create_timer(8).timeout
	if multiplayer.is_server() and not jogadores.has(id) and id in multiplayer.get_peers(): multiplayer.multiplayer_peer.disconnect_peer(id)

func _saiu(id: int) -> void:
	if not multiplayer.is_server() or not jogadores.has(id): return
	if dedicado: print("Saiu: %s (%d na sala)" % [jogadores[id], jogadores.size() - 1])
	jogadores.erase(id); placar.erase(id); fila.erase(id)
	if id == lider: lider = jogadores.keys()[0] if jogadores else 0
	if dedicado and jogadores.is_empty(): em_partida = false; _limpa(); return   # sala vazia: volta ao inicio
	if em_partida:
		if pecas[0].dono == id: _termina(false, "O fugitivo saiu da partida.")
		else:
			for p in pecas:
				if p.dono == id: vira_robo.rpc(p.idx)
	lista.rpc(jogadores, placar, em_partida, lider)

@rpc("authority", "call_local", "reliable")
func vira_robo(i: int) -> void:
	if pecas.is_empty(): return
	var p := pecas[i]; p.dono = 0; p.poe(lab.mais_perto(Labirinto.celula(p.global_position)), p.yaw)

func inicia() -> void:                 ## so o servidor
	if not multiplayer.is_server() or (dedicado and fila.is_empty()): return
	var donos := []; donos.resize(clampi(fila.size(), MIN_PECAS, MAX_JOGADORES)); donos.fill(0)
	if fila.is_empty(): donos[1 if _solo_espectro else 0] = 1
	else:
		for i in mini(fila.size(), donos.size()): donos[i] = fila[i]
		fila.append(fila.pop_front())  # na proxima rodada outro foge
	em_partida = true
	comeca.rpc(randi(), donos)

# ------------------------------------------------------------------ rodada
func _limpa() -> void:
	_rodada += 1; rodando = false; medo = 0
	for p in pecas: p.queue_free()
	pecas.clear()
	if fase: fase.queue_free(); fase = null
	if _cena_menu: _cena_menu.queue_free(); _cena_menu = null
	if _susto: _susto.queue_free(); _susto = null

@rpc("authority", "call_local", "reliable")
func comeca(semente: int, donos: Array) -> void:
	_limpa(); em_partida = true
	lab = Labirinto.new(semente); fase = _nova_fase(lab, donos.size() - 1)
	vidas = VIDAS; tempo = 0; aberto_portao = false; bolsa = [1, 1]; meta = int(fase.brasas.size() * PARTE_BRASAS)
	for i in donos.size():
		var p := Peca.new(); p.jogo = self; p.idx = i; p.dono = donos[i]; p.name = "peca%d" % i; add_child(p); pecas.append(p)
	_posiciona()
	var eu := minha(); var foge := eu != null and eu.fugitivo(); var caca := eu != null and not foge
	mao.visible = foge; brilho.visible = caca
	ambiente.ambient_light_energy = .22 if caca else .05; ambiente.ambient_light_color = Color(.9, .45, .4) if caca else Color(.45, .55, .8)
	if caca: brilho.light_color = Visual.CORES[eu.idx - 1].lerp(Color.WHITE, .35)
	if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ui.partida(); rodando = true

func _nova_fase(l: Labirinto, espectros := 4) -> Fase:
	var f := Fase.new(l, espectros); f.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(f); return f

func minha() -> Peca:
	for p in pecas:
		if p.local(): return p
	return null
func controla() -> bool: return rodando and not ui.pausado
func progresso() -> float: return clampf(float(fase.comida.size()) / meta, 0, 1) if fase else 0.0
func nome_de(p: Peca) -> String: return jogadores.get(p.dono, "Espectro" if p.idx else "Fugitivo")

func _posiciona() -> void:
	var livre := 0.0; escondido = -1; _dentro = -1; suspeito = -1; isca_tempo = 0; fase.tira_isca()
	for d in 4:                          # olha para um corredor aberto
		if lab.aberto.has(Labirinto.NASCE + Labirinto.DIRS[d]): livre = -d * PI / 2; break
	pecas[0].poe(Labirinto.NASCE, livre)
	const V: Array[Vector2i] = [Vector2i(9, 8), Vector2i(8, 9), Vector2i(10, 9), Vector2i(9, 10), Vector2i(8, 8), Vector2i(10, 8)]
	for i in range(1, pecas.size()):
		pecas[i].poe(V[i - 1], [0.0, PI / 2, -PI / 2, PI, -PI / 2, PI / 2][i - 1])
		pecas[i].preso = 4.0 if pecas[i].dono else [3.0, 9.0, 17.0, 27.0, 37.0, 47.0][i - 1]
	pista = Labirinto.NASCE; pista_idade = 9.0

func envia(p: Peca) -> void: _mv.rpc(p.idx, p.global_position, p.yaw, p.pitch, p.bits())

@rpc("any_peer", "unreliable_ordered")
func _mv(i: int, pos: Vector3, yaw: float, pitch: float, b: int) -> void:
	if i < 0 or i >= pecas.size() or not pos.is_finite(): return
	var de := multiplayer.get_remote_sender_id()
	if de == (pecas[i].dono if pecas[i].dono else 1): pecas[i].recebe(pos, yaw, pitch, b)

func _physics_process(dt: float) -> void:
	if not rodando: return
	tempo += dt; medo = maxf(medo - dt, 0)
	for a in fase.armarios: a.resta = maxf(a.resta - dt, 0)
	if escondido >= 0: ar = maxf(ar - dt, 0)
	if isca_tempo > 0:
		isca_tempo -= dt
		if isca_tempo <= 0: fase.tira_isca()
	if not multiplayer.is_server(): return
	var f := pecas[0]; var pos := f.global_position; var c := Labirinto.celula(pos)
	var perto := 99.0
	for i in range(1, pecas.size()): perto = minf(perto, pecas[i].global_position.distance_to(pos))
	pista_idade += dt
	if isca_tempo > 0 and (escondido >= 0 or perto >= 6): pista = isca_cel; pista_idade = 0
	elif escondido < 0 and (f.lanterna or perto < 9 or (f.correndo and perto < 18)): pista = lab.mais_perto(c); pista_idade = 0
	_confere_truques(pos)
	if not rodando: return
	if escondido >= 0: return            # la dentro ninguem encosta nele nem ele em nada
	for i in fase.brasas.size():
		if not fase.comida.has(i) and absf(fase.brasas[i].x * 3 - pos.x) < 1.0 and absf(fase.brasas[i].y * 3 - pos.z) < 1.0:
			come.rpc(i)
			if not aberto_portao and fase.comida.size() >= meta: abre.rpc()
	for i in fase.no_poder.size():
		if fase.no_poder[i].visible and Vector2(fase.no_poder[i].position.x - pos.x, fase.no_poder[i].position.z - pos.z).length() < 1.1: poder.rpc(i)
	if aberto_portao and c == Labirinto.SAIDA: _termina(true, "O fugitivo escapou pelo portão."); return
	for i in range(1, pecas.size()):
		var e := pecas[i]
		if e.preso > 0 and (medo <= 0 or lab.na_cripta(Labirinto.celula(e.global_position))): continue   # preso no sal nao pega ninguem
		if Vector2(e.global_position.x - pos.x, e.global_position.z - pos.z).length() > 1.15: continue
		if medo > 0: banido.rpc(i); _pontua(f.dono, 5)
		else: _pega(e); return

func _pega(e: Peca) -> void: _pontua(e.dono, 10); pego.rpc(e.idx, vidas - 1); _depois_do_susto(_rodada)

# ------------------------------------------------------------------ truques: pedidos vao ao servidor, que decide e avisa todos
func faz(o_que: String) -> void:
	if multiplayer.is_server(): age(minha(), o_que)
	else: _pede.rpc_id(1, o_que)

@rpc("any_peer", "reliable")
func _pede(o_que: String) -> void:
	if not multiplayer.is_server(): return
	var de := multiplayer.get_remote_sender_id()
	for p in pecas:
		if p.dono == de: age(p, o_que); return

func age(p: Peca, o_que: String, para := Vector2i.ZERO) -> void:   ## so no servidor. para: direcao da isca (padrao: para onde ele olha)
	if not rodando or p == null or p.preso > 0: return
	var pos := p.global_position; var c := Labirinto.celula(pos)
	if o_que == "armario" and escondido >= 0 and p.fugitivo(): sai_armario.rpc(); return
	if o_que == "armario":
		var a := fase.armario_em(pos)
		if a < 0: return
		if p.fugitivo():
			if fase.armarios[a].resta > 0: return
			var viram := pecas.slice(1).any(func(e: Peca) -> bool: return e.preso <= 0 and medo <= 0 and ve(e, p))
			esconde.rpc(a); suspeito = a if viram else -1
		elif medo <= 0:
			if a == suspeito: suspeito = -1
			if a == escondido: _pega(p)
			else: vazio.rpc(p.idx, a)
	elif not p.fugitivo() or escondido >= 0 or lab.na_cripta(c) or not lab.aberto.has(c): return
	elif o_que == "isca" and bolsa[0] > 0 and isca_tempo <= 0:
		if para == Vector2i.ZERO: var f := Basis(Vector3.UP, p.yaw) * Vector3.FORWARD; para = Vector2i(int(signf(f.x)), 0) if absf(f.x) > absf(f.z) else Vector2i(0, int(signf(f.z)))
		for k in 4:                      # voa ate 4 celulas, ou ate bater na parede
			if not lab.aberto.has(c + para) or lab.na_cripta(c + para): break
			c += para
		joga_isca.rpc(pos + Vector3.UP * 1.2, c)
	elif o_que == "sal" and bolsa[1] > 0 and not fase.sais.has(c): joga_sal.rpc(c)

func ve(e: Peca, f: Peca) -> bool:     ## o espectro enxerga o fugitivo? mesmo corredor, sem parede no meio, olhando para ele
	var a := Labirinto.celula(e.global_position); var b := Labirinto.celula(f.global_position); var d := b - a
	if d == Vector2i.ZERO: return true
	if (d.x != 0 and d.y != 0) or (d.length() > 1 and (Basis(Vector3.UP, e.yaw) * Vector3.FORWARD).dot(Vector3(d.x, 0, d.y)) < 0): return false
	if d.length() * Labirinto.TAM > (15 if f.lanterna else 8): return false
	var u := d.sign()
	while a != b:
		a += u
		if not lab.aberto.has(a): return false
	return true

func _confere_truques(pos: Vector3) -> void:
	if escondido >= 0 and ar <= 0: sai_armario.rpc()
	if escondido < 0:
		for i in fase.itens.size():
			var t := fase.itens[i]
			if t.no.visible and bolsa[t.tipo] < MAX_ITEM and t.no.position.distance_to(pos) < 1.2: pega_item.rpc(i)
	for e: Peca in pecas.slice(1):
		if e.preso > 0: continue
		var c := Labirinto.celula(e.global_position); var chao := e.global_position * Vector3(1, 0, 1)
		if isca_tempo > 0 and chao.distance_to(Labirinto.mundo(isca_cel)) < 1.2: pisa_isca.rpc()
		if fase.sais.has(c) and chao.distance_to(Labirinto.mundo(c)) < 1.3: prende.rpc(e.idx, c)

@rpc("authority", "call_local", "reliable")
func esconde(a: int) -> void:
	if pecas.is_empty(): return
	var f := pecas[0]; var d: Vector2i = fase.armarios[a].dir; escondido = a; ar = AR; f.lanterna = false; f.correndo = false; f.movendo = false
	f.poe(fase.armarios[a].cel, atan2(d.x, d.y), fase.dentro(a) - Labirinto.mundo(fase.armarios[a].cel)); fase.bate_porta(a)
	if f.local(): _dentro = a

@rpc("authority", "call_local", "reliable")
func sai_armario() -> void:            ## por vontade propria ou porque o ar acabou
	if pecas.is_empty() or escondido < 0: return
	var f := pecas[0]; var a := fase.armarios[escondido]; a.resta = DESCANSO; fase.bate_porta(escondido)
	if f.local() and ar <= 0: ui.recado("SEM AR", 1.5)
	escondido = -1; _dentro = -1; suspeito = -1; f.poe(a.cel, f.yaw, Vector3(a.dir.x, 0, a.dir.y) * .25)

@rpc("authority", "call_local", "reliable")
func vazio(i: int, a: int) -> void:    ## um espectro abriu um armario sem ninguem
	if pecas.is_empty(): return
	var e := pecas[i]; e.preso = REVISTA; e.motivo = "busca"; e.investida = 0; fase.bate_porta(a)

@rpc("authority", "call_local", "reliable")
func pega_item(i: int) -> void:
	if not fase: return
	var t := fase.itens[i]; t.no.visible = false; bolsa[t.tipo] += 1
	if minha() and minha().fugitivo(): Som.toca(self, "clique", 2); ui.recado(["ISCA: Q PARA JOGAR", "SAL: R PARA ESPALHAR"][t.tipo], 2)

@rpc("authority", "call_local", "reliable")
func joga_isca(de: Vector3, c: Vector2i) -> void:
	if not fase: return
	bolsa[0] -= 1; isca_cel = c; isca_tempo = DURACAO_ISCA; fase.solta_isca(de, c)

@rpc("authority", "call_local", "reliable")
func pisa_isca() -> void:
	if not fase: return
	isca_tempo = 0; Som.toca3d(fase, Labirinto.mundo(isca_cel), "clique", 4, .6, 20); fase.tira_isca()

@rpc("authority", "call_local", "reliable")
func joga_sal(c: Vector2i) -> void:
	if fase: bolsa[1] -= 1; fase.poe_sal(c)

@rpc("authority", "call_local", "reliable")
func prende(i: int, c: Vector2i) -> void:
	if pecas.is_empty(): return
	var e := pecas[i]; e.preso = SAL_PRENDE; e.motivo = "sal"; e.investida = 0; fase.gasta_sal(c)

func rastro(eu: Peca) -> Variant:      ## o que o faro mostra: o fugitivo, a isca no lugar dele, ou nada se ele esta escondido
	if isca_tempo > 0: return Labirinto.mundo(isca_cel)
	return null if escondido >= 0 or eu.fugitivo() else pecas[0].global_position

func _pontua(id: int, n: int) -> void:
	if placar.has(id): placar[id] += n

func _depois_do_susto(r: int) -> void:
	await get_tree().create_timer(2.6).timeout
	if r != _rodada or not em_partida: return
	if vidas <= 0: _termina(false, "Os espectros se fartaram.")
	else: renasce.rpc()

func _termina(ganhou: bool, motivo: String) -> void:
	if not em_partida: return
	em_partida = false; _pontua(pecas[0].dono, fase.comida.size() / 5 + (25 if ganhou else 0)); fim.rpc(ganhou, motivo, placar); lista.rpc(jogadores, placar, false, lider)

@rpc("authority", "call_local", "reliable")
func come(i: int) -> void:
	if not fase: return
	var c := fase.brasas[i]; fase.come(i)
	Som.toca3d(fase, Labirinto.mundo(c) + Vector3.UP, "brasa", -6, 1.0 + .03 * (fase.comida.size() % 8), 14)

@rpc("authority", "call_local", "reliable")
func poder(i: int) -> void:
	if not fase: return
	fase.no_poder[i].visible = false; medo = DURACAO_MEDO; Som.toca(self, "poder", -3)
	ui.recado("CACE OS ESPECTROS" if minha() and minha().fugitivo() else "FUJA DA LUZ", 2.5)

@rpc("authority", "call_local", "reliable")
func banido(i: int) -> void:
	if pecas.is_empty(): return
	var p := pecas[i]; Som.toca3d(self, p.global_position, "banido", 6, 1, 60)
	if not p.local():                    # deixa um resto que se desfaz
		var r := Visual.modelo("espectro"); add_child(r); r.global_transform = p.modelo.global_transform; var m := Visual.manto(true); m.set_shader_parameter("medo", 1.0)
		for q in r.find_children("*", "MeshInstance3D", true, false):
			q.visible = q.name in ["manto", "capuz"]; q.material_override = m
		var t := create_tween(); t.tween_method(func(x: float) -> void: m.set_shader_parameter("some", x), 0.0, 1.05, .9); t.tween_callback(r.queue_free)
	else: ui.recado("BANIDO PARA A CRIPTA", 2.5)
	p.poe(Labirinto.CRIPTA); p.preso = 6.0

@rpc("authority", "call_local", "reliable")
func abre() -> void:
	if not fase: return
	aberto_portao = true; lab.aberto[Labirinto.SAIDA] = true; fase.abre_portao()
	ui.recado("O PORTÃO NORTE ABRIU. CORRA!" if minha() and minha().fugitivo() else "O PORTÃO NORTE ABRIU. NÃO DEIXE ESCAPAR!", 4)

@rpc("authority", "call_local", "reliable")
func pego(i: int, restam: int) -> void:
	if pecas.is_empty(): return
	rodando = false; vidas = restam
	if escondido >= 0: fase.bate_porta(escondido); escondido = -1
	if minha() and minha().fugitivo():
		Som.toca(self, "susto", 0); pecas[i].modelo.visible = false   # o espectro do susto e outro, preso a camera
		_susto = Visual.modelo("espectro"); camera.add_child(_susto); _susto.rotation.y = PI; _susto.position = Vector3(0, -1.84, -1.5); mao.visible = false
		var l := OmniLight3D.new(); l.light_color = Visual.CORES[i - 1].lerp(Color.WHITE, .6); l.light_energy = 1.1; l.omni_range = 2.5; l.position = Vector3(.15, 1.45, -.75); _susto.add_child(l)
		_susto.find_child("olhos*").material_override = pecas[i].olhos; ui.recado("", 0)
		for b in ["espectro/braco_e", "espectro/braco_d"]: _susto.get_node(b).rotation.x = -.15
		create_tween().tween_property(_susto, "position", Vector3(0, -1.83, -.50), .16).set_ease(Tween.EASE_OUT)
		_tremor = 1.0; ui.escurece(1.3, 1.0)
	else:
		Som.toca3d(self, pecas[0].global_position, "susto", 0, 1, 90); ui.recado("%s PEGOU O FUGITIVO" % nome_de(pecas[i]).to_upper(), 2.5)

@rpc("authority", "call_local", "reliable")
func renasce() -> void:
	if pecas.is_empty(): return
	_tira_susto(); medo = 0; _posiciona(); rodando = true; ui.clareia()
	ui.recado("RESTA 1 VIDA" if vidas == 1 else "RESTAM %d VIDAS" % vidas, 2.5)

func _tira_susto() -> void:
	if _susto: _susto.queue_free(); _susto = null
	for p in pecas: p.modelo.visible = not p.local()
	mao.visible = minha() != null and minha().fugitivo()

@rpc("authority", "call_local", "reliable")
func fim(ganhou: bool, motivo: String, p: Dictionary) -> void:
	if pecas.is_empty(): return
	rodando = false; em_partida = false; placar = p; _tira_susto(); mao.visible = false
	var eu := minha(); var bom := eu == null or ganhou == eu.fugitivo()
	Som.toca(self, "vitoria" if bom else "derrota", -4)
	_fim_bom = bom; _fim_motivo = motivo; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; ui.fim(bom, motivo)

func sai(msg := "") -> void:
	multiplayer.multiplayer_peer.close.call_deferred(); multiplayer.set_deferred("multiplayer_peer", OfflineMultiplayerPeer.new())
	em_partida = false; _zera(); _limpa(); _mostra_menu_3d(); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; ui.menu(msg)

# ------------------------------------------------------------------ camera e clima
func _mostra_menu_3d() -> void:
	mao.visible = false; facho.visible = false; brilho.visible = false; ambiente.ambient_light_energy = .05; ambiente.ambient_light_color = Color(.45, .55, .8)
	lab = Labirinto.new(11); _cena_menu = _nova_fase(lab)
	var melhor := Vector2i(0, -1); var tam := 0
	for d in Labirinto.DIRS:
		var n := 0
		while lab.aberto.has(Labirinto.NASCE + d * (n + 1)): n += 1
		if n > tam: tam = n; melhor = d
	var o := Labirinto.mundo(Labirinto.NASCE); var dir := Vector3(melhor.x, 0, melhor.y)
	var e := Visual.modelo("espectro"); _cena_menu.add_child(e); e.position = o - dir * .1; e.rotation.y = atan2(-dir.x, -dir.z) + .12
	for m in e.find_children("olhos*", "MeshInstance3D", true, false):
		var x := StandardMaterial3D.new(); x.albedo_color = Visual.CORES[0]; x.emission_enabled = true; x.emission = Visual.CORES[0]; x.emission_energy_multiplier = 2.6; m.material_override = x
	for i in _cena_menu.brasas.size():
		if _cena_menu.brasas[i] in [Labirinto.NASCE + melhor, Labirinto.NASCE + melhor * 2]: _cena_menu.come(i)
	camera.position = o + dir * 3.9 + Vector3(0, 1.35, 0); camera.look_at(o + Vector3(0, 1.45, 0)); camera.rotate_object_local(Vector3.UP, .30)

func _process(dt: float) -> void:
	_tremor = maxf(_tremor - dt * .8, 0)
	if _susto: camera.h_offset = randf_range(-1, 1) * .03 * _tremor; camera.v_offset = randf_range(-1, 1) * .03 * _tremor
	else: camera.h_offset = 0; camera.v_offset = 0
	if pecas.is_empty(): ui.perigo = 0; return
	var eu := minha(); if eu == null: return
	var v := Vector2(eu.velocity.x, eu.velocity.z).length() if rodando else 0.0
	_balanco += dt * (5.5 + v) * (1.0 if v > .5 else 0.0)
	var amp := .035 if eu.fugitivo() else .0
	var y := (1.62 if eu.fugitivo() else 1.85 + sin(tempo * 1.6) * .04) + sin(_balanco * 2) * amp * clampf(v / 4, 0, 1.4)
	camera.global_position = eu.get_global_transform_interpolated().origin + Vector3(0, y, 0)
	camera.rotation = Vector3(eu.pitch, eu.yaw, sin(_balanco) * .006 * clampf(v / 4, 0, 1))
	for a in fase.armarios.size(): fase.armarios[a].no.visible = a != _dentro
	camera.fov = lerpf(camera.fov, 82.0 if eu.correndo or eu.investida > 0 else 74.0, 1 - exp(-6 * dt))
	if eu.fugitivo():
		var giro := Vector2(wrapf(eu.yaw - _atraso.x, -PI, PI), eu.pitch - _atraso.y); _atraso += giro * (1 - exp(-11 * dt))
		giro = giro.limit_length(.35); var b := Vector3(giro.y, giro.x, 0) * -.8
		mao.rotation = b + Vector3(.05, .07, 0); mao.position = Vector3(.19 + sin(_balanco) * .008, -.20 + absf(cos(_balanco)) * .008, -.36); facho.rotation = b
		if rodando: mao.visible = escondido < 0
		facho.visible = eu.lanterna and _susto == null and escondido < 0; facho.light_energy = 9.0 * (1.0 if fmod(tempo * 1.7, 13.0) > .35 or randf() > .5 else .35)
		var p := 99.0
		for i in range(1, pecas.size()): p = minf(p, eu.global_position.distance_to(pecas[i].global_position))
		ui.perigo = clampf(1 - (p - 2) / 13, 0, 1) if medo <= 0 and rodando else 0.0
		_batida -= dt
		if ui.perigo > .05 and _batida <= 0: _batida = lerpf(1.15, .42, ui.perigo); Som.toca(self, "coracao", lerpf(-16, 3, ui.perigo)); ui.pulso = 1
	else: ui.perigo = 0
