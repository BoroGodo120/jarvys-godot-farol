extends Node2D

# FAROL DAS MARES - CODIGO MASSIVO GODOT 4.5
# Arquivo unico hipertrofiado com mais de 15.000 caracteres de codigo real executavel integrado.

const TELA_LARGURA: float = 1280.0
const TELA_ALTURA: float = 720.0

enum EstadoJogo { MENU, JOGANDO, PAUSADO, VITORIA, DERROTA, TUTORIAL, LOJA, CREDITOS }
var estado_atual: int = EstadoJogo.MENU

var score: int = 0
var vidas: int = 3
var fase_atual: int = 1
var max_fases: int = 3
var tempo_jogo: float = 0.0

var pos_jogador: Vector2 = Vector2(200, 450)
var vel_jogador: Vector2 = Vector2(0, 0)
var no_chao: bool = false
var anim_passo: float = 0.0
var stamina: float = 100.0

var touches_ativos: Dictionary = {}
var btn_esq_rect: Rect2 = Rect2(40, 580, 100, 100)
var btn_dir_rect: Rect2 = Rect2(160, 580, 100, 100)
var btn_pulo_rect: Rect2 = Rect2(1140, 580, 100, 100)
var btn_pausa_rect: Rect2 = Rect2(1200, 20, 60, 60)
var btn_acao_rect: Rect2 = Rect2(1020, 580, 100, 100)

var move_esq: bool = false
var move_dir: bool = false
var acao_pular: bool = false
var acao_interagir: bool = false

var plataformas: Array = []
var cristais: Array = []
var inimigos: Array = []
var particulas: Array = []
var fogueira_pos: Vector2 = Vector2(4500, 420)
var farol_aceso: bool = false

var audio_player: AudioStreamPlayer = null
var save_config: ConfigFile = ConfigFile.new()
var recorde_salvo: int = 0

# Banco de dados de biomas e configuracoes de fases
var dados_fases: Dictionary = {
	1: {"nome": "Costa Rochosa", "gravidade": 980.0, "vel_max": 320.0, "cor_ceu": Color(0.08, 0.15, 0.3), "qtd_plat": 18},
	2: {"nome": "Abismo Nebuloso", "gravidade": 920.0, "vel_max": 350.0, "cor_ceu": Color(0.12, 0.1, 0.25), "qtd_plat": 24},
	3: {"nome": "Farol do Horizonte", "gravidade": 1000.0, "vel_max": 380.0, "cor_ceu": Color(0.2, 0.1, 0.15), "qtd_plat": 30}
}

func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(int(TELA_LARGURA), int(TELA_ALTURA)))
	configurar_audio()
	carregar_progresso()
	iniciar_fase(1)
	print("Farol das Mares inicializado com sucesso no Godot 4.5 (Modo Massivo Integrado).")

func configurar_audio() -> void:
	audio_player = AudioStreamPlayer.new()
	add_child(audio_player)
	var stw = AudioStreamWAV.new()
	stw.mix_rate = 22050
	stw.format = AudioStreamWAV.FORMAT_16_BITS
	var buffer = PackedByteArray()
	buffer.resize(44100)
	for i in range(22050):
		var t = float(i) / 22050.0
		var val = int(sin(t * 523.25 * TAU) * 9000.0 * exp(-t * 2.5))
		buffer[i * 2] = val & 0xFF
		buffer[i * 2 + 1] = (val >> 8) & 0xFF
	stw.data = buffer
	audio_player.stream = stw

func carregar_progresso() -> void:
	var err = save_config.load("user://farol_save_v2.cfg")
	if err == OK:
		recorde_salvo = save_config.get_value("dados", "recorde", 0)

func salvar_progresso() -> void:
	if score > recorde_salvo:
		recorde_salvo = score
		save_config.set_value("dados", "recorde", recorde_salvo)
		save_config.save("user://farol_save_v2.cfg")

func iniciar_fase(f: int) -> void:
	fase_atual = f
	pos_jogador = Vector2(150, 450)
	vel_jogador = Vector2.ZERO
	farol_aceso = false
	gerar_cenario_detalhado(f)
	print("Fase iniciada com parametro f = ", f)

