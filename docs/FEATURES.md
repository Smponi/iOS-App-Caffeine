# CaffeineTracker – Feature-Inventar (Ist-Zustand)

> Stand: 18.12.2026 · Basis: `master` @ `4743ad8` (letzter Commit 16.06.2025)
> Zweck: Ausgangspunkt für das UI/UX-Redesign und den App-Store-Release.
> Das App-Icon (weiße Bohne/Tasse auf Orange→Braun-Verlauf) bleibt unverändert.

Legende: ✅ funktioniert · ⚠️ funktioniert mit Einschränkung/Bug · 💤 Code existiert, aber nicht erreichbar · ❌ versprochen, aber nicht vorhanden

---

## 1. App-Struktur

| Tab | View | Zweck |
|---|---|---|
| Home („Heute“) | `HomeView` | Tagesstand + One-Tap-Logging |
| Protokoll | `LogView` | Historie pro Tag, Filter, Streak |
| Favoriten | `FavoritesView` | Getränke verwalten |
| Einstellungen | `SettingsView` | Limit, Erinnerungen, Theme, Haptik, Über |

Zusätzlich: Onboarding-Sheet (einmalig), Schlaf-Bewertungs-Sheet, Siri/Kurzbefehle-Intent.

---

## 2. Features im Detail

### 2.1 Onboarding — `OnboardingView`
- ✅ Wird beim ersten Start als nicht wegwischbares Sheet über Home gezeigt (`hasCompletedOnboarding`).
- ✅ Ein einziger Screen: Icon (SF Symbol, nicht das App-Icon), Willkommenstext, Tageslimit per −/+ in 25-mg-Schritten (Start 400 mg).
- ✅ Hinweis, dass Standard-Favoriten geschätzte Werte haben.
- ⚠️ Limit hier max. 975 mg, in den Einstellungen max. 1000 mg (inkonsistent).
- ⚠️ Ton wechselt zwischen „Sie“ (Onboarding) und „du“ (Rest der App).

### 2.2 Home / „Heute“ — `HomeView`, `DailyCaffeineDonutView`
- ✅ **Tages-Ring** (120 pt): mg heute + „von X mg“. Grüner Ring für verbleibendes Budget, roter zweiter Ring läuft animiert ein, sobald das Limit überschritten ist; Text „(+X mg drüber)“.
- ✅ Limit 0 = kein Limit → nur „konsumiert“.
- ✅ **Schnellauswahl-Grid** der Favoriten (adaptive Spalten, Icon + Name + mg), Press-Scale-Animation.
- ✅ **One-Tap-Logging**: Tap = Eintrag mit aktuellem Zeitstempel, Erfolgs-Haptik.
- ✅ **Undo-Toast** unten, 3 s sichtbar, „Rückgängig“ löscht den Eintrag.
- ✅ **Liste „Konsumiert heute“** (Icon, Name, mg, Uhrzeit), neueste oben.
- ✅ Leerer Zustand, wenn keine Favoriten existieren.
- ✅ **Schlaf-Bewertung-Karte**: erscheint 05–14 Uhr, wenn die letzte Nacht noch nicht bewertet ist → Sheet.
- ⚠️ Einträge auf Home sind nicht lösch-/editierbar (nur im Protokoll).
- ⚠️ Kein Weg, ein Getränk zu loggen, das kein Favorit ist; keine Uhrzeit wählbar (Nachtragen unmöglich).
- ⚠️ Doppeltes `NavigationStack` (Tab + View) – technischer Schmutz.

### 2.3 Koffein-Kurve / Prognose — `HomeChartView` 💤
- Fertiges Swift-Charts-Diagramm über 24 h mit:
  - kumuliertem Konsum als Stufenlinie (Farbverlauf grün→gelb→orange→rot),
  - **„Koffein im Körper“-Prognose** (Abbau mit 4 h Halbwertszeit, Fläche + Linie),
  - Tageslimit als gestrichelte Linie, Toggle-Chips für beide Kurven.
- **Wird nirgends eingebunden** – nur in der Preview. Das spannendste Feature der App ist für Nutzer unsichtbar.
- ⚠️ Bugs: „Aktuelle Uhrzeit“-Markierung zeichnet erneut die Limit-Linie statt einer vertikalen Zeitlinie; X-Achse ist fest auf `de_DE` gesetzt; der Lokalisierungsschlüssel `chart.current_time_indicator` fehlt.

### 2.4 Protokoll — `LogView`
- ✅ **Lückenlose Tagesliste** vom ersten Datensatz bis heute, neueste oben, je Tag ein Abschnitt.
- ✅ **Drei Tageszustände**:
  - *Erfasst*: Einträge (Uhrzeit, Icon, Name, mg) + Header-Pill „X / Limit mg“ grün ★ bzw. rot ⚠︎.
  - *Koffeinfrei*: bewusst markierter 0-mg-Tag (`ZeroCaffeineDay`).
  - *Nicht erfasst*: Button „Als koffeinfrei markieren“ (nur heute + 3 Tage zurück).
