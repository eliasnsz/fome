class_name Interface
extends CanvasLayer
## Menu, sala, HUD, mapa e fim de rodada.

const OSSO := Color("d8cdb2")
const BRASA := Color("ff6a21")
const CINZA := Color("8d877b")
const SALVO := "user://ajustes.cfg"

var jogo: Jogo
var pausado := false
var sensibilidade := 1.0
var volume := .8
var alta := true
var perigo := 0.0
var pulso := 0.0
var _apelido := ""
var _ip := ""
var _fonte: Font
var _forte: FontVariation
var _tela: ColorRect
var _hud: Control
var _painel: MarginContainer
var _recado: Label
var _msg := ""
var _t_recado: Tween

func _ready() -> void:
	var c := ConfigFile.new()
	if c.load(SALVO) == OK:
		sensibilidade = c.get_value("a", "sens", 1.0); volume = c.get_value("a", "vol", .8); alta = c.get_value("a", "alta", true); _apelido = c.get_value("a", "nome", ""); _ip = c.get_value("a", "ip", "")
	_fonte = load("res://assets/fontes/Inter.woff2"); _forte = FontVariation.new(); _forte.base_font = _fonte
	_forte.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 800}
	_tela = ColorRect.new(); _tela.material = ShaderMaterial.new(); _tela.material.shader = load("res://scripts/tela.gdshader"); _cheio(_tela)
	_hud = Control.new(); _cheio(_hud); _hud.draw.connect(_desenha)
	_recado = _rotulo("", 34, OSSO, true); _recado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; add_child(_recado)
	_recado.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); _recado.anchor_left = 0; _recado.anchor_right = 1; _recado.offset_left = 0; _recado.offset_right = 0; _recado.offset_top = 170; _recado.modulate.a = 0
	_painel = MarginContainer.new(); add_child(_painel); _painel.set_anchors_preset(Control.PRESET_FULL_RECT)
	for l in ["left", "right"]: _painel.add_theme_constant_override("margin_" + l, 120)
	for l in ["top", "bottom"]: _painel.add_theme_constant_override("margin_" + l, 80)
	_painel.theme = _tema(); _aplica(); menu()

func _cheio(c: Control) -> void:
	add_child(c); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _aplica() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, .0001))); jogo.qualidade(alta)
func _salva() -> void:
	var c := ConfigFile.new()
	for k in [["sens", sensibilidade], ["vol", volume], ["alta", alta], ["nome", _apelido], ["ip", _ip]]: c.set_value("a", k[0], k[1])
	c.save(SALVO)
func nome() -> String: return _apelido if _apelido.strip_edges() else "Jogador"

