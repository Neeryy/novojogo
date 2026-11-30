class_name SonsChefe
## Sons das magias/golpes do Devorador, GERADOS no código (não precisa de arquivo).
## Uso: SonsChefe.tocar(self, "raio")
##   raiz      = terra rachando e raízes rasgando o chão
##   carga     = energia zumbindo e subindo (bola de energia nas mãos)
##   disparo   = a bola saindo (whoosh grave)
##   raio      = estalo elétrico seco
##   tronco    = árvore caindo / batendo no chão (tum pesado + estilhaços)
##   pancada   = soco no chão (impacto grave)
##   bicuda    = vento do chute
##   transformar = rugido grave da floresta + rangido de madeira

const RATE := 22050
static var _cache := {}


static func tocar(quem: Node, nome: String, db := 0.0, pitch := 1.0) -> void:
	if quem == null or not quem.is_inside_tree():
		return
	var s := stream(nome)
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.bus = "SFX"
	quem.get_tree().current_scene.add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


static func stream(nome: String) -> AudioStreamWAV:
	if _cache.has(nome):
		return _cache[nome]
	var s: AudioStreamWAV
	match nome:
		"raiz": s = _gera(0.9, _raiz)
		"carga": s = _gera(1.6, _carga)
		"disparo": s = _gera(0.7, _disparo)
		"raio": s = _gera(0.6, _raio)
		"tronco": s = _gera(1.1, _tronco)
		"pancada": s = _gera(0.7, _pancada)
		"bicuda": s = _gera(0.35, _bicuda)
		"transformar": s = _gera(2.6, _transformar)
		_: return null
	_cache[nome] = s
	return s


static func _gera(secs: float, f: Callable) -> AudioStreamWAV:
	var n := int(secs * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var st := {"lp": 0.0, "lp2": 0.0, "ph": 0.0, "ph2": 0.0}
	for i in n:
		var t := float(i) / RATE
		var v: float = f.call(t, secs, st)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


static func _ruido(st: Dictionary, corte: float) -> float:
	# ruído filtrado (corte 0..1: mais baixo = mais grave)
	st.lp = lerpf(st.lp, randf_range(-1.0, 1.0), corte)
	return st.lp


static func _raiz(t: float, d: float, st: Dictionary) -> float:
	var env := minf(1.0, t * 30.0) * exp(-t * 3.5)
	var ronco := sin(TAU * (55.0 - t * 20.0) * t) * 0.6
	var rasga := _ruido(st, 0.25) * (0.6 + 0.4 * sin(t * 90.0))
	var estalo := 0.0
	if fmod(t, 0.11) < 0.01:
		estalo = randf_range(-1.0, 1.0) * 0.8
	return (ronco + rasga + estalo) * env * 0.8


static func _carga(t: float, d: float, st: Dictionary) -> float:
	var k := t / d
	var freq := 70.0 + 380.0 * k * k
	st.ph += TAU * freq / RATE
	st.ph2 += TAU * freq * 1.505 / RATE
	var trem := 0.6 + 0.4 * sin(t * (8.0 + 30.0 * k))
	var env := minf(1.0, t * 3.0) * (1.0 if k < 0.92 else (1.0 - k) / 0.08)
	return (sin(st.ph) * 0.5 + sin(st.ph2) * 0.25 + _ruido(st, 0.05) * 0.2) * trem * env * 0.7


static func _disparo(t: float, d: float, st: Dictionary) -> float:
	var env := minf(1.0, t * 40.0) * exp(-t * 5.0)
	var freq := 220.0 * exp(-t * 4.0) + 40.0
	st.ph += TAU * freq / RATE
	return (sin(st.ph) * 0.6 + _ruido(st, 0.35) * 0.5) * env


static func _raio(t: float, d: float, st: Dictionary) -> float:
	var env := exp(-t * 9.0)
	var crepita := 0.0
	if randf() < 0.08 * exp(-t * 4.0):
		crepita = randf_range(-1.0, 1.0)
	var estalo := randf_range(-1.0, 1.0) * exp(-t * 60.0)
	return (estalo + _ruido(st, 0.6) * env * 0.7 + crepita * 0.6 + sin(TAU * 60.0 * t) * env * 0.3) * 0.9


static func _tronco(t: float, d: float, st: Dictionary) -> float:
	var tum := sin(TAU * (45.0 + 60.0 * exp(-t * 12.0)) * t) * exp(-t * 4.0)
	var lascas := _ruido(st, 0.5) * exp(-t * 7.0) * 0.6
	var rangido := 0.0
	if t > 0.05 and t < 0.6:
		rangido = sin(TAU * (180.0 + sin(t * 40.0) * 30.0) * t) * 0.15 * exp(-t * 3.0)
	return (tum + lascas + rangido) * 0.95


static func _pancada(t: float, d: float, st: Dictionary) -> float:
	var tum := sin(TAU * (38.0 + 90.0 * exp(-t * 18.0)) * t) * exp(-t * 6.0)
	return (tum + _ruido(st, 0.3) * exp(-t * 14.0) * 0.5) * 1.0


static func _bicuda(t: float, d: float, st: Dictionary) -> float:
	var k := t / d
	var env := sin(PI * k)
	return _ruido(st, 0.15 + 0.5 * k) * env * 0.8


static func _transformar(t: float, d: float, st: Dictionary) -> float:
	var k := t / d
	var env := minf(1.0, t * 1.5) * (1.0 if k < 0.8 else (1.0 - k) / 0.2)
	var f1 := 40.0 + 25.0 * sin(t * 1.7)
	st.ph += TAU * f1 / RATE
	st.ph2 += TAU * f1 * 2.01 / RATE
	var urro := (sin(st.ph) * 0.5 + sin(st.ph2) * 0.25) * (0.7 + 0.3 * sin(t * 23.0))
	var madeira := 0.0
	if fmod(t, 0.37) < 0.12:
		madeira = sin(TAU * (260.0 + randf() * 40.0) * t) * 0.2
	return (urro + madeira + _ruido(st, 0.08) * 0.35) * env * 0.85
