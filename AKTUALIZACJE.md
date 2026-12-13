# Aktualizacje aplikacji z pomocą Claude

Każda zmiana w aplikacji przechodzi tę samą, prostą drogę. Nic nie trzeba wgrywać ręcznie.

```
Ty opisujesz zmianę  →  Claude zmienia kod i testuje  →  zapis na GitHubie (main)
      →  GitHub sam sprawdza i publikuje (1–2 min)  →  telefony same pobierają nową wersję
```

## Jak zlecić aktualizację

1. Otwórz rozmowę z Claude i podaj repozytorium, np.: *„Pracujemy na repozytorium axelnnr2-lab/beauty-files”*.
2. Napisz, co zmienić, np. *„Dodaj usługę lifting rzęs za 180 zł”*.
3. Claude:
   - wprowadza zmianę w plikach w folderze `app/`,
   - testuje aplikację na telefonie i komputerze (układ, błędy, zapisywanie danych),
   - uruchamia kontrolę `node scripts/check.mjs app`,
   - dopisuje wpis do `CHANGELOG.md` i podnosi numer wersji,
   - zapisuje zmianę na GitHubie (commit na gałęzi `main`) z opisem po polsku.
4. GitHub (zakładka *Actions*, „Publikacja aplikacji”) sam sprawdza aplikację i publikuje ją na stronie. Jeśli kontrola wykryje błąd, publikacja się nie odbywa, a działająca wersja zostaje.
5. Telefony stylistek pobierają nową wersję przy następnym otwarciu aplikacji. Pojawia się komunikat „Aplikacja została zaktualizowana”.

## Zasady

- **Gałąź `main` = to, co widzą stylistki.** Większe zmiany Claude może najpierw zrobić na osobnej gałęzi i pokazać do akceptacji, a dopiero potem połączyć z `main`.
- **Zmiany w bazie danych** (nowe tabele, kolumny) Claude zapisuje jako nowy plik w `supabase/migrations/` z datą w nazwie. Taki plik trzeba raz uruchomić w Supabase *SQL Editor* – GitHub nie zmienia bazy sam, żeby nie ryzykować danych klientek.
- **Nigdy** nie wklejamy do repozytorium klucza `service_role` ani haseł.
- Dane klientek nie są w repozytorium – są tylko w bazie Supabase.

## Numeracja wersji

`główna.funkcja.poprawka`, np. `1.2.3`:
- poprawka (`1.0.1`) – naprawa błędu, drobna zmiana wyglądu,
- funkcja (`1.1.0`) – nowa możliwość, np. nowa usługa lub zakładka,
- główna (`2.0.0`) – duża przebudowa.

## Gdy coś pójdzie nie tak

- **Cofnięcie zmiany:** na GitHubie wejdź w historię zmian (*Commits*), wybierz ostatnią dobrą wersję i poproś Claude: *„Cofnij ostatnią aktualizację”*. Claude robi `git revert` i strona wraca do poprzedniej wersji w 1–2 minuty.
- **Publikacja nie przeszła:** w zakładce *Actions* czerwony krzyżyk pokazuje, który krok się nie udał. Wklej Claude treść błędu.
- **Ręczne ponowienie publikacji:** *Actions → Publikacja aplikacji → Run workflow*.
