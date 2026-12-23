# Construcoes na visao de cima

Casa do chao = 32x32 px. PNG sem meia transparencia. Na Godot: filtro Nearest, `centered = false`, offset = menos o ponto de apoio.

**Ponto de apoio (pe)** = meio da borda de BAIXO da area ocupada (nao e o centro da area). E por ele que se ordena
o que fica na frente e atras. Estagios: 1 palha e estaca, 2 madeira, 3 pedra, 4 fortificado. A area e a mesma nos 4.

| Pasta | Area (casas) | Tamanho do PNG | Pe (x, y) |
|---|---|---|---|
| castelo | 4x4 (128x128 px) | 160x192 | 80, 184 |
| quartel, serraria, fazenda, pedreira, mina_de_ouro | 3x3 (96x96 px) | 128x176 | 64, 168 |
| torre_arqueiros (tambem torre de comando) | 1x1 | 64x136 | 32, 128 |

## Altura do desenho, do pe ate o topo (px)

| Desenho | Est. 1 | Est. 2 | Est. 3 | Est. 4 |
|---|---|---|---|---|
| castelo | 134 | 146 | 146 | 168 |
| quartel | 95 | 108 | 110 | 128 |
| serraria | 112 | 112 | 112 | 120 |
| fazenda | 141 | 146 | 145 | 153 |
| pedreira | 100 | 100 | 100 | 101 |
| mina_de_ouro | 116 | 117 | 119 | 121 |
| torre_arqueiros | 109 | 109 | 109 | 120 |

O que passa da altura da area (128, 96 ou 32 px) cobre as casas de tras: quem estiver ali fica escondido.

## O que passa da casa para os lados

So a torre: 3 a 4 px de cada lado nos estagios 1 a 3 (telhado) e 6 a 7 px no estagio 4 (base). Nenhum desenho passa abaixo do pe.

Na serraria e na mina, o toco, a serra e os trilhos encostam na borda de baixo; a parede comeca de 5 a 9 px acima.

## Muralha (pasta muralha)

| Peca | PNG | Pe (x, y) | Altura est. 1 / 2 / 3 / 4 |
|---|---|---|---|
| muro_horizontal | 32x64 | 16, 56 | 36 / 38 / 38 / 46 |
| muro_vertical | 32x32 | casa inteira, sem pe | 32 (largura 11 / 13 / 15 / 26, no meio da casa) |
| muro_poste | 64x96 | 32, 88 | 47 / 49 / 53 / 65 (com a bandeira) |
| muro_meio_direita, muro_meio_esquerda | 32x64 | 16, 56 | igual ao muro_horizontal |

- muro_horizontal repete para os lados. muro_vertical repete para cima e para baixo e e o muro visto de cima.
- O poste vai em canto, ponta e lado do portao. Ele e mais estreito que a casa (uns 20 px).
- Meias pecas: na MESMA casa do poste, por baixo dele, desenhar muro_meio_direita se o muro segue para a direita,
  muro_meio_esquerda se segue para a esquerda, ou o muro_horizontal inteiro se segue para os dois lados.
- Nome antigo e novo: muro_reto_a = muro_horizontal, muro_reto_b = muro_vertical.

Ainda nao testado na Godot.