func _caixa(cor: Color, borda := Color.TRANSPARENT, esq := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = cor; s.border_color = borda; s.border_width_left = esq; s.content_margin_left = 18; s.content_margin_right = 18; s.content_margin_top = 11; s.content_margin_bottom = 11; return s

func _tema() -> Theme:
	var t := Theme.new(); t.default_font = _fonte; t.default_font_size = 21
	t.set_stylebox("normal", "Button", _caixa(Color(0, 0, 0, .45), Color(OSSO, .25), 3)); t.set_stylebox("hover", "Button", _caixa(Color(.20, .07, .02, .8), BRASA, 3))
	t.set_stylebox("pressed", "Button", _caixa(Color(.35, .12, .03, .9), BRASA, 3)); t.set_stylebox("focus", "Button", _caixa(Color(.20, .07, .02, .5), BRASA, 3)); t.set_stylebox("disabled", "Button", _caixa(Color(0, 0, 0, .3)))
	for k in ["font_color", "font_focus_color"]: t.set_color(k, "Button", OSSO)
	for k in ["font_hover_color", "font_pressed_color"]: t.set_color(k, "Button", Color.WHITE)
	t.set_stylebox("normal", "LineEdit", _caixa(Color(0, 0, 0, .6), Color(OSSO, .25), 1)); t.set_stylebox("focus", "LineEdit", _caixa(Color(0, 0, 0, .1), BRASA, 3)); t.set_color("font_color", "LineEdit", Color.WHITE)
	t.set_color("font_color", "Label", OSSO); return t

func _rotulo(txt: String, tam: int, cor := OSSO, forte := false) -> Label:
	var l := Label.new(); l.text = txt; l.add_theme_font_override("font", _forte if forte else _fonte); l.add_theme_font_size_override("font_size", tam); l.add_theme_color_override("font_color", cor); return l
func _botao(p: Control, txt: String, f: Callable, foco := false) -> Button:
	var b := Button.new(); b.text = txt; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size.x = 400; b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(func() -> void: Som.toca(self, "clique", -4); f.call()); p.add_child(b)
	if foco: b.grab_focus.call_deferred()
	return b
func _campo(p: Control, dica: String, valor: String, f: Callable) -> LineEdit:
	var e := LineEdit.new(); e.placeholder_text = dica; e.text = valor; e.custom_minimum_size.x = 400; e.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; e.text_changed.connect(f); p.add_child(e); return e
func _deslize(p: Control, txt: String, v: float, a: float, b: float, f: Callable) -> void:
	p.add_child(_rotulo(txt, 17, CINZA)); var s := HSlider.new(); s.min_value = a; s.max_value = b; s.step = .05; s.value = v; s.custom_minimum_size = Vector2(400, 24); s.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; s.value_changed.connect(f); p.add_child(s)

func _coluna(fundo := false) -> VBoxContainer:
	for c in _painel.get_children(): c.queue_free()
	var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", 10); _painel.add_child(v); _painel.visible = true; _hud.visible = false
	_tela.material.set_shader_parameter("preto", .72 if fundo else 0.0); return v
func _vao(p: Control, h: int) -> void: var c := Control.new(); c.custom_minimum_size.y = h; p.add_child(c)

func menu(msg := "") -> void:
	pausado = false; _recado.modulate.a = 0; var v := _coluna(); _msg = msg
	v.add_child(_rotulo("FOME", 150, OSSO, true)); v.add_child(_rotulo("Junte as brasas. Abra o portão. Não seja pego.", 22, CINZA)); _vao(v, 22)
	if msg: v.add_child(_rotulo(msg, 19, BRASA)); _vao(v, 6)
	_campo(v, "Seu nome", _apelido, func(t: String) -> void: _apelido = t.substr(0, 16)).max_length = 16
	_botao(v, "Fugir sozinho", func() -> void: _salva(); jogo.solo(false), true)
	_botao(v, "Caçar sozinho", func() -> void: _salva(); jogo.solo(true))
	_botao(v, "Criar sala para amigos", func() -> void: _salva(); jogo.cria_sala())
	_botao(v, "Entrar em uma sala", _entrar); _botao(v, "Ajustes", func() -> void: _ajustes(menu)); _botao(v, "Sair", func() -> void: get_tree().quit())

func _nada() -> void: pass
func aviso(t: String) -> void: menu(t)

func _entrar() -> void:
	var v := _coluna(true); v.add_child(_rotulo("Entrar em uma sala", 48, OSSO, true)); v.add_child(_rotulo("Digite o endereço de quem criou a sala ou do servidor de vocês.", 20, CINZA)); _vao(v, 14)
	var e := _campo(v, "Ex.: 192.168.0.12", _ip, func(t: String) -> void: _ip = t); e.grab_focus.call_deferred()
	var ir := func() -> void: _salva(); jogo.entra_sala(_ip)
	e.text_submitted.connect(func(_t: String) -> void: ir.call()); _botao(v, "Entrar", ir); _botao(v, "Voltar", menu)

func conectando() -> void:
	var v := _coluna(true); v.add_child(_rotulo("Conectando…", 48, OSSO, true)); _botao(v, "Cancelar", func() -> void: jogo.sai())

func _enderecos() -> String:
	var r: Array[String] = []
	for ip in IP.get_local_addresses():
		if ip.count(".") == 3 and not ip.begins_with("127.") and not ip.begins_with("169.254."): r.append(ip)
	return "   ou   ".join(r)

func sala(esperando := false) -> void:
	var v := _coluna(true); v.add_child(_rotulo("Sala", 60, OSSO, true)); var host := jogo.multiplayer.is_server()
	if host: v.add_child(_rotulo("Endereço para os amigos:  " + _enderecos(), 21, BRASA))
	_vao(v, 10)
	for id in jogo.jogadores: v.add_child(_rotulo("%s%s     %d pts" % [jogo.jogadores[id], "  (anfitrião)" if id == 1 else ("  (líder)" if id == jogo.lider else ""), jogo.placar.get(id, 0)], 25))
	_vao(v, 10); v.add_child(_rotulo("%d de %d jogadores. Com menos de %d, espectros automáticos completam a rodada. A cada rodada outra pessoa foge." % [jogo.jogadores.size(), Jogo.MAX_JOGADORES, Jogo.MIN_PECAS], 18, CINZA)); _vao(v, 10)
	if jogo.manda() and not esperando: _botao(v, "Começar rodada", jogo.nova_rodada, true)
	else: v.add_child(_rotulo("Há uma rodada em andamento. Você entra na próxima." if esperando else "Esperando %s começar…" % jogo.jogadores.get(jogo.lider, "o líder"), 21))
	_botao(v, "Sair da sala", func() -> void: jogo.sai())

func _ajustes(volta: Callable) -> void:
	var v := _coluna(true); v.add_child(_rotulo("Ajustes", 48, OSSO, true)); _vao(v, 10)
	_deslize(v, "Sensibilidade do mouse", sensibilidade, .2, 3, func(x: float) -> void: sensibilidade = x)
	_deslize(v, "Volume", volume, 0, 1, func(x: float) -> void: volume = x; _aplica())
	var b := _botao(v, "", _nada)
	var rot := func() -> void: b.text = "Gráficos: " + ("altos" if alta else "leves")
	rot.call()
	b.pressed.connect(func() -> void: alta = not alta; _aplica(); rot.call())
	_botao(v, "Voltar", func() -> void: _salva(); volta.call())

func partida() -> void:
	pausado = false; _painel.visible = false; _hud.visible = true; clareia(); var eu := jogo.minha()
	if eu and eu.fugitivo(): recado("JUNTE %d BRASAS E FUJA PELO PORTÃO NORTE" % jogo.meta, 4.5)
	else: recado("CACE O FUGITIVO", 4)

func fim(bom: bool, motivo: String) -> void:
	var v := _coluna(true); v.add_child(_rotulo("Vitória" if bom else "Derrota", 90, BRASA if bom else OSSO, true)); v.add_child(_rotulo(motivo, 24)); _recado.modulate.a = 0
	v.add_child(_rotulo("Brasas: %d de %d     Tempo: %d:%02d" % [jogo.fase.comida.size(), jogo.meta, int(jogo.tempo) / 60, int(jogo.tempo) % 60], 20, CINZA)); _vao(v, 14)
	var ids := jogo.placar.keys(); ids.sort_custom(func(a: int, b: int) -> bool: return jogo.placar[a] > jogo.placar[b])
	for id in ids: v.add_child(_rotulo("%s     %d pts" % [jogo.jogadores.get(id, "?"), jogo.placar[id]], 24))
	_vao(v, 14)
	if jogo.manda(): _botao(v, "Jogar de novo" if jogo.jogadores.size() == 1 and jogo.lider == 1 and jogo.fila.is_empty() else "Próxima rodada", jogo.nova_rodada, true)
	else: v.add_child(_rotulo("Esperando %s…" % jogo.jogadores.get(jogo.lider, "o líder"), 21))
	_botao(v, "Voltar ao menu", func() -> void: jogo.sai())

func pausa(sim: bool) -> void:
	if jogo.pecas.is_empty() or not jogo.em_partida: return
	pausado = sim; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if sim else Input.MOUSE_MODE_CAPTURED
	if not sim: _painel.visible = false; _hud.visible = true; clareia(); return
	var v := _coluna(true); v.add_child(_rotulo("Pausa", 60, OSSO, true)); v.add_child(_rotulo("A partida continua rodando.", 20, CINZA)); _vao(v, 12)
	_botao(v, "Continuar", func() -> void: pausa(false), true); _botao(v, "Ajustes", func() -> void: _ajustes(func() -> void: pausa(true))); _botao(v, "Sair da partida", func() -> void: jogo.sai())

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and jogo.em_partida: pausa(not pausado); get_viewport().set_input_as_handled()
	if e is InputEventKey and e.pressed and e.keycode == KEY_F11: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
func _notification(q: int) -> void:
	if q == NOTIFICATION_APPLICATION_FOCUS_OUT and jogo and jogo.em_partida and not pausado and OS.get_environment("FOME_TESTE") == "": pausa(true)

func recado(t: String, dur: float) -> void:
	_recado.text = t
	if _t_recado: _t_recado.kill()
	_recado.modulate.a = 1; _t_recado = create_tween(); _t_recado.tween_interval(dur); _t_recado.tween_property(_recado, "modulate:a", 0.0, .8)
var _t_preto: Tween
func escurece(espera: float, dur: float) -> void:
	if _t_preto: _t_preto.kill()
	_t_preto = create_tween(); _t_preto.tween_interval(espera); _t_preto.tween_property(_tela.material, "shader_parameter/preto", 1.0, dur)
func clareia() -> void:
	if _t_preto: _t_preto.kill()
	_tela.material.set_shader_parameter("preto", 0.0)

func _process(dt: float) -> void:
	pulso = maxf(pulso - dt * 2.6, 0); var m := _tela.material as ShaderMaterial
	m.set_shader_parameter("perigo", perigo); m.set_shader_parameter("pulso", pulso); m.set_shader_parameter("medo", clampf(jogo.medo, 0, 1)); _hud.queue_redraw(); _recado.visible = not Input.is_action_pressed("mapa") and not _painel.visible

# ------------------------------------------------------------------ HUD desenhado
func _texto(p: Vector2, t: String, tam: int, cor: Color, forte := false) -> void:
	var f: Font = _forte if forte else _fonte
	_hud.draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 6, Color(0, 0, 0, .55)); _hud.draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)
