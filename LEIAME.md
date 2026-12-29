# FOME

Um jogador foge pelo labirinto escuro juntando brasas; os outros são os espectros. Com 60% das brasas o portão norte abre. São 3 vidas, e cada rodada tem um mapa novo.

| | Fugitivo | Espectro |
|---|---|---|
| WASD + mouse | andar e olhar | andar e olhar |
| Shift | correr (gasta fôlego) | investida (7 s de recarga) |
| F ou botão direito | liga e desliga a lanterna | farejar o fugitivo (20 s de recarga) |
| Tab | mapa | mapa |

F11 alterna tela cheia. Controle também funciona. As quatro candeias deixam os espectros vulneráveis por 8 segundos.

## Jogar com amigos (até 5)

1. Uma pessoa escolhe **Criar sala para amigos** e passa o endereço que aparece na tela.
2. Os outros escolhem **Entrar em uma sala** e digitam esse endereço.

Na mesma rede funciona direto (aceite o aviso do firewall do Windows). De casas diferentes, usem uma rede virtual como Radmin VPN ou Tailscale, ou abram a porta UDP 24565 no roteador de quem criou a sala.

## Mexer no jogo

- `scripts/`: o jogo. Velocidades em `peca.gd`, regras em `jogo.gd`, mapa em `labirinto.gd`.
- `tools/`: scripts do Blender que geram modelos, texturas e sons.
- `tests/`: testes automáticos (`godot --headless --path . res://tests/teste.tscn -- mapas`).

A fonte Inter é distribuída sob a licença SIL OFL 1.1.
