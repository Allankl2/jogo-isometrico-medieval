extends RefCounted
## Testes da propria regra de tempo (testes/testes_tempo_regra.gd), com quadros inventados.

const Regra := preload("res://testes/testes_tempo_regra.gd")

var r


func rodar(executor) -> void:
	r = executor
	# passo de quadro: 600 quadros de 0,30 ms
	var base := []
	for i in 600:
		base.append(0.30)
	r.checar("regra de tempo: quadros normais passam", Regra.erro_quadros(base) == "", Regra.erro_quadros(base))
	var pico := base.duplicate()
	pico[300] += 20.0
	r.checar("regra de tempo: um pico unico de +20 ms passa (tranco do PC)", Regra.erro_quadros(pico) == "",
		Regra.erro_quadros(pico))
	var lento := base.map(func(v): return v + 1.0)
	r.checar("regra de tempo: +1 ms em todo quadro reprova", Regra.erro_quadros(lento) != "")
	var engasgo := base.duplicate()
	for i in range(0, engasgo.size(), 30):
		engasgo[i] += 5.0
	r.checar("regra de tempo: engasgo repetido (+5 ms a cada 30 quadros) reprova", Regra.erro_quadros(engasgo) != "",
		"%d picos" % Regra.picos(engasgo, Regra.PICO_MS))
	r.checar("regra de tempo: a mensagem traz media, p95 e picos",
		"media" in Regra.erro_quadros(lento) and "p95" in Regra.erro_quadros(lento) and "picos" in Regra.erro_quadros(lento))
	# montagem da rua: 300 quadros, metade montando a 1,2 ms e metade sem montagem
	var rua := []
	for i in 300:
		rua.append(1.2 if i % 2 == 0 else 0.0)
	r.checar("regra de tempo da rua: montagem normal passa", Regra.erro_montagem(rua) == "", Regra.erro_montagem(rua))
	var rua_pico := rua.duplicate()
	rua_pico[100] += 20.0
	r.checar("regra de tempo da rua: um pico unico de +20 ms passa", Regra.erro_montagem(rua_pico) == "",
		Regra.erro_montagem(rua_pico))
	var rua_lenta := rua.map(func(v): return v + 1.5 if v > 0.0 else v)
	r.checar("regra de tempo da rua: +1,5 ms em toda montagem reprova", Regra.erro_montagem(rua_lenta) != "")
	var rua_engasgo := rua.duplicate()
	var k := 0
	for i in rua_engasgo.size():
		if rua_engasgo[i] > 0.0:
			if k % 2 == 0:
				rua_engasgo[i] += 2.5
			k += 1
	r.checar("regra de tempo da rua: +2,5 ms em metade das montagens reprova", Regra.erro_montagem(rua_engasgo) != "")
