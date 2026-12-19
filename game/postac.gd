extends CharacterBody2D

# Wspólna stała maksymalnego HP (GDD 3.1, 6.2.2) — jedno źródło prawdy dla gry i RL.
const HP_MAX: int = 100

enum StanWalki {
	IDLE_RUCH,
	W_POWIETRZU,
	STARTUP,
	ACTIVE,
	RECOVERY,
	HITSTUN,
	BLOCKSTUN,
	BLOK,
}

signal hp_zmienione(aktualne_hp: int, maksymalne_hp: int)
signal otrzymano_obrazenia(ilosc: int)

@export var imie: String = "Postać"
@export var steruje_bot: bool = false
# Wartości w klatkach (GDD 2.7): piksele na klatkę przy stałym ticku fizyki 60 Hz.
@export var predkosc: float = 8.0
@export var sila_skoku: float = -18.0
@export var grawitacja: float = 1.0

var hp: int = HP_MAX
var sterowanie_aktywne: bool = true

var przycisk_lewo: bool = false
var przycisk_prawo: bool = false
var przycisk_skok: bool = false
var przycisk_lekki: bool = false
var przycisk_mocny: bool = false
var przycisk_chwyt: bool = false
var przycisk_blok: bool = false

var zwrot: int = 1
var czas_bota: float = 0.0
var w_powietrzu_blokada_ruchu: bool = false
var predkosc_w_powietrzu_x: float = 0.0

# Stan walki (klatki fizyki)
var stan_walki: StanWalki = StanWalki.IDLE_RUCH
var aktywny_atak: String = ""
var licznik_fazy: int = 0
var trafiono_w_biezacym_ataku: bool = false
var odrzut_klatki_x: float = 0.0

# Bufor wejścia: { "akcja": String, "klatki": int }
var bufor_ataku: Dictionary = {"akcja": "", "klatki": 0}
var bufor_skok_klatki: int = 0

@onready var _hitbox: Area2D = get_node_or_null("HitboxAtaku")
@onready var _hitbox_shape: CollisionShape2D = get_node_or_null("HitboxAtaku/CollisionShape2D")
@onready var _hurtbox: Area2D = get_node_or_null("Hurtbox")

func _ready() -> void:
	_ustaw_hitbox_aktywny(false, "")
	queue_redraw()

func _physics_process(delta: float) -> void:
	if not sterowanie_aktywne:
		_wyzeruj_przyciski()
		_wyczysc_bufory()
		_zakoncz_atak_do_idle()
		velocity = Vector2.ZERO
		queue_redraw()
		return

	if steruje_bot:
		_aktualizuj_bota(delta)
	else:
		_czytaj_klawiature()

	_aktualizuj_bufory()
	_krok_maszyny_walki()

	var klatki_na_s: float = Engine.physics_ticks_per_second
	velocity /= klatki_na_s

	var ruch_x: float = 0.0
	if przycisk_lewo:
		ruch_x -= 1.0
	if przycisk_prawo:
		ruch_x += 1.0

	var na_ziemi: bool = is_on_floor()
	var w_ataku: bool = stan_walki in [StanWalki.STARTUP, StanWalki.ACTIVE, StanWalki.RECOVERY]
	var w_stunie: bool = stan_walki in [StanWalki.HITSTUN, StanWalki.BLOCKSTUN]

	if na_ziemi:
		w_powietrzu_blokada_ruchu = false
		if w_stunie:
			velocity.x = move_toward(velocity.x, 0.0, 1.5)
		elif stan_walki == StanWalki.BLOK or w_ataku:
			velocity.x = 0.0
		else:
			velocity.x = ruch_x * predkosc

		if odrzut_klatki_x != 0.0:
			velocity.x += odrzut_klatki_x
			odrzut_klatki_x = move_toward(odrzut_klatki_x, 0.0, 2.0)

		if not w_ataku and not w_stunie and stan_walki != StanWalki.BLOK and bufor_skok_klatki > 0:
			velocity.y = sila_skoku
			w_powietrzu_blokada_ruchu = true
			predkosc_w_powietrzu_x = velocity.x
			bufor_skok_klatki = 0
	else:
		if odrzut_klatki_x != 0.0:
			velocity.x = odrzut_klatki_x
			odrzut_klatki_x = move_toward(odrzut_klatki_x, 0.0, 1.5)
		elif w_powietrzu_blokada_ruchu:
			velocity.x = predkosc_w_powietrzu_x
		elif not w_ataku and not w_stunie:
			velocity.x = ruch_x * predkosc
		velocity.y += grawitacja

	velocity *= klatki_na_s
	_zablokuj_wejscie_w_rywala()
	move_and_slide()
	_aktualizuj_zwrot_na_ziemi()
	_odswiez_kolor_debug()
	queue_redraw()

