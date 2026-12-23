extends RefCounted

# Prosty bot skryptowy (GDD 6.1, etap 2) — przeciwnik do testów, zanim pojawi się bot RL.
# Steruje wyłącznie wirtualnymi przyciskami postaci (GDD 4.3) i patrzy tylko na to, co bot RL
# też dostaje w obserwacjach (GDD 6.2.3): dystans, wysokość, stan i atak rywala.
# Losowość z ustalonym seedem (GDD 2.7), więc ta sama sytuacja daje ten sam przebieg.

const Postac := preload("res://game/postac.gd")

# Decyzja co 4 klatki — tak samo jak bot RL (ACTION_REPEAT, GDD 6.2.1)
const KLATKI_DECYZJI: int = 4

# Charakter bota — tu się go stroi
const SZANSA_BLOKU: float = 0.35          # blok, gdy rywal zaczyna cios w zasięgu
const SZANSA_ODSKOKU_OD_CHWYTU: float = 0.5
const SZANSA_KARY: float = 0.6            # mocny w rywala, który spudłował (recovery)
const SZANSA_CHWYTU_NA_BLOK: float = 0.6
const SZANSA_SKOKU: float = 0.05          # skok w stronę rywala przy podchodzeniu
const SZANSA_PODCHODZENIA: float = 0.85   # reszta: stoi i czeka
const MAKS_ROZNICA_WYSOKOSCI: float = 60.0  # wyżej cios i tak nie sięga (hitbox w górnej połowie ciała)

var _rng := RandomNumberGenerator.new()
var _ziarno: int
var _klatka: int = 0
# Przyciski trzymane przez całą decyzję
var _ruch: int = 0
var _blok: bool = false

func _init(ziarno: int) -> void:
	_ziarno = ziarno
	resetuj()

func resetuj() -> void:
	_rng.seed = _ziarno
	_klatka = 0
	_ruch = 0
	_blok = false

# Wywoływane co klatkę zamiast czytania klawiatury
func steruj(ja: Postac) -> void:
	# Skok i ataki to pojedyncze wciśnięcia (jak is_action_just_pressed u gracza)
	ja.przycisk_skok = false
	ja.przycisk_lekki = false
	ja.przycisk_mocny = false
	ja.przycisk_chwyt = false

	match ja.tryb_bota:
		Postac.TrybBota.STOI:
			ja.przycisk_lewo = false
			ja.przycisk_prawo = false
			ja.przycisk_blok = false
			_klatka += 1
			return
		Postac.TrybBota.TRZYMA_BLOK:
			ja.przycisk_lewo = false
			ja.przycisk_prawo = false
			ja.przycisk_blok = true
			_klatka += 1
			return
		Postac.TrybBota.ATAKUJE_LEKKIM:
			ja.przycisk_lewo = false
			ja.przycisk_prawo = false
			ja.przycisk_blok = false
			var interwal_ataku: int = maxi(1, ja.interwal_ataku_bota_kl)
			if _klatka % interwal_ataku == 0:
				ja.przycisk_lekki = true
			_klatka += 1
			return
		Postac.TrybBota.CHODZI_I_SKACZE:
			var interwal_ruchu: int = maxi(1, ja.interwal_ruchu_bota_kl)
			var pozycja_w_cyklu: int = _klatka % (interwal_ruchu * 2)
			_ruch = -1 if pozycja_w_cyklu < interwal_ruchu else 1
			var klatka_skoku: int = mini(15, interwal_ruchu - 1)
			if pozycja_w_cyklu % interwal_ruchu == klatka_skoku:
				ja.przycisk_skok = true
			ja.przycisk_lewo = _ruch < 0
			ja.przycisk_prawo = _ruch > 0
			ja.przycisk_blok = false
			_klatka += 1
			return

	# Domyślny tryb: BOT_SKRYPTOWY
	if _klatka % KLATKI_DECYZJI == 0:
		_decyduj(ja)
	_klatka += 1

	ja.przycisk_lewo = _ruch < 0
	ja.przycisk_prawo = _ruch > 0
	ja.przycisk_blok = _blok

func _decyduj(ja: Postac) -> void:
	_ruch = 0
	_blok = false
	var rywal: Postac = ja._znajdz_rywala() as Postac
	if rywal == null:
		return

	var dx: float = rywal.global_position.x - ja.global_position.x
	var kierunek: int = 1 if dx >= 0.0 else -1
	var dystans: float = abs(dx)
	var blisko_w_pionie: bool = abs(rywal.global_position.y - ja.global_position.y) < MAKS_ROZNICA_WYSOKOSCI
	var stan_rywala: int = rywal.stan_walki
	var los: float = _rng.randf()

	# 1. Obrona: rywal zaczyna cios, który może mnie sięgnąć
	if stan_rywala in [Postac.StanWalki.STARTUP, Postac.StanWalki.ACTIVE] and rywal.aktywny_atak != "":
		if dystans < _zasieg(rywal.aktywny_atak, ja) + 20.0:
			if rywal.aktywny_atak == "chwyt":
				# Chwyt przebija blok (GDD 2.4) — lepiej się cofnąć
				if los < SZANSA_ODSKOKU_OD_CHWYTU:
					_ruch = -kierunek
					return
			elif ja.is_on_floor() and los < SZANSA_BLOKU:
				_blok = true
				return

	# 2. Kara: rywal spudłował i stoi w recovery
	if stan_rywala == Postac.StanWalki.RECOVERY and blisko_w_pionie:
		if dystans < _zasieg("mocny", rywal) and los < SZANSA_KARY:
			ja.przycisk_mocny = true
			return

	# 3. Rywal się zastawia — chwyt łamie blok (trójkąt zależności, GDD 2.3)
	if stan_rywala == Postac.StanWalki.BLOK and dystans < _zasieg("chwyt", rywal):
		if los < SZANSA_CHWYTU_NA_BLOK:
			ja.przycisk_chwyt = true
			return

	# 4. Rywal w zasięgu lekkiego — zwykle bije, czasem się cofa albo czeka
	if blisko_w_pionie and dystans < _zasieg("lekki", rywal):
		if los < 0.45:
			ja.przycisk_lekki = true
		elif los < 0.6:
			ja.przycisk_mocny = true
		elif los < 0.7:
			ja.przycisk_chwyt = true
		elif los < 0.8:
			_ruch = -kierunek
		return

	# 5. Daleko — podchodzi, czasem skacze w stronę rywala
	if los < SZANSA_SKOKU:
		ja.przycisk_skok = true
		_ruch = kierunek
	elif los < SZANSA_PODCHODZENIA:
		_ruch = kierunek

# Największa odległość środków postaci, przy której atak trafia cel (z WalkaConfig i hurtboxa celu)
func _zasieg(nazwa_ataku: String, cel: Postac) -> float:
	var polowa_hurtboxa: float = 30.0
	if cel._hurtbox_shape != null and cel._hurtbox_shape.shape is RectangleShape2D:
		polowa_hurtboxa = (cel._hurtbox_shape.shape as RectangleShape2D).size.x * 0.5
	return WalkaConfig.HITBOX_ODSUNIECIE_X + WalkaConfig.ATAKI[nazwa_ataku]["zasieg_x"] + polowa_hurtboxa
