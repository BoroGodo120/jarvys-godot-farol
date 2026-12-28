extends Node2D
# =====================================================================
# FAROL DAS MARES - GODOT 4.5 GDScript Completo e Integrado (v4)
# Sistemas: Menu, Tutorial, 3 Fases, Parallax, Chuva, Multitouch Index,
# Coyote Time, Áudio Procedural WAV, Partículas, Vidas (3), Dano/Invulnerabilidade,
# Derrota Real, Recorde ConfigFile, Bonequinho Animado e HUD Definitivo.
# =====================================================================

const SAVE_PATH = "user://farol_save.cfg"

# Estados do Jogo
enum Estado { MENU, TUTORIAL, JOGO, PAUSE, DERROTA, VITORIA }
var estado_atual: int = Estado.MENU

# Variáveis de Jogo e Jogador
var score: int = 0
var vidas: int = 3
var fase_atual: int = 1
var recorde: int = 0
var invulneravel_timer: float = 0.0

# Posição e Física do Jogador
var player_pos: Vector2 = Vector2(200, 500)
var player_vel: Vector2 = Vector2.ZERO
var no_chao: bool = false
var coyote_timer: float = 0.0
var salto_buffer: float = 0.0
var anim_timer: float = 0.0

# Controles Multitouch por Index
var toques_ativos: Dictionary = {}
var btn_esq_pressionado: bool = false
var btn_dir_pressionado: bool = false
var btn_pular_pressionado: bool = false

# Mundo e Câmera
var camera_x: float = 0.0
var largura_mundo: float = 3840.0
var inimigos: Array = []
var particulas: Array = []
var gotas_chuva: Array = []
var audio_player: AudioStreamPlayer = null

# Configurações de Tela e Parallax
const LARGURA_TELA = 1280.0
const ALTURA_TELA = 720.0

func _ready() -> void:
	# Inicialização de áudio e salvamento
	audio_player = AudioStreamPlayer.new()
	add_child(audio_player)
	carregar_jogo()
	iniciar_chuva()
	iniciar_fase(1)

func _process(delta: float) -> void:
	processar_particulas(delta)
	processar_chuva(delta)
	
	if invulneravel_timer > 0:
		invulneravel_timer -= delta
		
	match estado_atual:
		Estado.MENU:
			pass
		Estado.TUTORIAL:
			pass
		Estado.JOGO:
			processar_jogo(delta)
		Estado.PAUSE:
			pass
		Estado.DERROTA:
			pass
		Estado.VITORIA:
			pass
	
	queue_redraw()

func processar_jogo(delta: float) -> void:
	anim_timer += delta
	
	# Coyote Time e Buffer
	if no_chao:
		coyote_timer = 0.12
	else:
		coyote_timer -= delta
		
	if salto_buffer > 0:
		salto_buffer -= delta
	
	# Movimento Horizontal
	var dir: float = 0.0
	if btn_esq_pressionado: dir -= 1.0
	if btn_dir_pressionado: dir += 1.0
	
	# Teclado reserva
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A): dir -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D): dir += 1.0
	
	player_vel.x = move_toward(player_vel.x, dir * 420.0, 1800.0 * delta)
	
	# Pulo
	var quer_pular = btn_pular_pressionado or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_W)
	if quer_pular:
		salto_buffer = 0.15
	
	if salto_buffer > 0 and coyote_timer > 0:
		player_vel.y = -750.0
		no_chao = false
		coyote_timer = 0.0
		salto_buffer = 0.0
		tocar_som_pulo()
		criar_particulas_explosao(player_pos, Color(1, 1, 1))
	
	# Gravidade
	player_vel.y += 1800.0 * delta
	player_pos += player_vel * delta
	
	# Colisão com o solo
	var solo_y = 560.0
	if player_pos.y >= solo_y:
		player_pos.y = solo_y
		player_vel.y = 0.0
		no_chao = true
	else:
		no_chao = false
	
	# Limites do mundo
	player_pos.x = clamp(player_pos.x, 40.0, largura_mundo - 40.0)
	
	# Câmera segue o jogador suavemente
	var alvo_cam_x = player_pos.x - LARGURA_TELA * 0.4
	camera_x = lerp(camera_x, clamp(alvo_cam_x, 0.0, largura_mundo - LARGURA_TELA), 10.0 * delta)
	
	# Atualizar Inimigos
	for inimigo in inimigos:
		inimigo["x"] += inimigo["vel"] * delta
		if inimigo["x"] < inimigo["min_x"] or inimigo["x"] > inimigo["max_x"]:
			inimigo["vel"] *= -1.0
		
		# Colisão com Jogador
		var rect_player = Rect2(player_pos.x - 20, player_pos.y - 50, 40, 50)
		var rect_inimigo = Rect2(inimigo["x"] - 25, 520, 50, 40)
		if rect_player.intersects(rect_inimigo) and invulneravel_timer <= 0:
			sofrer_dano()
	
	# Avanço de fase
	if player_pos.x >= largura_mundo - 100:
		if fase_atual < 3:
			iniciar_fase(fase_atual + 1)
		else:
			estado_atual = Estado.VITORIA
			tocar_som_vitoria()