- ✅ Tages-Header zeigt Schlaf-Emoji 😔😐😊, falls bewertet.
- ✅ **Historisches Limit**: jeder Eintrag speichert das Limit zum Zeitpunkt des Konsums (`dailyLimitAtConsumptionMg`) → alte Tage werden gegen ihr damaliges Limit bewertet. Gute Idee, beibehalten.
- ✅ **Swipe-to-Delete** für Einträge und Koffeinfrei-Markierungen.
- ✅ **Streak** (🔥 + Zahl) in der Toolbar: aufeinanderfolgende erfasste oder koffeinfreie Tage (heute zählt optional).
- ✅ **Filter-Sheet**: Alle · Nur erfasste Tage · Unter Limit · Über Limit · Konsum über X mg.
- ⚠️ Filter-Sheet ist hart englisch („Show All“, „Apply“ …), nicht lokalisiert.
- ⚠️ Kein Bearbeiten von Einträgen (Zeit, Menge), kein manuelles Hinzufügen für vergangene Tage.
- ⚠️ Lange Historie = lange Liste mit vielen „Tag nicht erfasst“-Zeilen; keine Kalender-/Wochenansicht, keine Statistik.
- ℹ️ Lokale, uncommittete Änderung an `LogView.swift` ist reine Formatierung.

### 2.5 Schlaf-Tracking — `SleepRating`, `SleepRatingSheetView`
- ✅ 3-stufige Bewertung (Schlecht/Mittel/Gut, Emoji) für die vergangene Nacht, max. eine pro Datum.
- ✅ Anzeige im Protokoll-Header.
- ⚠️ Nur vom Home-Screen und nur 05–14 Uhr erreichbar; nicht änderbar, nicht für ältere Nächte nachholbar.
- ⚠️ Daten werden erhoben, aber **nie ausgewertet** (kein Zusammenhang Koffein ↔ Schlaf) – großes ungenutztes Potenzial.

### 2.6 Favoriten — `FavoritesView`, `AddFavoriteView`, `FavoriteDetailView`
- ✅ 5 Standard-Favoriten beim ersten Start: Espresso 80, Filterkaffee 120, Cappuccino 80, Schwarztee 50, Energy Drink 80 mg (lokalisiert).
- ✅ Anlegen: Name, Koffein 0–500 mg (Stepper, 5er-Schritte), Symbol aus 8 SF Symbols.
- ✅ Bearbeiten in Detailansicht, speichert automatisch beim Verlassen.
- ✅ Löschen (Swipe, Edit-Modus, Detail-Toolbar), Umsortieren per Drag im Edit-Modus → Reihenfolge = Home-Grid.
- ⚠️ Nur 8 Icons, keine Farben, keine Größen/Varianten (z. B. Single/Double Shot).
- ⚠️ 5er-Stepper bis 500 ist mühsam (Filterkaffee 120 mg = 24 Taps ab 0).
- ⚠️ Keine Getränke-Datenbank/Vorschläge mit realen Werten.
- ⚠️ Add- und Detail-View duplizieren den kompletten Form-Code.

### 2.7 Einstellungen — `SettingsView`
- ✅ **Erscheinungsbild**: System/Hell/Dunkel (Segment-Picker, persistent).
- ✅ **Tageslimit**: −/+ (25 mg) und Textfeld, 0–1000 mg.
- ⚠️ **Erinnerungen** (Toggle): plant 3 tägliche Notifications – 09:00 „Guten Morgen“, 09:00 „Wie war dein Schlaf?“, 14:00 „Nachmittags-Check“.
  - **Bug**: Ausschalten storniert die geplanten Notifications nicht – sie kommen weiter.
  - Zwei Notifications gleichzeitig um 09:00; Zeiten nicht einstellbar.
  - Erinnern auch, wenn schon getrackt wurde (keine Intelligenz).
- ✅ **Haptisches Feedback** an/aus (wird überall respektiert).
- ✅ **Über**: Version/Build, „App bewerten“, Datenschutz.
  - ⚠️ „App bewerten“ verlinkt auf Platzhalter `id123456789`.
  - ⚠️ Datenschutz-Text beschreibt eine **HealthKit-Integration, die es nicht gibt**, Kontakt `privacy@example.com`.
  - ⚠️ Picker-Label lautet wörtlich „theme“ (fehlende Übersetzung).

### 2.8 Siri / Kurzbefehle — `AddConsumptionIntent`, `DrinkEntity`
- ✅ App Intent „Koffein-Konsum hinzufügen“ mit Favoriten als Parameter → nutzbar in Kurzbefehle-App/Siri.
- ⚠️ Kein `AppShortcutsProvider` → erscheint nicht automatisch in Spotlight/Siri-Vorschlägen.
- ⚠️ Nimmt immer Limit 400 mg statt des eingestellten Werts; übernimmt das Icon des Favoriten nicht.
- ⚠️ Eigener zweiter `ModelContainer`, Titel/Beschreibung hart deutsch; versprochene Tagessumme wird nicht ausgegeben.

