extends Node2D

var vp: Vector2 = Vector2(1280, 720)
var state: String = "MENU"
var score: int = 0
var lives: int = 3
var level: int = 1
var player_pos: Vector2 = Vector2(200, 500)
var player_vel: Vector2 = Vector2.ZERO
var is_grounded: bool = false
var camera_x: float = 0.0
var touches: Dictionary = {}
var audio_player: AudioStreamPlayer
var particles: Array = []
var enemies: Array = []
var collectibles: Array = []
var platforms: Array = []
var checkpoints: Array = []
var current_checkpoint: Vector2 = Vector2(200, 500)
var boss_active: bool = false
var boss_hp: int = 200
var boss_pos: Vector2 = Vector2(5000, 400)
var game_time: float = 0.0
var tutorial_timer: float = 5.0
var screen_shake: float = 0.0

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	audio_player = AudioStreamPlayer.new()
	add_child(audio_player)
	_init_level()

func _init_level():
	enemies.clear()
	collectibles.clear()
	platforms.clear()
	checkpoints.clear()
	
	for i in range(25):
		enemies.append({"pos": Vector2(900 + i * 500, 520), "vel": 2.0 + (i % 3) * 0.5, "type": "crab", "alive": true, "hp": 1})
	
	for i in range(20):
		collectibles.append({"pos": Vector2(600 + i * 350, 320 + sin(i) * 120), "collected": false, "type": "star"})
	
	for i in range(12):
		platforms.append({"rect": Rect2(1200 + i * 750, 420 - (i % 3) * 60, 220, 24), "type": "moving"})
	
	for i in range(4):
		checkpoints.append({"pos": Vector2(1500 + i * 1200, 500), "activated": false})

func _process(delta):
	vp = get_viewport_rect().size
	game_time += delta
	if screen_shake > 0:
		screen_shake -= delta
	
	if state == "PLAYING":
		_update_game(delta)
		_update_particles(delta)
	
	queue_redraw()

func _update_game(delta):
	var move_dir = 0.0
	var jump_pressed = false
	
	for id in touches:
		var t = touches[id]
		if t.x < vp.x * 0.2:
			move_dir = -1.0
		elif t.x > vp.x * 0.2 and t.x < vp.x * 0.4:
			move_dir = 1.0
		if t.x > vp.x * 0.75 and t.y > vp.y * 0.5:
			jump_pressed = true

	if Input.is_action_pressed("ui_left"): move_dir = -1.0
	if Input.is_action_pressed("ui_right"): move_dir = 1.0
	if Input.is_action_pressed("ui_accept") or Input.is_action_pressed("ui_up"): jump_pressed = true

	player_vel.x = move_dir * 460.0
	player_vel.y += 1600.0 * delta
	
	if jump_pressed and is_grounded:
		player_vel.y = -680.0
		is_grounded = false
		_spawn_particles(player_pos, Color(1, 1, 1), 8)
		_play_sound(520, 0.1)

	player_pos += player_vel * delta
	
	var ground_y = vp.y - 140.0
	if player_pos.y >= ground_y:
		player_pos.y = ground_y
		player_vel.y = 0.0
		is_grounded = true

	# Colisão com plataformas
	for p in platforms:
		var r = p["rect"]
		if player_pos.x >= r.position.x and player_pos.x <= r.position.x + r.size.x:
			if player_vel.y > 0 and player_pos.y >= r.position.y and player_pos.y <= r.position.y + 20:
				player_pos.y = r.position.y
				player_vel.y = 0.0
				is_grounded = true

	camera_x = clamp(player_pos.x - vp.x * 0.3, 0.0, 6000.0)

	# Inimigos
	for e in enemies:
		if e.alive:
			e.pos.x += e.vel * sin(game_time * 2.0)
			if abs(player_pos.x - e.pos.x) < 45 and abs(player_pos.y - e.pos.y) < 45:
				if player_vel.y > 0 and player_pos.y < e.pos.y + 10:
					e.alive = false
					player_vel.y = -500.0
					score += 250
					screen_shake = 0.2
					_spawn_particles(e.pos, Color(1, 0.2, 0.2), 12)
					_play_sound(880, 0.15)
				else:
					_damage_player()

	# Coletáveis
	for c in collectibles:
		if not c.collected and player_pos.distance_to(c.pos) < 45:
			c.collected = true
			score += 100
			_spawn_particles(c.pos, Color(1, 0.9, 0.2), 10)
			_play_sound(1046, 0.1)

	# Checkpoints
	for cp in checkpoints:
		if not cp["activated"] and abs(player_pos.x - cp["pos"].x) < 50:
			cp["activated"] = true
			current_checkpoint = cp["pos"]
			score += 500
			_play_sound(1318, 0.3)

	# Chefe Final
	if player_pos.x > 4800 and not boss_active:
		boss_active = true

	if boss_active and boss_hp > 0:
		if abs(player_pos.x - boss_pos.x) < 60 and abs(player_pos.y - boss_pos.y) < 60:
			if player_vel.y > 0 and player_pos.y < boss_pos.y:
				boss_hp -= 10
				player_vel.y = -550.0
				screen_shake = 0.3
				_play_sound(300, 0.2)
				if boss_hp <= 0:
					state = "VICTORY"
					score += 5000
			else:
				_damage_player()

