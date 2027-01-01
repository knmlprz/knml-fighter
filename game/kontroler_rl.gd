extends AIController2D

# Kontroler RL (GDD 6.2, wersja kontraktu: 1).
# Tłumaczy 48 znormalizowanych, lustrzanych obserwacji (GDD 6.2.3) oraz 4 akcje
# dyskretne MultiDiscrete([3, 2, 4, 2]) (GDD 6.2.4) na 7 wirtualnych przycisków postaci.

const Postac := preload("res://game/postac.gd")

var _pozostale_klatki_akcji: int = 0
var _trzymane_lewo: bool = false
var _trzymane_prawo: bool = false
var _trzymany_blok: bool = false
var _jednorazowy_skok: bool = false
var _jednorazowy_atak: String = ""

func _init() -> void:
	action_repeat = WalkaConfig.ACTION_REPEAT
	# Powyżej najdłuższej rundy (40 s + 15 s dogrywka + zapas = 4000 kl., GDD 6.3.1)
	reset_after = 4000

func _ready() -> void:
	super._ready()
	if _player == null and get_parent() is CharacterBody2D:
		init(get_parent())

func get_obs() -> Dictionary:
	var ja := _player as CharacterBody2D
	if ja == null:
		return {"obs": _wektor_zerowy(48)}
	var rywal := ja._znajdz_rywala() as CharacterBody2D
	if rywal == null:
		return {"obs": _wektor_zerowy(48)}

	var s: float = _oblicz_s(ja, rywal)
	var arena := ja.get_parent()
	var sciany: Vector2 = _pobierz_krawedzie_scian(arena)
	var norm_arena: float = WalkaConfig.ARENA_W - WalkaConfig.PUSH_W
	var polowa_push: float = WalkaConfig.PUSH_W * 0.5

	var obs: Array = []

	# Pozycja (indeksy 0–3)
	var dystans: float = clampf((absf(rywal.global_position.x - ja.global_position.x) - WalkaConfig.PUSH_W) / norm_arena, 0.0, 1.0)
	var dy_rywal: float = clampf((ja.global_position.y - rywal.global_position.y) / WalkaConfig.JUMP_H, -1.0, 1.0)
	var odl_lewa: float = (ja.global_position.x - polowa_push) - sciany.x
	var odl_prawa: float = sciany.y - (ja.global_position.x + polowa_push)
	var sciana_przod: float = clampf((odl_prawa if s > 0.0 else odl_lewa) / norm_arena, 0.0, 1.0)
	var sciana_tyl: float = clampf((odl_lewa if s > 0.0 else odl_prawa) / norm_arena, 0.0, 1.0)

	obs.append(dystans)
	obs.append(dy_rywal)
	obs.append(sciana_przod)
	obs.append(sciana_tyl)

	# Postać: ja (4–23) i rywal (24–43)
	_zakoduj_postac(obs, ja, rywal, s)
	_zakoduj_postac(obs, rywal, ja, s)

	# Runda i butelka (44–47); butelka w MVP wypełniona zerami
	var czas: float = 0.0
	if arena != null and arena.has_method("pobierz_znormalizowany_czas"):
		czas = clampf(float(arena.pobierz_znormalizowany_czas()), 0.0, 1.0)
	obs.append(czas)
	obs.append(0.0) # butelka
	obs.append(0.0) # butelka_dx
	obs.append(0.0) # butelka_dy

	return {"obs": obs}

func get_reward() -> float:
	return reward

func get_action_space() -> Dictionary:
	return {
		"ruch": {"size": 3, "action_type": "discrete"},
		"skok": {"size": 2, "action_type": "discrete"},
		"atak": {"size": 4, "action_type": "discrete"},
		"blok": {"size": 2, "action_type": "discrete"},
	}

func set_action(action) -> void:
	wyczysc_akcje()
	var ja := _player as CharacterBody2D
	if ja == null:
		return
	var rywal := ja._znajdz_rywala() as CharacterBody2D
	var s: float = _oblicz_s(ja, rywal) if rywal != null else float(ja.zwrot)

	var ruch: int = int(action["ruch"]) if action.has("ruch") else 0
	var skok: int = int(action["skok"]) if action.has("skok") else 0
	var atak: int = int(action["atak"]) if action.has("atak") else 0
	var blok: int = int(action["blok"]) if action.has("blok") else 0

	# Priorytety w jednej decyzji (GDD 6.2.4): atak > blok > skok > ruch
	if atak > 0:
		match atak:
			1:
				_jednorazowy_atak = "lekki"
			2:
				_jednorazowy_atak = "mocny"
			3:
				_jednorazowy_atak = "chwyt"
	elif blok == 1:
		_trzymany_blok = true
	else:
		_jednorazowy_skok = (skok == 1)
		if ruch == 1:
			# Przód: prawo przy s = +1, lewo przy s = -1
			_trzymane_prawo = s > 0.0
			_trzymane_lewo = s < 0.0
		elif ruch == 2:
			# Tył: odwrotnie do przodu
			_trzymane_lewo = s > 0.0
			_trzymane_prawo = s < 0.0

	_pozostale_klatki_akcji = maxi(1, action_repeat)

