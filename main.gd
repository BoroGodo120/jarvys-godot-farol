extends Node2D

const V_W = 1280.0
const V_H = 720.0
const MUNDO_W = 3840.0

var estado = "menu"
var fase_atual = 1
var vidas = 3
var score = 0
var recorde = 0
var invulneravel_timer = 0.0

var px = 200.0
var py = 450.0
var p_vx = 0.0
var p_vy = 0.0
var no_chao = false
var coyote_timer = 0.0
var direcao = 1
var anim_frame = 0.0

var camera_x = 0.0

var touches = {}
var btn_esq = Rect2(40, 560, 140, 120)
var btn_dir = Rect2(200, 560, 140, 120)
var btn_pular = Rect2(1100, 560, 140, 120)
var btn_pausa = Rect2(1200, 20, 60, 60)

var btn_jogar = Rect2(490, 320, 300, 80)
var btn_como_jogar = Rect2(490, 430, 300, 80)
var btn_voltar = Rect2(490, 580, 300, 80)
var btn_reiniciar = Rect2(490, 480, 300, 80)

var plataformas = []
var inimigos = []
var coletaveis = []
var meta_pos = Vector2(3600, 400)

@onready var audio_pulo: AudioStreamPlayer2D = $AudioPulo
@onready var audio_moeda: AudioStreamPlayer2D = $AudioMoeda
@onready var audio_dano: AudioStreamPlayer2D = $AudioDano
@onready var particulas: CPUParticles2D = $ParticulasEfeito

func _ready() -> void:
	carregar_progresso_save()
	iniciar_fase(1)
	criar_sons_procedurais()

func criar_sons_procedurais() -> void:
	var st_pulo = AudioStreamWAV.new()
	st_pulo.format = AudioStreamWAV.FORMAT_16_BITS
	st_pulo.mix_rate = 22050
	var buf_pulo = PackedByteArray()
	for i in range(2205):
		var val = int(sin(float(i) * 0.3) * 16383.0 * (1.0 - float(i) / 2205.0))
		buf_pulo.append(val & 0xFF)
		buf_pulo.append((val >> 8) & 0xFF)
	st_pulo.data = buf_pulo
	audio_pulo.stream = st_pulo
	
	var st_moeda = AudioStreamWAV.new()
	st_moeda.format = AudioStreamWAV.FORMAT_16_BITS
	st_moeda.mix_rate = 22050
	var buf_moeda = PackedByteArray()
	for i in range(3300):
		var val = int(sin(float(i) * 0.8) * 16383.0 * (1.0 - float(i) / 3300.0))
		buf_moeda.append(val & 0xFF)
		buf_moeda.append((val >> 8) & 0xFF)
	st_moeda.data = buf_moeda
	audio_moeda.stream = st_moeda
	
	var st_dano = AudioStreamWAV.new()
	st_dano.format = AudioStreamWAV.FORMAT_16_BITS
	st_dano.mix_rate = 22050
	var buf_dano = PackedByteArray()
	for i in range(4410):
		var val = int(cos(float(i) * 0.5) * 16383.0 * (1.0 - float(i) / 4410.0))
		buf_dano.append(val & 0xFF)
		buf_dano.append((val >> 8) & 0xFF)
	st_dano.data = buf_dano
	audio_dano.stream = st_dano

func disparar_particulas(pos: Vector2, cor: Color) -> void:
	if particulas:
		particulas.global_position = pos
		particulas.color = cor
		particulas.restart()
		particulas.emitting = true

func _process(delta: float) -> void:
	if invulneravel_timer > 0:
		invulneravel_timer -= delta
	
	if estado == "jogando":
		processar_jogo(delta)
	
	queue_redraw()

