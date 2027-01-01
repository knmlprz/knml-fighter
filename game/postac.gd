extends CharacterBody2D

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
enum TrybBota {
	BOT_SKRYPTOWY,
	STOI,
	CHODZI_I_SKACZE,
	TRZYMA_BLOK,
	ATAKUJE_LEKKIM,
}

signal hp_zmienione(aktualne_hp: int, maksymalne_hp: int)
signal otrzymano_obrazenia(ilosc: int)

@export var imie: String = "Postać"
@export var steruje_bot: bool = false
@export var steruje_rl: bool = false
@export var tryb_bota: TrybBota = TrybBota.BOT_SKRYPTOWY
# Interwały (w klatkach przy 60 Hz) dla trybów testowych worka
@export var interwal_ataku_bota_kl: int = 30
@export var interwal_ruchu_bota_kl: int = 60
# Seed losowości bota skryptowego (GDD 2.7: losowość tylko z ustalonym seedem)
@export var ziarno_bota: int = 1

var hp: int = WalkaConfig.HP_MAX
var sterowanie_aktywne: bool = true

var przycisk_lewo: bool = false
var przycisk_prawo: bool = false
var przycisk_skok: bool = false
var przycisk_lekki: bool = false
var przycisk_mocny: bool = false
var przycisk_chwyt: bool = false
var przycisk_blok: bool = false

var zwrot: int = 1
# Bot skryptowy (game/bot_skryptowy.gd), tworzony przy pierwszym użyciu
var _bot = null
var _kontroler_rl: AIController2D = null
var w_powietrzu_blokada_ruchu: bool = false
var predkosc_w_powietrzu_x: float = 0.0

# Stan walki (klatki fizyki)
var stan_walki: StanWalki = StanWalki.IDLE_RUCH
var aktywny_atak: String = ""
var licznik_fazy: int = 0
var trafiono_w_biezacym_ataku: bool = false
var odrzut_klatki_x: float = 0.0
# Pozostałe klatki zatrzymania po trafieniu (hitstop)
var hitstop_klatki: int = 0
# Numer klatki fizyki, w której ta postać skończyła swój krok — do symetrycznego rozstrzygania trafień
var ostatnia_klatka_fizyki: int = -1

# Bufor wejścia: { "akcja": String, "klatki": int }
var bufor_ataku: Dictionary = {"akcja": "", "klatki": 0}
var bufor_skok_klatki: int = 0

@onready var _hitbox: Area2D = get_node_or_null("HitboxAtaku")
@onready var _hitbox_shape: CollisionShape2D = get_node_or_null("HitboxAtaku/CollisionShape2D")
@onready var _hurtbox: Area2D = get_node_or_null("HurtBox")
@onready var _hurtbox_shape: CollisionShape2D = get_node_or_null("HurtBox/CollisionShape2D")

# Rysowanie hitboxów i kolor fazy; domyślnie z WalkaConfig, przełączane w grze (arena, F1)
var debug_walki: bool = WalkaConfig.DEBUG_RYSUJ_HITBOXY

func _ready() -> void:
	# Kształt z postac.tscn jest wspólny dla wszystkich instancji sceny — bez kopii zmiana
	# rozmiaru hitboxa u jednej postaci zmieniałaby go też u drugiej.
	if _hitbox_shape != null and _hitbox_shape.shape != null:
		_hitbox_shape.shape = _hitbox_shape.shape.duplicate()
	_ustaw_hitbox_aktywny(false, "")
	queue_redraw()

func ustaw_debug_walki(wlaczony: bool) -> void:
	debug_walki = wlaczony
	var cialo := get_node_or_null("Cialo") as ColorRect
	if cialo != null and not wlaczony:
		cialo.modulate = Color(1.0, 1.0, 1.0)
	queue_redraw()

