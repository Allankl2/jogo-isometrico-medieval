# Bordas do chao (visao de cima)

Pecas de 32x32 com fundo transparente. A peca vai na casa do chao de BAIXO (terra, agua, seixos, estrada...), por cima do tile normal dela. A casa de grama nao leva nada.
Nome: `<cima>_<baixo>/<cima>_<baixo>_<peca>.png`. Exemplo: `grama_agua` = grama em volta, agua na casa.

Direcoes: n = cima, s = baixo, l = direita, o = esquerda.

## 1. Olhar os 4 vizinhos retos (quais sao o chao de cima?)

| Vizinhos de grama | Peca |
|---|---|
| nenhum | nada |
| 1 | `lado_<dir>` |
| 2 opostos (n e s, ou l e o) | os dois `lado_`, um sobre o outro |
| 2 juntos | `canto_no`, `canto_nl`, `canto_so`, `canto_sl` |
| 3 | `beco_<dir>`: a direcao e o fundo do beco, o lado oposto ao aberto. Aberto embaixo = `beco_n` |
| 4 | `sozinho` |

## 2. Depois, olhar as 4 diagonais

Se a diagonal e grama e os dois vizinhos retos ao lado dela NAO sao, por tambem `ponta_no`, `ponta_nl`, `ponta_so` ou `ponta_sl`. Pode haver mais de uma, e ela soma com a peca do passo 1.

As pecas servem para qualquer variacao do tile de baixo (_1, _2, _3...).
