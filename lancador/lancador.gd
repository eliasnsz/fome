extends Control
## Procura a versao publicada do FOME, baixa se for diferente da que esta na pasta, e abre o jogo.
## E um projeto separado do jogo de proposito: se uma versao do jogo sair quebrada, este continua funcionando e a proxima conserta.
##   --so-atualiza    atualiza e sai, sem abrir o jogo (servidor dedicado). Sai com 0 se ha um jogo pronto para usar
##   --pasta=<dir>    onde fica o jogo (padrao: a pasta do executavel)
##   --origem=<url>   de onde baixar (para testes)

const ARQUIVOS: Array[String] = ["fome.pck", "dados.pck"]     ## codigo, e modelos, texturas e sons. So baixa o que mudou
const ORIGEM := "https://github.com/eliasnsz/fome/releases"
const OSSO := Color("d8cdb2")
const BRASA := Color("ff6a21")
const CINZA := Color("8d877b")
const PARADO := 25.0                   ## segundos sem receber nada ate desistir

var origem := ORIGEM
var pasta := OS.get_executable_path().get_base_dir()
var so_atualiza := false
var resto: PackedStringArray = []      ## argumentos repassados ao jogo
var _texto: Label
var _nota: Label
var _barra: ProgressBar
var _botoes: HBoxContainer

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--so-atualiza": so_atualiza = true
		elif a.begins_with("--pasta="): pasta = a.trim_prefix("--pasta=")
		elif a.begins_with("--origem="): origem = a.trim_prefix("--origem=")
		else: resto.append(a)
	_monta(); atualiza()

func tem_jogo() -> bool: return ARQUIVOS.all(func(a: String) -> bool: return FileAccess.file_exists(pasta.path_join(a)))
func motor() -> String: var v := Engine.get_version_info(); return "%d.%d" % [v.major, v.minor]

func atualiza() -> void:
	_diz("Procurando atualizações…")
	var v := await _versao_publicada()
	if v.is_empty():
		if not tem_jogo(): _para("Não consegui baixar o jogo.", "Confira a internet e tente de novo."); return
		_diz("Não consegui procurar atualizações.", "Abrindo a versão que você já tem."); await _espera(1.6); abre(); return
	if v.motor != motor():
		_para("Saiu uma versão que precisa do pacote completo.", "Baixe de novo, só desta vez, e use a pasta nova.", "Baixar"); return
	var faltam: Array[String] = ARQUIVOS.filter(func(a: String) -> bool: return FileAccess.get_sha256(pasta.path_join(a)) != v.arquivos[a] if FileAccess.file_exists(pasta.path_join(a)) else true)
	if faltam.is_empty(): _diz("Tudo atualizado.", "Versão %d" % v.build); abre(); return
	_diz("Baixando a versão %d…" % v.build); var erro := ""
	for a in faltam:
		erro = await _baixa(a, v)
		if erro: break
	if erro == "": erro = _troca(faltam)
	for a in faltam: DirAccess.remove_absolute(pasta.path_join(a + ".parte"))
	if erro: _para("Não consegui atualizar.", erro); return
	_diz("Pronto.", "Versão %d" % v.build); abre()

func _versao_publicada() -> Dictionary:        ## vazio se nao der para saber
	for tentativa in 2:
		var h := HTTPRequest.new(); h.timeout = 10; h.body_size_limit = 65536; add_child(h)
		if h.request(origem + "/latest/download/versao.json") == OK:
			var r: Array = await h.request_completed
			var j: Variant = JSON.parse_string(r[3].get_string_from_utf8()) if r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200 else null
			if j is Dictionary and j.get("build") is float and j.get("motor") is String and j.get("arquivos") is Dictionary and ARQUIVOS.all(func(a: String) -> bool: return j.arquivos.get(a) is String and j.arquivos[a].length() == 64):
				h.queue_free(); return {build = int(j.build), motor = j.motor, arquivos = j.arquivos}
		h.queue_free()
	return {}

func _baixa(arquivo: String, v: Dictionary) -> String:          ## "" se deu certo. Fica em .parte ate todos chegarem inteiros
	var parte := pasta.path_join(arquivo + ".parte"); var erro := ""
	for tentativa in 2:
		erro = "O download foi interrompido. Confira a internet."
		var h := HTTPRequest.new(); h.use_threads = true; h.accept_gzip = false; h.download_chunk_size = 1 << 18; h.download_file = parte; add_child(h)
		var fim := []; h.request_completed.connect(func(r: int, c: int, _h: PackedStringArray, _b: PackedByteArray) -> void: fim.assign([r, c]))
		if h.request("%s/download/build-%d/%s" % [origem, v.build, arquivo]) != OK: h.queue_free(); continue
		var antes := 0; var parado := 0.0
		while fim.is_empty() and parado < PARADO:
			await get_tree().process_frame
			var n := h.get_downloaded_bytes(); var total := h.get_body_size()
			parado = 0.0 if n != antes else parado + get_process_delta_time(); antes = n
			if total > 0: _barra.value = 100.0 * n / total; _nota.text = "%.1f de %.1f MB" % [n / 1048576.0, total / 1048576.0]
		if fim.is_empty(): h.cancel_request()
		h.queue_free(); await get_tree().process_frame
		if fim and fim[0] == HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN: return "Não posso gravar nesta pasta. Mude o FOME para a Área de Trabalho."
		if fim != [HTTPRequest.RESULT_SUCCESS, 200]: continue
		if FileAccess.get_sha256(parte) != v.arquivos[arquivo]: erro = "O arquivo chegou com defeito."; continue
		return ""
	return erro