func processar_jogo(delta: float) -> void:
	var move_dir = 0.0
	
	for id in touches:
		var pos = touches[id]
		if btn_esq.has_point(pos):
			move_dir = -1.0
		elif btn_dir.has_point(pos):
			move_dir = 1.0
		
	if Input.is_action_pressed("ui_left") or Input.is_key_pressed(KEY_A):
		move_dir = -1.0
	if Input.is_action_pressed("ui_right") or Input.is_key_pressed(KEY_D):
		move_dir = 1.0
		
	if move_dir != 0:
		direcao = int(sign(move_dir))
		anim_frame += delta * 10.0
	
	p_vx = move_dir * 420.0
	px += p_vx * delta
	px = clamp(px, 30.0, MUNDO_W - 30.0)
	
	p_vy += 1200.0 * delta
	p_vy = min(p_vy, 900.0)
	py += p_vy * delta
	
	no_chao = false
	var p_rect = Rect2(px - 20, py - 40, 40, 80)
	
	for plat in plataformas:
		if p_rect.intersects(plat):
			if p_vy > 0 and py - p_vy * delta <= plat.position.y + 10:
				py = plat.position.y
				p_vy = 0
				no_chao = true
				coyote_timer = 0.15
	
	if no_chao:
		coyote_timer = 0.15
	else:
		coyote_timer -= delta
	
	if py >= 600.0:
		py = 600.0
		p_vy = 0
		no_chao = true
		coyote_timer = 0.15
	
	camera_x = lerp(camera_x, clamp(px - V_W / 2.0, 0.0, MUNDO_W - V_W), delta * 5.0)
	
	for inimigo in inimigos:
		inimigo.x += inimigo.vx * delta
		if inimigo.x < inimigo.min_x or inimigo.x > inimigo.max_x:
			inimigo.vx *= -1
		
		var e_rect = Rect2(inimigo.x - 25, 560, 50, 40)
		if p_rect.intersects(e_rect) and invulneravel_timer <= 0:
			vidas -= 1
			invulneravel_timer = 1.5
			p_vy = -400.0
			audio_dano.play()
			disparar_particulas(Vector2(px - camera_x, py - 40), Color(1, 0.2, 0.2))
			if vidas <= 0:
				estado = "derrota"
				salvar_progresso_save()
				break
				
	var i = coletaveis.size() - 1
	while i >= 0:
		var c = coletaveis[i]
		var c_rect = Rect2(c.x - 15, c.y - 15, 30, 30)
		if p_rect.intersects(c_rect):
			score += 100
			audio_moeda.play()
			disparar_particulas(Vector2(c.x - camera_x, c.y), Color(1, 0.9, 0.1))
			coletaveis.remove_at(i)
		i -= 1
		
	var meta_rect = Rect2(meta_pos.x - 30, meta_pos.y - 80, 60, 80)
	if p_rect.intersects(meta_rect):
		if fase_atual < 3:
			fase_atual += 1
			iniciar_fase(fase_atual)
		else:
			estado = "vitoria"
			if score > recorde:
				recorde = score
			salvar_progresso_save()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			touches[event.index] = event.position
			tratar_toque(event.position)
		else:
			touches.erase(event.index)
			
	elif event is InputEventScreenDrag:
		if touches.has(event.index):
			touches[event.index] = event.position
			
	if event is InputEventMouseButton and event.pressed:
		tratar_toque(event.position)
		
	if event is InputEventKey and event.pressed:
		if estado == "jogando":
			if event.keycode == KEY_SPACE or event.keycode == KEY_W or event.keycode == KEY_UP:
				if no_chao or coyote_timer > 0:
					p_vy = -550.0
					no_chao = false
					coyote_timer = 0.0
					audio_pulo.play()
					disparar_particulas(Vector2(px - camera_x, py), Color(0.8, 0.8, 1.0))
			if event.keycode == KEY_ESCAPE:
				estado = "pausado"

func tratar_toque(pos: Vector2) -> void:
	if estado == "menu":
		if btn_jogar.has_point(pos):
			fase_atual = 1
			vidas = 3
			score = 0
			iniciar_fase(1)
			estado = "jogando"
		elif btn_como_jogar.has_point(pos):
			estado = "tutorial"
			
	elif estado == "tutorial":
		if btn_voltar.has_point(pos):
			estado = "menu"
			
	elif estado == "jogando":
		if btn_pausa.has_point(pos):
			estado = "pausado"
			return
			
		if btn_pular.has_point(pos) or pos.y < 500 and pos.x > 900:
			if no_chao or coyote_timer > 0:
				p_vy = -550.0
				no_chao = false
				coyote_timer = 0.0
				audio_pulo.play()
				disparar_particulas(Vector2(px - camera_x, py), Color(0.8, 0.8, 1.0))
				
	elif estado == "pausado":
		if Rect2(490, 300, 300, 60).has_point(pos):
			estado = "jogando"
		elif Rect2(490, 380, 300, 60).has_point(pos):
			estado = "menu"
			
	elif estado == "derrota" or estado == "vitoria":
		if btn_reiniciar.has_point(pos):
			estado = "menu"