func _damage_player():
	livers_func_loss()

func livers_func_loss():
	lives -= 1
	screen_shake = 0.4
	player_pos = current_checkpoint
	player_vel = Vector2.ZERO
	_play_sound(180, 0.5)
	if lives <= 0:
		state = "GAMEOVER"

func _spawn_particles(pos: Vector2, color: Color, count: int):
	for i in range(count):
		var angle = randf() * TAU
		var speed = randf_range(50, 200)
		particles.append({
			"pos": pos,
			"vel": Vector2(cos(angle), sin(angle)) * speed,
			"color": color,
			"life": 0.5,
			"size": randf_range(3, 7)
		})

func _update_particles(delta):
	for i in range(particles.size() - 1, -1, -1):
		var p = particles[i]
		p["pos"] += p["vel"] * delta
		p["life"] -= delta
		if p["life"] <= 0:
			particles.remove_at(i)

func _play_sound(freq: float, duration: float):
	var sample_rate = 22050
	var frames = int(sample_rate * duration)
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	var data = PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var t = float(i) / sample_rate
		var val = int(sin(t * freq * TAU) * 32767 * exp(-t * 4.0))
		data.encode_s16(i * 2, val)
	wav.data = data
	audio_player.stream = wav
	audio_player.play()

func _input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			touches[event.index] = event.position
			if state == "MENU":
				if event.position.x > vp.x * 0.3 and event.position.x < vp.x * 0.7 and event.position.y > vp.y * 0.55 and event.position.y < vp.y * 0.7:
					state = "PLAYING"
					_play_sound(600, 0.2)
			elif state == "PAUSED":
				if event.position.x > vp.x * 0.3 and event.position.x < vp.x * 0.7 and event.position.y > vp.y * 0.45 and event.position.y < vp.y * 0.55:
					state = "PLAYING"
				elif event.position.x > vp.x * 0.3 and event.position.x < vp.x * 0.7 and event.position.y > vp.y * 0.6 and event.position.y < vp.y * 0.7:
					state = "MENU"
			elif state == "GAMEOVER" or state == "VICTORY":
				if event.position.x > vp.x * 0.3 and event.position.x < vp.x * 0.7 and event.position.y > vp.y * 0.6 and event.position.y < vp.y * 0.75:
					state = "MENU"
					lives = 3
					score = 0
					_init_level()
			else:
				# Botão de Pausa
				if event.position.x > vp.x - 120 and event.position.y < 90:
					state = "PAUSED"
		else:
			touches.erase(event.index)

	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			if state == "PLAYING": state = "PAUSED"
			elif state == "PAUSED": state = "PLAYING"

