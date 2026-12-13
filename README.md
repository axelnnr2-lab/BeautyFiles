# Beauty Files by mbvbeautyy

Aplikacja dla stylistek rzęs i brwi: karty klientek, ankiety przedzabiegowe, mapki rzęs, zdjęcia przed i po, terminarz z wolnymi terminami, cennik, rabat lojalnościowy i SMS-y do klientek. Każdy salon ma własne, oddzielone dane. Założyciel (mbvbeautyy) ma panel do zarządzania salonami.

## Co jest w repozytorium

| Folder / plik | Co to jest |
|---|---|
| `app/` | Gotowa aplikacja, która jest publikowana na stronie |
| `app/config.js` | Adres i klucz publiczny Supabase (tylko klucz **anon/publishable**) |
| `app/sw.js` | Działanie offline i automatyczne aktualizacje na telefonach |
| `supabase/schema.sql` | Baza danych: tabele, zabezpieczenia, funkcje |
| `docs/INSTRUKCJA.html` | Instrukcja konfiguracji krok po kroku |
| `.github/workflows/deploy.yml` | Automatyczna kontrola i publikacja po każdej zmianie |
| `scripts/check.mjs` | Kontrola jakości przed publikacją |
| `AKTUALIZACJE.md` | Jak wprowadzamy aktualizacje z pomocą Claude |
| `CHANGELOG.md` | Historia zmian |

## Uruchomienie (jednorazowo)

1. **Supabase:** załóż projekt (region UE, np. Frankfurt), w SQL Editor wklej i uruchom `supabase/schema.sql`. Szczegóły w `docs/INSTRUKCJA.html`.
2. **Klucze:** w repozytorium na GitHubie wejdź w *Settings → Secrets and variables → Actions → Variables* i dodaj:
   - `SUPABASE_URL` – adres projektu, np. `https://abcd.supabase.co`
   - `SUPABASE_ANON_KEY` – klucz *anon* / *publishable* (nigdy `service_role`)
3. **Strona:** *Settings → Pages → Build and deployment → Source:* **GitHub Actions**.
4. Wejdź w zakładkę *Actions*, wybierz „Publikacja aplikacji” i kliknij *Run workflow*. Po 1–2 minutach aplikacja jest pod adresem `https://<konto>.github.io/<repozytorium>/`.
5. **Logowanie:** w Supabase *Authentication → URL Configuration* wpisz ten adres jako *Site URL* i dodaj go do *Redirect URLs* (potrzebne do resetu hasła i zaproszeń).
6. Zarejestruj się w aplikacji jako pierwsza osoba – zostajesz założycielem (patrz instrukcja).

## Instalacja na telefonie

Otwórz adres aplikacji w Safari (iPhone) lub Chrome (Android) → *Udostępnij → Do ekranu początkowego*. Aplikacja ma własną ikonę i sama pobiera nowe wersje.

## Bezpieczeństwo

- Dane salonów są od siebie oddzielone zasadami bezpieczeństwa w bazie (Row Level Security).
- W repozytorium i w aplikacji jest tylko klucz publiczny. Kontrola jakości blokuje publikację, jeśli ktoś wklei klucz `service_role`.
- Repozytorium najlepiej trzymać jako **prywatne** (publikacja z prywatnego repozytorium na GitHub Pages wymaga planu GitHub Pro).