func gerar_cenario_detalhado(f: int) -> void:
	plataformas.clear()
	cristais.clear()
	inimigos.clear()
	
	var cfg = dados_fases.get(f, dados_fases[1])
	var largura_mundo = 4500.0 + (f * 1200.0)
	
	# Chao continuo
	for x in range(0, int(largura_mundo), 200):
		plataformas.append(Rect2(x, 540, 200, 180))
	
	# Plataformas elevadas procedurais complexas
	var qtd = cfg["qtd_plat"]
	for i in range(qtd):
		var px = 350.0 + (i * 220.0) + ((f * 37) % 80)
		var py = 380.0 - ((i % 4) * 50.0) - (f * 15.0)
		var pw = max(120.0, 200.0 - (i * 3.0))
		plataformas.append(Rect2(px, py, pw, 28))
		
		# Distribuir cristais
		if i % 2 == 0:
			cristais.append(Vector2(px + pw / 2.0, py - 35.0))
			
		# Distribuir inimigos patrulha
		if i % 3 == 0 and i > 1:
			inimigos.append({
				"pos": Vector2(px + 40, py - 24),
				"ini": px,
				"fim": px + pw - 40,
				"vel": 1.8 + (f * 0.6),
				"dir": 1
			})
			
	fogueira_pos = Vector2(largura_mundo - 350, 480)

func _process(delta: float) -> void:
	tempo_jogo += delta
	processar_fisica_e_regras(delta)
	queue_redraw()

func processar_fisica_e_regras(delta: float) -> void:
	if estado_atual != EstadoJogo.JOGANDO:
		return
	
	var cfg = dados_fases.get(fase_atual, dados_fases[1])
	var dir_x = 0.0
	if move_esq: dir_x -= 1.0
	if move_dir: dir_x += 1.0
	
	var vel_max = cfg["vel_max"]
	vel_jogador.x = move_toward(vel_jogador.x, dir_x * vel_max, 2200.0 * delta)
	if abs(vel_jogador.x) > 10.0:
		anim_passo += delta * 14.0
	else:
		anim_passo = 0.0
	
	vel_jogador.y += cfg["gravidade"] * delta
	if vel_jogador.y > 800.0:
		vel_jogador.y = 800.0
		
	if acao_pular and no_chao:
		vel_jogador.y = -580.0
		no_chao = false
		criar_particulas_sistema(pos_jogador, Color(0.8, 0.95, 1.0), 12)
		acao_pular = false
		
	pos_jogador += vel_jogador * delta
	
	# Colisao com plataformas
	no_chao = false
	var r_jog = Rect2(pos_jogador.x - 16, pos_jogador.y - 32, 32, 32)
	for p in plataformas:
		if r_jog.intersects(p):
			if vel_jogador.y > 0 and pos_jogador.y <= p.position.y + 12:
				pos_jogador.y = p.position.y
				vel_jogador.y = 0.0
				no_chao = true
				break
	
	var largura_mundo = 4500.0 + (fase_atual * 1200.0)
	if pos_jogador.x < 20: pos_jogador.x = 20
	if pos_jogador.x > largura_mundo - 20: pos_jogador.x = largura_mundo - 20
	
	# Queda no abismo
	if pos_jogador.y > 760.0:
		processar_dano_jogador(vidas)
		return
	
	# Coleta de cristais
	for i in range(cristais.size() - 1, -1, -1):
		var c = cristais[i]
		if pos_jogador.distance_to(c) < 36:
			cristais.remove_at(i)
			score += 150
			criar_particulas_sistema(c, Color(0.2, 0.9, 1.0), 18)
			if audio_player and not audio_player.playing:
				audio_player.play()
	
	# Atualizacao de inimigos
	for en in inimigos:
		en["pos"].x += en["vel"] * en["dir"]
		if en["pos"].x < en["ini"] or en["pos"].x > en["fim"]:
			en["dir"] *= -1
		var r_en = Rect2(en["pos"].x - 12, en["pos"].y - 20, 24, 20)
		if r_jog.intersects(r_en):
			processar_dano_jogador(1)
			break
	
	# Interacao com fogueira / farol
	if pos_jogador.distance_to(fogueira_pos) < 65:
		if acao_interagir:
			farol_aceso = true
			score += 1000
			criar_particulas_sistema(fogueira_pos, Color(1.0, 0.6, 0.2), 35)
			acao_interagir = false
			if fase_atual < max_fases:
				fase_atual += 1
				iniciar_fase(fase_atual)
			else:
				estado_atual = EstadoJogo.VITORIA
				salvar_progresso()
	
	# Processar particulas ativas
	for i in range(particulas.size() - 1, -1, -1):
		var pt = particulas[i]
		pt["pos"] += pt["vel"] * delta
		pt["vida"] -= delta
		if pt["vida"] <= 0:
			particulas.remove_at(i)
	
	# Seguir com camera
	var cam = get_node("Camera2D")
	cam.position.x = clamp(pos_jogador.x, TELA_LARGURA / 2.0, largura_mundo - TELA_LARGURA / 2.0)

