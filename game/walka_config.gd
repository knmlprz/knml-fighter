class_name WalkaConfig
extends RefCounted

# Wspólne stałe gry i RL (GDD 6.2.2) — jedyne miejsce, w którym są zdefiniowane. Mechanika,
# obserwacje i nagroda mają czytać je stąd. Zmiana wartości wymaga ponownego treningu bota.
const TICK_HZ: int = 60               # klatki gry na sekundę (GDD 2.7), nie Engine.physics_ticks_per_second: tę wartość zmienia speedup treningu
const HP_MAX: int = 100
const ROUND_T: float = 40.0          # s
const DOGRYWKA_T: float = 15.0       # s (GDD 2.6)
const ARENA_W: float = 1056.0        # px między wewnętrznymi krawędziami ścian (arena.tscn)
const PUSH_W: float = 60.0           # px, szerokość pushboxa (postac.tscn)
const FRAMES_N: int = 30             # normalizacja liczby klatek stanu
const PROMILE_MAX: int = 3           # GDD 2.5, w MVP nieużywane
const W_WIN: float = 1.0             # nagroda za wynik rundy (GDD 6.3.2)
const ACTION_REPEAT: int = 4          # decyzja bota co 4 klatki = 15 decyzji/s (GDD 6.2.1)

# Ruch w pikselach na klatkę (GDD 2.7), stały tick 60 Hz
const PREDKOSC_CHODU: float = 8.0    # cała arena w ~125 kl. ≈ 2 s
const GRAWITACJA: float = 1.0        # px/kl.²
const MAX_VY: float = 18.0           # prędkość wybicia; skok trwa 37 kl. ≈ 0,62 s
const JUMP_H: float = MAX_VY * (MAX_VY / GRAWITACJA + 1.0) / 2.0  # 18 + 17 + … + 1 = 171 px
const POSTAC_H: float = 120.0        # px, wysokość postaci
const PUSH_ODSTEP: float = 4.0       # px, dodatkowy odstęp między pushboxami postaci

# Odrzut (GDD 2.7): prędkość w pierwszej klatce = odrzut_x ataku * mnożnik, potem stałe hamowanie
const ODRZUT_TRAFIENIE: float = 0.04
const ODRZUT_BLOK: float = 0.02
const ODRZUT_HAMOWANIE_ZIEMIA: float = 2.0
const ODRZUT_HAMOWANIE_POWIETRZE: float = 1.5
# Największa prędkość pozioma: chodzenie albo najmocniejszy odrzut (22 px/kl.)
const MAX_VX: float = maxf(PREDKOSC_CHODU, maxf(ATAKI["lekki"]["odrzut_x"],
	maxf(ATAKI["mocny"]["odrzut_x"], ATAKI["chwyt"]["odrzut_x"])) * ODRZUT_TRAFIENIE)

const BUFOR_WEJSCIA_KL: int = 5
const BLOCKSTUN_KL: int = 8
# Hitstop: po trafieniu obie postacie zamierają na tyle samo klatek (pole "hitstop" ataku),
# więc nie zmienia on przewagi klatkowej. Zablokowany cios zatrzymuje krócej. 0 = wyłączony.
const HITSTOP_BLOK_KL: int = 3
const DEBUG_RYSUJ_HITBOXY: bool = true
# Odległość tylnej krawędzi hitboxa od środka postaci (px); zasięg ataku liczony od tego miejsca
const HITBOX_ODSUNIECIE_X: float = 24.0

const ATAKI := {
	"lekki": {
		"startup": 4,
		"active": 3,
		"recovery": 12,
		"obrazenia": 5,
		"hitstun": 12,
		"hitstop": 4,
		"odrzut_x": 240.0,
		"zasieg_x": 56.0,
		"wysokosc": 48.0,
		"priorytet": 1,
		"w_powietrzu": true,
		"lamie_blok": false,
		"blokowalny": true,
	},
	"mocny": {
		"startup": 12,
		"active": 4,
		"recovery": 20,
		"obrazenia": 14,
		"hitstun": 20,
		"hitstop": 9,
		"odrzut_x": 550.0,
		"zasieg_x": 74.0,
		"wysokosc": 64.0,
		"priorytet": 2,
		"w_powietrzu": true,
		"lamie_blok": false,
		"blokowalny": true,
	},
	"chwyt": {
		"startup": 6,
		"active": 2,
		"recovery_pudlo": 25,
		"recovery_trafienie": 12,
		"obrazenia": 10,
		"hitstun": 14,
		"hitstop": 6,
		"odrzut_x": 180.0,
		"zasieg_x": 44.0,
		"wysokosc": 56.0,
		"priorytet": 3,
		"w_powietrzu": false,
		"lamie_blok": true,
		"blokowalny": false,
	},
}
