extends CharacterBody2D

# Wspólna stała maksymalnego HP (GDD 3.1, 6.2.2) — jedno źródło prawdy dla gry i RL.
const HP_MAX: int = 100

signal hp_zmienione(aktualne_hp: int, maksymalne_hp: int)
signal otrzymano_obrazenia(ilosc: int)

@export var imie: String = "Postać"
@export var steruje_bot: bool = false
# Wartości w klatkach (GDD 2.7): piksele na klatkę przy stałym ticku fizyki 60 Hz.
# Chodzenie: środek postaci przebywa arenę (1032 - 60 = 972 px) w ~121 kl. ≈ 2 s.
@export var predkosc: float = 8.0
# Skok: 37 klatek w powietrzu ≈ 0,62 s, wysokość 18 + 17 + … + 1 = 171 px (wyżej niż postać, 120 px).
@export var sila_skoku: float = -18.0
# Przyrost prędkości pionowej na klatkę (px/kl.²)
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

func _physics_process(delta: float) -> void:
	if not sterowanie_aktywne:
		_wyzeruj_przyciski()
		velocity = Vector2.ZERO
		return

	if steruje_bot:
		_aktualizuj_bota(delta)
	else:
		_czytaj_klawiature()

	# Logika ruchu liczy w px/kl.; velocity i move_and_slide są w px/s, więc przeliczamy tam i z powrotem
	var klatki_na_s: float = Engine.physics_ticks_per_second
	velocity /= klatki_na_s

	var ruch_x: float = 0.0
	if przycisk_lewo:
		ruch_x -= 1.0
	if przycisk_prawo:
		ruch_x += 1.0

	if is_on_floor():
		w_powietrzu_blokada_ruchu = false
		velocity.x = ruch_x * predkosc
		if przycisk_skok:
			velocity.y = sila_skoku
			w_powietrzu_blokada_ruchu = true
			predkosc_w_powietrzu_x = velocity.x
	else:
		if w_powietrzu_blokada_ruchu:
			velocity.x = predkosc_w_powietrzu_x
		else:
			velocity.x = ruch_x * predkosc
		velocity.y += grawitacja

	velocity *= klatki_na_s
	_zablokuj_wejscie_w_rywala()
	move_and_slide()
	_aktualizuj_zwrot_na_ziemi()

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
	sterowanie_aktywne = true
	_wyzeruj_przyciski()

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
	# Auto-obrót tylko na ziemi (GDD 2.7): w powietrzu postać zachowuje zwrot z chwili wybicia
	if not is_on_floor():
		return

	var rywal := _znajdz_rywala()
	if rywal != null:
		zwrot = 1 if rywal.global_position.x >= global_position.x else -1
	elif velocity.x != 0.0:
		zwrot = 1 if velocity.x > 0.0 else -1

	_odswiez_oko()

func _odswiez_oko() -> void:
	# Oko przy prawym brzegu ciała przy zwrocie w prawo (1), przy lewym przy zwrocie w lewo (-1)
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

	# Postacie nie zderzają się ze sobą fizycznie (osobna warstwa kolizji), więc to jedyne,
	# co je rozdziela: także gdy jedna spada na drugą, zostaje zepchnięta w bok.
	if abs(dx) < min_odleglosc_x:
		var znak: float = 1.0 if dx >= 0.0 else -1.0
		var nadmiar: float = (min_odleglosc_x - abs(dx)) * 0.5
		# Rywal zatrzymuje się na ścianie; czego nie dało się mu oddać, odsuwa ta postać
		var kolizja := rywal.move_and_collide(Vector2(znak * nadmiar, 0.0))
		var niedopchniete: float = kolizja.get_remainder().x if kolizja != null else 0.0
		move_and_collide(Vector2(-znak * nadmiar - niedopchniete, 0.0))