func _draw():
	var shake_offset = Vector2(randf_range(-screen_shake, screen_shake), randf_range(-screen_shake, screen_shake)) * 20.0 if screen_shake > 0 else Vector2.ZERO
	
	# Fundo Dinâmico Céu/Mar
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.08, 0.12, 0.25))
	
	# Parallax Nuvens
	for i in range(15):
		var px = fmod(float(i * 400) - camera_x * 0.2 + shake_offset.x, vp.x + 300) - 150
		var py = 80.0 + (i * 45) % 250
		draw_circle(Vector2(px, py), 25, Color(1, 1, 1, 0.15))

	if state == "MENU":
		draw_string(ThemeDB.fallback_font, Vector2(vp.x * 0.5 - 220, vp.y * 0.3), "FAROL DAS MARES", HORIZONTAL_ALIGNMENT_CENTER, -1, 56, Color(1, 1, 1))
		draw_string(ThemeDB.fallback_font, Vector2(vp.x * 0.5 - 180, vp.y * 0.38), "Aventura Marinha Épica", HORIZONTAL_ALIGNMENT_CENTER, -1, 24, Color(0.7, 0.9, 1.0))
		
		# Botão Iniciar
		draw_rect(Rect2(vp.x * 0.3, vp.y * 0.55, vp.x * 0.4, 90), Color(0.2, 0.6, 0.4))
		draw_string(ThemeDB.fallback_font, Vector2(vp.x * 0.5 - 70, vp.y * 0.615), "INICIAR JOGO", HORIZONTAL_ALIGNMENT_CENTER, -1, 32, Color(1, 1, 1))
		return

	# Mundo do Jogo com Offset de Câmera
	var ground_y = vp.y - 140.0
	draw_rect(Rect2(-camera_x + shake_offset.x, ground_y, 8000, 200), Color(0.15, 0.35, 0.2))

	# Plataformas
	for p in platforms:
		var r = p["rect"]
		draw_rect(Rect2(r.position.x - camera_x + shake_offset.x, r.position.y, r.size.x, r.size.y), Color(0.5, 0.3, 0.2))

	# Checkpoints
	for cp in checkpoints:
		var cp_col = Color(0, 1, 0) if cp["activated"] else Color(0.5, 0.5, 0.5)
		draw_rect(Rect2(cp["pos"].x - camera_x + shake_offset.x - 10, ground_y - 80, 20, 80), cp_col)

	# Coletáveis
	for c in collectibles:
		if not c.collected:
			draw_circle(c["pos"] - Vector2(camera_x, 0) + shake_offset, 14, Color(1, 0.85, 0.1))

	# Inimigos
	for e in enemies:
		if e.alive:
			var e_pos = e["pos"] - Vector2(camera_x, 0) + shake_offset
			draw_rect(Rect2(e_pos.x - 22, e_pos.y - 22, 44, 44), Color(0.85, 0.2, 0.2))
			draw_circle(e_pos + Vector2(-10, -10), 6, Color(1, 1, 1))
			draw_circle(e_pos + Vector2(10, -10), 6, Color(1, 1, 1))

	# Chefe
	if boss_active and boss_hp > 0:
		var b_pos = boss_pos - Vector2(camera_x, 0) + shake_offset
		draw_rect(Rect2(b_pos.x - 50, b_pos.y - 50, 100, 100), Color(0.7, 0.1, 0.7))
		# Barra de Vida do Chefe
		draw_rect(Rect2(vp.x * 0.5 - 200, 70, 400, 25), Color(0.2, 0.2, 0.2))
		draw_rect(Rect2(vp.x * 0.5 - 200, 70, 400 * (boss_hp / 200.0), 25), Color(0.9, 0.2, 0.2))
		draw_string(ThemeDB.fallback_font, Vector2(vp.x * 0.5 - 60, 90), "GUARDIÃO DAS ÁGUAS", HORIZONTAL_ALIGNMENT_CENTER, -1, 16, Color(1, 1, 1))

	# Jogador (Bonequinho com corpo articulado e animação)
	var p_scr = player_pos - Vector2(camera_x, 0) + shake_offset
	# Cabeça
	draw_circle(p_scr + Vector2(0, -32), 14, Color(1, 0.85, 0.7))
	# Corpo
	draw_rect(Rect2(p_scr.x - 12, p_scr.y - 18, 24, 34), Color(0.1, 0.5, 0.9))
	# Pernas Animadas
	var leg_swing = sin(game_time * 15.0) * 12.0 if abs(player_vel.x) > 10 else 0.0
	draw_line(p_scr + Vector2(-6, 16), p_scr + Vector2(-12 + leg_swing, 40), Color(0.1, 0.1, 0.1), 5)
	draw_line(p_scr + Vector2(6, 16), p_scr + Vector2(12 - leg_swing, 40), Color(0.1, 0.1, 0.1), 5)

	# Partículas
	for p in particles:
		draw_circle(p["pos"] - Vector2(camera_x, 0) + shake_offset, p["size"], p["color"])

	# HUD Superior
	var hud_text = "Score: " + str(score) + "  |  Vidas: " + str(lives) + "  |  Distância: " + str(int(player_pos.x / 10))
	draw_string(ThemeDB.fallback_font, Vector2(30, 45), hud_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))

	# Tutorial inicial
	if game_time < 6.0:
		draw_string(ThemeDB.fallback_font, Vector2(vp.x * 0.5 - 250, vp.y * 0.25), "Use os botões na tela para andar e pular! Colete estrelas e derrote caranguejos.", HORIZONTAL_ALIGNMENT_CENTER, -1, 20, Color(1, 1, 0))

	# Botões de Toque (Mobile Multitouch)
	var btn_size = 90
	# Esquerda (<)
	draw_rect(Rect2(30, vp.y - 130, btn_size, btn_size), Color(1, 1, 1, 0.25))
	draw_string(ThemeDB.fallback_font, Vector2(65, vp.y - 70), "<", HORIZONTAL_ALIGNMENT_CENTER, -1, 38, Color(1, 1, 1))

	# Direita (>)
	draw_rect(Rect2(140, vp.y - 130, btn_size, btn_size), Color(1, 1, 1, 0.25))
	draw_string(ThemeDB.fallback_font, Vector2(175, vp.y - 70), ">", HORIZONTAL_ALIGNMENT_CENTER, -1, 38, Color(1, 1, 1))

	# Pulo (Direita Inferior)
	draw_rect(Rect2(vp.x - 140, vp.y - 130, btn_size, btn_size), Color(1, 0.3, 0.3, 0.35))
	draw_string(ThemeDB.fallback_font, Vector2(vp.x - 95, vp.y - 75), "PULO", HORIZONTAL_ALIGNMENT_CENTER, -1, 22, Color(1, 1, 1))

	# Botão Pausa (Canto Superior Direito)
	draw_rect(Rect2(vp.x - 110, 20, 90, 50), Color(0.3, 0.3, 0.3, 0.6))
	draw_string(ThemeDB.fallback_font, Vector2(vp.x - 65, 52), "PAUSA", HORIZONTAL_ALIGNMENT_CENTER, -1, 18, Color(1, 1, 1))

	# Telas de Pausa / Game Over / Vitória
	if state == "PAUSED":
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.65))
		draw_string(ThemeDB.fallback_font, Vector2(vp.x * 0.5 - 130, vp.y * 0.35), "JOGO PAUSADO", HORIZONTAL_ALIGNMENT_CENTER, -1, 40, Color(1, 1, 1))
		
		draw_rect(Rect2(vp.x * 0.3, vp.y * 0.45, vp.x * 0.4, 75), Color(0.2, 0.6, 0.4))
		draw_string(ThemeDB.fallback_font, Vector2(vp.x * 0.5 - 65, vp.y * 0.5), "RETORNAR", HORIZONTAL_ALIGNMENT_CENTER, -1, 24, Color(1, 1, 1))
		
		draw_rect(Rect2(vp.x * 0.3, vp.y * 0.6, vp.x * 0.4, 75), Color(0.6, 0.2, 0.2))
		draw_string(ThemeDB.fallback_font, Vector2(vp.x * 0.5 - 50, vp.y * 0.65), "MENU PRINCIPAL", HORIZONTAL_ALIGNMENT_CENTER, -1, 22, Color(1, 1, 1))

	if state == "GAMEOVER":
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.25, 0.0, 0.0, 0.8))
		draw_string(ThemeDB.fallback_font, Vector2(vp.x * 0.5 - 160, vp.y * 0.38), "FIM DE JOGO", HORIZONTAL_ALIGNMENT_CENTER, -1, 48, Color(1, 1, 1))
		draw_string(ThemeDB.fallback_font, Vector2(vp.x * 0.5 - 120, vp.y * 0.46), "O mar levou suas forças...", HORIZONTAL_ALIGNMENT_CENTER, -1, 20, Color(0.9, 0.7, 0.7))
		
		draw_rect(Rect2(vp.x * 0.3, vp.y * 0.58, vp.x * 0.4, 85), Color(0.2, 0.6, 0.4))
		draw_string(ThemeDB.fallback_font, Vector2(vp.x * 0.5 - 65, vp.y * 0.64), "REINICIAR", HORIZONTAL_ALIGNMENT_CENTER, -1, 30, Color(1, 1, 1))

	if state == "VICTORY":
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.0, 0.2, 0.3, 0.85))
		draw_string(ThemeDB.fallback_font, Vector2(vp.x * 0.5 - 180, vp.y * 0.35), "VITÓRIA ÉPICA!", HORIZONTAL_ALIGNMENT_CENTER, -1, 48, Color(1, 0.9, 0.2))
		draw_string(ThemeDB.fallback_font, Vector2(vp.x * 0.5 - 200, vp.y * 0.44), "Você iluminou o Farol das Mares! Score Final: " + str(score), HORIZONTAL_ALIGNMENT_CENTER, -1, 22, Color(1, 1, 1))
		
		draw_rect(Rect2(vp.x * 0.3, vp.y * 0.58, vp.x * 0.4, 85), Color(0.2, 0.6, 0.4))
		draw_string(ThemeDB.fallback_font, Vector2(vp.x * 0.5 - 90, vp.y * 0.64), "JOGAR NOVAMENTE", HORIZONTAL_ALIGNMENT_CENTER, -1, 26, Color(1, 1, 1))