# Wywoływane przez postac.gd w każdej klatce fizyki, gdy steruje_rl == true.
func zastosuj_przyciski(ja: CharacterBody2D) -> void:
	if _pozostale_klatki_akcji <= 0:
		ja.przycisk_lewo = false
		ja.przycisk_prawo = false
		ja.przycisk_blok = false
		ja.przycisk_skok = false
		ja.przycisk_lekki = false
		ja.przycisk_mocny = false
		ja.przycisk_chwyt = false
		return

	ja.przycisk_lewo = _trzymane_lewo
	ja.przycisk_prawo = _trzymane_prawo
	ja.przycisk_blok = _trzymany_blok

	ja.przycisk_skok = _jednorazowy_skok
	ja.przycisk_lekki = _jednorazowy_atak == "lekki"
	ja.przycisk_mocny = _jednorazowy_atak == "mocny"
	ja.przycisk_chwyt = _jednorazowy_atak == "chwyt"

	# Skok i atak to jedno wciśnięcie w pierwszej klatce decyzji
	_jednorazowy_skok = false
	_jednorazowy_atak = ""
	_pozostale_klatki_akcji -= 1

func wyczysc_akcje() -> void:
	_pozostale_klatki_akcji = 0
	_trzymane_lewo = false
	_trzymane_prawo = false
	_trzymany_blok = false
	_jednorazowy_skok = false
	_jednorazowy_atak = ""

func reset() -> void:
	super.reset()
	wyczysc_akcje()

func _oblicz_s(ja: CharacterBody2D, rywal: CharacterBody2D) -> float:
	return 1.0 if rywal.global_position.x >= ja.global_position.x else -1.0

func _zakoduj_postac(obs: Array, postac: CharacterBody2D, cel: CharacterBody2D, s: float) -> void:
	var tick_hz: float = float(WalkaConfig.TICK_HZ)

	# +0 hp, +1 na_ziemi, +2 vx, +3 vy, +4 zwrot_do_rywala
	obs.append(clampf(float(postac.hp) / float(WalkaConfig.HP_MAX), 0.0, 1.0))
	obs.append(1.0 if postac.is_on_floor() else 0.0)
	obs.append(clampf((postac.velocity.x / tick_hz) * s / WalkaConfig.MAX_VX, -1.0, 1.0))
	obs.append(clampf(-(postac.velocity.y / tick_hz) / WalkaConfig.MAX_VY, -1.0, 1.0))
	var kierunek_do_celu: int = 1 if cel.global_position.x >= postac.global_position.x else -1
	obs.append(1.0 if postac.zwrot == kierunek_do_celu else 0.0)

	# +5 … +13 stan (one-hot, 9): idle_ruch, w_powietrzu, startup, active, recovery,
	# hitstun, blockstun, blok, podnoszenie (w MVP zawsze 0)
	var indeks_stanu: int = -1
	match postac.stan_walki:
		Postac.StanWalki.IDLE_RUCH:
			indeks_stanu = 0
		Postac.StanWalki.W_POWIETRZU:
			indeks_stanu = 1
		Postac.StanWalki.STARTUP:
			indeks_stanu = 2
		Postac.StanWalki.ACTIVE:
			indeks_stanu = 3
		Postac.StanWalki.RECOVERY:
			indeks_stanu = 4
		Postac.StanWalki.HITSTUN:
			indeks_stanu = 5
		Postac.StanWalki.BLOCKSTUN:
			indeks_stanu = 6
		Postac.StanWalki.BLOK:
			indeks_stanu = 7
	for i in range(9):
		obs.append(1.0 if i == indeks_stanu else 0.0)

	# +14 … +17 atak (one-hot, 4): brak, lekki, mocny, chwyt
	var w_ataku: bool = postac.stan_walki in [
		Postac.StanWalki.STARTUP,
		Postac.StanWalki.ACTIVE,
		Postac.StanWalki.RECOVERY,
	]
	var indeks_ataku: int = 0
	if w_ataku:
		match postac.aktywny_atak:
			"lekki":
				indeks_ataku = 1
			"mocny":
				indeks_ataku = 2
			"chwyt":
				indeks_ataku = 3
	for i in range(4):
		obs.append(1.0 if i == indeks_ataku else 0.0)

	# +18 klatki_stanu (0 dla stanów bez czasu trwania)
	var w_fazie: bool = w_ataku or postac.stan_walki in [
		Postac.StanWalki.HITSTUN,
		Postac.StanWalki.BLOCKSTUN,
	]
	var klatki_stanu: float = 0.0
	if w_fazie:
		klatki_stanu = clampf(float(maxi(0, postac.licznik_fazy)) / float(WalkaConfig.FRAMES_N), 0.0, 1.0)
	obs.append(klatki_stanu)

	# +19 promile (w MVP zawsze 0)
	obs.append(0.0)

func _pobierz_krawedzie_scian(arena: Node) -> Vector2:
	if arena != null:
		var lewa := arena.get_node_or_null("ScianaLewa/CollisionShape2D") as CollisionShape2D
		var prawa := arena.get_node_or_null("ScianaPrawa/CollisionShape2D") as CollisionShape2D
		if lewa != null and prawa != null and lewa.shape != null and prawa.shape != null:
			var x_lewa: float = lewa.global_position.x + lewa.shape.get_rect().size.x * 0.5
			var x_prawa: float = prawa.global_position.x - prawa.shape.get_rect().size.x * 0.5
			return Vector2(x_lewa, x_prawa)
	return Vector2(0.0, WalkaConfig.ARENA_W)

func _wektor_zerowy(rozmiar: int) -> Array:
	var zera: Array = []
	zera.resize(rozmiar)
	zera.fill(0.0)
	return zera
