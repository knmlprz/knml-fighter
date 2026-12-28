# Game Design Document — „Król Ławki” (tytuł roboczy)

> Żywy dokument. Zawiera tylko **zaakceptowane** decyzje. Propozycje i niezamknięte tematy trafiają do sekcji „Otwarte pytania”.
>
> Ostatnia aktualizacja: 2026-12-23

---

## 1. Wizja

**Tytuł roboczy:** Król Ławki (nazwa jeszcze nieustalona; roboczo też „Walki żulów”)

**Koncept:**
Bijatyka 2D 1v1, w której gracz walczy osiedlowym menelem przeciwko innemu menelowi sterowanemu przez bota RL. Gracz wspina się w rankingu osiedla („Król Ławki”), pokonując coraz trudniejszych rywali.

**Cel projektu:**
Zainteresowanie innych studentów i zachęcenie ich do dołączenia do koła.

**Odbiorca i kontekst:**
Osoba podchodząca do stoiska, bez wcześniejszego zapoznania się z grą.

**Pierwsza wersja (v1):**
Krótka sesja **2–4 minuty**, możliwa do rozegrania bez wcześniejszej znajomości gry.

**Progresja:**
Kolejni rywale są coraz trudniejsi (coraz mocniejszy bot).

**Struktura sesji (drabinka):**
Pierwsze walki są **jednorundowe**, a walka finałowa o tytuł Króla Ławki rozgrywana jest **do dwóch wygranych rund (best of 3)**. Dzięki temu sesja mieści się w 2–4 minutach, a napięcie rośnie na końcu.

- **3 rywali:** rywal 1 (1 runda) → rywal 2 (1 runda) → finał z Królem Ławki (best of 3).
- **Runda: 40 s.**
- Łącznie z ekranami przejść ok. 2–4 min. Przegrana kończy sesję.

---

## 2. Core gameplay / mechaniki

**Wszystkie wartości liczbowe w tej sekcji to punkt startowy do balansu.** Klatki liczone przy 60 FPS.

### 2.1 Pętla rozgrywki

Start → walka → KO lub koniec czasu → wynik.

### 2.2 Ruch

- **Chodzenie** w lewo/prawo, stała prędkość.
- **Skok** — stały łuk, kierunek ustalany w momencie wybicia, bez sterowania w powietrzu.

### 2.3 Ataki

| Atak | Rola | Startup | Aktywne | Recovery | Obrażenia | Uwagi |
|---|---|---|---|---|---|---|
| **Lekki** („z liścia”) | szybki, małe ryzyko | 4 kl. | 3 | 12 | 5 | krótki zasięg, przerywa ataki rywala |
| **Mocny** („z dyni”) | ryzyko/nagroda | 12 | 4 | 20 | 14 | odrzut, łatwo go ukarać po pudle |
| **Chwyt** („przez ławkę”) | łamie blok | 6 | 2 | 25 przy pudle, 12 po trafieniu | 10 | bardzo krótki zasięg, nie da się zablokować |

**Trójkąt zależności:** atak pokonuje chwyt, blok pokonuje atak, chwyt pokonuje blok. Na chwyt odpowiedzią jest lekki; mocny pokonuje go tylko wciśnięty z wyprzedzeniem, bo ma dłuższy startup.

**Ataki w powietrzu:** lekki i mocny działają także w skoku (ta sama lub jedna wspólna animacja, bez osobnych ruchów).

### 2.4 Obrona — blok

- Trzymany przycisk, postać stoi w miejscu.
- Zablokowany cios zadaje **0 obrażeń**.
- **Blockstun** ~8 kl. — blokujący nie może od razu kontratakować.
- Blok nie działa w powietrzu.
- Chwyt przebija blok.
- Zablokowany cios odpycha z połową prędkości odrzutu (2.7): lekki o ok. 8 px, mocny o ok. 36 px.

### 2.5 Promile (power-upy)

- Butelki nie mają nazw — w grze to po prostu „butelka”.
- Butelka pojawia się w losowym miejscu areny co ~10 s (losowanie z ustalonym seedem — determinizm).
- Podniesienie trwa ~20 kl.; w tym czasie postać jest odsłonięta.
- Poziom promili **0–3**, każdy poziom: **+15% obrażeń**.
- **Koszt:** każdy poziom spowalnia chodzenie i wydłuża recovery ataków o kilka klatek (postać się „chwieje”).
- Promile powoli spadają z czasem i **resetują się między rundami**.

### 2.6 Zasady rundy i warunki wygranej

- Każda postać ma pasek **HP** oraz poziom **promili**.
- **KO:** HP rywala spada do 0 → wygrana rundy.
- **Koniec czasu:** wygrywa postać z wyższym procentem HP.
- **Remis HP:** runda nie jest liczona i rozgrywana jest **dogrywka 15 s**.
- Walki w drabince: jednorundowe; finał: best of 3 (patrz sekcja 1).

### 2.7 Fizyka

Własna, prosta i **deterministyczna** — bez fizyki rigidbody Godota.