func sofrer_dano() -> void:
	vidas -= 1
	invulneravel_timer = 1.5
	tocar_som_dano()
	criar_particulas_explosao(player_pos, Color(1, 0.2, 0.2))
	if vidas <= 0:
		estado_atual = Estado.DERROTA
		if score > recorde:
			recorde = score
			salvar_jogo()

func iniciar_fase(f: int) -> void:
	fase_atual = f
	player_pos = Vector2(100, 500)
	player_vel = Vector2.ZERO
	largura_mundo = 3840.0 + (f - 1) * 1200.0
	
	# Gerar inimigos da fase
	inimigos.clear()
	var qtd = 3 + f * 2
	for i in range(qtd):
		var ex = 600.0 + i * 450.0
		inimigos.append({
			"x": ex,
			"min_x": ex - 200.0,
			"max_x": ex + 200.0,
			"vel": 120.0 + f * 30.0
		})

func iniciar_chuva() -> void:
	gotas_chuva.clear()
	for i in range(120):
		gotas_chuva.append({
			"x": randf() * LARGURA_TELA,
			"y": randf() * ALTURA_TELA,
			"vel_y": 600.0 + randf() * 400.0,
			"comprimento": 15.0 + randf() * 15.0
		})

func processar_chuva(delta: float) -> void:
	for gota in gotas_chuva:
		gota["y"] += gota["vel_y"] * delta
		gota["x"] -= 100.0 * delta
		if gota["y"] > ALTURA_TELA:
			gota["y"] = -20.0
			gota["x"] = randf() * LARGURA_TELA

func criar_particulas_explosao(pos: Vector2, cor: Color) -> void:
	for i in range(15):
		var ang = randf() * PI * 2
		var vel = randf() * 300.0
		particulas.append({
			"pos": pos,
			"vel": Vector2(cos(ang), sin(ang)) * vel,
			"vida": 0.6,
			"cor": cor
		})

func processar_particulas(delta: float) -> void:
	var i = particulas.size() - 1
	while i >= 0:
		particulas[i]["pos"] += particulas[i]["vel"] * delta
		particulas[i]["vida"] -= delta
		if particulas[i]["vida"] <= 0:
			particulas.remove_at(i)
		i -= 1

# --- MULTITOUCH POR INDEX ---
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			toques_ativos[event.index] = event.position
			avaliar_toque(event.position, event.index, true)
		else:
			toques_ativos.erase(event.index)
			avaliar_toque(event.position, event.index, false)
		elif event is InputEventScreenDrag:
		toques_ativos[event.index] = event.position
		
	if event is InputEventMouseButton and event.pressed:
		avaliar_toque(event.position, 0, true)

func avaliar_toque(pos: Vector2, index: int, pressed: bool) -> void:
	match estado_atual:
		Estado.MENU:
			if pressed:
				# Botão Jogar
				if Rect2(440, 360, 400, 80).has_point(pos):
					, vidas = 3, 1
					score = 0
					iniciar_fase(1)
					estado_atual = Estado.JOGO
				# Botão Como Jogar / Tutorial
				elif Rect2(440, 470, 400, 80).has_point(pos):
					estado_atual = Estado.TUTORIAL
		Estado.TUTORIAL:
			if pressed and Rect2(440, 580, 400, 80).has_point(pos):
				estado_atual = Estado.MENU
		Estado.DERROTA, Estado.VITORIA:
			if pressed and Rect2(440, 500, 400, 80).has_point(pos):
				score = 0
				vidas = 3
				iniciar_fase(1)
				estado_atual = Estado.JOGO
		Estado.JOGO:
			# Verificar botões virtuais HUD
			if Rect2(1150, 20, 100, 60).has_point(pos):
				if pressed:
					estado_atual = Estado.PAUSE
					return
					
			verificar_controles_tela(pos, pressed)
		Estado.PAUSE:
			if pressed and Rect2(440, 420, 400, 80).has_point(pos):
				estado_atual = Estado.JOGO

