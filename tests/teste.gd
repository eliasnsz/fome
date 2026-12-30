extends Node
## Testes. Uso: godot --headless --path . res://tests/teste.tscn -- <mapas|robos|anfitriao|cliente|fotos> [args]
var a := OS.get_cmdline_user_args()
var jogo: Jogo
var falhas := 0

func confere(ok: bool, o_que: String) -> void:
	if not ok: falhas += 1; printerr("FALHOU: ", o_que)
func acaba() -> void: print("RESULTADO %s: %s" % [a[0], "ok" if falhas == 0 else "%d falhas" % falhas]); get_tree().quit(falhas)
func espera(s: float) -> void: await get_tree().create_timer(s).timeout

func _ready() -> void:
	if a[0] != "mapas":
		jogo = (load("res://scenes/jogo.tscn") as PackedScene).instantiate(); jogo.name = "Jogo"
		get_tree().root.add_child.call_deferred(jogo); await jogo.ready
	await call(a[0])
	acaba()

func mapas() -> void:
	for s in 400:
		var l := Labirinto.new(s); var d := l.distancias(Labirinto.NASCE); var becos := 0
		confere(d.size() == l.aberto.size(), "mapa %d tem area isolada" % s)
		confere(l.aberto.has(Vector2i(9, 1)), "mapa %d sem acesso ao portao" % s)
		for p in Fase.candeias(6): confere(d.has(p) and not l.na_cripta(p), "mapa %d sem candeia %s" % [s, p])
		for c: Vector2i in l.aberto:
			if l.vizinhos(c).size() < 2: becos += 1
			confere(l.aberto.has(Vector2i(18 - c.x, c.y)), "mapa %d assimetrico" % s)
		confere(becos == 0, "mapa %d com %d becos" % [s, becos])
		confere(Labirinto.new(s).aberto == l.aberto, "mapa %d nao se repete" % s)
		var f := Fase.new(l, 6); f._sorteia(); var g := Fase.new(Labirinto.new(s), 6); g._sorteia(); var ocupa := {}
		confere(f.armarios.size() == Fase.ARMARIOS and f.itens.size() == Fase.ITENS * 2, "mapa %d com %d armarios e %d itens" % [s, f.armarios.size(), f.itens.size()])
		confere(str(f.armarios) == str(g.armarios) and str(f.itens) == str(g.itens), "mapa %d sorteia truques diferentes em cada PC" % s)
		for x in f.armarios + f.itens: confere(d.has(x.cel) and not l.na_cripta(x.cel) and not ocupa.has(x.cel) and not f.poderes.has(x.cel), "mapa %d: truque em lugar ruim %s" % [s, x.cel]); ocupa[x.cel] = true
		for x in f.armarios: confere(not l.aberto.has(x.cel + x.dir), "mapa %d: armario sem parede" % s)
		f.free(); g.free()

func robos() -> void:                  ## partidas inteiras so com robos, em tempo acelerado
	Engine.time_scale = 12; Engine.max_physics_steps_per_frame = 64; seed(int(a[1])); var v := 0
	for n in 2:
		jogo.multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new(); jogo.fila.clear(); jogo.em_partida = true; jogo.comeca(int(a[1]) * 100 + n, [0, 0, 0, 0, 0])
		var ant := jogo.vidas; var quedas := []
		while jogo.em_partida and jogo.tempo < 600:
			await get_tree().physics_frame
			if jogo.vidas < ant: ant = jogo.vidas; quedas.append(int(jogo.tempo))
			for p in jogo.pecas:
				if not jogo.lab.aberto.has(Labirinto.celula(p.global_position)) and Labirinto.celula(p.global_position) != Labirinto.SAIDA: confere(false, "peca %d dentro da parede em %s" % [p.idx, p.global_position])
			if falhas > 5: return
		confere(jogo.tempo < 600, "partida nao terminou")
		var venceu: bool = jogo.aberto_portao and jogo.vidas > 0; v += int(venceu)
		print("partida %d: %s em %ds, brasas %d/%d, quedas em %s" % [n, "fugiu" if venceu else "pego", jogo.tempo, jogo.fase.comida.size(), jogo.meta, quedas])
	print("fugas: %d/2" % v)

