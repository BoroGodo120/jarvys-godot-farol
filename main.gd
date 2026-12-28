extends Node2D

var estado = 0
var vidas = 3
var score = 0
var nivel = 1
var max_niveis = 3
var player_x = 250.0
var player_y = 500.0
var player_vx = 0.0
var player_vy = 0.0
var no_chao = false
var direcao = 1
var anim_timer = 0.0
var cam_x = 0.0
var cam_alvo_x = 0.0
var pausado = false
var inputs_ativos = {}
var inimigos = []
var particulas = []
var moedas = []
var chaves_coletadas = 0
var chefao_ativo = false
var chefao_hp = 40
var boss_x = 4200.0
var boss_y = 420.0
var boss_dir = 1
var boss_timer = 0.0
var tempo_jogo = 0.0
var mensagem_tutorial = "Ajude o Farol a acender as chamas das marés!"
var timer_tutorial = 5.0
var audio_player = null
var checkpoints = [100.0, 1600.0, 3000.0]
var ultimo_checkpoint = 100.0
var flash_dano = 0.0
var vitoria_fase_timer = 0.0
var plataformas = []

func _ready():
	var sz = get_viewport_rect().size
	player_y = sz.y - 220.0
	gerar_nivel()
	setup_audio()

func setup_audio():
	audio_player = AudioStreamPlayer.new()
	add_child(audio_player)

func tocar_som_procedural(freq, dur):
	pass

func gerar_nivel():
	inimigos.clear()
	moedas.clear()
	plataformas.clear()
	
	# Criar plataformas e obstaculos do mundo expandido (4500px)
	for i in range(15):
		var px = 600.0 + i * 280.0
		var py = 450.0 - ((i % 3) * 60.0)
		platforms_append(px, py, 160.0, 24.0)
		moedas.append({"x": px + 80.0, "y": py - 35.0, "coletada": false})
		
		var tipo_inimigo = (i % 3) + 1
		inimigos.append({"x": px + 50.0, "y": py - 40.0, "vx": 1.8 * ((i % 2) * 2 - 1), "tipo": tipo_inimigo, "vivo": true, "hp": 3, "limite_esq": px, "limite_dir": px + 160.0})

func platforms_append(x, y, w, h):
	plataformas.append({"x": x, "y": y, "w": w, "h": h})

func _process(delta):
	var vp = get_viewport_rect().size
	if vp.x <= 0 or vp.y <= 0:
		return
	
	if flash_dano > 0:
		flash_dano -= delta
	
	if timer_tutorial > 0:
		timer_tutorial -= delta
	
	if estado == 1 and not pausado:
		tempo_jogo += delta
		var move_esq = false
		var move_dir = false
		var quer_pular = false
		
		for id in inputs_ativos:
			var pos = inputs_ativos[id]
			if pos.x < 240 and pos.y > vp.y - 200:
				if pos.x < 120:
					move_esq = true
				else:
					move_dir = true
			elif pos.x > vp.x - 240 and pos.y > vp.y - 200:
				quer_pular = true
				
		# Teclado reserva
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
			move_esq = true
		if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
			move_dir = true
		if Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_UP):
			quer_pular = true
			
		var target_vx = 0.0
		if move_esq:
			target_vx = -400.0
			direcao = -1
			anim_timer += delta * 14.0
		elif move_dir:
			target_vx = 400.0
			direcao = 1
			anim_timer += delta * 14.0
		else:
			_vx_amortecido()
		
		player_vx = lerp(player_vx, target_vx, 0.25)
		player_x += player_vx * delta
		
		if player_x < 40.0:
			player_x = 40.0
		
		player_vy += 1250.0 * delta
		player_y += player_vy * delta
		
		var chao_y = vp.y - 150.0
		no_chao = false
		
		# Colisao com o chao principal
		if player_y >= chao_y:
			player_y = chao_y
			player_vy = 0.0
			no_chao = true
		
		# Colisao com plataformas
		for plat in plataformas:
			if player_x >= plat.x - 15 and player_x <= plat.x + plat.w + 15:
				if player_vy > 0 and player_y >= plat.y - 15 and player_y <= plat.y + 15:
					player_y = plat.y
					player_vy = 0.0
					no_chao = true
					break
					
		if no_chao and quer_pular:
			player_vy = -680.0
			no_chao = false
			criar_particulas(player_x, player_y, Color(0.3, 0.9, 1.0), 15)
			
		# Camera seguindo o jogador suavemente (Viewport expandido)
		cam_alvo_x = player_x - vp.x * 0.4
		if cam_alvo_x < 0: cam_alvo_x = 0
		if cam_alvo_x > 4500 - vp.x: cam_alvo_x = 4500 - vp.x
		cam_x = lerp(cam_x, cam_alvo_x, 0.12)
		
		# Atualizar inimigos e colisões
		for ini in inimigos:
			if not ini.vivo:
				continue
			ini.x += ini.vx * delta * 60.0
			if ini.x < ini.limite_esq or ini.x > ini.limite_dir:
				ini.vx *= -1.0
			
			# Colisao com o jogador
			if abs(player_x - ini.x) < 36 and abs(player_y - ini.y) < 36:
				if flash_dano <= 0:
					vidas -= 1
					flash_dano = 1.2
					player_vy = -450.0
					criar_particulas(player_x, player_y, Color(1, 0.2, 0.2), 12)
					if vidas <= 0:
						estado = 3
						
		# Coleta de moedas / fragmentos de luz
		for m in moedas:
			if not m.coletada and abs(player_x - m.x) < 30 and abs(player_y - m.y) < 30:
				m.coletada = true
				score += 150
				criar_particulas(m.x, m.y, Color(1, 0.9, 0.2), 10)
				
		# Chefao final
		if chefao_ativo:
			job_boss(delta)
		elif player_x > 3800.0:
			chefao_ativo = true
		
		# Atualizar particulas
		var novas = []
		for p in particulas:
			p.x += p.vx * delta
			p.y += p.vy * delta
			p.vida -= delta
			if p.vida > 0:
				novas.append(p)
		particulas = novas
		
		# Vitoria
		if player_x >= 4400.0 and chefao_hp <= 0:
			estado = 2
	
	queue_redraw()