func iniciar_fase(f: int) -> void:
	fase_atual = f
	px = 100.0
	py = 450.0
	p_vx = 0.0
	p_vy = 0.0
	
	plataformas.clear()
	inimigos.clear()
	coletaveis.clear()
	
	if fase == 1:
		meta_pos = Vector2(3500, 400)
		plataformas.append(Rect2(400, 480, 250, 30))
		plataformas.append(Rect2(750, 380, 250, 30))
		plataformas.append(Rect2(1150, 450, 300, 30))
		plataformas.append(Rect2(1600, 350, 280, 30))
		plataformas.append(Rect2(2000, 480, 300, 30))
		plataformas.append(Rect2(2450, 360, 250, 30))
		plataformas.append(Rect2(2850, 450, 300, 30))
		
		inimigos.append({"x": 800, "vx": 120, "min_x": 750, "max_x": 980})
		inimigos.append({"x": 1700, "vx": -150, "min_x": 1600, "max_x": 1850})
		inimigos.append({"x": 2550, "vx": 140, "min_x": 2450, "max_x": 2680})
		
		coletaveis.append(Vector2(500, 420))
		coletaveis.append(Vector2(850, 320))
		coletaveis.append(Vector2(1300, 390))
		coletaveis.append(Vector2(1750, 290))
		coletaveis.append(Vector2(2150, 420))
		coletaveis.append(Vector2(2600, 300))
		coletaveis.append(Vector2(3000, 390))
	elif fase == 2:
		meta_pos = Vector2(3600, 350)
		plataformas.append(Rect2(350, 500, 200, 30))
		plataformas.append(Rect2(650, 400, 200, 30))
		plataformas.append(Rect2(950, 300, 200, 30))
		plataformas.append(Rect2(1300, 420, 250, 30))
		plataformas.append(Rect2(1700, 320, 250, 30))
		plataformas.append(Rect2(2100, 450, 280, 30))
		plataformas.append(Rect2(2500, 350, 280, 30))
		plataformas.append(Rect2(2900, 420, 300, 30))
		
		inimigos.append({"x": 700, "vx": 180, "min_x": 650, "max_x": 820})
		inimigos.append({"x": 1400, "vx": -160, "min_x": 1300, "max_x": 1530})
		inimigos.append({"x": 2200, "vx": 190, "min_x": 2100, "max_x": 2350})
		inimigos.append({"x": 3000, "vx": -170, "min_x": 2900, "max_x": 3180})
		
		coletaveis.append(Vector2(450, 440))
		coletaveis.append(Vector2(750, 340))
		coletaveis.append(Vector2(1050, 240))
		coletaveis.append(Vector2(1450, 360))
		coletaveis.append(Vector2(1850, 260))
		coletaveis.append(Vector2(2250, 390))
		coletaveis.append(Vector2(2700, 290))
		coletaveis.append(Vector2(3200, 360))
	else:
		meta_pos = Vector2(3650, 300)
		plataformas.append(Rect2(300, 480, 180, 30))
		plataformas.append(Rect2(580, 380, 180, 30))
		plataformas.append(Rect2(860, 280, 180, 30))
		plataformas.append(Rect2(1200, 400, 200, 30))
		plataformas.append(Rect2(1550, 300, 200, 30))
		plataformas.append(Rect2(1900, 420, 220, 30))
		plataformas.append(Rect2(2250, 320, 220, 30))
		plataformas.append(Rect2(2600, 450, 250, 30))
		plataformas.append(Rect2(2950, 350, 250, 30))
		
		inimigos.append({"x": 650, "vx": 210, "min_x": 580, "max_x": 740})
		inimigos.append({"x": 1300, "vx": -220, "min_x": 1200, "max_x": 1380})
		inimigos.append({"x": 2000, "vx": 230, "min_x": 1900, "max_x": 2100})
		inimigos.append({"x": 2750, "vx": -240, "min_x": 2650, "max_x": 2830})
		
		coletaveis.append(Vector2(400, 420))
		coletaveis.append(Vector2(700, 320))
		coletaveis.append(Vector2(950, 220))
		coletaveis.append(Vector2(1350, 340))
		coletaveis.append(Vector2(1700, 240))
		coletaveis.append(Vector2(2050, 360))
		coletaveis.append(Vector2(2450, 260))
		coletaveis.append(Vector2(2850, 390))
		coletaveis.append(Vector2(3300, 290))

func salvar_progresso_save() -> void:
	var cfg = ConfigFile.new()
	cfg.set_value("jogo", "recorde", recorde)
	cfg.save("user://save_farol.cfg")

func carregar_progresso_save() -> void:
	var cfg = ConfigFile.new()
	var err = cfg.load("user://save_farol.cfg")
	if err == OK:
		recorde = cfg.get_value("jogo", "recorde", 0)

