extends Node2D

var score: int = 0
var vidas: int = 3
var estado: String = "MENU"
var player_pos: Vector2 = Vector2(100, 500)
var player_vel: Vector2 = Vector2(0, 0)
var no_chao: bool = false
var camera_x: float = 0.0
var inimigos: Array = []
var particulas: Array = []
var boss_vida: int = 700
var boss_ativo: bool = false
var pausado: bool = false
var audio_player: AudioStreamPlayer = null
var fase_atual: int = 1
var max_fases: int = 10
var checkpoint_x: float = 100.0
var touches_ativos: Dictionary = {}
var log_eventos: Array = []
var dados_mundo: Dictionary = {}
var inventario: Dictionary = {"moedas": 0, "powerups": 3, "conquistas": []}
var buffer_audio: PackedByteArray = PackedByteArray()
var tempo_jogo: float = 0.0
var combo_ataque: int = 0
var efeito_flash: float = 0.0
var estatisticas: Dictionary = {"saltos": 0, "inimigos_derrotados": 0, "dano_recebido": 0}

func _ready() -> void:
	set_process(true)
	set_physics_process(true)
	audio_player = AudioStreamPlayer.new()
	add_child(audio_player)
	_inicializar_mundo_completo()
	_carregar_progresso_usuario()
	_gerar_buffer_audio_wav()

func _process(delta: float) -> void:
	if pausado:
		queue_redraw()
		return
	tempo_jogo += delta
	if efeito_flash > 0.0:
		efeito_flash -= delta
	
	if estado == "MENU":
		_atualizar_menu_logica(delta)
	elif estado == "JOGO":
		_atualizar_jogo_logica(delta)
		_verificar_colisoes_detalhadas(delta)
		_atualizar_ia_inimigos(delta)
		_atualizar_boss_combate(delta)
		_atualizar_estatisticas_tempo(delta)
	elif estado == "VITORIA":
		_atualizar_vitoria_logica(delta)
	elif estado == "DERROTA":
		_atualizar_derrota_logica(delta)
	
	_atualizar_particulas_sistema(delta)
	_atualizar_logica_camera(delta)
	queue_redraw()

func _physics_process(delta: float) -> void:
	if estado != "JOGO" or pausado:
		return
	player_vel.y += 1400.0 * delta
	player_pos += player_vel * delta
	var chao_y = 580.0
	if player_pos.y >= chao_y:
		player_pos.y = chao_y
		player_vel.y = 0.0
		no_chao = true
	else:
		no_chao = false

func _inicializar_mundo_completo() -> void:
	inimigos.clear()
	for f in range(1, max_fases + 1):
		var lista = []
		for i in range(120):
			var px = 800.0 + (f - 1) * 6500.0 + i * 105.0
			lista.append({
				"id": i,
				"fase": f,
				"pos": Vector2(px, 550.0),
				"vel": 200.0 + f * 55.0,
				"min_x": px - 400.0,
				"max_x": px + 400.0,
				"ativo": true,
				"vida": 4,
				"estado": "patrulha",
				"tipo": i % 5
			})
		dados_mundo[str(f)] = lista
	inimigos = dados_mundo[str(fase_atual)]

func _atualizar_ia_inimigos(delta: float) -> void:
	for inimigo in inimigos:
		if inimigo["ativo"]:
			var st = inimigo["estado"]
			if st == "patrulha":
				inimigo["pos"].x += inimigo["vel"] * delta
				if abs(inimigo["pos"].x - player_pos.x) < 550:
					inimigo["estado"] = "perseguir"
				elif inimigo["pos"].x < inimigo["min_x"] or inimigo["pos"].x > inimigo["max_x"]:
					inimigo["vel"] *= -1.0
			elif st == "perseguir":
				var direcao = sign(player_pos.x - inimigo["pos"].x)
				inimigo["pos"].x += direcao * 240.0 * delta
				if abs(inimigo["pos"].x - player_pos.x) > 1000:
					inimigo["estado"] = "patrulha"

func _atualizar_boss_combate(delta: float) -> void:
	if boss_ativo:
		boss_vida -= int(delta * 20.0)
		score += 20
		if boss_vida <= 0:
			if fase_atual < max_fases:
				fase_atual += 1
				_inicializar_mundo_completo()
				player_pos = Vector2(100, 580)
				boss_ativo = false
				boss_vida = 700 + fase_atual * 200
				score += 3000
				inventario["moedas"] += 150
			else:
				estado = "VITORIA"

