# Jogo Isométrico Medieval (nome provisório)

Jogo 2D isométrico em pixel art: o jogador constrói a base, junta recursos, treina tropas e ataca acampamentos de monstros. Foco no celular deitado (Android), com versão para PC, e joga sem internet.

O design completo está em [`docs/GDD.md`](docs/GDD.md).

## Requisitos

| Programa | Versão | Para quê |
| --- | --- | --- |
| Godot (editor **Mono**) | 4.7 | Abrir, rodar e exportar o jogo (o código é só GDScript) |
| Python + Pillow | 3.x + Pillow 12 | Só para gerar a arte desenhada em código (`tools/`) |
| JDK 17 + Android SDK | ver guia | Só para gerar o APK |

Instalar o Pillow: `pip install -r tools/requirements.txt`

## Como rodar

- **No editor:** abra a Godot, importe o `project.godot` e aperte F5. A cena inicial é `inicio/tela_inicial.tscn` (a tela com o menu).
- **Testes automáticos** (precisam passar antes de cada commit):

```powershell
& "C:\Users\Allan\Desktop\Godot_v4.7\Godot_v4.7-stable_mono_win64_console.exe" --headless --path . --fixed-fps 60 -s res://testes/rodar_testes.gd
```

Mostra `TOTAL: N OK, 0 FALHOU (N testes rodaram)` e sai com código 1 se algum teste falhar. Erro de script dentro de um teste também conta como FALHOU.

- **APK de teste para Android:** siga [`docs/exportar-android.md`](docs/exportar-android.md). O APK sai em `builds/android/`.

## Pastas

O projeto é organizado **por funcionalidade**: cada parte do jogo tem cena, script e dados juntos.

```
game/
├── autoload/   Jogo (estado da partida e tempo real), Save (grava em user://save.json) e Telas (troca de cena)
├── mundo/      O que a base e a rua têm em comum (mapa isométrico, ponte) e o gerador do mundo por semente
├── base/       Tela da base: cena, mapa (com fosso e ponte), câmera e TileSet do chão
├── inimigos/   Goblins (estados), o bando que os faz nascer e as moedas que soltam
├── rua/        A rua: área de luta fora da base, do outro lado da ponte (bioma, TileSet próprio)
├── construcoes/ Fichas das construções (fichas/*.tres), a cena que mostra cada uma e a barra da obra
├── construir/  Loja, prévia verde/vermelha e regras de onde construir (modo torre)
├── muralha/    O muro 1x1: escolhe a peça do desenho pelos muros vizinhos
├── fundar/     Prévia de fundar a vila no mundo grande (as regras ficam em mundo/fundacao.gd)
├── quartel/    Painel do quartel: treinar tropas, fila, exército e melhorar o quartel
├── inicio/     Tela inicial com o castelo (Continuar, Novo jogo, Opções, Sair) e as opções do jogador
├── personagem/ Status do personagem (regras) e as telas de criação (status; nome no P4)
├── heroi/      O herói: movimento, colisão, animação, espada e a câmera do modo chão
├── combate/    Regras dos golpes (gesto, área, dano), o número de dano e as regras da luta das tropas
├── tropas/     Script da tropa, fichas (fichas/*.tres), animações (animacoes/) e as tropas no pátio
├── caminho/    Busca de caminho das tropas na base (AStarGrid2D)
├── ui/         HUD, joystick, tema visual, o menu de pausa (engrenagem) e a mochila
├── noite/      Dia e noite: o escuro da noite (camada com shader), a luz do herói, as luzes da vila e os goblins da noite
├── natureza/   O herói bate em árvore e pedra no mundo grande (batidas e tremida)
├── inventario/ A mochila do herói: os itens (machado velho, picareta) e o que cada um é
├── senhor/     O senhor da floresta: o acampamento do começo, as falas e o bilhete
├── medidor/    Medidor de lag e passeio automático, só no APK de teste (docs/medir-lag.md)
├── assets/     Arte final usada pelo jogo (situação de cada peça em assets/LISTA.md)
├── testes/     Testes automáticos, cenas de teste e roteiro manual do celular
├── tools/      Scripts Python que desenham tropas, construções e ícones
├── docs/       GDD e guias
└── builds/     APKs gerados (fora do git)
```

Funcionalidades novas ganham pasta própria na raiz (ex.: `batalha/`). O que é compartilhado por várias partes fica em `assets/`, `ui/` ou `autoload/`.

## Arte

- **Tiles e natureza:** gerados no PixelLab.
- **Tropas, construções e ícones:** desenhados em código pelos scripts de `tools/`. Para mudar, edite o script e rode de novo; não edite o PNG à mão.
- **Arte recebida pronta** (o goblin e parte dos golpes do herói): não sai dos scripts e não se gera de novo; está marcada no `assets/LISTA.md`.
- Tamanhos, pontos de apoio e como gerar cada peça: [`assets/LISTA.md`](assets/LISTA.md).

## Documentos

| Documento | Conteúdo |
| --- | --- |
| [`docs/GDD.md`](docs/GDD.md) | Design do jogo e ordem de trabalho (cópia do GDD oficial) |
| [`docs/exportar-android.md`](docs/exportar-android.md) | Como gerar e instalar o APK |
| [`assets/LISTA.md`](assets/LISTA.md) | Situação, tamanho e origem de cada arte |
| [`testes/roteiro_celular.md`](testes/roteiro_celular.md) | Teste manual no celular |
| [`docs/arquitetura.md`](docs/arquitetura.md) | Como o código está montado: cenas, coordenadas isométricas, toque, y_sort |
| [`CHANGELOG.md`](CHANGELOG.md) | Histórico de versões (cada APK leva uma) |
| [`CLAUDE.md`](CLAUDE.md) | Regras de trabalho para o Claude Code |
