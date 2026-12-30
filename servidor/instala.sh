#!/usr/bin/env bash
# Instala ou atualiza o servidor dedicado do FOME (Ubuntu, Debian ou Arch com systemd).
# Rode de novo para atualizar. Isso reinicia o servidor e derruba a partida em andamento.
set -euo pipefail

PASTA=/opt/fome
JOGO=https://github.com/eliasnsz/fome/releases/latest/download
PORTA=24565
BASE=https://github.com/godotengine/godot/releases/download/4.8-stable

[ "$(id -u)" = 0 ] || { echo "Rode com sudo."; exit 1; }
case "$(uname -m)" in
	x86_64) NOME=Godot_v4.8-stable_linux.x86_64
		SOMA=3b56f9fe8f0ea24c9af9ed820d6f7897664aef4aa0fba5fa8cfc2ed6022782bba1a7a1ca69b940e680b0e942b3e154c651db1609c9eb9c96f31f2fad8352193b ;;
	aarch64) NOME=Godot_v4.8-stable_linux.arm64
		SOMA=c137be7214ece88592209cb92d9b6e23c841941a2ddd919469232cff6acd284d9122cdec958bc791277da62b0520d828c370894601cbffc087054bcfa90a289c ;;
	*) echo "Processador não suportado: $(uname -m)"; exit 1 ;;
esac

echo "== Programas necessários"
if command -v apt-get >/dev/null; then
	apt-get update -q
	DEBIAN_FRONTEND=noninteractive apt-get install -yq curl unzip ca-certificates libfontconfig1
elif command -v pacman >/dev/null; then
	pacman -S --needed --noconfirm curl unzip fontconfig
fi

id fome >/dev/null 2>&1 || useradd --system --home-dir "$PASTA" --shell /usr/sbin/nologin fome
install -d -o fome -g fome "$PASTA"
como_fome() { (cd "$PASTA" && runuser -u fome -- env HOME="$PASTA" "$@"); }

if [ ! -x "$PASTA/$NOME" ]; then
	echo "== Godot 4.8"
	TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
	curl -fL --retry 3 -o "$TMP/godot.zip" "$BASE/$NOME.zip"
	echo "$SOMA  $TMP/godot.zip" | sha512sum -c -
	unzip -q "$TMP/godot.zip" -d "$TMP"
	install -m 755 "$TMP/$NOME" "$PASTA/$NOME"
fi

echo "== Jogo"
# o mesmo lançador dos jogadores baixa a versão publicada; ele roda de novo a cada início do serviço
como_fome curl -fL --retry 3 -o "$PASTA/lancador.pck" "$JOGO/lancador.pck"
ATUALIZA="$PASTA/$NOME --headless --main-pack $PASTA/lancador.pck -- --so-atualiza"
como_fome $ATUALIZA

echo "== Serviço"
cat >/etc/systemd/system/fome.service <<FIM
[Unit]
Description=Servidor do jogo FOME
After=network-online.target
Wants=network-online.target

[Service]
User=fome
Environment=HOME=$PASTA
ExecStartPre=-$ATUALIZA
ExecStart=$PASTA/$NOME --headless --main-pack $PASTA/fome.pck -- --servidor
TimeoutStartSec=300
Restart=always
RestartSec=3
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
PrivateTmp=true
ReadWritePaths=$PASTA

[Install]
WantedBy=multi-user.target
FIM
systemctl daemon-reload
systemctl enable fome.service
systemctl restart fome.service

if command -v ufw >/dev/null && ufw status | grep -q "Status: active"; then ufw allow "$PORTA/udp"; fi

sleep 5
if ! systemctl is-active --quiet fome.service; then
	echo "O servidor não ficou de pé. Últimas mensagens:"; journalctl -u fome.service -n 30 --no-pager; exit 1
fi
echo
echo "Servidor no ar. No jogo: Entrar em uma sala, com o IP público desta máquina."
echo "Se ninguém conseguir entrar, libere a porta UDP $PORTA também no firewall do painel do provedor."
echo "Ver mensagens: sudo journalctl -u fome -f"
