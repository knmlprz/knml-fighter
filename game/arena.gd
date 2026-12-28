extends Node2D

const AUTO_RESET_T: float = 3.0
const TESTOWE_OBRAZENIA: int = 25

enum StanRundy { WALKA, KONIEC }
enum PowodKonca { BRAK, KO, CZAS }
enum Zwyciezca { BRAK, GRACZ, RYWAL, REMIS }

signal runda_rozpoczeta
signal dogrywka_rozpoczeta
signal runda_zakonczona(zwyciezca: Zwyciezca, powod: PowodKonca)

# W trybie treningu RL (M2) można wyłączyć auto-reset i dogrywkę (GDD 6.3.1).
@export var auto_reset_po_rundzie: bool = true
@export var dogrywka_aktywna: bool = true
# Tymczasowe skróty M1 (przed zmergowaniem ataków): 1 = obrażenia rywalowi, 2 = graczowi, 3 = timer 3 s.
@export var klawisze_testowe_aktywne: bool = true

@onready var gracz: CharacterBody2D = $Gracz
@onready var rywal: CharacterBody2D = $Rywal
@onready var hud: CanvasLayer = $HUD

var stan_rundy: StanRundy = StanRundy.WALKA
var ostatni_zwyciezca: Zwyciezca = Zwyciezca.BRAK
var ostatni_powod: PowodKonca = PowodKonca.BRAK
var czy_dogrywka: bool = false
var pozostale_klatki: int = 0
var klatki_do_auto_resetu: int = 0
var zadane_obrazenia_gracza: int = 0
var zadane_obrazenia_rywala: int = 0

var _pozycja_startowa_gracza: Vector2
var _pozycja_startowa_rywala: Vector2

func _ready() -> void:
	_pozycja_startowa_gracza = gracz.global_position
	_pozycja_startowa_rywala = rywal.global_position

	gracz.hp_zmienione.connect(_na_zmianie_hp_gracza)
	rywal.hp_zmienione.connect(_na_zmianie_hp_rywala)
	gracz.otrzymano_obrazenia.connect(_na_obrazeniach_gracza)
	rywal.otrzymano_obrazenia.connect(_na_obrazeniach_rywala)

	_sprawdz_wymiary()
	resetuj_runde()

# Wymiary w scenach muszą zgadzać się ze stałymi, bo z nich liczone są obserwacje bota (GDD 6.2.2).
func _sprawdz_wymiary() -> void:
	var lewa := $ScianaLewa/CollisionShape2D as CollisionShape2D
	var prawa := $ScianaPrawa/CollisionShape2D as CollisionShape2D
	var szerokosc: float = (
		(prawa.global_position.x - prawa.shape.get_rect().size.x * 0.5)
		- (lewa.global_position.x + lewa.shape.get_rect().size.x * 0.5)
	)
	if not is_equal_approx(szerokosc, WalkaConfig.ARENA_W):
		push_error("Arena ma szerokość %.1f px, a WalkaConfig.ARENA_W = %.1f" % [szerokosc, WalkaConfig.ARENA_W])
	for postac in [gracz, rywal]:
		var pushbox: Vector2 = postac.get_node("CollisionShape2D").shape.get_rect().size
		if not pushbox.is_equal_approx(Vector2(WalkaConfig.PUSH_W, WalkaConfig.POSTAC_H)):
			push_error("Pushbox %s ma wymiary %s, inne niż w WalkaConfig" % [postac.name, pushbox])