func verificar_controles_tela(pos: Vector2, pressed: bool) -> void:
	btn_esq_pressionado = false
	btn_dir_pressionado = false
	btn_pular_pressionado = false
	
	for idx in toques_ativos:
		var p = toques_ativos[idx]
		if p.x < 220 and p.y > 450: btn_esq_pressionado = true
		elif p.x >= 220 and p.x < 440 and p.y > 450: btn_dir_pressionado = true
		elif p.x > 1040 and p.y > 450: btn_pular_pressionado = true

# --- RENDERIZAÇÃO VISUAL (DRAW) ---
func _draw() -> void:
	draw_ceu_parallax()
	
	match estado_atual:
		Estado.MENU:
			draw_menu()
		Estado.TUTORIAL:
			draw_tutorial()
		Estado.JOGO, Estado.PAUSE:
			draw_cenario_jogo()
			draw_hud()
			if estado_atual == Estado.PAUSE:
				draw_pause()
		Estado.DERROTA:
			draw_derrota()
		Estado.VITORIA:
			draw_vitoria()
				
draw_chuva()

func draw_ceu_parallax() -> void:
	# Céu noturno com gradiente
	draw_rect(Rect2(0, 0, LARGURA_TELA, ALTURA_TELA), Color(0.04, 0.08, 0.15))
	
	# Camadas Parallax
	var p1 = fmod(camera_x * 0.2, LARGURA_TELA)
	draw_rect(Rect2(-p1, 350, LARGURA_TELA, 250), Color(0.08, 0.14, 0.25))
	draw_rect(Rect2(LARGURA_TELA - p1, 350, LARGURA_TELA, 250), Color(0.08, 0.14, 0.25))
	
	var p2 = fmod(camera_x * 0.5, LARGURA_TELA)
	draw_rect(Rect2(-p2, 450, LARGURA_TELA, 150), Color(0.12, 0.20, 0.35))
	draw_rect(Rect2(LARGURA_TELA - p2, 450, LARGURA_TELA, 150), Color(0.12, 0.20, 0.35))

func draw_cenario_jogo() -> void:
	# Chão
	var chao_screen_x = -fmod(camera_x, 100.0)
	for i in range(int(LARGURA_TELA / 100) + 3):
		var rx = chao_screen_x + (i - 1) * 100
		draw_rect(Rect2(rx, 600, 102, 120), Color(0.15, 0.25, 0.20) if i % 2 == 0 else Color(0.12, 0.22, 0.18))
		draw_line(Vector2(rx, 600), Vector2(rx + 100, 600), Color(0.3, 0.7, 0.5), 3)
	
	# Inimigos
	for inimigo in inimigos:
		var sx = inimigo["x"] - camera_x
		if sx > -50 and sx < LARGURA_TELA + 50:
			draw_rect(Rect2(sx - 25, 520, 50, 40), Color(0.9, 0.3, 0.3))
			draw_circle(Vector2(sx - 10, 535), 6, Color.WHITE)
			draw_circle(Vector2(sx + 10, 535), 6, Color.WHITE)
			draw_circle(Vector2(sx - 10, 535), 2, Color.BLACK)
			draw_circle(Vector2(sx + 10, 535), 2, Color.BLACK)
	
	# Bonequinho Animado (Jogador)
	var px = player_pos.x - camera_x
	var py = player_pos.y
	var cor_jogador = Color(1, 0.4, 0.4) if invulneravel_timer > 0 and int(invulneravel_timer * 15) % 2 == 0 else Color(0.2, 0.8, 1.0)
	
	# Corpo e Cabeça
	draw_circle(Vector2(px, py - 35), 14, cor_jogador)
	draw_rect(Rect2(px - 10, py - 22, 20, 26), cor_jogador)
	
	# Pernas animadas
	var balanco = sin(anim_timer * 15.0) * 8.0 if abs(player_vel.x) > 10 else 0.0
	draw_line(Vector2(px - 5, py + 4), Vector2(px - 8 + balanco, py + 20), cor_jogador, 4)
	draw_line(Vector2(px + 5, py + 4), Vector2(px + 8 - balanco, py + 20), cor_jogador, 4)
	
	# Partículas
	for pt in particulas:
		var psx = pt["pos"].x - camera_x
		draw_circle(Vector2(psx, pt["pos"].y), 4, pt["cor"])

func draw_chuva() -> void:
	for gota in gotas_chuva:
		draw_line(Vector2(gota["x"], gota["y"]), Vector2(gota["x"] - 5, gota["y"] + gota["comprimento"]), Color(0.6, 0.8, 1.0, 0.4), 1.5)

