# Fogueira e tocha na visao de cima

Casa do chao = 32x32 px. PNG sem meia transparencia. Na Godot: filtro Nearest, `centered = false`, offset = menos o
ponto de apoio (pe). Pe = meio da borda de BAIXO da area ocupada, igual as outras construcoes desta pasta.

| Arquivo | Area (casas) | Tira | Quadro | Quadros | Pe (x, y) |
|---|---|---|---|---|---|
| fogueira/fogueira.png | 4x4 (128x128 px) | 960x192 | 160x192 | 6 | 80, 184 |
| tocha/tocha_estagio1.png a tocha_estagio4.png | 1x1 | 384x96 | 64x96 | 6 | 32, 88 |

- Tempo: 110 ms por quadro (uns 9 quadros por segundo), em ciclo. O quadro 6 emenda no quadro 1.
- Sem halo de luz no PNG: a luz e do jogo.

## Fogueira

- Fica no lugar do castelo, antes de ele existir. Pe e quadro iguais aos do castelo.
- Pedras e lenha ficam dentro do 2x2 do meio (no quadro: x 48 a 111, y 88 a 151). So esse 2x2 bloqueia o passo.
- A terra batida em volta e so chao, da para pisar. Ela esta no mesmo PNG: quem pisa na faixa de cima dela pode ser
  coberto por ela, se a ordem de desenho usar o pe do 4x4.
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
