# FOME

Um jogador foge pelo labirinto escuro juntando brasas; os outros são os espectros. Com 60% das brasas o portão norte abre. São 3 vidas, e cada rodada tem um mapa novo.

| | Fugitivo | Espectro |
|---|---|---|
| WASD + mouse | andar e olhar | andar e olhar |
| Shift | correr (gasta fôlego) | investida (7 s de recarga) |
| F ou botão direito | liga e desliga a lanterna | farejar o fugitivo (20 s de recarga) |
| E | entra e sai do armário | revista o armário |
| Q | joga a isca | |
| R | espalha sal | |
| Tab | mapa | mapa |

F11 alterna tela cheia. Controle também funciona. As candeias (pontos amarelos no mapa) deixam os espectros vulneráveis por 8 segundos. São 8 com até 4 espectros, 10 com 5 e 12 com 6.

## Truques do fugitivo

- **Armário** (azul no mapa): dentro dele o fugitivo some, e nem o faro o encontra. O ar dura 12 segundos, e depois o armário fica emperrado por 20. Se um espectro vir a entrada, ou revistar o armário certo, pega. Revistar um armário vazio custa 2 segundos ao espectro.
- **Isca**: botinas de corda que imitam os passos do fugitivo por 8 segundos e enganam o faro. Um espectro que chega perto acaba com ela.
- **Sal**: um círculo no chão que prende por 5 segundos o primeiro espectro que pisar. Preso, ele não pega ninguém.

O fugitivo começa com uma isca e um sal, acha mais pelo labirinto e carrega até 2 de cada. Só ele vê os itens no mapa. No controle: A armário, LB isca, RB sal.

## Jogar com amigos (até 7)

1. Uma pessoa escolhe **Criar sala para amigos** e passa o endereço que aparece na tela.
2. Os outros escolhem **Entrar em uma sala** e digitam esse endereço.

Um foge e os outros caçam. Com menos de 5 pessoas, espectros automáticos completam a rodada. Todos precisam estar com a mesma versão do jogo.

Na mesma rede funciona direto (aceite o aviso do firewall do Windows). De casas diferentes, usem uma rede virtual como Radmin VPN ou Tailscale, ou abram a porta UDP 24565 no roteador de quem criou a sala.

## Servidor dedicado

Uma máquina Linux (Ubuntu, Debian ou Arch) pode ficar com a sala sempre aberta, sem ninguém jogando nela. Nela, rode:

```bash
curl -fsSL https://raw.githubusercontent.com/eliasnsz/fome/main/servidor/instala.sh | sudo bash
```

Libere também a porta UDP 24565 no firewall do provedor. Todos escolhem **Entrar em uma sala** e digitam o IP público da máquina. Quem entra primeiro é o líder e começa as rodadas; se sair, o próximo assume. Rode o mesmo comando para atualizar. Não há senha: quem souber o IP consegue entrar.

Para abrir à mão, na pasta do projeto: `godot --headless --path . -- --servidor`

## No Linux

Com a Godot 4.8, na pasta do projeto: `godot --headless --import` na primeira vez e a cada atualização, depois `godot --path .`

## Mexer no jogo

- `scripts/`: o jogo. Velocidades em `peca.gd`, regras em `jogo.gd`, mapa em `labirinto.gd`.
- `servidor/`: instalador do servidor dedicado.
- `tools/`: scripts do Blender que geram modelos, texturas e sons.
- `tests/`: testes automáticos (`godot --headless --path . res://tests/teste.tscn -- mapas`).

A fonte Inter é distribuída sob a licença SIL OFL 1.1.