func aperta(acao: String) -> void:     ## tecla de verdade, passando pelo mesmo caminho do jogador
	var e := InputEventAction.new(); e.action = acao; e.pressed = true; Input.parse_input_event(e); await espera(.15); e = InputEventAction.new(); e.action = acao; Input.parse_input_event(e); await espera(.1)

func truques() -> void:                ## regras de armario, isca e sal, sozinho
	jogo.solo(false); await espera(.3); var f := jogo.fase; var p := jogo.minha(); var a := f.armarios[0]
	for e in jogo.pecas.slice(1): e.preso = 999
	var e1 := jogo.pecas[1]; var longe: Vector2i = f.armarios.back().cel
	p.poe(a.cel); await aperta("interagir"); confere(jogo.escondido == 0, "nao entrou no armario"); confere(jogo.suspeito == -1 and not p.lanterna, "entrada devia ser secreta")
	var idade := jogo.pista_idade; var pos := p.global_position; Input.action_press("frente"); await espera(.5); Input.action_release("frente")
	confere(p.global_position == pos, "andou dentro do armario"); confere(jogo.pista_idade > idade + .3, "os espectros sentem quem esta no armario"); confere(jogo.rastro(e1) == null, "faro acha quem esta no armario")
	e1.poe(a.cel); e1.preso = 0; e1.dono = 99; await espera(.4); confere(jogo.vidas == 3 and jogo.rodando, "pego atraves da porta"); e1.preso = 999; e1.dono = 0
	await aperta("interagir"); confere(jogo.escondido == -1, "nao saiu do armario"); confere(jogo.vidas == 3, "espectro preso pegou"); await aperta("interagir"); confere(jogo.escondido == -1, "armario devia estar emperrado")
	e1.poe(longe); a = f.armarios[1]; p.poe(a.cel); jogo.age(p, "armario"); confere(jogo.escondido == 1, "segundo armario"); jogo.ar = .2; await espera(.5); confere(jogo.escondido == -1, "ficou sem ar e nao saiu")
	# revista: vazio prende por um instante, cheio pega
	a = f.armarios[2]; var o := f.armarios[3]; e1.poe(o.cel); e1.preso = 0; e1.dono = 99; jogo.age(e1, "armario"); confere(e1.preso > 1 and e1.motivo == "busca" and jogo.vidas == 3, "revista em armario vazio")
	p.poe(a.cel); jogo.age(p, "armario"); e1.poe(a.cel); e1.preso = 0; jogo.age(e1, "armario"); confere(jogo.vidas == 2 and jogo.escondido == -1, "revista em armario cheio nao pegou"); await espera(3); confere(jogo.rodando and jogo.escondido == -1, "nao renasceu")
	for e in jogo.pecas.slice(1): e.preso = 999
	# visto entrando
	a = f.armarios[4]; var d := jogo.lab.vizinhos(a.cel)[0]; var u: Vector2i = a.cel - d; p.poe(a.cel); e1.poe(d, atan2(-u.x, -u.y)); e1.dono = 99; e1.preso = 0; e1.global_position -= Vector3(u.x, 0, u.y) * .4; jogo.age(p, "armario"); confere(jogo.suspeito == 4, "espectro ao lado nao viu entrar"); jogo.sai_armario.rpc()
	f.armarios[4].resta = 0; e1.yaw += PI; jogo.lab.aberto[d] = true; e1.poe(longe); jogo.age(p, "armario"); confere(jogo.suspeito == -1 and jogo.escondido == 4, "espectro longe viu entrar"); jogo.sai_armario.rpc(); e1.preso = 999
	# isca: engana a pista e o faro; pisada, acaba
	p.poe(Labirinto.NASCE); var q := jogo.lab.vizinhos(Labirinto.NASCE)[0] - Labirinto.NASCE; p.yaw = atan2(-q.x, -q.y); jogo.bolsa = [1, 1]; p.lanterna = true; await aperta("isca")
	confere(jogo.isca_tempo > 0 and jogo.bolsa[0] == 0 and jogo.isca_cel != Labirinto.NASCE and f.isca != null, "isca nao saiu"); confere(jogo.pista == jogo.isca_cel, "robos nao seguem a isca"); confere(jogo.rastro(e1) == Labirinto.mundo(jogo.isca_cel), "faro nao segue a isca")
	await aperta("isca"); confere(jogo.bolsa[0] == 0, "isca sem ter"); e1.poe(jogo.isca_cel); e1.preso = 0; await espera(.2); confere(jogo.isca_tempo <= 0 and f.isca == null, "isca nao foi pisada"); e1.preso = 999
	# sal: prende uma vez, e quem esta preso nao pega
	await aperta("sal"); var c := Labirinto.celula(p.global_position); confere(f.sais.has(c) and jogo.bolsa[1] == 0, "sal nao caiu"); var v := jogo.vidas; e1.poe(c); e1.preso = 0; await espera(.3)
	confere(e1.preso > 2 and e1.motivo == "sal" and not f.sais.has(c), "sal nao prendeu"); confere(jogo.vidas == v and jogo.rodando, "preso no sal pegou o fugitivo")
	e1.preso = 0; await espera(.2); confere(jogo.vidas == v - 1, "solto do sal, tinha que pegar"); await espera(3)
	for e in jogo.pecas.slice(1): e.preso = 999
	jogo.bolsa = [0, 0]; p.poe(f.itens[0].cel); await espera(.2); p.poe(f.itens[1].cel); await espera(.2); confere(jogo.bolsa == [1, 1] and not f.itens[0].no.visible, "itens nao entraram no bolso: %s" % [jogo.bolsa])
	jogo.bolsa = [2, 2]; p.poe(f.itens[2].cel); await espera(.2); confere(f.itens[2].no.visible and jogo.bolsa == [2, 2], "bolso passou do limite")
	jogo.age(e1, "isca"); jogo.age(e1, "sal"); confere(jogo.bolsa == [2, 2], "espectro usou item")
