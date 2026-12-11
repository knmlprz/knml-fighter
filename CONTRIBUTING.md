# Zasady pracy z repozytorium

Krótko: **`main` to zawsze działające minimum**. Wszystko inne trafia tam tylko przez Pull Request, po review.

Instalacja środowiska jest opisana w [README.md](README.md).

---

## 1. `main` zawsze działa

Po sklonowaniu `main` każdy musi móc:

1. zainstalować zależności Pythona według README (`pip install -r requirements.txt` na Pythonie 3.10),
2. otworzyć projekt w Godocie 4.7.2 .NET bez błędów,
3. zbudować go (ikona młotka) bez błędów w panelu MSBuild.

Zmiana, która psuje którykolwiek z tych punktów, nie trafia na `main`.

## 2. Gałęzie

Nie pushujemy bezpośrednio na `main`. Każdą zmianę robimy na osobnej gałęzi, tworzonej zawsze z aktualnego `main`:

| Prefiks | Do czego | Przykład |
|---|---|---|
| `feat/` | nowa funkcjonalność | `feat/ruch-gracza`, `feat/srodowisko-rl` |
| `fix/` | poprawka błędu | `fix/kolizje-areny` |
| `docs/` | dokumentacja | `docs/sterowanie` |
| `chore/` | porządki, konfiguracja | `chore/gitignore` |
| `nauka/` | eksperymenty i nauka — **nie są mergowane do `main`** | `nauka/kacper` |

```bash
git checkout main
git pull
git checkout -b feat/krotki-opis
```

Po merge'u gałąź usuwamy.

## 3. Pull Request

1. Wypchnij gałąź: `git push -u origin nazwa-galezi`.
2. Otwórz Pull Request do `main`.
3. **Jeden PR = jeden temat.** Mniejszy PR szybciej przejdzie review.
4. W opisie napisz: **co zmienia** i **jak to sprawdzić** (np. „uruchom scenę X, wciśnij J — postać wyprowadza lekki atak”).
5. Poproś kogoś z zespołu o review.

### Review

Review to **uruchomienie**, a nie tylko przeczytanie kodu. Osoba robiąca review:

- pobiera gałąź (`git fetch` + `git checkout nazwa-galezi`),
- buduje projekt i sprawdza punkty z sekcji 1,
- sprawdza to, co jest opisane w PR w części „jak to sprawdzić”.

Dotyczy to też PR-ów od botów (np. Dependabot).

## 4. Czego nie wrzucamy do repo

- archiwów `.zip`, `.rar`, `.7z` — pliki dodajemy normalnie, przez gita,
- plików przez **„Add files via upload”** na stronie GitHuba,
- `venv/`, `.godot/`, `bin/`, `obj/`, plików ustawień IDE,
- modeli, checkpointów i logów z treningu — chyba że zespół wspólnie ustali inaczej (np. finalny model `.onnx` do gry),
- scen i skryptów „testowych”, kodu z tutoriali, prywatnych notatek — to idzie na gałąź `nauka/…`.

Większość z tego blokuje już [`.gitignore`](.gitignore), ale nie wszystko — sprawdzaj `git status` przed commitem.

## 5. Wersje są zamrożone

| Narzędzie | Wersja |
|---|---|
| Godot | **4.7.2 .NET** |
| Python | **3.10** |
| Biblioteki Pythona | dokładnie te z `requirements.txt` |

- Nie aktualizujemy Godota, Pythona ani `requirements.txt` bez uzgodnienia z PM.
- Nowa biblioteka Pythona = PR, który dopisuje **jedną linię** do `requirements.txt`, z uzasadnieniem w opisie. Nie nadpisujemy pliku całym `pip freeze`.
- Nie otwieramy projektu w innej wersji Godota — edytor konwertuje pliki i psuje je innym.

## 6. Godot

- Logika gry w **GDScript**. C# jest tylko w pluginie Godot RL Agents (uruchamianie modeli ONNX) — nie piszemy w nim własnego kodu.
- Pliki `.uid` commitujemy **razem** z plikami, do których należą (`.gd`, `.tscn` itd.).
- Nie zmieniamy plików w `addons/godot_rl_agents/` — to kod zewnętrznej biblioteki.

## 7. Commity

- Opis po polsku, w trybie rozkazującym, mówiący co robi zmiana: „Dodaj blok postaci”, „Popraw kolizję ze ścianą”.
- Nie commitujemy rzeczy, które nie dotyczą tematu gałęzi.

## Pytania

Wątpliwości → do PM (Krystian). Lepiej zapytać niż odkręcać.