func _barra(p: Vector2, larg: float, v: float, cor: Color) -> void:
	_hud.draw_rect(Rect2(p, Vector2(larg, 5)), Color(0, 0, 0, .6)); _hud.draw_rect(Rect2(p, Vector2(larg * clampf(v, 0, 1), 5)), cor)

func _meio(y: float, t: String, tam := 24, cor := OSSO) -> void:
	if t == "": return
	var l := _forte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x; var x := (_hud.size.x - l) / 2
	_hud.draw_rect(Rect2(x - 14, y - tam - 2, l + 28, tam * 1.5), Color(0, 0, 0, .62)); _texto(Vector2(x, y), t, tam, cor, true)

func _fresta(s: Vector2) -> void:      ## a porta do armario vista por dentro: so as frestas deixam ver
	var cor := Color(.012, .010, .009); var a := s.y * .20; var b := s.y * .80; var n := 6; var passo := (b - a) / n
	_hud.draw_rect(Rect2(0, 0, s.x, a), cor); _hud.draw_rect(Rect2(0, b, s.x, s.y - b), cor)
	for k in n: _hud.draw_rect(Rect2(0, a + k * passo + passo * .66, s.x, passo * .34), cor)
	for x in [0.0, s.x * .84]: _hud.draw_rect(Rect2(x, 0, s.x * .16, s.y), cor)