func _physics_process(_delta: float) -> void:
	if stan_rundy == StanRundy.WALKA:
		_krok_walki()
	elif stan_rundy == StanRundy.KONIEC:
		_krok_po_rundzie()

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return

	var klawisz: Key = event.physical_keycode
	# Podgląd hitboxów i faz ataku (debug) — działa w każdym stanie rundy
	if klawisz == KEY_F1:
		var wlaczony: bool = not gracz.debug_walki
		gracz.ustaw_debug_walki(wlaczony)
		rywal.ustaw_debug_walki(wlaczony)
		return

	if klawisz == KEY_R:
		resetuj_runde()
		return

	if stan_rundy == StanRundy.KONIEC:
		if klawisz == KEY_SPACE or klawisz == KEY_ENTER or klawisz == KEY_KP_ENTER:
			resetuj_runde()
		return

	if klawisze_testowe_aktywne and stan_rundy == StanRundy.WALKA:
		match klawisz:
			KEY_1:
				rywal.zadaj_obrazenia(TESTOWE_OBRAZENIA)
			KEY_2:
				gracz.zadaj_obrazenia(TESTOWE_OBRAZENIA)
			KEY_3:
				var trzy_sekundy: int = 3 * Engine.physics_ticks_per_second
				pozostale_klatki = min(pozostale_klatki, trzy_sekundy)
				hud.ustaw_czas(pobierz_pozostaly_czas())

# Jedna funkcja resetu wywoływana z gry i z kodu (np. przy resecie epizodu w M2).
func resetuj_runde() -> void:
	var klatki_na_s: int = Engine.physics_ticks_per_second
	stan_rundy = StanRundy.WALKA
	ostatni_zwyciezca = Zwyciezca.BRAK
	ostatni_powod = PowodKonca.BRAK
	czy_dogrywka = false
	pozostale_klatki = int(round(WalkaConfig.ROUND_T * klatki_na_s))
	klatki_do_auto_resetu = 0
	zadane_obrazenia_gracza = 0
	zadane_obrazenia_rywala = 0

	gracz.resetuj(_pozycja_startowa_gracza, 1)
	rywal.resetuj(_pozycja_startowa_rywala, -1)

	hud.ustaw_imiona(gracz.imie, rywal.imie)
	hud.ustaw_hp_gracza(gracz.hp, WalkaConfig.HP_MAX)
	hud.ustaw_hp_rywala(rywal.hp, WalkaConfig.HP_MAX)
	hud.ustaw_czas(pobierz_pozostaly_czas())
	hud.ustaw_dogrywke(false)
	hud.ukryj_koniec_rundy()
	_odswiez_podpowiedz_sterowania()

	runda_rozpoczeta.emit()

func _rozpocznij_dogrywke() -> void:
	# Walka toczy się dalej bez resetu HP i pozycji — timer przełącza się na 15 s (GDD 2.6).
	czy_dogrywka = true
	pozostale_klatki = int(round(WalkaConfig.DOGRYWKA_T * Engine.physics_ticks_per_second))
	hud.ustaw_czas(pobierz_pozostaly_czas())
	hud.ustaw_dogrywke(true)
	dogrywka_rozpoczeta.emit()

func pobierz_pozostaly_czas() -> float:
	return float(pozostale_klatki) / float(Engine.physics_ticks_per_second)

func pobierz_znormalizowany_czas() -> float:
	return clampf(pobierz_pozostaly_czas() / WalkaConfig.ROUND_T, 0.0, 1.0)

func _krok_walki() -> void:
	# Sprawdzenie KO (GDD 2.6) — oba HP sprawdzane na jednej klatce dla obsługi podwójnego KO.
	if gracz.hp <= 0 or rywal.hp <= 0:
		if gracz.hp <= 0 and rywal.hp <= 0:
			_zakoncz_runde(Zwyciezca.REMIS, PowodKonca.KO)
		elif rywal.hp <= 0:
			_zakoncz_runde(Zwyciezca.GRACZ, PowodKonca.KO)
		else:
			_zakoncz_runde(Zwyciezca.RYWAL, PowodKonca.KO)
		return

	pozostale_klatki = max(0, pozostale_klatki - 1)
	hud.ustaw_czas(pobierz_pozostaly_czas())

	if pozostale_klatki == 0:
		# Koniec czasu: wygrywa wyższy % HP, przy remisie decydują zadane obrażenia,
		# a jeśli dalej jest remis — uruchamiana jest dogrywka 15 s (GDD 2.6).
		var procent_gracza: float = gracz.pobierz_procent_hp()
		var procent_rywala: float = rywal.pobierz_procent_hp()
		if procent_gracza > procent_rywala:
			_zakoncz_runde(Zwyciezca.GRACZ, PowodKonca.CZAS)
		elif procent_rywala > procent_gracza:
			_zakoncz_runde(Zwyciezca.RYWAL, PowodKonca.CZAS)
		elif zadane_obrazenia_gracza > zadane_obrazenia_rywala:
			_zakoncz_runde(Zwyciezca.GRACZ, PowodKonca.CZAS)
		elif zadane_obrazenia_rywala > zadane_obrazenia_gracza:
			_zakoncz_runde(Zwyciezca.RYWAL, PowodKonca.CZAS)
		elif dogrywka_aktywna and not czy_dogrywka:
			_rozpocznij_dogrywke()
		else:
			_zakoncz_runde(Zwyciezca.REMIS, PowodKonca.CZAS)

