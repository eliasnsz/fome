#!/usr/bin/env bash
# Roda todos os testes, sem abrir janela. Uso: tests/roda.sh <godot> [pasta para os registros]
set -u
cd "$(dirname "$0")/.."; G=$1; L=${2:-$(mktemp -d)}; mkdir -p "$L"; export FOME_TESTE=1; FALHAS=0; TODOS=()
T() { timeout "$1" "$G" --headless --path . "${@:2}"; }
r() { local n=$1; shift; TODOS+=("$n"); { T 150 res://tests/teste.tscn -- "$@"; echo "SAIDA $?"; } >"$L/$n.log" 2>&1 & }

if T 240 --import 2>&1 | tee "$L/importa.log" | grep -E "SCRIPT ERROR|Parse Error" -A3; then echo "O projeto não abre."; exit 1; fi

echo "== regras e partidas inteiras"
r mapas mapas; r armarios armarios; r robos3 robos 3; r robos4 robos 4; wait
echo "== sala entre amigos"
r anfitriao anfitriao; r bia cliente Bia; r caio cliente Caio; wait
echo "== servidor dedicado"
T 55 -- --servidor >"$L/servidor.log" 2>&1 & for i in 0 1 2 intruso depois; do r "dedicado_$i" dedicado $i; done; wait
echo "== servidor dedicado desatualizado"
T 25 -- --servidor >"$L/servidor_velho.log" 2>&1 & VELHO=$!; r futuro futuro; wait $VELHO; [ $? = 0 ] || { echo "FALHOU: o servidor vazio não saiu para se atualizar"; FALHAS=1; }; wait

for n in "${TODOS[@]}"; do
	if grep -q "^SAIDA 0" "$L/$n.log" && ! grep -q "SCRIPT ERROR" "$L/$n.log"; then echo "ok      $n"
	else echo "FALHOU  $n"; grep -E "FALHOU|SCRIPT ERROR|SAIDA" -A2 "$L/$n.log" | head -20; FALHAS=1; fi
done
exit $FALHAS