- **CharacterBody2D**, cała logika w `_physics_process`, stały tick **60 Hz**.
- Ruch liczony w **klatkach** (prędkość = piksele na klatkę), nie w sekundach.
- **Chodzenie:** stała prędkość, bez przyspieszania/hamowania; przejście całej areny ~2 s.
- **Skok:** stały łuk, ~0,6 s w powietrzu, bez sterowania w powietrzu.
- **Grawitacja:** jedna stała wartość dla wszystkich.
- **Pushbox:** postacie nie mogą na siebie wejść, tylko się odpychają.
- **Arena:** jeden ekran, ściany po bokach, bez przewijania kamery.
- **Auto-obrót:** postać na ziemi zawsze zwrócona do rywala.
- **Hitboxy/hurtboxy:** Area2D włączane tylko w aktywnych klatkach ataku.
- **Odrzut:** stała wartość dla każdego ataku; mocny cios odpycha wyraźnie. Prędkość w pierwszej klatce: lekki 9,6, mocny 22, chwyt 7,2 px/kl., potem −2 na klatkę, czyli przesunięcie rywala na ziemi o ok. 28 / 132 / 17 px.
- **Hitstun:** lekki 12 kl., mocny 20 kl., chwyt 14 kl.
- **Wymiary (szerokość × wysokość):** hurtbox = całe ciało, 60×120 px. Hitbox jest przed postacią, w górnej połowie ciała: lekki 56×48, mocny 74×64, chwyt 44×56 px.
- **Ataki w skoku** trafiają stojącego rywala, gdy atakujący jest najwyżej ok. 60 px nad nim (szczyt skoku: 171 px), czyli w dolnej części skoku.
- **Hitstop:** po trafieniu **obie** postacie zamierają na tyle samo klatek: lekki 4, mocny 9, chwyt 6, cios zablokowany 3. Przy jednoczesnym trafieniu liczy się dłuższy.
  - Stoją fazy ataku, hitstun, blockstun, ruch i odliczanie bufora, więc hitstop nie zmienia przewagi klatkowej. Timer rundy biegnie dalej.
  - Przyciski wciśnięte w czasie hitstopu trafiają do bufora wejścia (4.3).

**Odłożone do v2:** combo, juggle w powietrzu, kucanie i ataki dolne/górne.

## 3. Postacie i arena

### 3.1 Postacie — jedna mechanika, różne wyglądy

