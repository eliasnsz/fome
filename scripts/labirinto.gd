class_name Labirinto
extends RefCounted
## Gera um labirinto simetrico novo a partir de uma semente. A mesma semente da o mesmo mapa em todos os PCs.

const W := 19
const H := 19
const TAM := 3.0                       ## metros por celula
const SAIDA := Vector2i(9, 0)
const NASCE := Vector2i(9, 17)
const CRIPTA := Vector2i(9, 9)
const TUNEL_Y := 9
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var aberto := {}                       ## Vector2i -> true
var rng := RandomNumberGenerator.new()

func _init(semente: int) -> void:
	rng.seed = semente
	_escava_metade()
	for y in range(8, 11):
		for x in range(8, 11):
			aberto[Vector2i(x, y)] = true
	_abre(Vector2i(7, 9)); _abre(Vector2i(9, 7)); _abre(Vector2i(9, 11)); _abre(Vector2i(0, TUNEL_Y)); _abre(Vector2i(1, TUNEL_Y))
	_remove_becos()
	var lacos := 0
	while lacos < 5:                    # atalhos extras: ninguem fica encurralado sem opcao
		var c := Vector2i(rng.randi_range(1, 8), rng.randi_range(1, 17))
		if (c.x + c.y) % 2 == 1 and not aberto.has(c):
			_abre(c); lacos += 1

func _abre(c: Vector2i) -> void:
	aberto[c] = true
	aberto[Vector2i(W - 1 - c.x, c.y)] = true

func _escava_metade() -> void:
	var pilha: Array[Vector2i] = [NASCE]
	_abre(NASCE)
	while not pilha.is_empty():
		var c: Vector2i = pilha.back()
		var op: Array[Vector2i] = []
		for d in DIRS:
			var n := c + d * 2
			if n.x >= 1 and n.x <= 9 and n.y >= 1 and n.y <= 17 and not aberto.has(n):
				op.append(d)
		if op.is_empty():
			pilha.pop_back(); continue
		var e: Vector2i = op[rng.randi() % op.size()]
		_abre(c + e); _abre(c + e * 2); pilha.append(c + e * 2)

func _remove_becos() -> void:
	for y in range(1, 18, 2):
		for x in range(1, 10, 2):
			var c := Vector2i(x, y)
			if vizinhos(c).size() > 1: continue
			var op: Array[Vector2i] = []
			for d in DIRS:
				var n := c + d * 2
				if not aberto.has(c + d) and n.x >= 1 and n.x <= 17 and n.y >= 1 and n.y <= 17:
					op.append(c + d)
			if not op.is_empty(): _abre(op[rng.randi() % op.size()])

func passo(c: Vector2i, d: Vector2i) -> Vector2i:      ## proxima celula, com o tunel dando a volta
	var n := c + d
	if n.y == TUNEL_Y: n.x = posmod(n.x, W)
	return n

func vizinhos(c: Vector2i) -> Array[Vector2i]:
	var r: Array[Vector2i] = []
	for d in DIRS:
		var n := passo(c, d)
		if aberto.has(n): r.append(n)
	return r

func distancias(origem: Vector2i) -> Dictionary:       ## distancia em celulas ate todas as outras
	var dist := {origem: 0}
	var fila: Array[Vector2i] = [origem]
	var i := 0
	while i < fila.size():
		var c := fila[i]; i += 1
		for n in vizinhos(c):
			if not dist.has(n):
				dist[n] = dist[c] + 1; fila.append(n)
	return dist

func mais_perto(c: Vector2i) -> Vector2i:              ## celula aberta mais proxima de um ponto qualquer
	var melhor := NASCE; var m := 1 << 30
	for a: Vector2i in aberto:
		var q := (a - c).length_squared()
		if q < m: m = q; melhor = a
	return melhor

func na_cripta(c: Vector2i) -> bool: return absi(c.x - 9) <= 1 and absi(c.y - 9) <= 1
static func mundo(c: Vector2i) -> Vector3: return Vector3(c.x * TAM, 0, c.y * TAM)
static func celula(p: Vector3) -> Vector2i: return Vector2i(roundi(p.x / TAM), roundi(p.z / TAM))