func draw_menu() -> void:
	draw_rect(Rect2(0, 0, LARGURA_TELA, ALTURA_TELA), Color(0.02, 0.05, 0.1, 0.85))
	draw_string(ThemeDB.fallback_font, Vector2(LARGURA_TELA/2 - 240, 180), "FAROL DAS MARES", HORIZONTAL_ALIGNMENT_CENTER, 480, 56, Color(1, 0.9, 0.4))
	draw_string(ThemeDB.fallback_font, Vector2(LARGURA_TELA/2 - 200, 240), "Aventura Noturna na Costa", HORIZONTAL_ALIGNMENT_CENTER, 400, 24, Color(0.7, 0.8, 0.9))
	
	# Botão Jogar
	draw_rect(Rect2(440, 360, 400, 80), Color(0.2, 0.7, 0.4), true)
	draw_rect(Rect2(440, 360, 400, 80), Color(0.4, 0.9, 0.6), false, 3)
	draw_string(ThemeDB.fallback_font, Vector2(440, 412), "JOGAR", HORIZONTAL_ALIGNMENT_CENTER, 400, 32, Color.WHITE)
	
	# Botão Como Jogar
	draw_rect(Rect2(440, 470, 400, 80), Color(0.2, 0.4, 0.7), true)
	draw_rect(Rect2(440, 470, 400, 80), Color(0.4, 0.6, 0.9), false, 3)
	draw_string(ThemeDB.fallback_font, Vector2(440, 522), "COMO JOGAR", HORIZONTAL_ALIGNMENT_CENTER, 400, 32, Color.WHITE)
	
	draw_string(ThemeDB.fallback_font, Vector2(440, 640), "Recorde: %d" % recorde, HORIZONTAL_ALIGNMENT_CENTER, 400, 24, Color(0.9, 0.9, 0.5))

func draw_tutorial() -> void:
	draw_rect(Rect2(0, 0, LARGURA_TELA, ALTURA_TELA), Color(0.02, 0.05, 0.1, 0.92))
	draw_string(ThemeDB.fallback_font, Vector2(LARGURA_TELA/2 - 240, 120), "COMO JOGAR", HORIZONTAL_ALIGNMENT_CENTER, 480, 48, Color(1, 0.9, 0.4))
	
	var instrucoes = [
		"• Use os botões esquerdo/direito na tela para mover.",
		"• Use o botão de pulo para saltar (inclui Coyote Time).",
		"• Desvie dos perigos e monstros da costa em 3 fases.",
		"• Você possui 3 vidas. Ao perder todas, é Game Over.",
		"• Alcance o final da 3ª fase para vencer a aventura!"
	]
	var y_pos = 200
	for linha in instrucoes:
		draw_string(ThemeDB.fallback_font, Vector2(160, y_pos), linha, HORIZONTAL_ALIGNMENT_LEFT, 960, 22, Color(0.9, 0.9, 0.9))
		y_pos += 60
	
	# Botão Voltar
	draw_rect(Rect2(440, 580, 400, 80), Color(0.7, 0.3, 0.3), true)
	draw_rect(Rect2(440, 580, 400, 80), Color(0.9, 0.5, 0.5), false, 3)
	draw_string(ThemeDB.fallback_font, Vector2(440, 632), "VOLTAR AO MENU", HORIZONTAL_ALIGNMENT_CENTER, 400, 28, Color.WHITE)

func draw_hud() -> void:
	# HUD Superior
	draw_rect(Rect2(20, 20, 320, 60), Color(0.05, 0.1, 0.2, 0.8))
	draw_string(ThemeDB.fallback_font, Vector2(30, 58), "FASE: %d/3   VIDAS: %d" % [fase_atual, vidas], HORIZONTAL_ALIGNMENT_LEFT, 300, 24, Color(1, 1, 1))
	
	# Botão Pause
	draw_rect(Rect2(1150, 20, 100, 60), Color(0.3, 0.3, 0.4), true)
	draw_string(ThemeDB.fallback_font, Vector2(1150, 58), "PAUSE", HORIZONTAL_ALIGNMENT_CENTER, 100, 22, Color.WHITE)
	
	# Controles Virtuais na Tela (Toque)
	draw_rect(Rect2(20, 520, 180, 180), Color(0.2, 0.2, 0.3, 0.4), true)
	draw_string(ThemeDB.fallback_font, Vector2(20, 615), "< ESQ", HORIZONTAL_ALIGNMENT_CENTER, 180, 28, Color.WHITE)
	
	draw_rect(Rect2(220, 520, 180, 180), Color(0.2, 0.2, 0.3, 0.4), true)
	draw_string(ThemeDB.fallback_font, Vector2(220, 615), "DIR >", HORIZONTAL_ALIGNMENT_CENTER, 180, 28, Color.WHITE)
	
	draw_rect(Rect2(1080, 520, 180, 180), Color(0.3, 0.5, 0.7, 0.4), true)
	draw_string(ThemeDB.fallback_font, Vector2(1080, 615), "PULAR", HORIZONTAL_ALIGNMENT_CENTER, 180, 28, Color.WHITE)