func _vx_amortecido():
	player_vx = 0.0

func job_boss(delta):
	boss_timer += delta
	 boss_x += boss_dir * 120.0 * delta
	if boss_x < 3600.0 or boss_x > 4300.0:
		boss_dir *= -1.0
	
	# Colisao jogador vs boss
	if abs(player_x - boss_x) < 55 and abs(player_y - boss_y) < 55:
		if flash_dano <= 0:
			vidas -= 1
			flash_dano = 1.2
			player_vy = -500.0
			if vidas <= 0:
				estado = 3
				
	# Ataque do jogador ao boss
	if Input.is_action_just_pressed("ui_accept") or Input.is_key_pressed(KEY_X):
		if abs(player_x - boss_x) < 90:
			chefao_hp -= 2
			criar_particulas(boss_x, boss_y, Color(0.2, 1, 0.8), 18)
			if chefao_hp <= 0:
				score += 2000
				chefao_ativo = false

func criar_particulas(px, py, cor, qtd):
	for i in range(qtd):
		particulas.append({"x": px, "y": py, "vx": randf_range(-180, 180), "vy": randf_range(-220, -60), "vida": 0.7, "cor": cor})

func _input(event):
	var vp = get_viewport_rect().size
	if event is InputEventScreenTouch:
		if event.pressed:
			inputs_ativos[event.index] = event.position
			verificar_cliques_ui(event.position, vp)
		else:
			inputs_ativos.erase(event.index)
	elif event is InputEventScreenDrag:
		if event.index in inputs_ativos:
			inputs_ativos[event.index] = event.position
	elif event is InputEventMouseButton and event.pressed:
		verificar_cliques_ui(event.position, vp)

func verificar_cliques_ui(p, vp):
	if estado == 0:
		if p.x > vp.x / 2 - 150 and p.x < vp.x / 2 + 150 and p.y > vp.y / 2 + 30 and p.y < vp.y / 2 + 110:
			estado = 1
			vidas = 3
			score = 0
			player_x = 250.0
			player_y = vp.y - 220.0
			chefao_hp = 40
			chefao_ativo = false
			gerar_nivel()
	elif estado == 1:
		var btn_pausa_x = vp.x - 80
		if p.x > btn_pausa_x and p.y < 80:
			pausado = not pausado
		elif pausado:
			if p.x > vp.x / 2 - 130 and p.x < vp.x / 2 + 130 and p.y > vp.y / 2 and p.y < vp.y / 2 + 70:
				pausado = false
			elif p.x > vp.x / 2 - 130 and p.x < vp.x / 2 + 130 and p.y > vp.y / 2 + 90 and p.y < vp.y / 2 + 160:
				estado = 0
				pausado = false
	elif estado >= 2:
		if p.x > vp.x / 2 - 150 and p.x < vp.x / 2 + 150 and p.y > vp.y / 2 + 70 and p.y < vp.y / 2 + 150:
			estado = 0