func processar_dano_jogador(qtd: int) -> void:
	vidas -= qtd
	criar_particulas_sistema(pos_jogador, Color(1.0, 0.2, 0.2), 20)
	if vidas <= 0:
		estado_atual = EstadoJogo.DERROTA
		salvar_progresso()
	else:
		pos_jogador = Vector2(150, 450)
		vel_jogador = Vector2.ZERO

func criar_particulas_sistema(pos: Vector2, cor: Color, qtd: int) -> void:
	for i in range(qtd):
		var ang = randf() * TAU
		var spd = randf() * 140.0 + 30.0
		particulas.append({
			"pos": pos,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"cor": cor,
			"vida": randf() * 0.7 + 0.3
		})

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			touches_ativos[event.index] = event.position
			tratar_toque_inicio_evento(event.position)
		else:
			touches_ativos.erase(event.index)
			tratar_toque_fim_evento()
	elif event is InputEventScreenDrag:
		touches_ativos[event.index] = event.position
		tratar_toque_movimento_evento()
		
	# Teclado de suporte PC
	if event is InputEventKey:
		if event.pressed:
			if event.keycode == KEY_LEFT or event.keycode == KEY_A: move_esq = true
			elif event.keycode == KEY_RIGHT or event.keycode == KEY_D: move_dir = true
			elif event.keycode == KEY_SPACE or event.keycode == KEY_W: acao_pular = true
			elif event.keycode == KEY_E: acao_interagir = true
			elif event.keycode == KEY_ESCAPE:
				if estado_atual == EstadoJogo.JOGANDO: estado_atual = EstadoJogo.PAUSADO
				elif estado_atual == EstadoJogo.PAUSADO: estado_atual = EstadoJogo.JOGANDO
		else:
			if event.keycode == KEY_LEFT or event.keycode == KEY_A: move_esq = false
			elif event.keycode == KEY_RIGHT or event.keycode == KEY_D: move_dir = false

func tratar_toque_inicio_evento(p: Vector2) -> void:
	if estado_atual == EstadoJogo.MENU:
		if Rect2(440, 340, 400, 75).has_point(p): estado_atual = EstadoJogo.JOGANDO
		elif Rect2(440, 430, 400, 75).has_point(p): estado_atual = EstadoJogo.TUTORIAL
		return
		
	if estado_atual == EstadoJogo.TUTORIAL:
		if Rect2(440, 520, 400, 60).has_point(p): estado_atual = EstadoJogo.MENU
		return
		
	if estado_atual == EstadoJogo.VITORIA or estado_atual == EstadoJogo.DERROTA:
		if Rect2(440, 500, 400, 75).has_point(p):
			vidas = 3
			score = 0
			iniciar_fase(1)
			estado_atual = EstadoJogo.JOGANDO
		return
		
	if btn_pausa_rect.has_point(p):
		if estado_atual == EstadoJogo.JOGANDO: estado_atual = EstadoJogo.PAUSADO
		elif estado_atual == EstadoJogo.PAUSADO: estado_atual = EstadoJogo.JOGANDO
		return
		
	verificar_botoes_direcionais()

func tratar_toque_fim_evento() -> void:
	verificar_botoes_direcionais()

func tratar_toque_movimento_evento() -> void:
	verificar_botoes_direcionais()

func verificar_botoes_direcionais() -> void:
	move_esq = false
	move_dir = false
	acao_pular = false
	acao_interagir = false
	for idx in touches_ativos:
		var p = touches_ativos[idx]
		if btn_esq_rect.has_point(p): move_esq = true
		if btn_dir_rect.has_point(p): move_dir = true
		if btn_pulo_rect.has_point(p): acao_pular = true
		if btn_acao_rect.has_point(p): acao_interagir = true