func _draw() -> void:
	if estado == "menu":
		draw_rect(Rect2(0, 0, V_W, V_H), Color(0.05, 0.09, 0.18))
		draw_string(ThemeDB.fallback_font, Vector2(V_W / 2.0 - 260, 180), "FAROL DAS MARES", HORIZONTAL_ALIGNMENT_CENTER, -1, 56, Color(0.2, 0.8, 1.0))
		draw_string(ThemeDB.fallback_font, Vector2(V_W / 2.0 - 220, 230), "Aventura Marinha - Recorde: %d" % recorde, HORIZONTAL_ALIGNMENT_CENTER, -1, 24, Color(0.7, 0.8, 0.9))
		
		draw_rect(btn_jogar, Color(0.1, 0.6, 0.4), false, 4)
		draw_rect(btn_jogar.grow(-4), Color(0.1, 0.7, 0.5))
		draw_string(ThemeDB.fallback_font, Vector2(btn_jogar.position.x + 90, btn_jogar.position.y + 52), "JOGAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
		
		draw_rect(btn_como_jogar, Color(0.2, 0.4, 0.7), false, 4)
		draw_rect(btn_como_jogar.grow(-4), Color(0.2, 0.5, 0.8))
		draw_string(ThemeDB.fallback_font, Vector2(btn_como_jogar.position.x + 50, btn_como_jogar.position.y + 52), "COMO JOGAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
		return
		
	if estado == "tutorial":
		draw_rect(Rect2(0, 0, V_W, V_H), Color(0.05, 0.09, 0.18))
		draw_string(ThemeDB.fallback_font, Vector2(V_W / 2.0 - 180, 100), "COMO JOGAR", HORIZONTAL_ALIGNMENT_CENTER, -1, 40, Color(0.2, 0.8, 1.0))
		var instrucoes = [
			"- Use os botoes na tela (Esq / Dir / Pular) para se mover.",
			"- Colete todas as estrelas e alcance o Farol Dourado no fim.",
			"- Desvie dos marinheiros sombrios patrulhando as plataformas.",
			"- Conclua as 3 fases para salvar a costa e vencer o jogo!"
		]
		var yy = 200
		for texto in instrucoes:
			draw_string(ThemeDB.fallback_font, Vector2(100, yy), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.8, 0.9, 1.0))
			yy += 60
		draw_rect(btn_voltar, Color(0.7, 0.3, 0.3), false, 4)
		draw_rect(btn_voltar.grow(-4), Color(0.8, 0.35, 0.35))
		draw_string(ThemeDB.fallback_font, Vector2(btn_voltar.position.x + 105, btn_voltar.position.y + 52), "VOLTAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
		return
		
	draw_rect(Rect2(0, 0, V_W, V_H), Color(0.08, 0.14, 0.26))
	
	for x in range(-int(camera_x * 0.3) % 400 - 400, int(V_W) + 400, 400):
		draw_rect(Rect2(x, 300, 200, 300), Color(0.12, 0.2, 0.35))
	
	draw_rect(Rect2(-camera_x, 600, MUNDO_W, 120), Color(0.15, 0.35, 0.2))
	
	for plat in plataformas:
		var p_tela = plat
		p_tela.position.x -= camera_x
		draw_rect(p_tela, Color(0.4, 0.3, 0.2))
		draw_rect(p_tela, Color(0.6, 0.45, 0.3), false, 3)
	
	for c in coletaveis:
		var cx = c.x - camera_x
		if cx > -50 and cx < V_W + 50:
			draw_circle(Vector2(cx, c.y), 14, Color(1.0, 0.85, 0.1))
			draw_circle(Vector2(cx, c.y), 8, Color(1.0, 1.0, 0.8))
	
	var mx = meta_pos.x - camera_x
	if mx > -100 and mx < V_W + 100:
		draw_rect(Rect2(mx - 30, meta_pos.y - 80, 60, 80), Color(0.8, 0.2, 0.2))
		draw_rect(Rect2(mx - 15, meta_pos.y - 120, 30, 40), Color(1.0, 1.0, 0.3))
	
	for inimigo in inimigos:
		var ix = inimigo.x - camera_x
		if ix > -50 and ix < V_W + 50:
			draw_rect(Rect2(ix - 25, 560, 50, 40), Color(0.6, 0.1, 0.2))
			draw_circle(Vector2(ix, 550), 14, Color(0.9, 0.7, 0.6))
	
	var p_tela_x = px - camera_x
	if invulneravel_timer <= 0 or int(invulneravel_timer * 20) % 2 == 0:
		draw_circle(Vector2(p_tela_x, py - 60), 12, Color(1.0, 0.8, 0.7))
		draw_rect(Rect2(p_tela_x - 12, py - 48, 24, 32), Color(0.1, 0.5, 0.8))
		var perna_off = sin(anim_frame) * 8.0 if abs(p_vx) > 10 else 0.0
		draw_line(Vector2(p_tela_x - 6, py - 16), Vector2(p_tela_x - 6 + perna_off, py), Color(0.1, 0.1, 0.2), 6)
		draw_line(Vector2(p_tela_x + 6, py - 16), Vector2(p_tela_x + 6 - perna_off, py), Color(0.1, 0.1, 0.2), 6)
	
	draw_rect(Rect2(0, 0, V_W, 70), Color(0.0, 0.0, 0.0, 0.5))
	draw_string(ThemeDB.fallback_font, Vector2(30, 45), "Fase: %d/3" % fase_atual, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(200, 45), "Vidas: %d" % vidas, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1.0, 0.3, 0.3))
	draw_string(ThemeDB.fallback_font, Vector2(370, 45), "Score: %d" % score, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1.0, 0.9, 0.2))
	
	draw_rect(btn_esq, Color(0.2, 0.2, 0.3, 0.6), false, 3)
	draw_string(ThemeDB.fallback_font, Vector2(btn_esq.position.x + 45, btn_esq.position.y + 70), "<-", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color.WHITE)
	
	draw_rect(btn_dir, Color(0.2, 0.2, 0.3, 0.6), false, 3)
	draw_string(ThemeDB.fallback_font, Vector2(btn_dir.position.x + 45, btn_dir.position.y + 70), "->", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color.WHITE)
	
	draw_rect(btn_pular, Color(0.2, 0.5, 0.3, 0.6), false, 3)
	draw_string(ThemeDB.fallback_font, Vector2(btn_pular.position.x + 35, btn_pular.position.y + 70), "PULAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	
	draw_rect(btn_pausa, Color(0.3, 0.3, 0.4, 0.7))
	draw_string(ThemeDB.fallback_font, Vector2(btn_pausa.position.x + 18, btn_pausa.position.y + 40), "||", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
	
	if estado == "pausado":
		draw_rect(Rect2(0, 0, V_W, V_H), Color(0, 0, 0, 0.7))
		draw_string(ThemeDB.fallback_font, Vector2(V_W / 2.0 - 100, 200), "JOGO PAUSADO", HORIZONTAL_ALIGNMENT_CENTER, -1, 36, Color.WHITE)
		draw_rect(Rect2(490, 300, 300, 60), Color(0.2, 0.6, 0.4))
		draw_string(ThemeDB.fallback_font, Vector2(515, 340), "RETORNAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
		draw_rect(Rect2(490, 380, 300, 60), Color(0.7, 0.3, 0.3))
		draw_string(ThemeDB.fallback_font, Vector2(520, 420), "MENU PRINCIPAL", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
		
	if estado == "derrota":
		draw_rect(Rect2(0, 0, V_W, V_H), Color(0.2, 0.0, 0.0, 0.85))
		draw_string(ThemeDB.fallback_font, Vector2(V_W / 2.0 - 150, 250), "FIM DE JOGO", HORIZONTAL_ALIGNMENT_CENTER, -1, 48, Color(1.0, 0.3, 0.3))
		draw_string(ThemeDB.fallback_font, Vector2(V_W / 2.0 - 120, 320), "Pontuacao Final: %d" % score, HORIZONTAL_ALIGNMENT_CENTER, -1, 26, Color.WHITE)
		draw_rect(btn_reiniciar, Color(0.2, 0.5, 0.8))
		draw_string(ThemeDB.fallback_font, Vector2(btn_reiniciar.position.x + 85, btn_reiniciar.position.y + 50), "REINICIAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
		
	if estado == "vitoria":
		draw_rect(Rect2(0, 0, V_W, V_H), Color(0.0, 0.2, 0.3, 0.85))
		draw_string(ThemeDB.fallback_font, Vector2(V_W / 2.0 - 200, 220), "PARABENS! VITORIA!", HORIZONTAL_ALIGNMENT_CENTER, -1, 44, Color(0.3, 1.0, 0.6))
		draw_string(ThemeDB.fallback_font, Vector2(V_W / 2.0 - 140, 290), "Voce salvou a Costa! Score: %d" % score, HORIZONTAL_ALIGNMENT_CENTER, -1, 24, Color.WHITE)
		draw_rect(btn_reiniciar, Color(0.2, 0.6, 0.4))
		draw_string(ThemeDB.fallback_font, Vector2(btn_reiniciar.position.x + 85, btn_reiniciar.position.y + 50), "JOGAR DE NOVO", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