func _aktualizuj_bufory() -> void:
	if bufor_skok_klatki > 0:
		bufor_skok_klatki -= 1
	if bufor_ataku["klatki"] > 0:
		bufor_ataku["klatki"] -= 1
		if bufor_ataku["klatki"] == 0:
			bufor_ataku["akcja"] = ""

	if przycisk_skok:
		bufor_skok_klatki = WalkaConfig.BUFOR_WEJSCIA_KL

	# Priorytet przy jednoczesnym wciśnięciu: chwyt > mocny > lekki
	var wcisniety_atak: String = ""
	if przycisk_chwyt:
		wcisniety_atak = "chwyt"
	elif przycisk_mocny:
		wcisniety_atak = "mocny"
	elif przycisk_lekki:
		wcisniety_atak = "lekki"

	if wcisniety_atak != "":
		var nowy_prio: int = WalkaConfig.ATAKI[wcisniety_atak]["priorytet"]
		var obecny_prio: int = 0
		if bufor_ataku["akcja"] != "" and bufor_ataku["klatki"] > 0:
			obecny_prio = WalkaConfig.ATAKI[bufor_ataku["akcja"]]["priorytet"]
		if nowy_prio >= obecny_prio:
			bufor_ataku = {"akcja": wcisniety_atak, "klatki": WalkaConfig.BUFOR_WEJSCIA_KL}

func _krok_maszyny_walki() -> void:
	match stan_walki:
		StanWalki.HITSTUN, StanWalki.BLOCKSTUN:
			_ustaw_hitbox_aktywny(false, "")
			licznik_fazy -= 1
			if licznik_fazy <= 0:
				stan_walki = StanWalki.IDLE_RUCH if is_on_floor() else StanWalki.W_POWIETRZU
			return

		StanWalki.STARTUP:
			_ustaw_hitbox_aktywny(false, aktywny_atak)
			licznik_fazy -= 1
			if licznik_fazy <= 0:
				stan_walki = StanWalki.ACTIVE
				licznik_fazy = WalkaConfig.ATAKI[aktywny_atak]["active"]
				_ustaw_hitbox_aktywny(true, aktywny_atak)
			return

		StanWalki.ACTIVE:
			_ustaw_hitbox_aktywny(true, aktywny_atak)
			_sprawdz_trafienie_hitboxa()
			licznik_fazy -= 1
			if licznik_fazy <= 0:
				_ustaw_hitbox_aktywny(false, aktywny_atak)
				stan_walki = StanWalki.RECOVERY
				licznik_fazy = _pobierz_recovery_dla_ataku(aktywny_atak)
			return

		StanWalki.RECOVERY:
			_ustaw_hitbox_aktywny(false, aktywny_atak)
			licznik_fazy -= 1
			if licznik_fazy <= 0:
				_zakoncz_atak_do_idle()
				_sprobuj_rozpoczac_zbuforowany_atak()
			return

		_:
			_ustaw_hitbox_aktywny(false, "")
			if not _sprobuj_rozpoczac_zbuforowany_atak():
				if is_on_floor() and przycisk_blok:
					stan_walki = StanWalki.BLOK
				elif is_on_floor():
					stan_walki = StanWalki.IDLE_RUCH
				else:
					stan_walki = StanWalki.W_POWIETRZU

func _sprobuj_rozpoczac_zbuforowany_atak() -> bool:
	var kandydat: String = bufor_ataku["akcja"]
	if kandydat == "" or bufor_ataku["klatki"] <= 0:
		return false

	var cfg: Dictionary = WalkaConfig.ATAKI[kandydat]
	if not is_on_floor() and not cfg["w_powietrzu"]:
		return false

	aktywny_atak = kandydat
	bufor_ataku = {"akcja": "", "klatki": 0}
	trafiono_w_biezacym_ataku = false
	stan_walki = StanWalki.STARTUP
	licznik_fazy = cfg["startup"]
	return true

func _pobierz_recovery_dla_ataku(nazwa_ataku: String) -> int:
	var cfg: Dictionary = WalkaConfig.ATAKI[nazwa_ataku]
	if nazwa_ataku == "chwyt":
		return cfg["recovery_trafienie"] if trafiono_w_biezacym_ataku else cfg["recovery_pudlo"]
	return cfg["recovery"]