func fotos_truques() -> void:          ## <pasta>: armario, fresta, itens, isca, sal e mapa
	seed(4); jogo.solo(false); jogo._limpa(); jogo.em_partida = true; jogo.comeca(4, [1, 0, 0, 0, 0]); await espera(.6); await foto("1_inicio"); var p := jogo.minha(); var f := jogo.fase
	for e in jogo.pecas.slice(1): e.preso = 999
	var a := f.armarios[0]; var olha := atan2(-a.dir.x, -a.dir.y); p.poe(a.cel, olha, Vector3(a.dir.x, 0, a.dir.y) * -1.0); await espera(.5); await foto("2_armario")
	p.poe(a.cel, olha); f.bate_porta(0); await espera(.25); await foto("3_porta"); jogo.age(p, "armario"); var e1 := jogo.pecas[1]; e1.poe(a.cel, atan2(a.dir.x, a.dir.y) + PI, Vector3(a.dir.x, 0, a.dir.y) * -.9); e1.preso = 999; await espera(1.0); await foto("4_fresta"); jogo.sai_armario.rpc()
	e1.poe(Vector2i(9, 9)); e1.preso = 999
	for k in 2:
		var c: Vector2i = f.itens[k].cel; var v := jogo.lab.vizinhos(c)[0]; var d := c - v; p.poe(c, atan2(-d.x, -d.y), Vector3(d.x, 0, d.y) * -1.4); p.pitch = -.6; await espera(.5); await foto("5_item%d" % k)
	var c := Labirinto.NASCE; var q := jogo.lab.vizinhos(c)[0] - c; p.poe(c, atan2(-q.x, -q.y)); jogo.bolsa = [2, 2]; jogo.joga_sal.rpc(c + q); jogo.joga_isca.rpc(p.global_position + Vector3.UP, c + q); p.pitch = -.35; await espera(1.2); await foto("6_sal_isca")
	Input.action_press("mapa"); await espera(.3); await foto("7_mapa"); Input.action_release("mapa")
	jogo._limpa(); jogo.em_partida = true; jogo.comeca(4, [0, 1, 0, 0, 0]); p = jogo.minha(); f = jogo.fase; a = f.armarios[0]; jogo.pecas[0].preso = 999; p.poe(a.cel, olha, Vector3(a.dir.x, 0, a.dir.y) * -.4); p.preso = 0; await espera(.6); await foto("8_espectro_armario")
	jogo.vazio.rpc(1, 0); await espera(.25); await foto("9_vazio")

