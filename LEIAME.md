# FOME

## Baixar

- Windows: [FOME-windows.zip](https://github.com/eliasnsz/fome/releases/latest/download/FOME-windows.zip). Extraia tudo e abra o **JOGAR**.
- Linux: [FOME-linux.tar.gz](https://github.com/eliasnsz/fome/releases/latest/download/FOME-linux.tar.gz). Extraia e rode `./jogar.sh`.

É só uma vez: a cada abertura, o jogo procura a versão nova e se atualiza sozinho. Sem internet, abre a versão que já está na pasta.

## O jogo

Um jogador foge pelo labirinto escuro juntando brasas; os outros são os espectros. Com 60% das brasas o portão norte abre. São 3 vidas, e cada rodada tem um mapa novo.

| | Fugitivo | Espectro |
|---|---|---|
| WASD + mouse | andar e olhar | andar e olhar |
| Shift | correr (gasta fôlego) | investida (7 s de recarga) |
| F ou botão direito | liga e desliga a lanterna | farejar o fugitivo (20 s de recarga) |
| E | entra e sai do armário | revista o armário |
| Tab | mapa | mapa |

F11 alterna tela cheia. Controle também funciona. As candeias (pontos amarelos no mapa) deixam os espectros vulneráveis por 8 segundos. São 8 com até 4 espectros, 10 com 5 e 12 com 6.

## Armários

Os armários (azuis no mapa) escondem o fugitivo: dentro deles ele some, e nem o faro o encontra. O ar dura 12 segundos, e depois o armário fica emperrado por 20. Se um espectro vir a entrada, ou revistar o armário certo, pega. Revistar um armário vazio custa 2 segundos ao espectro. No controle, o botão é o A.

## Jogar com amigos (até 7)

1. Uma pessoa escolhe **Criar sala para amigos** e passa o endereço que aparece na tela.
2. Os outros escolhem **Entrar em uma sala** e digitam esse endereço.

Um foge e os outros caçam. Com menos de 5 pessoas, espectros automáticos completam a rodada. O endereço fica guardado para a próxima vez. Todos precisam estar com a mesma versão do jogo: se alguém deixou o jogo aberto desde antes de uma atualização, é só fechar e abrir de novo.

Na mesma rede funciona direto (aceite o aviso do firewall do Windows). De casas diferentes, usem uma rede virtual como Radmin VPN ou Tailscale, ou abram a porta UDP 24565 no roteador de quem criou a sala.

## Servidor dedicado

Uma máquina Linux (Ubuntu, Debian ou Arch) pode ficar com a sala sempre aberta, sem ninguém jogando nela. Nela, rode:

```bash
curl -fsSL https://raw.githubusercontent.com/eliasnsz/fome/main/servidor/instala.sh | sudo bash
```

Libere também a porta UDP 24565 no firewall do provedor. Todos escolhem **Entrar em uma sala** e digitam o IP público da máquina. Quem entra primeiro é o líder e começa as rodadas; se sair, o próximo assume. O servidor usa a mesma versão publicada dos jogadores. Quando alguém com uma versão mais nova tenta entrar e a sala está vazia, ele reinicia e se atualiza sozinho. Não há senha: quem souber o IP consegue entrar.

Para abrir à mão, na pasta do projeto: `godot --headless --path . -- --servidor`

## Mexer no jogo

Com a Godot 4.8, na pasta do projeto: `godot --headless --import` na primeira vez e a cada mudança, depois `godot --path .`. Esta versão de teste só entra em salas criadas por ela mesma.

Todo envio para a `main` roda `.github/workflows/publica.yml`: testa, empacota e publica para todos. Se um teste falhar, nada é publicado. Mudanças só em arquivos `.md` não publicam.

- `lancador/`: o programa que atualiza e abre o jogo. É um projeto à parte e não se atualiza sozinho.
- `pacote/`: os atalhos que vão no pacote.
- O jogo publicado vem em dois arquivos: `fome.pck`, com o código, e `dados.pck`, com o que está em `assets/`. Cada jogador baixa só o que mudou.
- `scripts/`: o jogo. Velocidades em `peca.gd`, regras em `jogo.gd`, mapa em `labirinto.gd`.
- `servidor/`: instalador do servidor dedicado.
- `tools/`: scripts do Blender que geram modelos, texturas e sons, e `empacota.sh`, que monta os pacotes.
- `tests/`: testes automáticos. Todos de uma vez: `tests/roda.sh <godot>`.

A fonte Inter é distribuída sob a licença SIL OFL 1.1.
