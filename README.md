# KNML — Król Ławki

> Projekt gry 2D tworzony w ramach koła naukowego z wykorzystaniem **Godot Engine 4.7.2 .NET** oraz biblioteki **Godot RL Agents**.

---

## 1. Wymagania wstępne

* **Godot Engine 4.7.2 .NET** (wersja z obsługą C# / Mono — konieczna do budowania projektu i uruchamiania modeli `.onnx`).
* **Python 3.10** — **dokładnie ta wersja**. Plik `requirements.txt` jest przypięty do 3.10; na innej wersji (np. 3.12 lub 3.14, domyślnych w nowszych systemach) instalacja zależności się nie powiedzie. Instalacja opisana jest w kroku 0 poniżej.
* **.NET SDK** oraz **Git**.

---

## 2. Uruchomienie projektu po sklonowaniu

Repozytorium zawiera już skonfigurowaną wtyczkę `addons/godot_rl_agents` oraz zależność `Microsoft.ML.OnnxRuntime` w pliku projektu `.csproj`.

### Krok 0: Instalacja Pythona 3.10

Najpierw sprawdź, czy masz już Pythona 3.10:

* Windows: `py -3.10 --version`
* Linux: `python3.10 --version`

Jeśli komenda wypisze `Python 3.10.x`, przejdź do kroku 1. W przeciwnym razie zainstaluj go:

**Windows:**
Pobierz instalator **Python 3.10.11** (ostatni z instalatorem dla Windows) ze [strony python.org](https://www.python.org/downloads/release/python-31011/) — pozycja *Windows installer (64-bit)*. Podczas instalacji zostaw zaznaczoną opcję *py launcher*. Możesz mieć kilka wersji Pythona jednocześnie — `py -3.10` wybierze właściwą.

**Fedora:**
```bash
sudo dnf install python3.10
```

**Ubuntu / Debian** (repozytorium deadsnakes):
```bash
sudo add-apt-repository ppa:deadsnakes/ppa
sudo apt update
sudo apt install python3.10 python3.10-venv
```

**Arch / inne dystrybucje** — najprościej przez [`uv`](https://docs.astral.sh/uv/):
```bash
uv python install 3.10
uv venv --seed --python 3.10 venv
```

(po tym pomiń `python3.10 -m venv venv` w kroku 1 i od razu aktywuj środowisko).

> ⚠️ **Nie pozwalaj VS Code tworzyć `venv` automatycznie** (podpowiedź „Create Environment” po otwarciu `requirements.txt`). Użyje domyślnego Pythona systemowego, a nie 3.10. Twórz `venv` komendami z kroku 1, a w VS Code wybierz interpreter `./venv` (*Python: Select Interpreter*).

### Krok 1: Konfiguracja środowiska Python (`venv`)

W głównym katalogu repozytorium utwórz i aktywuj środowisko wirtualne, **sprawdź wersję Pythona**, a następnie zainstaluj wymagane biblioteki:

**Windows (`cmd`):**
```bat
py -3.10 -m venv venv
venv\Scripts\activate
python --version
pip install --upgrade pip
pip install -r requirements.txt
```

**Linux (`bash`/`zsh`):**
```bash
python3.10 -m venv venv
source venv/bin/activate
python --version
pip install --upgrade pip
pip install -r requirements.txt
```

`python --version` musi wypisać `Python 3.10.x`. Jeśli widzisz inną wersję, usuń katalog `venv` i utwórz go ponownie poleceniem z `3.10`.

### Krok 2: Otwarcie i budowanie projektu w Godocie

1. Uruchom **Godot Engine 4.7.2 .NET**, kliknij **Importuj** i wskaż plik `project.godot` z głównego folderu repozytorium.
2. W górnym menu sprawdź **Projekt -> Ustawienia projektu... -> Wtyczki** — upewnij się, że wtyczka **GodotRLAgents** jest zaznaczona jako **Włączona**.
3. Kliknij ikonę **młotka** (*Buduj* / *Build*) w prawym górnym rogu edytora, aby skompilować solucję C# (panel **MSBuild** powinien zakończyć budowanie bez błędów).

### Krok 3: Uruchomienie treningu RL (opcjonalnie)

1. W terminalu z aktywnym `(venv)` uruchom serwer treningowy:
   ```bash
   gdrl --viz
   ```
2. W edytorze Godot uruchom projekt klawiszem **F5** (przycisk *Play*).

---

## 3. Zasady pracy z branchami (Git Workflow)

* **Gałąź `main`** przechowuje wyłącznie stabilną, przetestowaną i budującą się wersję projektu — **nie pushujemy zmian bezpośrednio na `main`**.
* **Nowe zadania i poprawki** realizujemy na osobnych branchach tworzonych zawsze z aktualnego `main`:
  * `feat/krotki-opis` — nowa funkcjonalność (np. `feat/ruch-gracza`, `feat/srodowisko-rl`)
  * `fix/krotki-opis` — poprawka błędu (np. `fix/kolizje-areny`)
  * `docs/krotki-opis` — zmiany w dokumentacji
* **Łączenie zmian (Pull Request):**
  1. Wypchnij swój branch na GitHuba (`git push -u origin nazwa-brancha`).
  2. Otwórz **Pull Request** do gałęzi `main`.
  3. Poproś inną osobę z zespołu o krótkie **code review** i sprawdzenie, czy projekt po zmianach poprawnie się buduje przed wykonaniem merge'a.