### 2.9 Querschnitt
- ✅ Lokalisierung Deutsch + Englisch (`Localizable.strings`), bis auf Filter-Sheet und einzelne Keys.
- ✅ Dark Mode, Dynamic Type größtenteils über System-Fonts.
- ✅ Haptik-Manager (Impact, Notification, Selection).
- ✅ Strukturiertes Logging (`OSLog`, Kategorien).
- ✅ 100 % lokal, kein Netzwerk, kein Account.
- ⚠️ Markenfarben existieren (`AccentColor` #6E3B1E braun, `GradientStart` #FF9C42 orange = Icon-Verlauf, `Theme.gradient`), werden aber nirgends bewusst eingesetzt – die App wirkt wie eine generische System-App mit Grün/Rot/Blau.
- ⚠️ Nur Portrait; iPad-Icons vorhanden, aber kein iPad-Layout.

---

## 3. Datenmodell (SwiftData)

| Model | Felder | Anmerkung |
|---|---|---|
| `FavoriteDrink` | id, name, caffeineMg, iconName, sortOrder, createdAt | Vorlage fürs Logging |
| `ConsumptionEntry` | id, timestamp, drinkName, caffeineMg, iconName, dailyLimitAtConsumptionMg | Kopie der Werte, keine Relation zum Favoriten |
| `SleepRating` | dateStamp (unique), quality (1–3) | eine Bewertung pro Nacht |
| `ZeroCaffeineDay` | dateStamp (unique, Tagesbeginn) | bewusst koffeinfreier Tag |

Einstellungen in `@AppStorage`: `dailyLimitMg`, `remindersEnabled`, `hapticFeedbackEnabled`, `colorScheme`, `hasCompletedOnboarding`.
Keine App Group → Widgets/Intents können Einstellungen nicht lesen. Keine Schema-Versionierung/Migration.

---

## 4. Nicht vorhanden (README verspricht es teilweise)

❌ Widgets (Home/Lock Screen, StandBy) · ❌ Live Activity / Control Center · ❌ Apple Watch · ❌ HealthKit (Koffein ist ein offizieller `dietaryCaffeine`-Typ) · ❌ iCloud-Sync · ❌ Statistiken/Trends/Kalender · ❌ Eintrag bearbeiten / nachtragen · ❌ Einmal-Getränk ohne Favorit · ❌ „Schlafbereit ab“-Prognose · ❌ Export · ❌ Tests (nur `2+2 == 4`; UI-Test ist kein Target und erwartet 50er- statt 25er-Schritte)

---

## 5. App-Store-Blocker (unabhängig vom Redesign)

1. Bundle-ID ist `io.tuist.CaffeineTracker` → eigene ID + Team/Signing.
2. Datenschutztext falsch (HealthKit, Platzhalter-Mail) + Privacy Manifest (`PrivacyInfo.xcprivacy`, nötig wegen `UserDefaults`) + öffentliche Datenschutz-URL.
3. „App bewerten“-Link mit Platzhalter-ID → `SKStoreReviewController`/`requestReview` verwenden.
4. Reminder-Bug (Ausschalten wirkt nicht).
5. Gesundheitsbezogener Disclaimer (keine medizinische Beratung) prominent.
6. Repo-Altlasten: doppeltes `CaffeineTracker/CaffeineTracker.xcodeproj`, doppelte `Derived/`- und `de.lproj`-Ordner, `.DS_Store`.
7. Neue Screenshots im aktuellen Gerätformat.

---

## 6. Was das fürs Redesign heißt

**Kern, der bleibt (und glänzen soll):**
One-Tap-Logging mit Undo · Tagesbudget mit Limit-Überschreitung · historisches Limit pro Tag · Koffeinfrei-Tage + Streak · Schlafbewertung · Favoriten mit eigener Reihenfolge · Siri-Intent · lokal & privat.

**Versteckte Stärken, die nach vorne gehören:**
- Die **„Koffein im Körper“-Kurve** (existiert schon!) → Herzstück des neuen Home-Screens: „Jetzt ~140 mg aktiv · unter 50 mg ab 22:40“.
- **Schlaf × Koffein**: Daten werden schon gesammelt → Insight „An Tagen mit Koffein nach 15 Uhr schläfst du schlechter“.
- **Markenfarben aus dem Icon** (Orange→Braun-Verlauf) als durchgängige visuelle Identität statt System-Grün/Rot.

**Lücken mit größtem UX-Hebel:**
Eintrag bearbeiten/nachtragen · Schnell-Log ohne Favorit · Widgets + Live Activity · HealthKit · Statistiken/Wochenansicht · intelligente statt fester Erinnerungen.

**Technische Leitplanken:**
iOS 26 (Liquid Glass), `@Observable`, eine gemeinsame Datenschicht für App, Intents und Widgets (App Group), Schema-Versionierung vor dem ersten Release, echte Tests für Prognose- und Streak-Logik.