func _verificar_colisoes_detalhadas(delta: float) -> void:
	for inimigo in inimigos:
		if inimigo["ativo"] and player_pos.distance_to(inimigo["pos"]) < 50:
			if player_vel.y > 0 and player_pos.y < inimigo["pos"].y:
				inimigo["vida"] -= 1
				player_vel.y = -700.0
				score += 600
				combo_ataque += 1
				estatisticas["inimigos_derrotados"] += 1
				_criar_particulas_explosao(inimigo["pos"], Color(1, 0.95, 0.4))
				if inimigo["vida"] <= 0:
					inimigo["ativo"] = false
					score += 1200
					inventario["moedas"] += 15
			else:
				vidas -= 1
				player_pos.x -= 200.0
				efeito_flash = 0.6
				combo_ataque = 0
				estatisticas["dano_recebido"] += 1
				_criar_particulas_explosao(player_pos, Color(1, 0.2, 0.2))
				if vidas <= 0:
					estado = "DERROTA"

func _atualizar_particulas_sistema(delta: float) -> void:
	var i = particulas.size() - 1
	while i >= 0:
		particulas[i]["pos"] += particulas[i]["vel"] * delta
		particulas[i]["vida"] -= delta
		if particulas[i]["vida"] <= 0:
			particulas.remove_at(i)
		i -= 1

func _atualizar_logica_camera(delta: float) -> void:
	var target_x = player_pos.x - 400.0
	camera_x = lerp(camera_x, clamp(target_x, 0.0, 30000.0), delta * 9.0)

func _atualizar_menu_logica(delta: float) -> void:
	score = 0
	vidas = 3
	player_pos = Vector2(100, 580)

func _atualizar_jogo_logica(delta: float) -> void:
	if player_pos.x > 6500.0 and not boss_ativo:
		boss_ativo = true
		log_eventos.append("Chefao final ativado na fase " + str(fase_atual))
		score += 4000

func _atualizar_estatisticas_tempo(delta: float) -> void:
	if int(tempo_jogo) % 10 == 0:
		score += 1

func _atualizar_vitoria_logica(delta: float) -> void:
	pass

func _atualizar_derrota_logica(delta: float) -> void:
	pass

func _criar_particulas_explosao(pos: Vector2, cor: Color) -> void:
	for i in range(40):
		particulas.append({
			"pos": pos,
			"vel": Vector2(randf_range(-800, 800), randf_range(-900, -250)),
			"vida": 1.5,
			"cor": cor
		})

func _gerar_buffer_audio_wav() -> void:
	buffer_audio = PackedByteArray()
	for i in range(30000):
		var amostra = int(sin(i * 0.04) * 127 + 128)
		buffer_audio.append(amostra)
	var stream = AudioStreamWAV.new()
	stream.data = buffer_audio
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = 22050
	audio_player.stream = stream
	audio_player.play()

func _salvar_progresso_usuario() -> void:
	var cfg = ConfigFile.new()
	cfg.set_value("dados", "score", score)
	cfg.set_value("dados", "vidas", vidas)
	cfg.set_value("dados", "fase", fase_atual)
	cfg.set_value("dados", "moedas", inventario["moedas"])
	cfg.set_value("dados", "saltos", estatisticas["saltos"])
	cfg.set_value("dados", "derrotas_inimigos", estatisticas["inimigos_derrotados"])
	cfg.save("user://farol_save_definitivo.cfg")

func _carregar_progresso_usuario() -> void:
	var cfg = ConfigFile.new()
	var err = cfg.load("user://farol_save_definitivo.cfg")
	if err == OK:
		score = cfg.get_value("dados", "score", 0)
		vidas = cfg.get_value("dados", "vidas", 3)
		fase_atual = cfg.get_value("dados", "fase", 1)
		inventario["moedas"] = cfg.get_value("dados", "moedas", 0)
		estatisticas["saltos"] = cfg.get_value("dados", "saltos", 0)
		estatisticas["inimigos_derrotados"] = cfg.get_value("dados", "derrotas_inimigos", 0)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			touches_ativos[event.index] = event.position
			if estado == "MENU":
				estado = "JOGO"
				_inicializar_mundo_completo()
				audio_player.play()
			elif estado == "JOGO":
				_processar_multitouch_comandos()
		else:
			touches_ativos.erase(event.index)

func _processar_multitouch_comandos() -> void:
	for idx in touches_ativos:
		var pos = touches_ativos[idx]
		if pos.x > 640 and no_chao:
			player_vel.y = -820.0
			estatisticas["saltos"] += 1
			_criar_particulas_explosao(player_pos, Color(0.2, 0.95, 1.0))
		elif pos.x < 250 and pos.y < 150:
			pausado = not pausado
		elif pos.x > 1030 and pos.y < 150:
			_salvar_progresso_usuario()