func _troca(quais: Array[String]) -> String:   ## troca todos ou nenhum: codigo e dados tem que ser da mesma versao
	var feitos: Array[String] = []
	for a in quais:
		var p := pasta.path_join(a); DirAccess.remove_absolute(p + ".velho")
		if (not FileAccess.file_exists(p) or DirAccess.rename_absolute(p, p + ".velho") == OK) and DirAccess.rename_absolute(p + ".parte", p) == OK: feitos.append(a); continue
		if FileAccess.file_exists(p + ".velho") and not FileAccess.file_exists(p): DirAccess.rename_absolute(p + ".velho", p)
		for f in feitos:
			var q := pasta.path_join(f); DirAccess.remove_absolute(q)
			if FileAccess.file_exists(q + ".velho"): DirAccess.rename_absolute(q + ".velho", q)
		return "Feche o FOME que já está aberto e tente de novo."
	for a in feitos: DirAccess.remove_absolute(pasta.path_join(a + ".velho"))
	return ""

func abre() -> void:
	if so_atualiza: get_tree().quit(0); return
	var args: PackedStringArray = ["--main-pack", pasta.path_join("fome.pck"), "--", "--dados=" + pasta]; args.append_array(resto)
	if OS.create_process(OS.get_executable_path(), args) < 0: _para("Não consegui abrir o jogo.", "Tente de novo."); return
	await _espera(.8); get_tree().quit()

func _para(o_que: String, dica: String, principal := "Tentar de novo") -> void:   ## precisa de uma decisao de quem joga
	_diz(o_que, dica)
	if so_atualiza: get_tree().quit(0 if tem_jogo() else 1); return
	_botao(principal, func() -> void: OS.shell_open(origem + "/latest") if principal == "Baixar" else atualiza()).grab_focus()
	if tem_jogo(): _botao("Jogar a versão que tenho", abre); _nota.text += "\nCom versões diferentes, você não entra na sala dos amigos."
	_botao("Sair", func() -> void: get_tree().quit())

func _espera(s: float) -> void: if not so_atualiza: await get_tree().create_timer(s).timeout

# ------------------------------------------------------------------ tela
func _diz(t: String, nota := "") -> void:
	print(t, " " + nota if nota else ""); _texto.text = t; _nota.text = nota; _barra.value = 0; _barra.visible = t.begins_with("Baixando")
	for b in _botoes.get_children(): b.queue_free()

func _rotulo(pai: Control, tam: int, cor: Color) -> Label:
	var l := Label.new(); l.add_theme_font_size_override("font_size", tam); l.add_theme_color_override("font_color", cor); pai.add_child(l); return l

func _caixa(cor: Color) -> StyleBoxFlat:
	var c := StyleBoxFlat.new(); c.bg_color = cor; c.content_margin_left = 16; c.content_margin_right = 16; c.content_margin_top = 7; c.content_margin_bottom = 7; return c

func _botao(t: String, f: Callable) -> Button:
	var b := Button.new(); b.text = t; b.add_theme_font_size_override("font_size", 18); b.add_theme_color_override("font_color", OSSO)
	b.add_theme_stylebox_override("normal", _caixa(Color(1, 1, 1, .07))); b.add_theme_stylebox_override("hover", _caixa(Color(BRASA, .45))); b.add_theme_stylebox_override("pressed", _caixa(Color(BRASA, .7))); b.add_theme_stylebox_override("focus", _caixa(Color(BRASA, .22)))
	b.pressed.connect(f); _botoes.add_child(b); return b

func _monta() -> void:
	var v := VBoxContainer.new(); v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 40); v.add_theme_constant_override("separation", 8); add_child(v)
	_rotulo(v, 76, OSSO).text = "FOME"; _texto = _rotulo(v, 22, OSSO); _nota = _rotulo(v, 16, CINZA)
	_barra = ProgressBar.new(); _barra.show_percentage = false; _barra.custom_minimum_size.y = 8
	var fundo := _caixa(Color(1, 1, 1, .08)); var cheio := _caixa(BRASA)
	for c in [fundo, cheio]: c.set_content_margin_all(0)
	_barra.add_theme_stylebox_override("background", fundo); _barra.add_theme_stylebox_override("fill", cheio); v.add_child(_barra)
	_botoes = HBoxContainer.new(); _botoes.add_theme_constant_override("separation", 10); v.add_child(_botoes)