func _physics_process(_delta: float) -> void:
	if not sterowanie_aktywne:
		_wyzeruj_przyciski()
		_wyczysc_bufory()
		_zakoncz_atak_do_idle()
		hitstop_klatki = 0
		velocity = Vector2.ZERO
		queue_redraw()
		_zglos_koniec_klatki()
		return

	if steruje_rl:
		_aktualizuj_rl()
	elif steruje_bot:
		_aktualizuj_bota()
	else:
		_czytaj_klawiature()
	var swieze_bufory: Dictionary = _zapisz_wejscia_do_bufora()

	# Hitstop: stoją fazy, ruch i odliczanie bufora, ale nowe wciśnięcia są zapamiętywane —
	# inaczej gra gubiłaby przyciski wciśnięte w chwili trafienia.
	if hitstop_klatki > 0:
		hitstop_klatki -= 1
		_zglos_koniec_klatki()
		return

	_krok_maszyny_walki()

	var klatki_na_s: float = WalkaConfig.TICK_HZ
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
			# Odrzut (GDD 2.7): prędkość w stunie to wyłącznie bieżący odrzut, bez sumowania
			# z prędkością z poprzedniej klatki — inaczej mocny cios przesuwał rywala o ~580 px.
			velocity.x = odrzut_klatki_x
			odrzut_klatki_x = move_toward(odrzut_klatki_x, 0.0, WalkaConfig.ODRZUT_HAMOWANIE_ZIEMIA)
		elif stan_walki == StanWalki.BLOK or w_ataku:
			velocity.x = 0.0
		else:
			velocity.x = ruch_x * WalkaConfig.PREDKOSC_CHODU

		if not w_ataku and not w_stunie and stan_walki != StanWalki.BLOK and bufor_skok_klatki > 0:
			velocity.y = -WalkaConfig.MAX_VY
			w_powietrzu_blokada_ruchu = true
			predkosc_w_powietrzu_x = velocity.x
			bufor_skok_klatki = 0
	else:
		if odrzut_klatki_x != 0.0:
			velocity.x = odrzut_klatki_x
			odrzut_klatki_x = move_toward(odrzut_klatki_x, 0.0, WalkaConfig.ODRZUT_HAMOWANIE_POWIETRZE)
		elif w_powietrzu_blokada_ruchu:
			velocity.x = predkosc_w_powietrzu_x
		elif not w_ataku and not w_stunie:
			velocity.x = ruch_x * WalkaConfig.PREDKOSC_CHODU
		velocity.y += WalkaConfig.GRAWITACJA

	velocity *= klatki_na_s
	_zablokuj_wejscie_w_rywala()
	move_and_slide()
	_aktualizuj_zwrot_na_ziemi()
	# Hitbox włączony tylko w aktywnych klatkach (GDD 2.7), ustawiany po ruchu i auto-obrocie,
	# żeby jego położenie odpowiadało końcowej pozycji postaci w tej klatce.
	_ustaw_hitbox_aktywny(stan_walki == StanWalki.ACTIVE, aktywny_atak)
	_odswiez_kolor_debug()
	queue_redraw()
	_odlicz_bufory(swieze_bufory)
	_zglos_koniec_klatki()

func _zapisz_wejscia_do_bufora() -> Dictionary:
	var swieze: Dictionary = {"skok": false, "atak": false}

	if przycisk_skok:
		bufor_skok_klatki = WalkaConfig.BUFOR_WEJSCIA_KL
		swieze["skok"] = true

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
			swieze["atak"] = true

	return swieze

func _odlicz_bufory(swieze: Dictionary) -> void:
	if not swieze["skok"] and bufor_skok_klatki > 0:
		bufor_skok_klatki -= 1
	if not swieze["atak"] and bufor_ataku["klatki"] > 0:
		bufor_ataku["klatki"] -= 1
		if bufor_ataku["klatki"] == 0:
			bufor_ataku["akcja"] = ""

# Fazy ataku (GDD 2.3): faza o długości N trwa dokładnie N klatek. Przejście do następnej fazy
# dzieje się na początku klatki, więc stan_walki w danej klatce to zawsze faza, w której ta klatka
# się liczy. Przykład lekkiego (4/3/12): wciśnięcie w kl. 0 → startup 0–3, aktywne 4–6,
# recovery 7–18, w kl. 19 postać może działać.
func _krok_maszyny_walki() -> void:
	# 1. Zakończona faza → następna
	if _jest_w_fazie() and licznik_fazy <= 0:
		_przejdz_do_nastepnej_fazy()

	# 2. Stany swobodne: start zbuforowanego ataku albo blok / ruch / powietrze
	if not _jest_w_fazie():
		if not _sprobuj_rozpoczac_zbuforowany_atak():
			if is_on_floor() and przycisk_blok:
				stan_walki = StanWalki.BLOK
			elif is_on_floor():
				stan_walki = StanWalki.IDLE_RUCH
			else:
				stan_walki = StanWalki.W_POWIETRZU

	# 3. Bieżąca klatka fazy. Hitbox ustawia _physics_process po ruchu, a trafienie
	# rozstrzyga _rozstrzygnij_trafienia() po kroku obu postaci.
	if _jest_w_fazie():
		licznik_fazy -= 1