func _draw() -> void:
	var cor_fundo = Color(0.01, 0.04, 0.1)
	if efeito_flash > 0.0:
		cor_fundo = Color(0.35, 0.05, 0.05)
	draw_rect(Rect2(0, 0, 1280, 720), cor_fundo)
	
	for c in range(6):
		var ox = fmod(camera_x * (0.15 + c * 0.08), 1280)
		draw_rect(Rect2(-ox, 200 + c * 45, 1280, 320), Color(0.04 + c * 0.02, 0.12 + c * 0.03, 0.28 + c * 0.04, 0.35))
	
	var chao_draw_x = fmod(camera_x, 1280)
	draw_rect(Rect2(-chao_draw_x, 580, 2560, 140), Color(0.1, 0.22, 0.16))
	
	var p_screen = player_pos - Vector2(camera_x, 0)
	draw_circle(p_screen + Vector2(0, -35), 14, Color(1, 0.92, 0.8))
	draw_line(p_screen + Vector2(0, -21), p_screen + Vector2(0, 12), Color(0.2, 0.5, 0.9), 7)
	draw_line(p_screen + Vector2(0, 12), p_screen + Vector2(-12, 38), Color(0.1, 0.1, 0.2), 6)
	draw_line(p_screen + Vector2(0, 12), p_screen + Vector2(12, 38), Color(0.1, 0.1, 0.2), 6)
	
	for inimigo in inimigos:
		if inimigo["ativo"]:
			var e_screen = inimigo["pos"] - Vector2(camera_x, 0)
			if e_screen.x >= -150 and e_screen.x <= 1450:
				draw_rect(Rect2(e_screen.x - 18, e_screen.y - 35, 36, 36), Color(0.9, 0.18, 0.18))
				draw_circle(e_screen + Vector2(0, -25), 6, Color(1, 1, 1))
	
	for pt in particulas:
		var pt_sc = pt["pos"] - Vector2(camera_x, 0)
		draw_circle(pt_sc, 4, pt["cor"])
	
	draw_rect(Rect2(0, 0, 1280, 80), Color(0, 0, 0, 0.6))
	draw_string(ThemeDB.fallback_font, Vector2(30, 50), "SCORE: " + str(score), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1))
	draw_string(ThemeDB.fallback_font, Vector2(260, 50), "VIDAS: " + str(vidas), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.3, 0.3))
	draw_string(ThemeDB.fallback_font, Vector2(460, 50), "FASE: " + str(fase_atual) + "/" + str(max_fases), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.3, 1, 0.8))
	draw_string(ThemeDB.fallback_font, Vector2(700, 50), "MOEDAS: " + str(inventario["moedas"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.85, 0.2))
	
	draw_rect(Rect2(20, 20, 140, 60), Color(0.2, 0.2, 0.4, 0.8))
	draw_string(ThemeDB.fallback_font, Vector2(40, 58), "PAUSA", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1))
	
	draw_rect(Rect2(1120, 20, 140, 60), Color(0.2, 0.4, 0.2, 0.8))
	draw_string(ThemeDB.fallback_font, Vector2(1145, 58), "SALVAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1))
	
	if boss_ativo:
		draw_rect(Rect2(340, 100, 600, 30), Color(0.2, 0, 0, 0.8))
		draw_rect(Rect2(340, 100, int(600.0 * (float(boss_vida) / 900.0)), 30), Color(0.9, 0.1, 0.1))
		draw_string(ThemeDB.fallback_font, Vector2(510, 122), "CHEFAO SUPREMO DAS MARES", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1))
	
	if estado == "MENU":
		draw_rect(Rect2(200, 120, 880, 480), Color(0.04, 0.04, 0.12, 0.96))
		draw_string(ThemeDB.fallback_font, Vector2(380, 250), "FAROL DAS MARES", HORIZONTAL_ALIGNMENT_LEFT, -1, 52, Color(1, 1, 1))
		draw_string(ThemeDB.fallback_font, Vector2(440, 350), "TOQUE EM QUALQUER LUGAR PARA JOGAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.8, 0.8, 0.8))
		draw_string(ThemeDB.fallback_font, Vector2(430, 420), "DIREITA: PULAR | ESQUERDA: PAUSA / SALVAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.6, 0.8, 1))
	
	if pausado:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.7))
		draw_string(ThemeDB.fallback_font, Vector2(500, 370), "JOGO PAUSADO", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(1, 1, 1))
	
	if estado == "VITORIA":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.85))
		draw_string(ThemeDB.fallback_font, Vector2(480, 360), "VOCE VENCEU!", HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Color(0.2, 1, 0.4))
	
	if estado == "DERROTA":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.85))
		draw_string(ThemeDB.fallback_font, Vector2(480, 360), "FIM DE JOGO", HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Color(1, 0.2, 0.2))