func _zakoncz_atak_do_idle() -> void:
	aktywny_atak = ""
	licznik_fazy = 0
	trafiono_w_biezacym_ataku = false
	_ustaw_hitbox_aktywny(false, "")
	stan_walki = StanWalki.IDLE_RUCH if is_on_floor() else StanWalki.W_POWIETRZU

func _wyczysc_bufory() -> void:
	bufor_ataku = {"akcja": "", "klatki": 0}
	bufor_skok_klatki = 0

func _ustaw_hitbox_aktywny(aktywny: bool, nazwa_ataku: String) -> void:
	if _hitbox == null:
		return
	_hitbox.monitoring = aktywny
	_hitbox.monitorable = aktywny
	if nazwa_ataku != "" and _hitbox_shape != null:
		var cfg: Dictionary = WalkaConfig.ATAKI[nazwa_ataku]
		var rect := _hitbox_shape.shape as RectangleShape2D
		if rect != null:
			rect.size = Vector2(cfg["zasieg_x"], cfg["wysokosc"])
		_hitbox.position = Vector2(zwrot * (cfg["zasieg_x"] * 0.5 + 24.0), -cfg["wysokosc"] * 0.5)

func _sprawdz_trafienie_hitboxa() -> void:
	if trafiono_w_biezacym_ataku or _hitbox == null:
		return
	var rywal := _znajdz_rywala()
	if rywal == null:
		return

	var trafiony: bool = false
	for area in _hitbox.get_overlapping_areas():
		if area.get_parent() == rywal:
			trafiony = true
			break

	if not trafiony:
		# Fallback na wypadek prostego testu bez kolizji Area2D rywala
		var cfg: Dictionary = WalkaConfig.ATAKI[aktywny_atak]
		var dx: float = (rywal.global_position.x - global_position.x) * zwrot
		var dy: float = abs(rywal.global_position.y - global_position.y)
		if dx >= 0.0 and dx <= cfg["zasieg_x"] + 48.0 and dy <= cfg["wysokosc"] + 24.0:
			trafiony = true

	if trafiony:
		trafiono_w_biezacym_ataku = true
		rywal._przyjmij_cios(aktywny_atak, zwrot)

func _przyjmij_cios(nazwa_ataku: String, kierunek_atakujacego: int) -> void:
	if hp <= 0:
		return
	var cfg: Dictionary = WalkaConfig.ATAKI[nazwa_ataku]
	var zablokowano: bool = (
		stan_walki == StanWalki.BLOK
		and is_on_floor()
		and cfg["blokowalny"]
		and not cfg["lamie_blok"]
	)

	if zablokowano:
		stan_walki = StanWalki.BLOCKSTUN
		licznik_fazy = WalkaConfig.BLOCKSTUN_KL
		odrzut_klatki_x = kierunek_atakujacego * (cfg["odrzut_x"] * 0.02)
		return

	zadaj_obrazenia(cfg["obrazenia"])
	stan_walki = StanWalki.HITSTUN
	licznik_fazy = cfg["hitstun"]
	odrzut_klatki_x = kierunek_atakujacego * (cfg["odrzut_x"] * 0.04)

func _odswiez_kolor_debug() -> void:
	var cialo := get_node_or_null("Cialo") as ColorRect
	if cialo == null:
		return
	if not WalkaConfig.DEBUG_RYSUJ_HITBOXY:
		return
	match stan_walki:
		StanWalki.STARTUP:
			cialo.modulate = Color(1.0, 0.9, 0.2)
		StanWalki.ACTIVE:
			cialo.modulate = Color(1.0, 0.25, 0.25)
		StanWalki.RECOVERY:
			cialo.modulate = Color(0.55, 0.75, 1.0)
		StanWalki.BLOK:
			cialo.modulate = Color(0.3, 0.6, 1.0)
		StanWalki.HITSTUN:
			cialo.modulate = Color(1.0, 0.5, 0.8)
		_:
			cialo.modulate = Color(1.0, 1.0, 1.0)

func _draw() -> void:
	if not WalkaConfig.DEBUG_RYSUJ_HITBOXY:
		return
	if stan_walki == StanWalki.ACTIVE and aktywny_atak != "":
		var cfg: Dictionary = WalkaConfig.ATAKI[aktywny_atak]
		var rect := Rect2(
			Vector2(zwrot * 24.0 if zwrot == 1 else -24.0 - cfg["zasieg_x"], -cfg["wysokosc"]),
			Vector2(cfg["zasieg_x"], cfg["wysokosc"])
		)
		draw_rect(rect, Color(1.0, 0.15, 0.15, 0.35), true)
		draw_rect(rect, Color(1.0, 0.15, 0.15, 0.95), false, 2.0)

