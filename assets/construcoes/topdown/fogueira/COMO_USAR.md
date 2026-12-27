# Fogueira e tocha na visao de cima

Casa do chao = 32x32 px. PNG sem meia transparencia. Na Godot: filtro Nearest, `centered = false`, offset = menos o
ponto de apoio (pe). Pe = meio da borda de BAIXO da area ocupada, igual as outras construcoes desta pasta.

| Arquivo | Area (casas) | Tira | Quadro | Quadros | Pe (x, y) |
|---|---|---|---|---|---|
| fogueira/fogueira.png | 2x2 (64x64 px) | 960x192 | 160x192 | 6 | 80, 152 |
| fogueira/fogueira_chao.png | so chao, dentro do 4x4 | 160x192 | 160x192 | 1 (parado) | mesmo encaixe da fogueira |
| tocha/tocha_estagio1.png a tocha_estagio4.png | 1x1 | 384x96 | 64x96 | 6 | 32, 88 |

- Tempo: 110 ms por quadro (uns 9 quadros por segundo), em ciclo. O quadro 6 emenda no quadro 1.
- Sem halo de luz no PNG: a luz e do jogo.

## Fogueira

- Fica no lugar do castelo, antes de ele existir, no 2x2 do meio do 4x4. So esse 2x2 bloqueia o passo.
- Pe = meio da borda de baixo do 2x2: (80, 152) no quadro. E por ele que se ordena com quem anda.
- fogueira.png tem so pedras, lenha, cinza e fogo. Pedras e lenha: x 49 a 111, y 105 a 151.
- fogueira_chao.png e a terra batida em volta. Vai na camada do chao, sempre embaixo de quem anda, no MESMO encaixe
  (mesma posicao e mesmo offset da fogueira). E inteira, sem buraco embaixo das pedras.
- O castelo usa o pe do 4x4, (80, 184) no quadro dele: o centro dos dois quadros cai no mesmo ponto do mapa quando o pe
  da fogueira fica 32 px (1 casa) acima do pe do castelo.
- Base do fogo, para a luz: x 80, y 128 no quadro.

## Tocha

| Vila | Desenho |
|---|---|
| so com a fogueira | tocha_estagio1 |
| castelo 1 | tocha_estagio1 (estaca de madeira) |
| castelo 2 | tocha_estagio2 (madeira com suporte de ferro) |
| castelo 3 | tocha_estagio3 (luminaria em poste de pedra) |
| castelo 4 | tocha_estagio4 (luminaria em poste de ferro) |

- Base do fogo, para a luz: x 32 e, por estagio, y 42 / 40 / 38 / 38 no quadro.

Feito por codigo, sem IA de imagem. Ainda nao testado na Godot.