func anfitriao() -> void:
	jogo.ui._apelido = "Ana"; jogo.cria_sala()
	var t := 0.0
	while jogo.jogadores.size() < 3 and t < 20: await espera(.2); t += .2
	confere(jogo.jogadores.size() == 3, "clientes nao entraram: %s" % jogo.jogadores)
	jogo.inicia(); jogo.pecas[3].preso = 1.0; await espera(6)
	confere(jogo.pecas[1].dono != 0 and jogo.pecas[2].dono != 0, "donos errados")
	confere(jogo.pecas[1].global_position.distance_to(Labirinto.mundo(Vector2i(9, 8))) > 1, "servidor nao ve o cliente andar")
	jogo.pecas[0].poe(jogo.fase.brasas[5]); await espera(.6); confere(jogo.fase.comida.has(5), "brasa nao foi comida")
	jogo.pecas[0].poe(Vector2i(1, 3)); await espera(.5); confere(jogo.medo > 0, "candeia nao ativou")
	await espera(.5); jogo._termina(true, "fim de teste"); await espera(1.0)
	confere(jogo.fila[0] != 1, "fugitivo nao mudou"); jogo.inicia(); await espera(5)
	confere(jogo.pecas[0].dono != 1, "segunda rodada com o mesmo fugitivo"); confere(jogo.escondido == 2 and not jogo.pecas[0].modelo.visible, "servidor nao viu Bia se esconder")
	confere(jogo.pecas[0].global_position.distance_to(jogo.fase.dentro(2)) < .1, "Bia fora do armario no servidor"); await espera(3)
	confere(jogo.escondido == -1 and jogo.isca_tempo > 0 and jogo.fase.sais.size() == 1, "servidor nao viu Bia sair e usar os itens: %s" % [[jogo.escondido, jogo.isca_tempo, jogo.fase.sais]])
	confere(jogo.jogadores.size() == 2, "saida nao registrada"); await espera(1.5)

func cliente() -> void:
	jogo.ui._apelido = a[1]; await espera(1.5 if a[1] == "Bia" else 3.0); jogo.entra_sala("127.0.0.1"); var t := 0.0
	while not jogo.rodando and t < 20: await espera(.1); t += .1
	confere(jogo.rodando, "partida nao comecou"); if not jogo.rodando: return
	confere(jogo.minha() != null and not jogo.minha().fugitivo(), "papel errado"); var p := jogo.minha()
	await espera(4.2); var n := p.global_position; Input.action_press("correr"); Input.action_press("frente"); await espera(1.2); Input.action_release("frente"); Input.action_release("correr")
	confere(p.global_position.distance_to(n) > .5, "cliente nao andou")
	var bots := jogo.pecas[3].global_position; await espera(1.6)
	confere(jogo.fase.comida.has(5), "cliente nao viu a brasa sumir"); confere(jogo.pecas[3].global_position != bots, "robo parado no cliente"); confere(jogo.medo > 0 or jogo.fase.no_poder.any(func(x: Node3D) -> bool: return not x.visible), "cliente nao viu a candeia")
	t = 0
	while jogo.rodando and t < 5: await espera(.1); t += .1
	while not jogo.rodando and t < 12: await espera(.1); t += .1
	confere(jogo.rodando, "segunda rodada nao comecou no cliente")
	if a[1] == "Bia": confere(jogo.minha().fugitivo(), "Bia deveria fugir agora"); await _bia()
	else: await espera(4.5); confere(jogo.escondido == 2 and not jogo.pecas[0].modelo.visible, "Caio ve quem esta no armario"); await espera(1); jogo.sai(); await espera(.5); confere(jogo.pecas.is_empty(), "saida nao limpou")

func _bia() -> void:
	var p := jogo.minha(); await espera(1); p.poe(jogo.fase.armarios[2].cel); await espera(.6); await aperta("interagir"); await espera(.5)
	confere(jogo.escondido == 2 and p.global_position.distance_to(jogo.fase.dentro(2)) < .1, "Bia nao entrou no armario"); await espera(3.6)
	await aperta("interagir"); await espera(.4); confere(jogo.escondido == -1, "Bia nao saiu"); await aperta("isca"); await aperta("sal"); await espera(.3)
	confere(jogo.bolsa == [0, 0] and jogo.isca_tempo > 0 and jogo.fase.sais.size() == 1, "itens de Bia nao funcionaram: %s" % [jogo.bolsa]); await espera(2)