func _jest_w_fazie() -> bool:
	return stan_walki in [
		StanWalki.STARTUP, StanWalki.ACTIVE, StanWalki.RECOVERY,
		StanWalki.HITSTUN, StanWalki.BLOCKSTUN,
	]

func _przejdz_do_nastepnej_fazy() -> void:
	match stan_walki:
		StanWalki.STARTUP:
			stan_walki = StanWalki.ACTIVE
			licznik_fazy = WalkaConfig.ATAKI[aktywny_atak]["active"]
		StanWalki.ACTIVE:
			stan_walki = StanWalki.RECOVERY
			licznik_fazy = _pobierz_recovery_dla_ataku(aktywny_atak)
		StanWalki.RECOVERY:
			_zakoncz_atak_do_idle()
		StanWalki.HITSTUN, StanWalki.BLOCKSTUN:
			odrzut_klatki_x = 0.0
			_zakoncz_atak_do_idle()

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
		_hitbox.position = Vector2(zwrot * (cfg["zasieg_x"] * 0.5 + WalkaConfig.HITBOX_ODSUNIECIE_X), -cfg["wysokosc"] * 0.5)

# Symetria trafień (GDD 4.3): trafienia rozstrzyga ta postać, która jako druga skończy krok
# w danej klatce — najpierw wykrywa trafienia obu stron, dopiero potem je nakłada. Dzięki temu
# kolejność postaci w drzewie sceny nie daje przewagi, a jednoczesne trafienia to wymiana ciosów.
func _zglos_koniec_klatki() -> void:
	ostatnia_klatka_fizyki = Engine.get_physics_frames()
	var rywal = _znajdz_rywala()
	if rywal != null and rywal.ostatnia_klatka_fizyki == ostatnia_klatka_fizyki:
		_rozstrzygnij_trafienia(rywal)

func _rozstrzygnij_trafienia(rywal) -> void:
	var moj_atak: String = _wykryj_trafienie(rywal)
	var atak_rywala: String = rywal._wykryj_trafienie(self)
	var moj_kierunek: int = zwrot
	var kierunek_rywala: int = rywal.zwrot

	if moj_atak != "":
		trafiono_w_biezacym_ataku = true
	if atak_rywala != "":
		rywal.trafiono_w_biezacym_ataku = true

	var hitstop: int = 0
	if moj_atak != "":
		hitstop = maxi(hitstop, rywal._przyjmij_cios(moj_atak, moj_kierunek))
	if atak_rywala != "":
		hitstop = maxi(hitstop, _przyjmij_cios(atak_rywala, kierunek_rywala))
	# Obie strony zamierają od następnej klatki na tyle samo; przy wymianie ciosów liczy się dłuższy
	if hitstop > 0:
		hitstop_klatki = hitstop
		rywal.hitstop_klatki = hitstop

# Zwraca nazwę ataku, który w tej klatce trafia cel, albo "" — niczego nie zmienia.
func _wykryj_trafienie(cel) -> String:
	if stan_walki != StanWalki.ACTIVE or aktywny_atak == "" or trafiono_w_biezacym_ataku:
		return ""
	if _hitbox_shape == null or cel == null or cel._hurtbox_shape == null:
		return ""

	# Trafienie = przecięcie kształtu HitboxAtaku z kształtem HurtBox rywala (GDD 2.7).
	# Liczone wprost z geometrii obu Area2D, a nie z get_overlapping_areas(): lista nakładań
	# odświeża się dopiero po kroku fizyki, więc spóźniałaby się o klatkę.
	var hitbox: Rect2 = _prostokat_globalny(_hitbox_shape)
	var hurtbox: Rect2 = _prostokat_globalny(cel._hurtbox_shape)
	if hitbox.has_area() and hitbox.intersects(hurtbox):
		return aktywny_atak
	return ""

func _prostokat_globalny(ksztalt: CollisionShape2D) -> Rect2:
	var prostokat := ksztalt.shape as RectangleShape2D
	if prostokat == null:
		return Rect2()
	var rozmiar: Vector2 = prostokat.size * ksztalt.global_scale.abs()
	return Rect2(ksztalt.global_position - rozmiar * 0.5, rozmiar)