func zadaj_obrazenia(ilosc: int) -> int:
	if ilosc <= 0 or hp <= 0:
		return 0
	var poprzednie_hp: int = hp
	hp = max(0, hp - ilosc)
	var faktyczne_obrazenia: int = poprzednie_hp - hp
	if faktyczne_obrazenia > 0:
		hp_zmienione.emit(hp, HP_MAX)
		otrzymano_obrazenia.emit(faktyczne_obrazenia)
	return faktyczne_obrazenia

func pobierz_procent_hp() -> float:
	return float(hp) / float(HP_MAX)

func resetuj(pozycja_startowa: Vector2, zwrot_startowy: int = 0) -> void:
	global_position = pozycja_startowa
	velocity = Vector2.ZERO
	hp = HP_MAX
	czas_bota = 0.0
	w_powietrzu_blokada_ruchu = false
	predkosc_w_powietrzu_x = 0.0
	odrzut_klatki_x = 0.0
	sterowanie_aktywne = true
	_wyzeruj_przyciski()
	_wyczysc_bufory()
	_zakoncz_atak_do_idle()

	if zwrot_startowy == 1 or zwrot_startowy == -1:
		zwrot = zwrot_startowy
	else:
		var rywal := _znajdz_rywala()
		if rywal != null:
			zwrot = 1 if rywal.global_position.x >= global_position.x else -1
	_odswiez_oko()
	hp_zmienione.emit(hp, HP_MAX)

func _wyzeruj_przyciski() -> void:
	przycisk_lewo = false
	przycisk_prawo = false
	przycisk_skok = false
	przycisk_lekki = false
	przycisk_mocny = false
	przycisk_chwyt = false
	przycisk_blok = false

func _czytaj_klawiature() -> void:
	przycisk_lewo = Input.is_action_pressed("lewo")
	przycisk_prawo = Input.is_action_pressed("prawo")
	przycisk_skok = Input.is_action_just_pressed("skok")
	przycisk_lekki = Input.is_action_just_pressed("lekki")
	przycisk_mocny = Input.is_action_just_pressed("mocny")
	przycisk_chwyt = Input.is_action_just_pressed("chwyt")
	przycisk_blok = Input.is_action_pressed("blok")

func _aktualizuj_bota(delta: float) -> void:
	czas_bota += delta
	var faza: float = fmod(czas_bota, 2.4)
	przycisk_lewo = faza >= 1.2 and faza < 2.1
	przycisk_prawo = faza < 0.9
	przycisk_skok = faza > 0.95 and faza < 1.05
	przycisk_lekki = false
	przycisk_mocny = false
	przycisk_chwyt = false
	przycisk_blok = false

func _aktualizuj_zwrot_na_ziemi() -> void:
	if not is_on_floor():
		return

	var rywal := _znajdz_rywala()
	if rywal != null:
		zwrot = 1 if rywal.global_position.x >= global_position.x else -1
	elif velocity.x != 0.0:
		zwrot = 1 if velocity.x > 0.0 else -1

	_odswiez_oko()

func _odswiez_oko() -> void:
	if zwrot == 1:
		$Cialo/Oko.position.x = $Cialo.size.x - $Cialo/Oko.size.x
	else:
		$Cialo/Oko.position.x = 0.0

func _znajdz_rywala() -> CharacterBody2D:
	if get_parent() == null:
		return null
	for dziecko in get_parent().get_children():
		if dziecko != self and dziecko is CharacterBody2D:
			return dziecko
	return null

func _zablokuj_wejscie_w_rywala() -> void:
	var rywal := _znajdz_rywala()
	if rywal == null:
		return

	var min_odleglosc_x: float = 64
	var dx: float = rywal.global_position.x - global_position.x
	var dy: float = abs(rywal.global_position.y - global_position.y)

	if dy >= 120.0:
		return

	if abs(dx) < min_odleglosc_x:
		var znak: float = 1.0 if dx >= 0.0 else -1.0
		var nadmiar: float = (min_odleglosc_x - abs(dx)) * 0.5
		var kolizja := rywal.move_and_collide(Vector2(znak * nadmiar, 0.0))
		var niedopchniete: float = kolizja.get_remainder().x if kolizja != null else 0.0
		move_and_collide(Vector2(-znak * nadmiar - niedopchniete, 0.0))
