#!/usr/bin/env bash
# Monta o que os jogadores baixam, a partir do último commit. Uso: tools/empacota.sh <godot> <número da publicação> <pasta de saída>
# ANTERIOR=<pasta com versao.json e dados.pck da publicação anterior>: se os modelos, texturas e sons não mudaram, reaproveita o arquivo,
# e os jogadores não baixam de novo (importar outra vez gera bytes diferentes com o mesmo conteúdo).
# ZIPS=<pasta>: usa os arquivos da Godot que já estiverem lá, em vez de baixar.
set -euo pipefail
G=$1; N=$2; mkdir -p "$3"; SAIDA=$(cd "$3" && pwd); cd "$(dirname "$0")/.."
BASE=https://github.com/godotengine/godot/releases/download/4.8-stable
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; mkdir "$T/jogo"
git archive HEAD | tar -x -C "$T/jogo"
sed -i "s/^config\/name=.*/&\nconfig\/version=\"$N\"/" "$T/jogo/project.godot"; grep -q "config/version=\"$N\"" "$T/jogo/project.godot"

echo "== Jogo e lançador"
nativo() { if command -v cygpath >/dev/null; then cygpath -m "$1"; else echo "$1"; fi; }
exporta() { # pasta do projeto, preset, arquivo
	timeout 300 "$G" --headless --path "$(nativo "$1")" --import >"$T/registro" 2>&1 || true
	timeout 300 "$G" --headless --path "$(nativo "$1")" --export-pack "$2" "$(nativo "$3")" >>"$T/registro" 2>&1 || true
	if [ ! -s "$3" ] || grep -E "SCRIPT ERROR|Parse Error" "$T/registro"; then tail -30 "$T/registro"; echo "Não consegui empacotar $2."; exit 1; fi
}
exporta "$T/jogo" Windows "$SAIDA/fome.pck"
CHAVE=$(git rev-parse HEAD:assets | cut -c1-40)
if [ -n "${ANTERIOR:-}" ] && grep -q "\"chave_dados\": \"$CHAVE\"" "$ANTERIOR/versao.json" 2>/dev/null && grep -q "$(sha256sum "$ANTERIOR/dados.pck" | cut -c1-64)" "$ANTERIOR/versao.json"; then
	echo "Dados iguais aos da publicação anterior."; cp "$ANTERIOR/dados.pck" "$SAIDA/dados.pck"
else exporta "$T/jogo" Dados "$SAIDA/dados.pck"; fi
exporta "$T/jogo/lancador" Lancador "$SAIDA/lancador.pck"

echo "== O pacote abre?"
(cd "$SAIDA"; timeout 15 "$G" --headless --main-pack fome.pck -- --servidor || true) >"$T/registro" 2>&1
if ! grep -q "Servidor do FOME aberto.*versão $N\." "$T/registro" || grep "SCRIPT ERROR" "$T/registro"; then cat "$T/registro"; echo "O pacote não abre."; exit 1; fi

MOTOR=$("$G" --version | tr -d '\r' | cut -d. -f1,2)
soma() { sha256sum "$SAIDA/$1" | cut -c1-64; }
echo "{\"build\": $N, \"motor\": \"$MOTOR\", \"chave_dados\": \"$CHAVE\", \"arquivos\": {\"fome.pck\": \"$(soma fome.pck)\", \"dados.pck\": \"$(soma dados.pck)\"}}" >"$SAIDA/versao.json"; cat "$SAIDA/versao.json"

echo "== Pacotes completos, com a Godot"
completo() { # sistema, arquivo da Godot, soma, nome do executável, atalho
	local P="$T/$1/FOME"; mkdir -p "$P" "$T/$1/zip"
	if [ -f "${ZIPS:-/nada}/$2.zip" ]; then cp "$ZIPS/$2.zip" "$T/$1.zip"; else curl -fsSL --retry 3 -o "$T/$1.zip" "$BASE/$2.zip"; fi
	echo "$3  $T/$1.zip" | sha512sum -c - >/dev/null
	unzip -q "$T/$1.zip" -d "$T/$1/zip"; mv "$T/$1/zip/$2" "$P/$4"; chmod +x "$P/$4"
	cp "$SAIDA/fome.pck" "$SAIDA/dados.pck" "$SAIDA/lancador.pck" "$T/licenca/GODOT-LICENCA.txt" "$P/"; cp "$T/jogo/LEIAME.md" "$P/LEIAME.txt"; cp "$T/jogo/pacote/$5" "$P/"
}
mkdir "$T/licenca"; curl -fsSL --retry 3 -o "$T/licenca/GODOT-LICENCA.txt" https://raw.githubusercontent.com/godotengine/godot/4.8-stable/LICENSE.txt
completo windows Godot_v4.8-stable_win64.exe 77434f7784af1cdec189904028a8ba1fe491c101d95eed480f9fe09d960eb33c06bd1115b03f5ad70a644315973b869296eb1cc9b8be45940b0acce4a0dd9b7a godot.exe JOGAR.bat &
A=$!; completo linux Godot_v4.8-stable_linux.x86_64 3b56f9fe8f0ea24c9af9ed820d6f7897664aef4aa0fba5fa8cfc2ed6022782bba1a7a1ca69b940e680b0e942b3e154c651db1609c9eb9c96f31f2fad8352193b godot jogar.sh & B=$!; wait $A; wait $B
chmod +x "$T/linux/FOME/jogar.sh"; tar -czf "$SAIDA/FOME-linux.tar.gz" -C "$T/linux" FOME
if command -v zip >/dev/null; then (cd "$T/windows" && zip -qr "$SAIDA/FOME-windows.zip" FOME)
else (cd "$T/windows" && powershell -NoProfile -Command "Compress-Archive -Force FOME '$(cygpath -w "$SAIDA")\\FOME-windows.zip'"); fi
ls -la "$SAIDA"