func _acao_perto(eu: Peca) -> String:
	var a := jogo.fase.armario_em(eu.global_position)
	if a < 0 or eu.preso > 0 or not jogo.rodando: return ""
	if not eu.fugitivo(): return "E  revistar" if jogo.medo <= 0 else ""
	var r: float = jogo.fase.armarios[a].resta
	return "E  esconder" if r <= 0 else "Emperrado por %d s" % ceili(r)

func _desenha() -> void:
	if jogo.pecas.is_empty(): return
	var s := _hud.size; var eu := jogo.minha(); if eu == null: return
	var dentro := eu.fugitivo() and jogo.escondido >= 0
	if dentro: _fresta(s)
	else: _meio(s.y * .64, _acao_perto(eu))
	var n := jogo.fase.comida.size(); var x := 48.0; var y := s.y - 52
	_texto(Vector2(x, y), "%d" % mini(n, jogo.meta), 46, BRASA, true); _texto(Vector2(x + 14 + _forte.get_string_size(str(mini(n, jogo.meta)), HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x, y), "de %d brasas" % jogo.meta if not jogo.aberto_portao else "Portão norte aberto", 20, OSSO)
	_barra(Vector2(x, y + 14), 260, float(n) / jogo.meta, BRASA)
	for i in Jogo.VIDAS: _hud.draw_circle(Vector2(x + 8 + i * 26, y - 58), 8, OSSO if i < jogo.vidas else Color(OSSO, .18))
	if eu.fugitivo():
		for k in 2:
			var tem: int = jogo.bolsa[k]; _texto(Vector2(s.x - 300, y - 34 + k * 34), ["Q  isca", "R  sal"][k], 20, OSSO if tem else CINZA)
			for j in Jogo.MAX_ITEM: _hud.draw_circle(Vector2(s.x - 190 + j * 20, y - 41 + k * 34), 6, OSSO if j < tem else Color(OSSO, .18))
		if dentro:
			_meio(s.y - 84, "Ar            E  sair", 20, BRASA if jogo.ar < 4 else OSSO); _barra(Vector2(s.x / 2 - 110, s.y - 60), 220, jogo.ar / Jogo.AR, BRASA if jogo.ar < 4 else OSSO)
		elif eu.folego < .99: _barra(Vector2(s.x / 2 - 110, s.y - 60), 220, eu.folego, CINZA if eu.cansado else OSSO)
	else:
		_texto(Vector2(s.x - 300, y - 34), "Shift  investida" + ("" if eu.recarga <= 0 else "  %d s" % ceili(eu.recarga)), 20, OSSO if eu.recarga <= 0 else CINZA)
		_texto(Vector2(s.x - 300, y), "F  farejar" + ("" if eu.recarga_faro <= 0 else "  %d s" % ceili(eu.recarga_faro)), 20, OSSO if eu.recarga_faro <= 0 else CINZA)
		if eu.preso > 0: _meio(s.y * .6, "Vazio" if eu.motivo == "busca" else ("Preso no sal: %d" if eu.motivo == "sal" else "Liberto em %d") % ceili(eu.preso), 26)
		var onde: Variant = jogo.rastro(eu) if eu.faro > 0 else null
		if eu.faro > 0 and onde == null: _meio(s.y * .4, "Sem rastro", 24, CINZA)
		elif eu.faro > 0:
			var a: Vector3 = onde + Vector3(0, 1.2, 0); var q := jogo.camera.unproject_position(a) if not jogo.camera.is_position_behind(a) else Vector2(s.x / 2, s.y - 130)
			q = q.clamp(Vector2(60, 60), s - Vector2(120, 120)); _hud.draw_arc(q, 20, 0, TAU, 32, Color(BRASA, clampf(eu.faro, 0, 1)), 3); _texto(q + Vector2(30, 8), "%d m" % roundi(a.distance_to(eu.global_position)), 20, OSSO)
	if jogo.medo > 0: _barra(Vector2(s.x / 2 - 160, 120), 320, jogo.medo / Jogo.DURACAO_MEDO, Color(.3, .6, 1))
	if jogo.tempo < 18 and not Input.is_action_pressed("mapa"):
		_texto(Vector2(x, 60), "WASD anda    Shift corre    F lanterna    E esconde    Q isca    R sal    Tab mapa    Esc pausa" if eu.fugitivo() else "WASD anda    Shift investida    F fareja    E revista armário    Tab mapa    Esc pausa", 18, OSSO)
		if eu.fugitivo(): _texto(Vector2(x, 88), "Com a lanterna apagada eles perdem seu rastro. As candeias acesas (pontos amarelos no mapa) deixam você caçá-los.", 18, CINZA)
		if eu.fugitivo(): _texto(Vector2(x, 114), "Armário: some por %d s, se ninguém vir você entrar. Isca: imita seus passos. Sal: prende quem pisar." % Jogo.AR, 18, CINZA)
		else: _texto(Vector2(x, 88), "Ele pode estar em um armário (azul no mapa). Passos podem ser uma isca. O círculo de sal prende você.", 18, CINZA)
	if Input.is_action_pressed("mapa"): _mapa(s, eu)

func _legenda(p: Vector2) -> void:
	for l in [["candeia", Color(1, .75, .3)], ["armário", Color(.42, .62, .85)], ["isca", Color(.55, 1, .75)], ["sal", Color(.95, .95, .92)]]:
		_hud.draw_circle(p + Vector2(8, -6), 6, l[1]); _texto(p + Vector2(22, 0), l[0], 18, CINZA); p.x += 130

func _mapa(s: Vector2, eu: Peca) -> void:
	var u := s.y * .74 / Labirinto.H; var o := (s - Vector2(Labirinto.W, Labirinto.H) * u) / 2
	_hud.draw_rect(Rect2(o - Vector2(20, 20), Vector2(Labirinto.W, Labirinto.H) * u + Vector2(40, 40)), Color(.02, .018, .015, .93))
	for c: Vector2i in jogo.lab.aberto: _hud.draw_rect(Rect2(o + Vector2(c) * u, Vector2(u, u)), Color(.24, .07, .05) if jogo.lab.na_cripta(c) else Color(.20, .19, .17))
	for i in jogo.fase.brasas.size():
		if not jogo.fase.comida.has(i): _hud.draw_circle(o + (Vector2(jogo.fase.brasas[i]) + Vector2(.5, .5)) * u, 3, BRASA)
	for i in jogo.fase.no_poder.size():
		if jogo.fase.no_poder[i].visible: _hud.draw_circle(o + (Vector2(jogo.fase.poderes[i]) + Vector2(.5, .5)) * u, 8, Color(1, .75, .3))
	for a in jogo.fase.armarios:         # armarios: encostados na parede em que estao
		var c := o + (Vector2(a.cel) + Vector2(.5, .5) + Vector2(a.dir) * .33) * u; var t := (Vector2(.24, .62) if a.dir.x else Vector2(.62, .24)) * u
		_hud.draw_rect(Rect2(c - t / 2, t), Color(.42, .62, .85, 1.0 if a.resta <= 0 else .35))
	if eu.fugitivo():                    # so ele sabe onde estao os itens e o sal
		for t in jogo.fase.itens:
			if t.no.visible: _hud.draw_circle(o + (Vector2(t.cel) + Vector2(.5, .5)) * u, 6, Color(.55, 1, .75) if t.tipo == 0 else Color(.95, .95, .92))
		for c: Vector2i in jogo.fase.sais: _hud.draw_arc(o + (Vector2(c) + Vector2(.5, .5)) * u, u * .33, 0, TAU, 24, Color(.95, .95, .92), 2)
		_legenda(o + Vector2(0, Labirinto.H * u + 46))
	_hud.draw_rect(Rect2(o + Vector2(Labirinto.SAIDA) * u, Vector2(u, u)), Color(.45, .65, 1, 1.0 if jogo.aberto_portao else .35))
	var p := o + (Vector2(eu.global_position.x, eu.global_position.z) / Labirinto.TAM + Vector2(.5, .5)) * u; var d := Vector2(-sin(eu.yaw), -cos(eu.yaw)); var l := d.orthogonal()
	_hud.draw_colored_polygon(PackedVector2Array([p + d * 14, p - d * 9 + l * 9, p - d * 9 - l * 9]), Color.WHITE)