func foto(n: String) -> void:
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg(a[1] + "/" + n + ".jpg", .85)
func fotos() -> void:
	await espera(1.5); await foto("1_menu"); seed(4); jogo.solo(false); jogo._limpa(); jogo.em_partida = true; jogo.comeca(4, [1, 0, 0, 0, 0]); await espera(1.0); await foto("2_inicio")
	var p := jogo.minha(); var n := p.global_position; Input.action_press("frente"); await espera(1.2); Input.action_release("frente"); confere(p.global_position.distance_to(n) > 2, "jogador nao andou"); await foto("3_corredor")
	for i in range(1, 5): jogo.pecas[i].preso = 99
	var o := p.global_position; var c := Labirinto.celula(o); var d := Vector2i.ZERO
	for q in Labirinto.DIRS:
		if jogo.lab.aberto.has(c + q) and jogo.lab.aberto.has(c + q * 2): d = q
	p.poe(c, atan2(-d.x, -d.y)); jogo.pecas[1].poe(c + d, atan2(d.x, d.y)); jogo.pecas[1].preso = 99; await espera(.35); await foto("4_espectro")
	Input.action_press("mapa"); await espera(.2); await foto("5_mapa"); Input.action_release("mapa")
	jogo.poder(0); await espera(.4); await foto("6_medo"); jogo.medo = 0; jogo.pecas[1].poe(c + d, atan2(d.x, d.y)); jogo.pecas[1].global_position = p.global_position + Vector3(d.x, 0, d.y) * 1.1; await espera(.5); await foto("7_susto"); await espera(3)
	jogo.abre(); p.poe(Vector2i(9, 1), 0); await espera(2.9); await foto("8_portao")
	jogo.comeca(4, [0, 1, 0, 0, 0]); p = jogo.minha(); p.poe(c, atan2(-d.x, -d.y)); jogo.pecas[0].poe(c + d, .6); jogo.pecas[0].preso = 99; p.preso = 99; jogo.rodando = false; await espera(.6); await foto("9_visao_espectro")
	jogo.rodando = true; jogo._termina(false, "O fugitivo escapou pelo portão."); await espera(.4); await foto("a_fim"); jogo.ui._ajustes(jogo.ui.menu); await espera(.3); await foto("b_ajustes")
	jogo.sai(); await espera(.3); jogo.cria_sala(); jogo.jogadores[7] = "Bia"; jogo.placar[7] = 35; jogo.ui.sala(); await espera(.3); await foto("c_sala"); jogo.sai(); await espera(.3); jogo.solo(false); await espera(.5)
	var t := Time.get_ticks_usec(); var q0 := Engine.get_frames_drawn(); await espera(3); print("FPS sem trava: %.0f" % ((Engine.get_frames_drawn() - q0) / ((Time.get_ticks_usec() - t) / 1e6)), "  resolucao ", get_viewport().get_visible_rect().size)

func equilibrio() -> void:             ## <semente> <espectros> <pressao 0|1>: taxa de fuga. 1 = os espectros sempre sabem onde ele esta; 2 = tambem investem e saem juntos da cripta, como gente
	Engine.time_scale = 36; Engine.physics_ticks_per_second = 540; Engine.max_physics_steps_per_frame = 64; seed(int(a[1])); var ini := Time.get_ticks_msec(); var fugas := 0; var n := 0; var soma := 0.0; var luzes := 0
	var donos := []; donos.resize(int(a[2]) + 1); donos.fill(0)
	while Time.get_ticks_msec() - ini < 38000:
		jogo.multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new(); jogo.fila.clear(); jogo.em_partida = true; jogo.comeca(int(a[1]) * 100 + n, donos); var t := 0.0
		while jogo.em_partida and t < 600:
			await get_tree().physics_frame
			if a[3] == "2": _como_gente(t)
			t += .8 / 12
			if a[3] != "0" and jogo.escondido < 0 and jogo.isca_tempo <= 0: jogo.pista = jogo.lab.mais_perto(jogo.pecas[0].cel); jogo.pista_idade = 0; jogo.tempo = 10
			if Time.get_ticks_msec() - ini > 45000: break
		if jogo.em_partida: break
		n += 1; fugas += int(jogo.vidas > 0); soma += t; luzes += jogo.fase.no_poder.filter(func(x: Node3D) -> bool: return not x.visible).size()
	print("EQ %d %d %d %.0f %d" % [fugas, n, int(a[2]), soma, luzes])