func draw_pause() -> void:
	draw_rect(Rect2(0, 0, LARGURA_TELA, ALTURA_TELA), Color(0, 0, 0, 0.7))
	draw_string(ThemeDB.fallback_font, Vector2(LARGURA_TELA/2 - 200, 260), "JOGO PAUSADO", HORIZONTAL_ALIGNMENT_CENTER, 400, 40, Color.WHITE)
	
	draw_rect(Rect2(440, 420, 400, 80), Color(0.2, 0.7, 0.4), true)
	draw_string(ThemeDB.fallback_font, Vector2(440, 472), "RETOMAR", HORIZONTAL_ALIGNMENT_CENTER, 400, 32, Color.WHITE)

func draw_derrota() -> void:
	draw_rect(Rect2(0, 0, LARGURA_TELA, ALTURA_TELA), Color(0.2, 0.02, 0.02, 0.9))
	draw_string(ThemeDB.fallback_font, Vector2(LARGURA_TELA/2 - 240, 200), "DERROTA", HORIZONTAL_ALIGNMENT_CENTER, 480, 56, Color(1, 0.3, 0.3))
	draw_string(ThemeDB.fallback_font, Vector2(LARGURA_TELA/2 - 200, 280), "O farol se apagou nas marés...", HORIZONTAL_ALIGNMENT_CENTER, 400, 24, Color(0.9, 0.8, 0.8))
	
	draw_rect(Rect2(440, 500, 400, 80), Color(0.7, 0.3, 0.3), true)
	draw_string(ThemeDB.fallback_font, Vector2(440, 552), "REINICIAR", HORIZONTAL_ALIGNMENT_CENTER, 400, 32, Color.WHITE)

func draw_vitoria() -> void:
	draw_rect(Rect2(0, 0, LARGURA_TELA, ALTURA_TELA), Color(0.02, 0.2, 0.1, 0.9))
	draw_string(ThemeDB.fallback_font, Vector2(LARGURA_TELA/2 - 240, 200), "VITÓRIA!", HORIZONTAL_ALIGNMENT_CENTER, 480, 56, Color(0.4, 1, 0.6))
	draw_string(ThemeDB.fallback_font, Vector2(LARGURA_TELA/2 - 200, 280), "Você salvou o Farol das Marés!", HORIZONTAL_ALIGNMENT_CENTER, 400, 24, Color(0.8, 1, 0.9))
	
	draw_rect(Rect2(440, 500, 400, 80), Color(0.2, 0.7, 0.4), true)
	draw_string(ThemeDB.fallback_font, Vector2(440, 552), "JOGAR NOVAMENTE", HORIZONTAL_ALIGNMENT_CENTER, 400, 32, Color.WHITE)

# --- ÁUDIO PROCEDURAL WAV ---
func tocar_som_pulo() -> void:
	gerar_e_tocar_wav(400.0, 700.0, 0.12)

func tocar_som_dano() -> void:
	gerar_e_tocar_wav(220.0, 110.0, 0.25)

func tocar_som_vitoria() -> void:
	gerar_e_tocar_wav(523.25, 880.0, 0.4)

func gerar_e_tocar_wav(freq_inicio: float, freq_fim: float, duracao: float) -> void:
	var sample_rate = 22050
	var num_samples = int(sample_rate * duracao)
	var pcm = PackedByteArray()
	pcm.resize(num_samples * 2)
	
	for i in range(num_samples):
		var t = float(i) / sample_rate
		var prog = t / duracao
		var freq = lerp(freq_inicio, freq_fim, prog)
		var sample = sin(t * freq * TAU) * exp(-3.0 * prog)
		var val = int(clamp(sample * 32767.0, -32768, 32767))
		pcm.encode_s16(i * 2, val)
	
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = pcm
	audio_player.stream = wav
	audio_player.play()

# --- SALVAMENTO CONFIGFILE ---
func salvar_jogo() -> void:
	var config = ConfigFile.new()
	config.set_value("jogo", "recorde", recorde)
	config.save(SAVE_PATH)

func dar_jogo_salvo() -> void:
	carregar_jogo()

func carregar_jogo() -> void:
	var config = ConfigFile.new()
	var err = config.load(SAVE_PATH)
	if err == OK:
		recorde = config.get_value("jogo", "recorde", 0)