Wszystkie postacie (gracz i rywale) mają **identyczne statystyki i zestaw ruchów**. Rywale różnią się wyłącznie:
- wyglądem (sprite'y / paleta / dodatki),
- imieniem i tekstami (przed walką, po wygranej, po przegranej),
- **checkpointem bota** (poziomem wytrenowania).

Uzasadnienie: jedna polityka bota działa po obu stronach ekranu (obserwacje lustrzane); przegrana gracza wynika z tego, że bot jest mądrzejszy, a nie silniejszy; grafik pracuje na jednym szkielecie animacji.

**Statystyki (wspólne):**
- **HP: 100**
- prędkość chodzenia, skok, ataki, blok — zgodnie z sekcją 2.

### 3.2 Obsada

Projektuje graficzka. Role do obsadzenia:

| Rola | Bot | Postać |
|---|---|---|
| Gracz | — | _do zaprojektowania_ |
| Rywal 1 | wczesny checkpoint | _do zaprojektowania_ |
| Rywal 2 | średni checkpoint | _do zaprojektowania_ |
| Finał — Król Ławki | najlepszy checkpoint | _do zaprojektowania_ |

### 3.3 Arena

**Odwzorowanie prawdziwego miejsca:** plac przed neoklasycystycznym budynkiem w parku obok politechniki (zdjęcie referencyjne w materiałach zespołu).

Elementy sceny ze zdjęcia:
- **tło:** symetryczny, jasny budynek z pilastrami, rzędami wysokich okien i attyką z balustradą na dachu,
- **plan środkowy:** biały taras z tralkową balustradą biegnący przez całą szerokość, schody po bokach,
- **boki:** ciemne drzewa parku,
- **podłoga areny:** płaski, ciemny plac z płyt przed tarasem — na nim toczy się walka,
- naturalne krawędzie areny po bokach (np. słupki balustrady / schody) jako tło dla niewidzialnych ścian.

**Pora dnia:** stała przez całą grę, bez zmian kolorystyki tła między walkami.

Zasady techniczne areny (zgodnie z sekcją 2.7): jeden ekran, płaska podłoga, ściany po bokach, bez platform, symetryczne pozycje startowe. Elementy tła nie wchodzą w interakcję z postaciami.

## 4. Sterowanie i UI

Język interfejsu: **polski** (patrz sekcja 8). Cel: osoba podchodząca pierwszy raz zaczyna grać w kilka sekund, bez tłumaczenia.

### 4.1 Klawiatura

| Akcja | Klawisz |
|---|---|
| Chodzenie | A / D |
| Skok | W |
| Lekki | J |
| Mocny | K |
| Chwyt | L |
| Blok | Shift (trzymany) |

Klawisz S nie ma przypisanej akcji w v1 (brak kucania).

### 4.2 Pad (układ Xbox; PlayStation analogicznie)

| Akcja | Przycisk |
|---|---|
| Chodzenie | lewy drążek lub krzyżak ← → |
| Skok | drążek/krzyżak ↑ **oraz** A |
| Lekki | X |
| Mocny | Y |
| Chwyt | B |
| Blok | RB lub LB (trzymany) |

### 4.3 Zasady techniczne wejścia

- **Wspólna warstwa wejścia dla gracza i bota** — bot „naciska” te same wirtualne przyciski, przez ten sam kod. Gwarantuje uczciwość i ułatwia integrację z RL.
- **Bufor wejścia: 5 klatek**, dla ataków i skoku — przycisk wciśnięty najwyżej 5 kl. przed końcem animacji wykona się zaraz po niej, a wcześniejszy przepada.
- **Ataki mają priorytet nad ruchem.** Przy jednoczesnym wciśnięciu kilku ataków: chwyt > mocny > lekki.
- **Brak zmiany klawiszy** w v1.

### 4.4 HUD (podczas walki)

- **Góra:** paski HP (gracz po lewej, rywal po prawej) z imionami.
- **Pod paskami HP:** poziom promili jako 0–3 ikonki butelek.
- **Środek góry:** timer 40 s.
- **W finale:** znaczniki wygranych rund pod timerem.
- **Róg ekranu:** postęp w drabince („Rywal 2/3”).
- **Dół ekranu:** stała ściągawka sterowania, dopasowana do urządzenia (klawiatura: „A/D ruch · W skok · J lekki · K mocny · L chwyt · Shift blok”; na padzie odpowiednie ikony).

### 4.5 Przepływ ekranów

1. **Attract** — w pętli walka bot vs bot, napis „Naciśnij dowolny przycisk”.
2. **Sterowanie** — 5 s, rysunek klawiatury i pada, do pominięcia dowolnym przyciskiem.
3. **Intro rywala** — portret, imię, jeden tekst (~3 s).
4. **Walka** — odliczanie „3, 2, 1, Walcz!”.
5. **Koniec rundy** — „KO!” lub „Czas!”, zwycięzca.
6. **Między walkami** — drabinka z postępem (~3 s).
7. **Koniec sesji** — wynik („Doszedłeś do rywala 2/3” / „Zostałeś Królem Ławki!”) + **zaproszenie do koła z kodem QR** (prowadzi do https://knml.edu.pl/) + opcja **„Zagraj ponownie”**.
8. Bez wyboru „Zagraj ponownie” — po ~15 s powrót do attract.

W MVP (sekcja 9.1) ekran attract zastępuje prosty ekran startowy „Kliknij, aby wystartować”.

### 4.6 Dodatkowe zasady

- **Brak menu i pauzy** — dowolny przycisk na attract od razu rozpoczyna sesję.
- **Timeout bezczynności:** 30 s bez wejścia w trakcie walki → powrót do attract.
- **Ukryty reset dla obsługi:** przytrzymanie Esc przez 3 s → natychmiastowy powrót do attract.

## 5. Grafika i audio

_Do uzupełnienia._

## 6. Interfejs dla RL

### 6.1 Przeciwnik w treningu — trening etapowy

1. **Worek treningowy** — przeciwnik stoi lub porusza się prosto. Weryfikacja, czy obserwacje, akcje i nagroda działają. (laptopy)
2. **Boty skryptowane** — kilka prostych przeciwników w GDScript (np. losowy, agresor, blokujący, uciekający), losowanych do walk. Służą też jako benchmark postępu. Test ewaluacyjny (6.3.3) wymaga dodatkowo bota chwytającego i jednego bota, który nie bierze udziału w treningu. (laptopy)
3. **Self-play z pulą przeciwników** — bot walczy z zamrożonymi wcześniejszymi wersjami siebie oraz okazjonalnie z botami skryptowanymi. (serwer koła)

Checkpointy z self-play mogą posłużyć jako kolejni, coraz trudniejsi rywale w grze.

### 6.2 Obserwacje i akcje (kontrakt gra ↔ ML)

**Wersja kontraktu: 1.** Każda zmiana kolejności lub liczby obserwacji albo akcji to nowa wersja kontraktu i wymaga ponownego treningu (stare modele ONNX przestają pasować). Zmiana wartości stałych nie zmienia rozmiaru wektora, ale też wymaga ponownego treningu.

#### 6.2.1 Założenia

- **Kontroler:** `AIController2D` (Godot RL Agents) jako dziecko postaci sterowanej przez bota. W self-play (M5) taki sam kontroler steruje drugą postacią; obserwacje liczone są zawsze z perspektywy postaci, którą steruje.
- **Bot steruje wyłącznie przez wspólną warstwę wejścia** (sekcja 4.3) — te same 7 wirtualnych przycisków co gracz: `lewo`, `prawo`, `skok`, `lekki`, `mocny`, `chwyt`, `blok`. Tłumaczenie akcji na przyciski robi kontroler, nie kod postaci.
- **Decyzje co 4 klatki** (`ACTION_REPEAT = 4`, 15 decyzji/s przy ticku 60 Hz). Obserwacje są zbierane po kroku fizyki w klatce decyzji. Opóźnienie reakcji bota (kalibrowane w M5) to osobny mechanizm, nie część kontraktu.
- **Lustrzenie według strony rywala:** `s = +1`, gdy `rywal.x >= ja.x`, w przeciwnym razie `s = -1`. Wszystkie wielkości poziome są mnożone przez `s`, więc „przód” zawsze oznacza kierunek do rywala. Jedna polityka działa po obu stronach areny.
  - `s` to **nie** to samo co zwrot postaci: auto-obrót działa tylko na ziemi (2.7), więc po przeskoczeniu rywala postać w powietrzu patrzy od niego. Dlatego zwrot jest osobną obserwacją.
- **Oś Y:** w Godocie rośnie w dół. W obserwacjach wartości dodatnie oznaczają „wyżej” / „w górę”.
- **Pola v1 od początku:** promile, butelka i stan „podnoszenie” są w wektorze już w MVP (wypełnione zerami), żeby po dodaniu promili w M6 nie zmieniał się rozmiar wejścia modelu.

#### 6.2.2 Stałe

Zdefiniowane w **jednym miejscu w kodzie gry** i używane zarówno przez mechanikę, jak i przez obserwacje. Obserwacje nie mogą mieć własnych kopii tych wartości.

Plik: `game/walka_config.gd`. Wartości wynikające z innych (`JUMP_H`, `MAX_VX`) są tam liczone, a nie wpisane ręcznie.

| Stała | Wartość | Znaczenie |
|---|---|---|
| `ARENA_W` | 1056 | odległość między wewnętrznymi krawędziami ścian (px) |
| `PUSH_W` | 60 | szerokość pushboxa postaci (px); gra utrzymuje między pushboxami postaci dodatkowe 4 px odstępu |
| `JUMP_H` | 171 | maksymalna wysokość skoku (px) |
| `MAX_VX` | 22 | największa prędkość pozioma postaci — chodzenie (8) lub odrzut, która większa (px/kl.) |
| `MAX_VY` | 18 | prędkość pionowa w chwili wybicia (px/kl.) |
| `HP_MAX` | 100 | sekcja 3.1 |
| `ROUND_T` | 40 s | sekcja 1 |
| `FRAMES_N` | 30 | normalizacja liczby klatek stanu |
| `PROMILE_MAX` | 3 | sekcja 2.5 |

#### 6.2.3 Obserwacje (`get_obs()`)

Płaski wektor **48 liczb** `float`, w kolejności poniżej. Wszystkie wartości są przycinane (`clamp`) do podanego zakresu.

**Pozycja (0–3)**

| Indeks | Nazwa | Wzór | Zakres |
|---|---|---|---|
| 0 | `dystans` | `(abs(rywal.x - ja.x) - PUSH_W) / (ARENA_W - PUSH_W)`; `0` = pushboxy się stykają | `[0, 1]` |
| 1 | `dy_rywal` | `(ja.y - rywal.y) / JUMP_H`; dodatnie = rywal wyżej | `[-1, 1]` |
| 2 | `sciana_przod` | odległość mojego pushboxa od ściany w kierunku `s` / `(ARENA_W - PUSH_W)` | `[0, 1]` |
| 3 | `sciana_tyl` | odległość mojego pushboxa od ściany w kierunku `-s` / `(ARENA_W - PUSH_W)` | `[0, 1]` |

**Postać — ten sam układ 20 pól dla mnie (4–23) i dla rywala (24–43)**

| Przesunięcie | Nazwa | Wzór | Zakres |
|---|---|---|---|
| +0 | `hp` | `hp / HP_MAX` | `[0, 1]` |
| +1 | `na_ziemi` | `is_on_floor()` | `{0, 1}` |
| +2 | `vx` | `velocity.x * s / MAX_VX`; dodatnie = w stronę rywala (dla rywala: w moją stronę to wartości ujemne) | `[-1, 1]` |
| +3 | `vy` | `-velocity.y / MAX_VY`; dodatnie = w górę | `[-1, 1]` |
| +4 | `zwrot_do_rywala` | `1`, gdy postać patrzy w stronę przeciwnika, inaczej `0` | `{0, 1}` |
| +5 … +13 | `stan` (one-hot, 9) | `idle_ruch`, `w_powietrzu` (bez ataku), `startup`, `active`, `recovery`, `hitstun`, `blockstun`, `blok`, `podnoszenie` (v1, w MVP zawsze `0`) | `{0, 1}` |
| +14 … +17 | `atak` (one-hot, 4) | `brak`, `lekki`, `mocny`, `chwyt` — wykonywany atak w stanach `startup`/`active`/`recovery`, w pozostałych `brak` | `{0, 1}` |
| +18 | `klatki_stanu` | klatki do końca bieżącego stanu / `FRAMES_N`; `0` dla stanów bez czasu trwania (`idle_ruch`, `w_powietrzu`, `blok`) | `[0, 1]` |
| +19 | `promile` | `promile / PROMILE_MAX` (w MVP `0`) | `[0, 1]` |

Dla rywala (24–43) wielkości poziome też są mnożone przez **moje** `s`, a `zwrot_do_rywala` oznacza, czy rywal patrzy na mnie.

Atak w powietrzu (2.3) jest kodowany jako `na_ziemi = 0` oraz stan `startup`/`active`/`recovery` — stan `w_powietrzu` oznacza tylko skok bez ataku.

**Runda i butelka (44–47)**

| Indeks | Nazwa | Wzór | Zakres |
|---|---|---|---|
| 44 | `czas` | pozostały czas rundy / `ROUND_T` (dogrywka 15 s też liczona względem `ROUND_T`) | `[0, 1]` |
| 45 | `butelka` | butelka jest na arenie (w MVP `0`) | `{0, 1}` |
| 46 | `butelka_dx` | `(butelka.x - ja.x) * s / ARENA_W` (w MVP `0`) | `[-1, 1]` |
| 47 | `butelka_dy` | `(ja.y - butelka.y) / JUMP_H` (w MVP `0`) | `[-1, 1]` |

#### 6.2.4 Akcje (`get_action_space()` / `set_action()`)

Cztery niezależne akcje dyskretne (w SB3: `MultiDiscrete([3, 2, 4, 2])`):

| Akcja | Wartości | Przyciski | Jak długo |
|---|---|---|---|
| `ruch` | `0` brak, `1` przód, `2` tył | przód = `prawo` przy `s = +1`, `lewo` przy `s = -1`; tył odwrotnie | trzymany przez całą decyzję (4 kl.) |
| `skok` | `0` brak, `1` skok | `skok` | **jedno wciśnięcie** w pierwszej klatce decyzji |
| `atak` | `0` brak, `1` lekki, `2` mocny, `3` chwyt | `lekki` / `mocny` / `chwyt` | **jedno wciśnięcie** w pierwszej klatce decyzji |
| `blok` | `0` brak, `1` blok | `blok` | trzymany przez całą decyzję (4 kl.) |

Zasady:
- Jedna akcja `atak` wyklucza jednoczesne wciśnięcie kilku ataków, więc priorytet z 4.3 (`chwyt > mocny > lekki`) nie jest potrzebny po stronie bota.
- **Priorytety przy kilku akcjach w jednej decyzji:** atak > blok > skok > ruch. Atak ma pierwszeństwo przed ruchem (4.3) i przed blokiem; blok oznacza stanie w miejscu (2.4), więc wyklucza skok i ruch.
- Wciśnięcia `skok` i ataków przechodzą przez **bufor wejścia 5 kl.** (4.3) — tak samo jak u gracza. Wciśnięcie w trakcie recovery wykona się zaraz po nim.
- Akcje niemożliwe w danym stanie (np. blok w powietrzu, atak w hitstunie) są **ignorowane przez grę**, tak jak u gracza. Polityka nie dostaje maski akcji.

### 6.3 Nagroda i koniec epizodu

**Wersja nagrody: 1.** Zmiana nagrody nie zmienia rozmiaru obserwacji ani akcji (modele ONNX nadal pasują do gry), ale wyniki treningów można porównywać tylko w obrębie jednej wersji nagrody. Numer wersji zapisujemy przy każdym checkpoincie.

#### 6.3.1 Epizod

- **Epizod = jedna runda.** Kończy się KO albo końcem czasu (2.6). W finale best of 3 każda runda to osobny epizod.
- Koniec rundy to zwykły koniec epizodu (`done = true`), także przy końcu czasu: pozostały czas jest w obserwacjach (indeks 44), więc to stan końcowy gry, a nie ucięcie epizodu z zewnątrz.
- **`reset_after` w `AIController2D`** jest liczone w **klatkach fizyki**, a nie w decyzjach. Domyślne 1000 kl. ucięłoby rundę po ~17 s, dlatego ustawiamy je powyżej najdłuższej rundy (np. 4000 kl. = 40 s + dogrywka + zapas). Koniec epizodu zgłaszamy tylko przez `done`.
- **Remis w treningu:** gdy HP obu postaci są równe na koniec czasu (2.6), epizod kończy się bez dogrywki z wynikiem „remis”. Czy trening ma rozgrywać dogrywkę, ustalamy przy dodaniu jej do gry (M6).

#### 6.3.2 Nagroda startowa

Nagroda jest liczona w grze (`get_reward()`), co klatkę dodawana do `reward` kontrolera i odczytywana raz na decyzję (synchronizacja zeruje ją po odczycie), więc decyzja dostaje sumę z 4 klatek.

| Składnik | Kiedy | Wartość |
|---|---|---|
| Obrażenia | w każdej klatce | `(zadane − otrzymane) / HP_MAX` |
| Wygrana rundy | koniec epizodu (KO lub czas) | `+W_WIN` = **+1** |
| Przegrana rundy | koniec epizodu (KO lub czas) | `−W_WIN` = **−1** |
| Remis | koniec epizodu | **0** |

- Liczą się obrażenia faktycznie odjęte od HP: zablokowany cios daje 0 (2.4), a promile zwiększają nagrodę razem z obrażeniami (2.5).
- Zakres sumy za epizod: około `[−2, 2]`. Wygrana przez KO daje za obrażenia od `0` do `+1` (zadane 100 minus otrzymane) oraz `+1` bonusu, więc bonus waży tyle co cały pasek HP.
- Nagroda jest symetryczna: w self-play nagroda jednej strony to minus nagroda drugiej (poza remisem, gdzie obie dostają 0).
- **Celowo pomijamy na start** nagrody pomocnicze (za zbliżanie się, za próbę ataku, za podniesienie butelki). Każda z nich daje własny exploit: bot uczy się podchodzić bez bicia, machać w powietrze albo zbierać butelki zamiast walczyć. Dokładamy je tylko po wykryciu konkretnego problemu (6.3.4).
- `W_WIN` i ewentualne współczynniki z 6.3.4 trzymamy w tym samym miejscu co stałe z 6.2.2.

#### 6.3.3 Możliwe exploity i ich wykrywanie

Bot wybierze najprostszy sposób na nagrodę, także nudny dla gracza. Poniższe zachowania sprawdzamy w **teście ewaluacyjnym** po każdym etapie treningu (6.1) i przed wyborem checkpointu do gry:

- po **200 rund** z ustalonymi seedami przeciw każdemu botowi skryptowemu i każdemu checkpointowi z puli,
- metryki liczy skrypt w Pythonie z obserwacji (wszystkie potrzebne pola są w 6.2.3) oraz z wyniku rundy; gra nie musi wysyłać nic dodatkowego,
- przekroczenie progu to **alarm**: oglądamy powtórki kilku rund, zanim cokolwiek zmienimy. Progi są punktem startowym, do korekty po pierwszych treningach.

| # | Exploit | Jak wygląda | Metryka w teście | Próg alarmu |
|---|---|---|---|---|
| E1 | **Ucieczka do końca czasu** | bot zdobywa przewagę HP, potem ucieka pod ścianę lub skacze w kółko do końca rundy | udział wygranych na czas wśród wszystkich wygranych; średni `dystans` w ostatnich 10 s rundy, gdy bot prowadzi; udział czasu z `sciana_tyl < 0,05` | > 50% wygranych na czas **i** średni dystans przy prowadzeniu > 0,5 |
| E2 | **Ciągły blok** | bot stoi w bloku i kontruje tylko po zablokowaniu albo czeka na koniec czasu | udział decyzji z `blok = 1`; win rate przeciw botowi „chwytającemu” (skryptowy, używa głównie chwytu) | blok > 40% decyzji **lub** win rate z chwytającym wyraźnie niższy niż z pozostałymi |
| E3 | **Wspólna bierność (self-play)** | obie wersje bota unikają walki, rundy kończą się remisem lub minimalną różnicą HP | udział remisów; udział rund, w których łącznie zadano < 20 obrażeń | remisy > 10% **lub** rundy bez walki > 10% |
| E4 | **Ciągłe skakanie** | bot prawie nie stoi na ziemi (w powietrzu nie można blokować, ale trudno go też trafić) | udział klatek z `na_ziemi = 0` | > 50% |
| E5 | **Spam jednego ataku** | wygrywa z botami skryptowanymi jednym ciosem (np. samym lekkim), który człowiek szybko rozpracuje | udział najczęstszego ataku wśród wszystkich ataków; win rate przeciw botowi blokującemu | jeden atak > 80% ataków |
| E6 | **Dopasowanie do jednego rywala** | wykorzystuje lukę konkretnego bota skryptowanego lub checkpointu, a z innymi przegrywa | win rate osobno dla każdego przeciwnika, w tym bota skryptowego **nieużywanego w treningu** | różnica > 30 punktów procentowych między rywalami z treningu a rywalem spoza treningu |
| E7 | **Błąd gry** | bot znajduje błąd mechaniki: wyjście poza arenę, przejście przez rywala, nieskończony stun, trafienie przez ścianę | niezmienniki sprawdzane w każdej klatce testu: pozycja w granicach areny, pushboxy się nie nakładają, spadek HP rywala = obrażenia zgłoszone w nagrodzie, stan `hitstun` nie dłuższy niż hitstun ataku | każde naruszenie |

Uwaga do E7: przy recovery lekkiego 8 kl. i odrzucie ok. 8 px seria lekkich przy ścianie była nie do przerwania dla kogoś, kto sam odbijał lekkim (symulacja, 2026-12-23). Po zmianie na 12 kl. i ok. 28 px lekki trafiający **ostatnią** aktywną klatką daje przewagę 0 kl. (wcześniej +4), a startup lekkiego trwa 4 kl., więc trafiony zdąży zareagować. Każda zmiana klatek lub odrzutu lekkiego wymaga powtórzenia tego testu. Przy sprawdzaniu długości `hitstun` nie liczymy klatek hitstopu (2.7).

Ostateczny test „nudy” to gra ludzi przeciw botowi (kryterium M4); metryki z tabeli mają wychwycić problemy wcześniej i taniej.

#### 6.3.4 Reakcje na wykryte exploity

Nie włączamy ich na start. Po alarmie zmieniamy **jedną rzecz naraz**, podnosimy wersję nagrody (jeśli zmienia się nagroda) i powtarzamy test.

| Exploit | Pierwsza reakcja | Kolejna, jeśli nie pomoże |
|---|---|---|
| E1 | bonus za wygraną na czas mniejszy niż za KO (np. `+0,5` zamiast `+1`; przegrana nadal `−1`) | mała kara za każdą decyzję (np. `−0,0005`, łącznie do ok. `−0,3` za rundę), żeby opłacało się skończyć walkę wcześniej |
| E2 | więcej bota chwytającego w losowaniu przeciwników (zmiana treningu, nie nagrody) | kara za remis i wygraną na czas jak w E1/E3 |
| E3 | kara za remis dla obu stron (np. `−0,5`) | kara czasowa jak w E1 |
| E4 | więcej przeciwników karzących skoki (np. bot, który bije mocnym w lądującego) | korekta mechaniki (dłuższe lądowanie), a nie nagrody |
| E5 | więcej bota blokującego w losowaniu przeciwników | — |
| E6 | szersza pula przeciwników, częstsze losowanie botów skryptowych w self-play (6.1, etap 3) | — |
| E7 | poprawka gry (błąd zgłaszamy jako issue), ponowny trening od ostatniego checkpointu sprzed wykorzystania błędu | — |

Zasada: najpierw zmieniamy **przeciwników**, potem **nagrodę**. Nowi przeciwnicy naprawiają przyczynę, a dodatkowe składniki nagrody mogą tworzyć kolejne exploity.

## 7. Wymagania wobec gry (wersja na stoisko)

Zespół tworzy wyłącznie grę. Organizacja stoiska (sprzęt, obsługa, materiały) jest poza zakresem projektu.

### 7.1 Platforma i uruchamianie

- Gra działa na **laptopie z klawiaturą**, opcjonalnie z **padem**.
- **Windows i Linux** — eksport na obie platformy.
- **Łatwe uruchomienie** — bez instalacji i konfiguracji.
- **Działa w pełni offline** — nie wymaga Wi-Fi ani internetu.

### 7.2 Czytelność wizualna

- **Duże postacie** — ok. **1/5 wysokości ekranu**.
- **Wysoki kontrast** postaci z tłem (arena jest nocna i ciemna — postacie muszą się wyraźnie odcinać).
- **Duże czcionki** w UI.

### 7.3 Statystyki sesji

Gra zapisuje lokalnie i **anonimowo** (bez danych osobowych):
- liczbę rozegranych sesji,
- do którego rywala doszli gracze,
- ile razy ktoś został Królem Ławki.

Zastosowanie: ocena trudności bota oraz materiał do social mediów koła.

> Uwaga do przekazania organizatorom stoiska: na komputerze z Windows wyłączyć „Klawisze trwałe” (5× Shift wywołuje okienko systemowe, a Shift to blok).

## 8. Tech stack i architektura

| Obszar | Decyzja |
|---|---|
| Silnik | **Godot 4.7.2, wersja .NET** — ta sama wersja u wszystkich |
| Język logiki gry | **GDScript** |
| Język gry (UI, teksty) | **polski** |
| Most gra ↔ RL | **Godot RL Agents** (plugin w Godocie + `pip install godot-rl`) |
| Trening | **Python + Stable Baselines3** |
| Model na stoisku | eksport do **ONNX**, uruchamiany wewnątrz gry |
| Sprzęt do treningu | na początku **własne laptopy** (nauka), docelowo **serwer koła** |

**Zasady wersji silnika:**
- Cały projekt na **4.7.x .NET**; **bez przejścia na 4.8**, nawet po jej stabilnym wydaniu.
- Poprawki w obrębie 4.7 (np. 4.7.3) dopuszczalne tylko **u wszystkich naraz** i po sprawdzeniu, że projekt działa.
- W M0 potwierdzić działanie Godot RL Agents na 4.7.2; plan B: 4.6.3.

**Uwagi:**
- Wersja .NET jest potrzebna wyłącznie do uruchamiania modelu ONNX w grze (kod C# jest gotowy w pluginie). Nikt nie pisze w C#; trening odbywa się w Pythonie.
- Wsparcie ONNX w Godot RL Agents jest oznaczone jako eksperymentalne — sprawdzić wcześnie.

**Architektura:**

```
[Gra w Godocie]  <— Godot RL Agents —>  [Python: Stable Baselines3]
  trening: headless, speedup, wiele instancji        |
  stoisko: gracz vs model ONNX  <—— eksport ——  [wytrenowany model]
```

## 9. Kamienie milowe i MVP

Termin: stoisko za ok. 4 miesiące (od listopada 2026). Plan określa **kolejność** prac, bez szczegółowego harmonogramu.

### 9.1 MVP

Najmniejsza wersja gry, która spełnia cel projektu:

1. **Ekran startowy** z napisem „Kliknij, aby wystartować” — bez wyboru postaci; gracz potwierdza gotowość i od razu zaczyna walkę.
2. **Przeciwnik to wytrenowany bot RL**, który potrafi sprawić trudność przeciętnemu graczowi.
3. **Drabinka:**
   - walka 1 — prosty bot (1 runda),
   - walka 2 — trudniejszy bot (1 runda),
   - walka 3 — najmocniejszy bot, do dwóch wygranych.
4. **Ekran końcowy:** wynik gry, **kod QR** do koła (https://knml.edu.pl/) i możliwość **zagrania ponownie**.

Zakres mechanik i UI w MVP:
- ruch, skok, 3 ataki (lekki, mocny, chwyt), blok,
- HP, KO, timer,
- bot w grze (model ONNX),
- prosty HUD, ekran startowy, ekran końcowy z QR.

**Poza MVP** (rozwinięcie po jego ukończeniu): promile, ataki w powietrzu, ekran attract z walką botów, ekran sterowania, intro rywali, teksty i portrety postaci, pełna grafika wszystkich postaci, statystyki sesji, dźwięk, dogrywka przy remisie.

### 9.2 Kolejność prac

Grafika pracuje równolegle od początku (styl, arena na podstawie zdjęcia, szkice postaci) i nie czeka na kod.

| Kolejność | Kamień | Zakres | Gotowe, gdy… |
|---|---|---|---|
| **M0** | Setup | Godot .NET w jednej wersji, repo, środowisko Pythona, przykład Godot RL Agents uruchomiony u każdego | przykład i trening działają u wszystkich |
| **M1** | Prototyp walki | postacie jako prostokąty: ruch, skok, 3 ataki, blok, HP, KO, timer, wspólna warstwa wejścia; przeciwnik: worek treningowy | da się rozegrać pełną rundę na klawiaturze |
| **M2** | Środowisko RL + test ONNX | obserwacje, akcje, nagroda (sekcja 6), headless, speedup, reset z seedem; etap 1 treningu; eksport prostego bota do ONNX i uruchomienie w grze | bot uczy się trafiać worek, a model ONNX działa w grze |
| **M3** | Boty skryptowane | boty skryptowane, etap 2 treningu, metryki win rate | bot wyraźnie wygrywa z botami skryptowanymi |
| **M4** | **MVP** | bot ONNX w grze, drabinka 3 walk, prosty HUD, ekran startowy, ekran końcowy z QR i „zagraj ponownie”, pierwsza grafika | osoba spoza zespołu gra bez tłumaczenia i bot sprawia jej trudność |
| **M5** | Self-play | pula checkpointów na serwerze koła, wybór 3 poziomów rywali, kalibracja opóźnienia reakcji | każdy kolejny rywal wyraźnie wygrywa z poprzednim |
| **M6** | Rozwinięcie | elementy „poza MVP” (patrz 9.1) | — |
| **M7** | Wersja finalna | zamrożenie funkcji, eksport Windows + Linux, testy na różnych laptopach, balans trudności | gra gotowa na stoisko |

**Zależności i ryzyka:**
- M2 wymaga zaakceptowanej sekcji 6 (kontrakt gra ↔ ML) — domknąć ją przed końcem M1.
- Test ONNX w M2 to najważniejszy punkt kontrolny ryzyka technicznego (wsparcie eksperymentalne).
- Jeśli self-play (M5) się nie powiedzie, rywalami zostają checkpointy z etapu 2 — MVP pozostaje kompletne.

---

## 10. Log decyzji

| Data | Decyzja |
|---|---|
| 2026-11-01 | Wstępny projekt GDD |
| 2026-11-01 | Godot 4.7.2 .NET; QR → https://knml.edu.pl/; stała pora dnia; butelki bez nazw |
| 2026-12-11 | Kontrakt gra ↔ ML, wersja 1 (6.2): 48 obserwacji lustrzanych względem strony rywala, akcje `MultiDiscrete([3, 2, 4, 2])` przez wirtualne przyciski, decyzja co 4 kl. Na podstawie propozycji Sebastiana. Nagroda wydzielona do 6.3. |
| 2026-12-15 | Nagroda, wersja 1 (6.3): epizod = runda, nagroda za różnicę obrażeń i ±1 za wynik rundy, bez nagród pomocniczych; test ewaluacyjny z progami alarmu dla exploitów E1–E7; najpierw zmiana przeciwników, potem nagrody. |
| 2026-12-15 | 2.6: usunięte rozstrzyganie remisu HP przez zadane obrażenia (przy starcie ze 100 HP i braku leczenia równe HP oznacza równe obrażenia); remis HP od razu daje dogrywkę. |
| 2026-12-19 | Do otwartych pytań (11) trafiają wartości i zasady z prototypu systemu walki, których GDD jeszcze nie opisuje. Do czasu decyzji obowiązują w kodzie jako punkt startowy (`game/walka_config.gd`). |
| 2026-12-23 | Hitstop wchodzi do v1 (2.7), wcześniej był odłożony do v2: lekki 4, mocny 9, chwyt 6, blok 3 kl. Odrzut mocnego ok. 48 → 132 px. |
| 2026-12-23 | Lekki: recovery 8 → 12 kl., odrzut ok. 8 → 28 px, bo spam lekkim był przy ścianie nie do przerwania (6.3.3, E7). Rozmiar obserwacji i akcji się nie zmienia, więc kontrakt zostaje w wersji 1; `MAX_VX` (6.2.2) wynosi teraz 22 px/kl. Modeli sprzed tej zmiany nie ma. |
| 2026-12-23 | Przyjęte wartości z prototypu walki, wcześniej w otwartych pytaniach: chwyt (hitstun 14, recovery po trafieniu 12 kl., odrzut ok. 17 px), wymiary hitboxów, odrzut przy bloku, bufor wejścia 5 kl., zasięg ataków w skoku. |
| 2026-12-23 | Stałe z 6.2.2 mają wartości i jedno miejsce w kodzie (`game/walka_config.gd`). Kontrakt zostaje w wersji 1: obserwacje i akcje się nie zmieniły, a modeli jeszcze nie ma. |

## 11. Otwarte pytania

- [ ] Ostateczna nazwa gry
- [ ] Obsada: wygląd, imiona i teksty postaci (graficzka)
- [ ] Czy na arenie pojawia się ławka (nawiązanie do tytułu) jako element tła
- [ ] Ton humoru — ustalić granice (karykatura vs realizm), skonsultować z opiekunem koła
- [ ] Filary designu (propozycja: zrozumiałe w 10 s / śmieszne od pierwszej chwili / bot jest gwiazdą / trenowalne)
- [ ] Sterowanie przeciwnikiem przez zamrożony model w self-play — do zbadania technicznie
- [ ] Kto odpowiada za integrację Godot RL Agents