# Nakłada skutki ciosu i zwraca długość hitstopu w klatkach.
func _przyjmij_cios(nazwa_ataku: String, kierunek_atakujacego: int) -> int:
	if hp <= 0:
		return 0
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
		odrzut_klatki_x = kierunek_atakujacego * (cfg["odrzut_x"] * WalkaConfig.ODRZUT_BLOK)
		return WalkaConfig.HITSTOP_BLOK_KL

	zadaj_obrazenia(cfg["obrazenia"])
	# Trafienie przerywa własny atak (GDD 2.3: lekki przerywa ataki rywala)
	aktywny_atak = ""
	trafiono_w_biezacym_ataku = false
	_ustaw_hitbox_aktywny(false, "")
	stan_walki = StanWalki.HITSTUN
	licznik_fazy = cfg["hitstun"]
	odrzut_klatki_x = kierunek_atakujacego * (cfg["odrzut_x"] * WalkaConfig.ODRZUT_TRAFIENIE)
	return cfg["hitstop"]

func _odswiez_kolor_debug() -> void:
	var cialo := get_node_or_null("Cialo") as ColorRect
	if cialo == null:
		return
	if not debug_walki:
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
	if not debug_walki:
		return
	# Rysujemy dokładnie te kształty, którymi liczone są trafienia
	if _hurtbox_shape != null:
		draw_rect(_prostokat_lokalny(_hurtbox_shape), Color(0.2, 1.0, 0.3, 0.9), false, 1.0)
	if stan_walki == StanWalki.ACTIVE and _hitbox_shape != null:
		var rect: Rect2 = _prostokat_lokalny(_hitbox_shape)
		draw_rect(rect, Color(1.0, 0.15, 0.15, 0.35), true)
		draw_rect(rect, Color(1.0, 0.15, 0.15, 0.95), false, 2.0)

func _prostokat_lokalny(ksztalt: CollisionShape2D) -> Rect2:
	var globalny: Rect2 = _prostokat_globalny(ksztalt)
	return Rect2(to_local(globalny.position), globalny.size)

func zadaj_obrazenia(ilosc: int) -> int:
	if ilosc <= 0 or hp <= 0:
		return 0
	var poprzednie_hp: int = hp
	hp = max(0, hp - ilosc)
	var faktyczne_obrazenia: int = poprzednie_hp - hp
	if faktyczne_obrazenia > 0:
		hp_zmienione.emit(hp, WalkaConfig.HP_MAX)
		otrzymano_obrazenia.emit(faktyczne_obrazenia)
	return faktyczne_obrazenia

func pobierz_procent_hp() -> float:
	return float(hp) / float(WalkaConfig.HP_MAX)

func resetuj(pozycja_startowa: Vector2, zwrot_startowy: int = 0) -> void:
	global_position = pozycja_startowa
	velocity = Vector2.ZERO
	hp = WalkaConfig.HP_MAX
	if _bot != null:
		_bot.resetuj()
	if _kontroler_rl != null and _kontroler_rl.has_method("wyczysc_akcje"):
		_kontroler_rl.wyczysc_akcje()
	w_powietrzu_blokada_ruchu = false
	predkosc_w_powietrzu_x = 0.0
	odrzut_klatki_x = 0.0
	hitstop_klatki = 0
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
	hp_zmienione.emit(hp, WalkaConfig.HP_MAX)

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

func _aktualizuj_bota() -> void:
	# Bot ustawia te same wirtualne przyciski co klawiatura (GDD 4.3). load() zamiast preload,
	# bo bot_skryptowy.gd sam wczytuje postac.gd — tak unikamy cyklicznego ładowania skryptów.
	if _bot == null:
		_bot = load("res://game/bot_skryptowy.gd").new(ziarno_bota)
	_bot.steruj(self)
func _aktualizuj_rl() -> void:
	if _kontroler_rl == null:
		for dziecko in get_children():
			if dziecko is AIController2D and dziecko.has_method("zastosuj_przyciski"):
				_kontroler_rl = dziecko
				break
	if _kontroler_rl != null:
		_kontroler_rl.zastosuj_przyciski(self)
	else:
		_wyzeruj_przyciski()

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

	var min_odleglosc_x: float = WalkaConfig.PUSH_W + WalkaConfig.PUSH_ODSTEP
	var dx: float = rywal.global_position.x - global_position.x
	var dy: float = abs(rywal.global_position.y - global_position.y)

	if dy >= WalkaConfig.POSTAC_H:
		return

	if abs(dx) < min_odleglosc_x:
		var znak: float = 1.0 if dx >= 0.0 else -1.0
		var nadmiar: float = (min_odleglosc_x - abs(dx)) * 0.5
		var kolizja := rywal.move_and_collide(Vector2(znak * nadmiar, 0.0))
		var niedopchniete: float = kolizja.get_remainder().x if kolizja != null else 0.0
		move_and_collide(Vector2(-znak * nadmiar - niedopchniete, 0.0))