func _como_gente(t: float) -> void:
	for p: Peca in jogo.pecas.slice(1):
		if p.preso > 6: p.preso = 4
		if fmod(t, 7.0) < .07 and jogo.rodando and p.preso <= 0 and jogo.medo <= 0: p.investida = .8

func cheia() -> void:                  ## anfitriao de uma sala com 7 pessoas (rode junto com 7 "convidado": um tem que sobrar)
	jogo.ui._apelido = "Ana"; jogo.cria_sala(); var t := 0.0
	while jogo.jogadores.size() < 7 and t < 20: await espera(.2); t += .2
	await espera(2); confere(jogo.jogadores.size() == 7, "sala com %d pessoas" % jogo.jogadores.size())
	for rodada in 2:
		jogo.inicia(); var sai_de := jogo.pecas.map(func(p: Peca) -> Vector3: return p.global_position); await espera(6.5); _sala_cheia()
		for i in range(1, 7): confere(jogo.pecas[i].dono == 1 or jogo.pecas[i].global_position.distance_to(sai_de[i]) > 1.5, "espectro %d parado no servidor" % i)
		jogo.pecas[0].poe(jogo.fase.poderes[11]); await espera(.6); confere(rodada == 1 or jogo.medo > 0, "ultima candeia nao ativou")
		jogo._termina(true, "fim de teste"); await espera(1.5)
	await espera(1)
func convidado() -> void:
	jogo.ui._apelido = a[1]; await espera(1.5 + float(a[1]) * .15); jogo.entra_sala("127.0.0.1"); var t := 0.0; var papeis := []
	while not jogo.rodando and t < 14: await espera(.1); t += .1
	if not jogo.rodando: print("SOBROU"); return
	for rodada in 2:
		while not jogo.rodando and t < 25: await espera(.1); t += .1
		_sala_cheia(); papeis.append(jogo.minha().idx); await espera(4.3); Input.action_press("frente"); Input.action_press("correr"); await espera(1.6); Input.action_release("frente"); Input.action_release("correr")
		while jogo.rodando and t < 60: await espera(.1); t += .1
	confere(papeis[0] != papeis[1], "papel nao mudou: %s" % [papeis])
func _sala_cheia() -> void:
	confere(jogo.pecas.size() == 7, "%d pecas" % jogo.pecas.size()); confere(jogo.fase.no_poder.size() == 12, "%d candeias" % jogo.fase.no_poder.size()); var donos := {}
	for p in jogo.pecas: donos[p.dono] = true
	confere(donos.size() == 7 and not donos.has(0), "donos repetidos: %s" % donos)
func fotos7() -> void:                 ## sala cheia: lista, candeias, mapa e as cores dos espectros
	await espera(1); jogo.jogadores = {1: "Ana", 2: "Bia", 3: "Caio", 4: "Duda", 5: "Edu", 6: "Fabi", 7: "Gil"}; jogo.ui.sala(); await espera(.4); await foto("1_sala7")
	jogo._limpa(); jogo.em_partida = true; jogo.comeca(4, [1, 0, 0, 0, 0, 0, 0]); var p := jogo.minha(); await espera(.4)
	Input.action_press("mapa"); await espera(.3); await foto("2_mapa12"); Input.action_release("mapa")
	for e in jogo.pecas.slice(1): e.preso = 99
	for i in 2:                         # grupos de 3 na maior reta a frente do fugitivo
		jogo.rodando = false; p.poe(Vector2i(9, 9), 0); p.global_position = Vector3(27, 0, 30.5)
		for k in 6: jogo.pecas[k + 1].global_position = Vector3(25.3 + (k % 3) * 1.7, 0, 26.0) if k / 3 == i else Vector3(0, 0, -50); jogo.pecas[k + 1].yaw = PI; jogo.pecas[k + 1].rotation.y = PI
		await espera(.5); await foto("3_cores%d" % i)
	var c := Fase.candeias(6)[4]; var v := jogo.lab.vizinhos(c)[0]; p.poe(v, atan2(-(c - v).x, -(c - v).y)); await espera(.5); await foto("4_candeia"); jogo.rodando = true