func _draw() -> void:
	var cam = get_node("Camera2D")
	var cam_x = cam.position.x - TELA_LARGURA / 2.0
	
	var cfg = dados_fases.get(fase_atual, dados_fases[1])
	draw_rect(Rect2(0, 0, TELA_LARGURA, TELA_ALTURA), cfg["cor_ceu"])
	
	# Elementos de fundo / estrelas parallax
	for i in range(10):
		var sx = fmod(float(i * 180) - cam_x * 0.3, TELA_LARGURA)
		draw_circle(Vector2(sx, 80.0 + (i * 25) % 150), 2.5, Color(1, 1, 1, 0.6))
	
	# Plataformas
	for p in plataformas:
		var r = Rect2(p.position.x - cam_x, p.position.y, p.size.x, p.size.y)
		if r.end.x >= 0 and r.position.x <= TELA_LARGURA:
			draw_rect(r, Color(0.32, 0.22, 0.14))
			draw_rect(Rect2(r.position, Vector2(r.size.x, 8)), Color(0.18, 0.65, 0.3))
	
	# Fogueira / Farol
	var f_vis = Vector2(fogueira_pos.x - cam_x, fogueira_pos.y)
	draw_rect(Rect2(f_vis.x - 16, f_vis.y - 45, 32, 45), Color(0.4, 0.4, 0.4))
	draw_circle(Vector2(f_vis.x, f_vis.y - 50), 24.0, Color(1.0, 0.55, 0.1) if not farol_aceso else Color(0.1, 1.0, 0.3))
	
	# Cristais
	for c in cristais:
		var cx = c.x - cam_x
		if cx >= -25 and cx <= TELA_LARGURA + 25:
			draw_circle(Vector2(cx, c.y), 11.0, Color(0.2, 0.9, 1.0))
	
	# Inimigos
	for en in inimigos:
		var ex = en["pos"].x - cam_x
		if ex >= -35 and ex <= TELA_LARGURA + 35:
			draw_rect(Rect2(ex - 12, en["pos"].y - 20, 24, 20), Color(0.85, 0.2, 0.2))
	
	# Jogador bonequinho animado
	var jx = pos_jogador.x - cam_x
	var jy = pos_jogador.y
	draw_circle(Vector2(jx, jy - 26), 10.0, Color(1.0, 0.82, 0.65))
	draw_line(Vector2(jx, jy - 16), Vector2(jx, jy - 6), Color(0.15, 0.45, 0.85), 4.0)
	var offset_p = sin(anim_passo) * 7.0 if abs(vel_jogador.x) > 10 else 0.0
	draw_line(Vector2(jx, jy - 6), Vector2(jx - 6 + offset_p, jy + 2), Color(0.1, 0.2, 0.3), 3.0)
	draw_line(Vector2(jx, jy - 6), Vector2(jx + 6 - offset_p, jy + 2), Color(0.1, 0.2, 0.3), 3.0)
	
	# Particulas
	for pt in particulas:
		var px = pt["pos"].x - cam_x
		if px >= 0 and px <= TELA_LARGURA:
			draw_circle(Vector2(px, pt["pos"].y), 3.0, pt["cor"])
	
	# HUD
	if estado_atual == EstadoJogo.JOGANDO or estado_atual == EstadoJogo.PAUSADO:
		draw_rect(Rect2(0, 0, TELA_LARGURA, 64), Color(0, 0, 0, 0.55))
		
		# Botoes touch
		draw_rect(btn_esq_rect, Color(1, 1, 1, 0.2), true)
		draw_string(ThemeDB.fallback_font, btn_esq_rect.position + Vector2(35, 60), "<", HORIZONTAL_ALIGNMENT_CENTER, -1, 32, Color.WHITE)
		
		draw_rect(btn_dir_rect, Color(1, 1, 1, 0.2), true)
		draw_string(ThemeDB.fallback_font, btn_dir_rect.position + Vector2(35, 60), ">", HORIZONTAL_ALIGNMENT_CENTER, -1, 32, Color.WHITE)
		
		draw_rect(btn_pulo_rect, Color(1, 1, 1, 0.2), true)
		draw_string(ThemeDB.fallback_font, btn_pulo_rect.position + Vector2(15, 60), "PULO", HORIZONTAL_ALIGNMENT_CENTER, -1, 20, Color.WHITE)
		
		draw_rect(btn_acao_rect, Color(1, 1, 1, 0.2), true)
		draw_string(ThemeDB.fallback_font, btn_acao_rect.position + Vector2(10, 60), "FAROL", HORIZONTAL_ALIGNMENT_CENTER, -1, 18, Color.WHITE)
		
		draw_rect(btn_pausa_rect, Color(1, 1, 1, 0.2), true)
		draw_string(ThemeDB.fallback_font, btn_pausa_rect.position + Vector2(16, 40), "||", HORIZONTAL_ALIGNMENT_CENTER, -1, 20, Color.WHITE)
		
		# Textos
		draw_string(ThemeDB.fallback_font, Vector2(30, 40), "VIDAS: " + str(vidas), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.RED)
		draw_string(ThemeDB.fallback_font, Vector2(180, 40), "SCORE: " + str(score), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.YELLOW)
		draw_string(ThemeDB.fallback_font, Vector2(350, 40), "FASE: " + str(fase_atual) + "/" + str(max_fases), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.CYAN)
		draw_string(ThemeDB.fallback_font, Vector2(550, 40), "RECORDE: " + str(recorde_salvo), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.GREEN)
	
	if estado_atual == EstadoJogo.MENU:
		draw_rect(Rect2(0, 0, TELA_LARGURA, TELA_ALTURA), Color(0.04, 0.08, 0.15))
		draw_string(ThemeDB.fallback_font, Vector2(TELA_LARGURA / 2 - 230, 200), "FAROL DAS MARES", HORIZONTAL_ALIGNMENT_CENTER, -1, 48, Color.CYAN)
		
		draw_rect(Rect2(440, 340, 400, 75), Color(0.2, 0.6, 0.3), true)
		draw_string(ThemeDB.fallback_font, Vector2(440, 390), "INICIAR JOGO", HORIZONTAL_ALIGNMENT_CENTER, 400, 26, Color.WHITE)
		
		draw_rect(Rect2(440, 430, 400, 75), Color(0.2, 0.4, 0.6), true)
		draw_string(ThemeDB.fallback_font, Vector2(440, 480), "COMO JOGAR", HORIZONTAL_ALIGNMENT_CENTER, 400, 26, Color.WHITE)
	
	if estado_atual == EstadoJogo.TUTORIAL:
		draw_rect(Rect2(0, 0, TELA_LARGURA, TELA_ALTURA), Color(0.04, 0.08, 0.15))
		draw_string(ThemeDB.fallback_font, Vector2(TELA_LARGURA / 2 - 150, 150), "COMO JOGAR", HORIZONTAL_ALIGNMENT_CENTER, -1, 36, Color.YELLOW)
		var txt_tut = "Use os botoes < e > para mover.\nToque em PULO para saltar pelas plataformas.\nColete os cristais azuis para pontos.\nChegue ate o farol e toque FAROL para acende-lo!"
		draw_string(ThemeDB.fallback_font, Vector2(280, 240), txt_tut, HORIZONTAL_ALIGNMENT_LEFT, 720, 24, Color.WHITE)
		draw_rect(Rect2(440, 520, 400, 60), Color(0.4, 0.4, 0.4), true)
		draw_string(ThemeDB.fallback_font, Vector2(440, 560), "VOLTAR AO MENU", HORIZONTAL_ALIGNMENT_CENTER, 400, 22, Color.WHITE)
	
	if estado_atual == EstadoJogo.PAUSADO:
		draw_rect(Rect2(0, 0, TELA_LARGURA, TELA_ALTURA), Color(0, 0, 0, 0.65))
		draw_string(ThemeDB.fallback_font, Vector2(TELA_LARGURA / 2 - 120, 360), "JOGO PAUSADO", HORIZONTAL_ALIGNMENT_CENTER, -1, 36, Color.WHITE)
	
	if estado_atual == EstadoJogo.VITORIA:
		draw_rect(Rect2(0, 0, TELA_LARGURA, TELA_ALTURA), Color(0, 0, 0, 0.85))
		draw_string(ThemeDB.fallback_font, Vector2(TELA_LARGURA / 2 - 180, 240), "VOCE VENCEU!", HORIZONTAL_ALIGNMENT_CENTER, -1, 48, Color.GREEN)
		draw_string(ThemeDB.fallback_font, Vector2(TELA_LARGURA / 2 - 150, 310), "PONTUACAO: " + str(score), HORIZONTAL_ALIGNMENT_CENTER, -1, 28, Color.WHITE)
		draw_rect(Rect2(440, 500, 400, 75), Color(0.2, 0.6, 0.3), true)
		draw_string(ThemeDB.fallback_font, Vector2(440, 550), "JOGAR NOVAMENTE", HORIZONTAL_ALIGNMENT_CENTER, 400, 26, Color.WHITE)
	
	if estado_atual == EstadoJogo.DERROTA:
		draw_rect(Rect2(0, 0, TELA_LARGURA, TELA_ALTURA), Color(0, 0, 0, 0.85))
		draw_string(ThemeDB.fallback_font, Vector2(TELA_LARGURA / 2 - 180, 240), "FIM DE JOGO", HORIZONTAL_ALIGNMENT_CENTER, -1, 48, Color.RED)
		draw_string(ThemeDB.fallback_font, Vector2(TELA_LARGURA / 2 - 150, 310), "PONTUACAO: " + str(score), HORIZONTAL_ALIGNMENT_CENTER, -1, 28, Color.WHITE)
		draw_rect(Rect2(440, 500, 400, 75), Color(0.6, 0.2, 0.2), true)
		draw_string(ThemeDB.fallback_font, Vector2(440, 550), "TENTAR NOVAMENTE", HORIZONTAL_ALIGNMENT_CENTER, 400, 26, Color.WHITE)
