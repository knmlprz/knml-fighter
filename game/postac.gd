extends CharacterBody2D

@export var steruje_bot: bool = false
@export var predkosc: float = 280.0
@export var sila_skoku: float = -680.0
@export var grawitacja: float = 1200.0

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
	if steruje_bot:
		_aktualizuj_bota(delta)
	else:
		_czytaj_klawiature()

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
		velocity.y += grawitacja * delta

	_zablokuj_wejscie_w_rywala()
	move_and_slide()
	_aktualizuj_zwrot_na_ziemi()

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
	var rywal := _znajdz_rywala()
	if rywal != null:
		zwrot = 1 if rywal.global_position.x >= global_position.x else -1
	elif velocity.x != 0.0:
		zwrot = 1 if velocity.x > 0.0 else -1

	# Oko przy prawym brzegu ciała przy zwrocie w prawo (1), przy lewym przy zwrocie w lewo (-1)
	if zwrot == 1:
		$Cialo/Oko.position.x = $Cialo.size.x - $Cialo/Oko.size.x
	else:
		$Cialo/Oko.position.x = 0.0

func _znajdz_rywala() -> Node2D:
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
		global_position.x -= znak * nadmiar
		rywal.global_position.x += znak * nadmiar