func dedicado() -> void:               ## <0|1|2|intruso|depois>: clientes de um servidor aberto a parte com "-- --servidor"
	var t := 0.0; jogo.ui._apelido = a[1]
	if a[1] == "depois":               # a sala esvaziou: tem que estar zerada, e ele vira o lider
		await espera(37); jogo.entra_sala("localhost"); await espera(2)
		confere(jogo.jogadores.size() == 1 and jogo.manda() and jogo.pecas.is_empty() and not jogo.em_partida, "sala nao zerou: %s" % jogo.jogadores)
		jogo.nova_rodada(); await espera(2); confere(jogo.rodando and jogo.minha().fugitivo(), "nao comecou sozinho"); jogo.sai(); await espera(.5); return
	if a[1] == "intruso":              # versao antiga: recebe o aviso; e quem nao se apresenta cai em 8 s
		for k in multiplayer.connected_to_server.get_connections(): multiplayer.connected_to_server.disconnect(k.callable)
		await espera(2); var p := ENetMultiplayerPeer.new(); p.create_client("127.0.0.1", Jogo.PORTA); multiplayer.multiplayer_peer = p
		await espera(1); jogo.entra.rpc_id(1, "velho", 1); await espera(1); confere(jogo.ui._msg.contains("versão"), "versao antiga nao foi avisada: '%s'" % jogo.ui._msg)
		await espera(1); p = ENetMultiplayerPeer.new(); p.create_client("127.0.0.1", Jogo.PORTA); multiplayer.multiplayer_peer = p; jogo.ui._msg = ""
		await espera(6); confere(jogo.ui._msg == "", "caiu cedo demais"); await espera(5); confere(jogo.ui._msg != "", "mudo continuou na vaga"); return
	var n := int(a[1]); await espera(1.0 + n); jogo.entra_sala("127.0.0.1:24565")
	while jogo.jogadores.size() < 3 and t < 10: await espera(.1); t += .1
	await espera(3); confere(jogo.jogadores.size() == 3 and not jogo.jogadores.has(1), "sala errada: %s" % jogo.jogadores); confere(jogo.manda() == (n == 0), "lider errado")
	if n == 1: jogo.pede_rodada.rpc_id(1)      # quem nao e lider nao pode comecar
	await espera(1.5); confere(not jogo.rodando, "comecou sem o lider")
	if n == 0: await espera(1); confere(not jogo.rodando, "comecou sem o lider"); jogo.nova_rodada()
	t = 0; while not jogo.rodando and t < 5: await espera(.1); t += .1
	confere(jogo.rodando and jogo.minha() != null and jogo.minha().fugitivo() == (n == 0), "papel errado")
	await espera(1); var eu := jogo.minha(); var de := eu.global_position; var c := jogo.fase.comida.size()
	if n == 0: eu.poe(jogo.fase.brasas[5])
	else: await espera(3.4); Input.action_press("frente"); Input.action_press("correr"); await espera(1); Input.action_release("frente"); Input.action_release("correr"); confere(eu.global_position.distance_to(de) > 1, "nao andou")
	await espera(1); confere(jogo.fase.comida.size() > c, "servidor nao contou a brasa")
	if n == 0: await espera(5); jogo.sai(); await espera(.5); return   # lider e fugitivo saem no meio da partida
	t = 0; while jogo.rodando and t < 12: await espera(.1); t += .1
	await espera(1); confere(not jogo.em_partida and jogo.jogadores.size() == 2, "partida nao acabou: em partida %s, rodando %s, tempo %.1f, vidas %d, na sala %s" % [jogo.em_partida, jogo.rodando, jogo.tempo, jogo.vidas, jogo.jogadores]); confere(jogo.manda() == (n == 1), "lideranca nao passou")
	var botoes := jogo.ui._painel.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Próxima rodada" and not b.is_queued_for_deletion())
	confere(botoes.size() == int(n == 1), "botao de proxima rodada: %d" % botoes.size())
	if n == 1: await espera(.7); botoes[0].pressed.emit()      # da tempo do outro cliente conferir o fim da rodada
	await espera(2.7); confere(jogo.rodando and jogo.pecas.size() == 5, "segunda rodada nao comecou"); var robo := jogo.pecas[2].global_position
	await espera(9); confere(jogo.pecas[2].dono == 0 and jogo.pecas[2].global_position.distance_to(robo) > 1, "robo do servidor parado"); jogo.sai(); await espera(.5)
