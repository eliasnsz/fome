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
		for p in [Vector2i(1, 3), Vector2i(17, 3), Vector2i(1, 15), Vector2i(17, 15)]: confere(d.has(p), "mapa %d sem candeia %s" % [s, p])
		for c: Vector2i in l.aberto:
			if l.vizinhos(c).size() < 2: becos += 1
			confere(l.aberto.has(Vector2i(18 - c.x, c.y)), "mapa %d assimetrico" % s)
		confere(becos == 0, "mapa %d com %d becos" % [s, becos])
		confere(Labirinto.new(s).aberto == l.aberto, "mapa %d nao se repete" % s)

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
	confere(jogo.pecas[0].dono != 1, "segunda rodada com o mesmo fugitivo"); await espera(3)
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
	if a[1] == "Bia": confere(jogo.minha().fugitivo(), "Bia deveria fugir agora"); await espera(9)
	else: await espera(5.5); jogo.sai(); await espera(.5); confere(jogo.pecas.is_empty(), "saida nao limpou")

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
