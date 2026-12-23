class_name WalkaConfig
extends RefCounted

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