func _draw():
	var vp = get_viewport_rect().size
	if vp.x <= 0 or vp.y <= 0:
		return
	
	# Fundo Noturno Estilizado do Farol
	draw_rect(Rect2(0, 0, vp.x, vp.y), Color(0.03, 0.04, 0.1))
	draw_rect(Rect2(0, 0, vp.x, vp.y * 0.65), Color(0.07, 0.09, 0.22))
	
	# Estrelas em Parallax
	for i in range(25):
		var sx = fposmod(i * 180.0 - cam_x * 0.25, vp.x + 120.0) - 60.0
		var sy = fmod(i * 85.0, vp.y * 0.55)
		draw_circle(Vector2(sx, sy), 2.2, Color(1, 1, 1, 0.7))
	
	# Chao Principal
	var chao_y = vp.y - 150.0
	draw_rect(Rect2(0, chao_y, vp.x, 150.0), Color(0.1, 0.14, 0.2))
	draw_rect(Rect2(0, chao_y, vp.x, 14.0), Color(0.2, 0.85, 0.95))

	# Elementos do Mundo (com deslocamento de Camera cam_x)
	if estado == 1:
		# Plataformas
		for plat in plataformas:
			var px_t = plat.x - cam_x
			if px_t > -200 and px_t < vp.x + 200:
				draw_rect(Rect2(px_t, plat.y, plat.w, plat.h), Color(0.18, 0.24, 0.38))
				draw_rect(Rect2(px_t, plat.y, plat.w, 5.0), Color(0.3, 0.9, 1.0))
		
		# Moedas
		for m in moedas:
			if not m.coletada:
				var mx = m.x - cam_x
				if mx > -50 and mx < vp.x + 50:
					draw_circle(Vector2(mx, m.y), 10.0, Color(1, 0.85, 0.2))
					draw_circle(Vector2(mx, m.y), 6.0, Color(1, 1, 0.6))
					
		# Inimigos
		for ini in inimigos:
			if ini.vivo:
				var ix = ini.x - cam_x
				if ix > -60 and ix < vp.x + 60:
					draw_circle(Vector2(ix, ini.y - 15), 18.0, Color(0.9, 0.25, 0.25))
					draw_rect(Rect2(ix - 12, ini.y, 24, 26), Color(0.7, 0.1, 0.15))
					
		# Chefao
		if chefao_ativo:
			var bx = boss_x - cam_x
			draw_circle(Vector2(bx, boss_y - 30), 35.0, Color(0.8, 0.2, 0.9))
			draw_rect(Rect2(bx - 30, boss_y, 60, 50), Color(0.5, 0.1, 0.6))
			# Barra de HP do chefe
			draw_rect(Rect2(bx - 40, boss_y - 75, 80, 10), Color(0.3, 0.3, 0.3))
			draw_rect(Rect2(bx - 40, boss_y - 75, 80 * (float(chefao_hp) / 40.0), 10), Color(0.9, 0.2, 0.2))
		
		# Jogador (Bonequinho com corpo animado)
		var px_tela = player_x - cam_x
		var cor_jogador = Color(1, 0.5, 0.4) if flash_dano <= 0 else Color(1, 1, 1)
		# Cabeca
		draw_circle(Vector2(px_tela, player_y - 42), 13.0, cor_jogador)
		# Corpo
		draw_rect(Rect2(px_tela - 9, player_y - 28, 18, 28), Color(0.2, 0.65, 0.95))
		# Pernas animadas
		var balanco = sin(anim_timer) * 9.0 if abs(player_vx) > 15 else 0.0
		draw_line(Vector2(px_tela - 8, player_y), Vector2(px_tela - 14 + balanco, player_y + 18), Color(0.2, 0.65, 0.95), 4.0)
		draw_line(Vector2(px_tela + 8, player_y), Vector2(px_tela + 14 - balanco, player_y + 18), Color(0.2, 0.65, 0.95), 4.0)
		
		# Particulas
		for p in particulas:
			draw_circle(Vector2(p.x - cam_x, p.y), 4.0, p.cor)
		
		# Tutorial flutuante
		if timer_tutorial > 0:
			draw_string(ThemeDB.fallback_font, Vector2(vp.x / 2 - 200, 120), mensagem_tutorial, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 0.8))
	
	# HUD Superior Fixo
	draw_string(ThemeDB.fallback_font, Vector2(30, 45), "VIDAS: " + str(vidas), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1))
	draw_string(ThemeDB.fallback_font, Vector2(190, 45), "SCORE: " + str(score), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1))
	
	# Botão Pausa Canto Superior Direito Fixo
	var btn_pausa_x = vp.x - 75
	draw_rect(Rect2(btn_pausa_x, 15, 60, 45), Color(0.2, 0.2, 0.35, 0.85))
	draw_string(ThemeDB.fallback_font, Vector2(btn_pausa_x + 16, 45), "||", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))
	
	# Controles Táteis Cantos Inferiores Fixos (Multitouch)
	if estado == 1:
		var y_btn = vp.y - 135
		# Esquerda (< e >)
		draw_rect(Rect2(20, y_btn, 85, 95), Color(0.2, 0.2, 0.35, 0.65))
		draw_string(ThemeDB.fallback_font, Vector2(50, y_btn + 60), "<", HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color(1, 1, 1))
		
		draw_rect(Rect2(115, y_btn, 85, 95), Color(0.2, 0.2, 0.35, 0.65))
		draw_string(ThemeDB.fallback_font, Vector2(145, y_btn + 60), ">", HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color(1, 1, 1))
		
		# Direita (PULO) posicionado exatamente em vp.x - largura - margem
		var p_pulo_x = vp.x - 135
		draw_rect(Rect2(p_pulo_x, y_btn, 115, 95), Color(0.2, 0.55, 0.35, 0.75))
		draw_string(ThemeDB.fallback_font, Vector2(p_pulo_x + 24, y_btn + 58), "PULO", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1))
	
	# Telas de Menu / Pausa / Fim
	if estado == 0:
		var cx = vp.x / 2
		var cy = vp.y / 2
		draw_rect(Rect2(cx - 240, cy - 150, 480, 300), Color(0.06, 0.08, 0.18, 0.96))
		draw_string(ThemeDB.fallback_font, Vector2(cx - 180, cy - 90), "FAROL DAS MARES", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(0.2, 0.85, 0.95))
		
		# Botão Jogar Centrado
		draw_rect(Rect2(cx - 150, cy + 20, 300, 75), Color(0.2, 0.65, 0.45))
		draw_string(ThemeDB.fallback_font, Vector2(cx - 65, cy + 68), "JOGAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 1))
	
	elif pausado:
		var cx = vp.x / 2
		var cy = vp.y / 2
		draw_rect(Rect2(cx - 180, cy - 110, 360, 260), Color(0.08, 0.1, 0.22, 0.96))
		draw_string(ThemeDB.fallback_font, Vector2(cx - 70, cy - 55), "PAUSADO", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 1))
		
		draw_rect(Rect2(cx - 130, cy + 5, 260, 60), Color(0.2, 0.55, 0.75))
		draw_string(ThemeDB.fallback_font, Vector2(cx - 75, cy + 45), "CONTINUAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))
		
		draw_rect(Rect2(cx - 130, cy + 80, 260, 60), Color(0.75, 0.3, 0.3))
		draw_string(ThemeDB.fallback_font, Vector2(cx - 55, cy + 120), "SAIR", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))
	
	elif estado == 2:
		var cx = vp.x / 2
		var cy = vp.y / 2
		draw_rect(Rect2(cx - 220, cy - 130, 440, 260), Color(0.1, 0.22, 0.12, 0.96))
		draw_string(ThemeDB.fallback_font, Vector2(cx - 140, cy - 65), "VITORIA DA LUZ!", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(0.3, 0.95, 0.4))
		draw_rect(Rect2(cx - 150, cy + 60, 300, 75), Color(0.2, 0.65, 0.45))
		draw_string(ThemeDB.fallback_font, Vector2(cx - 95, cy + 105), "MENU PRINCIPAL", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))
	
	elif estado == 3:
		var cx = vp.x / 2
		var cy = vp.y / 2
		draw_rect(Rect2(cx - 220, cy - 130, 440, 260), Color(0.32, 0.1, 0.1, 0.96))
		draw_string(ThemeDB.fallback_font, Vector2(cx - 130, cy - 65), "FIM DE JOGO", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(0.95, 0.3, 0.3))
		draw_rect(Rect2(cx - 150, cy + 60, 300, 75), Color(0.65, 0.2, 0.2))
		draw_string(ThemeDB.fallback_font, Vector2(cx - 95, cy + 105), "TENTAR DENOVO", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))
