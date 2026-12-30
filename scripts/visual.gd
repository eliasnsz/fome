class_name Visual
extends RefCounted
## Materiais e modelos compartilhados. Os GLB so trazem o nome do material; a aparencia vem daqui.

const CORES: Array[Color] = [Color(1, .10, .04), Color(.75, .12, 1), Color(.05, .85, 1), Color(1, .55, .05), Color(.2, 1, .15), Color(.8, .85, 1)]
static var _mats := {}

static func mat(nome: String) -> Material:
	if _mats.has(nome): return _mats[nome]
	var m := StandardMaterial3D.new()
	match nome:
		"parede", "piso", "concreto", "ferro", "osso":
			m.albedo_texture = load("res://assets/tex/%s_cor.png" % nome)
			m.normal_enabled = true; m.normal_texture = load("res://assets/tex/%s_nor.png" % nome)
			if nome == "osso": m.roughness = .55; m.normal_scale = .7
			else: m.roughness_texture = load("res://assets/tex/%s_rug.png" % nome)
			if nome == "ferro": m.metallic = .55
		"capa": m.albedo_color = Color(.78, .47, .03); m.roughness = .32; m.clearcoat_enabled = true; m.clearcoat = .5
		"pele": m.albedo_color = Color(.10, .07, .06); m.roughness = .8
		"calca": m.albedo_color = Color(.05, .06, .10); m.roughness = .9
		"luva": m.albedo_color = Color(.13, .075, .04); m.roughness = .7
		"borracha": m.albedo_color = Color(.03, .03, .03); m.roughness = .5
		"metal_escuro": m.albedo_color = Color(.07, .07, .08); m.metallic = .8; m.roughness = .35
		"lente_escura": m.albedo_color = Color(.02, .03, .03); m.metallic = .4; m.roughness = .05
		"estopa": m.albedo_color = Color(.36, .27, .16); m.roughness = 1
		"sal": m.albedo_color = Color(.92, .91, .86); m.roughness = .9; m.emission_enabled = true; m.emission = Color(.75, .8, .9); m.emission_energy_multiplier = .10
		"vazio": m.albedo_color = Color.BLACK; m.roughness = 1; m.metallic_specular = 0
		"lente": _brilho(m, Color(1, .93, .8), 4)
		"bulbo": _brilho(m, Color(1, .62, .28), 6)
		"brasa": _brilho(m, Color(1, .33, .05), 3.2)
		"chama": _brilho(m, Color(1, .5, .12), 7)
		"manto": _mats[nome] = manto(false); return _mats[nome]
	_mats[nome] = m
	return m

static func _brilho(m: StandardMaterial3D, c: Color, e: float) -> void:
	m.albedo_color = c; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e

static func manto(_x: bool) -> ShaderMaterial:
	var s := ShaderMaterial.new(); s.shader = load("res://scripts/manto.gdshader")
	s.set_shader_parameter("cor", load("res://assets/tex/tecido_cor.png")); s.set_shader_parameter("nor", load("res://assets/tex/tecido_nor.png"))
	return s

static func veste(n: Node) -> Node:             ## troca os materiais importados pelos do jogo
	for f in n.find_children("*", "MeshInstance3D", true, false):
		for i in f.mesh.get_surface_count(): f.set_surface_override_material(i, mat(f.mesh.surface_get_material(i).resource_name))
	return n

static func modelo(nome: String) -> Node3D:
	return veste((load("res://assets/models/%s.glb" % nome) as PackedScene).instantiate())
