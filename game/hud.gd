extends CanvasLayer

const KOLOR_TIMERA_NORMALNY := Color(1.0, 1.0, 1.0, 1.0)
const KOLOR_TIMERA_OSTRZEZENIE := Color(1.0, 0.35, 0.25, 1.0)

@onready var imie_gracza_label: Label = %ImieGracza
@onready var hp_gracza_label: Label = %HpGraczaTekst
@onready var pasek_hp_gracza: ProgressBar = %PasekHpGracza

@onready var timer_label: Label = %TimerLabel
@onready var etykieta_dogrywki: Label = %EtykietaDogrywki

@onready var imie_rywala_label: Label = %ImieRywala
@onready var hp_rywala_label: Label = %HpRywalaTekst
@onready var pasek_hp_rywala: ProgressBar = %PasekHpRywala

@onready var baner_konca: CenterContainer = %BanerKonca
@onready var napis_konca_label: Label = %NapisKonca
@onready var napis_zwyciezcy_label: Label = %NapisZwyciezcy
@onready var napis_resetu_label: Label = %NapisResetu

@onready var podpowiedz_sterowania_label: Label = %PodpowiedzSterowania

func ustaw_imiona(imie_gracza: String, imie_rywala: String) -> void:
	imie_gracza_label.text = imie_gracza
	imie_rywala_label.text = imie_rywala

func ustaw_hp_gracza(aktualne_hp: int, maksymalne_hp: int) -> void:
	pasek_hp_gracza.max_value = maksymalne_hp
	pasek_hp_gracza.value = aktualne_hp
	hp_gracza_label.text = "%d / %d" % [aktualne_hp, maksymalne_hp]

func ustaw_hp_rywala(aktualne_hp: int, maksymalne_hp: int) -> void:
	pasek_hp_rywala.max_value = maksymalne_hp
	pasek_hp_rywala.value = aktualne_hp
	hp_rywala_label.text = "%d / %d" % [aktualne_hp, maksymalne_hp]

func ustaw_czas(pozostale_sekundy: float) -> void:
	var sekundy_do_wyswietlenia: int = int(ceil(maxf(0.0, pozostale_sekundy)))
	timer_label.text = str(sekundy_do_wyswietlenia)
	if sekundy_do_wyswietlenia <= 10:
		timer_label.add_theme_color_override("font_color", KOLOR_TIMERA_OSTRZEZENIE)
	else:
		timer_label.add_theme_color_override("font_color", KOLOR_TIMERA_NORMALNY)

func ustaw_dogrywke(aktywna: bool) -> void:
	etykieta_dogrywki.visible = aktywna

func pokaz_koniec_rundy(tytul: String, opis_wyniku: String, opis_resetu: String = "") -> void:
	napis_konca_label.text = tytul
	napis_zwyciezcy_label.text = opis_wyniku
	ustaw_komunikat_resetu(opis_resetu)
	baner_konca.visible = true

func ustaw_komunikat_resetu(tekst: String) -> void:
	napis_resetu_label.text = tekst
	napis_resetu_label.visible = not tekst.is_empty()

func ukryj_koniec_rundy() -> void:
	baner_konca.visible = false

func ustaw_podpowiedz_sterowania(tekst: String) -> void:
	podpowiedz_sterowania_label.text = tekst
	podpowiedz_sterowania_label.visible = not tekst.is_empty()