func _krok_po_rundzie() -> void:
	if not auto_reset_po_rundzie or klatki_do_auto_resetu <= 0:
		return

	klatki_do_auto_resetu -= 1
	if klatki_do_auto_resetu == 0:
		resetuj_runde()
	else:
		hud.ustaw_komunikat_resetu(_sformatuj_komunikat_resetu())

func _zakoncz_runde(zwyciezca: Zwyciezca, powod: PowodKonca) -> void:
	stan_rundy = StanRundy.KONIEC
	ostatni_zwyciezca = zwyciezca
	ostatni_powod = powod

	gracz.sterowanie_aktywne = false
	rywal.sterowanie_aktywne = false

	if auto_reset_po_rundzie:
		klatki_do_auto_resetu = int(round(AUTO_RESET_T * Engine.physics_ticks_per_second))
	else:
		klatki_do_auto_resetu = 0

	var tytul: String = "KO!" if powod == PowodKonca.KO else "Czas!"
	var opis_wyniku: String = _sformatuj_zwyciezce(zwyciezca)
	hud.pokaz_koniec_rundy(tytul, opis_wyniku, _sformatuj_komunikat_resetu())

	runda_zakonczona.emit(zwyciezca, powod)

func _sformatuj_zwyciezce(zwyciezca: Zwyciezca) -> String:
	match zwyciezca:
		Zwyciezca.GRACZ:
			return "Wygrywa %s" % gracz.imie
		Zwyciezca.RYWAL:
			return "Wygrywa %s" % rywal.imie
		_:
			return "Remis"

func _sformatuj_komunikat_resetu() -> String:
	if auto_reset_po_rundzie and klatki_do_auto_resetu > 0:
		var sekundy: int = int(ceil(float(klatki_do_auto_resetu) / float(Engine.physics_ticks_per_second)))
		return "Nowa runda za %d s (R / Spacja — od razu)" % sekundy
	return "Wciśnij R lub Spację, aby zresetować rundę"

func _odswiez_podpowiedz_sterowania() -> void:
	var podstawa: String = "A/D ruch · W skok · J/K/L ataki · Shift blok · R reset · F1 hitboxy"
	if klawisze_testowe_aktywne:
		hud.ustaw_podpowiedz_sterowania("%s  |  Test: 1 (-%d HP rywal) · 2 (-%d HP gracz) · 3 (czas 3 s)" % [podstawa, TESTOWE_OBRAZENIA, TESTOWE_OBRAZENIA])
	else:
		hud.ustaw_podpowiedz_sterowania(podstawa)

func _na_zmianie_hp_gracza(aktualne_hp: int, maksymalne_hp: int) -> void:
	hud.ustaw_hp_gracza(aktualne_hp, maksymalne_hp)

func _na_zmianie_hp_rywala(aktualne_hp: int, maksymalne_hp: int) -> void:
	hud.ustaw_hp_rywala(aktualne_hp, maksymalne_hp)

func _na_obrazeniach_gracza(ilosc: int) -> void:
	zadane_obrazenia_rywala += ilosc

func _na_obrazeniach_rywala(ilosc: int) -> void:
	zadane_obrazenia_gracza += ilosc
