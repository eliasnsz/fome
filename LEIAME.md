# FOME

Um jogador foge pelo labirinto escuro juntando brasas; os outros são os espectros. Com 60% das brasas o portão norte abre. São 3 vidas, e cada rodada tem um mapa novo.

| | Fugitivo | Espectro |
|---|---|---|
| WASD + mouse | andar e olhar | andar e olhar |
| Shift | correr (gasta fôlego) | investida (7 s de recarga) |
| F ou botão direito | liga e desliga a lanterna | farejar o fugitivo (20 s de recarga) |
| Tab | mapa | mapa |

F11 alterna tela cheia. Controle também funciona. As candeias (pontos amarelos no mapa) deixam os espectros vulneráveis por 8 segundos. São 8 com até 4 espectros, 10 com 5 e 12 com 6.

## Jogar com amigos (até 7)

1. Uma pessoa escolhe **Criar sala para amigos** e passa o endereço que aparece na tela.
2. Os outros escolhem **Entrar em uma sala** e digitam esse endereço.

Um foge e os outros caçam. Com menos de 5 pessoas, espectros automáticos completam a rodada. Todos precisam estar com a mesma versão do jogo.

Na mesma rede funciona direto (aceite o aviso do firewall do Windows). De casas diferentes, usem uma rede virtual como Radmin VPN ou Tailscale, ou abram a porta UDP 24565 no roteador de quem criou a sala.

## No Linux

Com a Godot 4.8, na pasta do projeto: `godot --headless --import` na primeira vez e a cada atualização, depois `godot --path .`

## Mexer no jogo

- `scripts/`: o jogo. Velocidades em `peca.gd`, regras em `jogo.gd`, mapa em `labirinto.gd`.
- `tools/`: scripts do Blender que geram modelos, texturas e sons.
- `tests/`: testes automáticos (`godot --headless --path . res://tests/teste.tscn -- mapas`).

A fonte Inter é distribuída sob a licença SIL OFL 1.1.
