# Beanline – Redesign-Konzept (ehemals CaffeineTracker)

> Stand: 18.12.2026 · baut auf [FEATURES.md](FEATURES.md) (Ist-Zustand) auf
> Visuelle Screens (klickbar): Design-Canvas „Beanline Redesign“ – https://claude.ai/artifact/8cjHt8N2bAt1FcZ6iChDwT
> Das App-Icon bleibt exakt wie es ist. Alles Visuelle wird **aus dem Icon abgeleitet**.

---

## 1. Die Idee: ein Tag, eine Linie

**Weg von „Wie viel habe ich getrunken?“, hin zu „Wie viel wirkt gerade – und wann kann ich schlafen?“**

Die alte App ist ein Zähler mit Limit. Die neue App zeigt, wie viel Koffein *jetzt* in dir wirkt, wann du in der Schlafzone ankommst und ob noch ein Kaffee drin ist. Die Rechnung dafür steckt schon im Code (`HomeChartView`, Halbwertszeit-Modell), sie war nur nie sichtbar.

### Das Potenzial, das im Namen steckt
**Beanline: Name, Icon und Funktion sind dieselbe Sache, nämlich eine Linie.** Im Icon läuft eine Linie durch die Bohne und fließt in eine Tasse. In der App wird daraus die Koffeinkurve: eine einzige Linie, die durch deinen Tag läuft, mit dem Kaffee steigt und abends sanft in der Schlafzone ankommt. Diese Linie ist das Logo, die Hauptansicht, das Widget, die Live Activity und die Dynamic Island. Jedes Getränk sitzt als kleine Bohne auf ihr. Keine andere Koffein-App hat so ein eigenständiges, wiedererkennbares Motiv.

Die App heißt künftig **Beanline**, im Store **„Beanline – Koffein & Schlaf“**.

**Festgelegt (18.12.2026):** Name **Beanline** · **komplett kostenlos** · **Live Activity schon in 1.0** · **Schlaf aus Apple Health + manuelle Bewertung**.

---

## 2. Design-Prinzipien

1. **Die Linie ist die Oberfläche.** Keine Kacheln, keine Dashboards. Eine Zahl, ein Satz, eine Linie.
2. **Das Licht erzählt die Tageszeit.** Wie die Wetter-App ihr Wetter zeigt, zeigt Beanline deinen Tag: Milchschaum am Morgen, goldenes Licht am Nachmittag, Dämmerung, wenn der Schlaf näher rückt.
3. **Sprechen statt beschriften.** Die App sagt einen Satz („Schlafzone ab 20:20. Ein Espresso geht noch bis 15:50.“) statt Labels und Kacheln zu stapeln.
4. **Vorausschauen statt zurückblicken.** Jede Aussage betrifft die nächsten Stunden.
5. **Ruhig und warm.** Kein Leuchten, keine Signalfarben-Gewitter, keine Verläufe auf Buttons. Material, Licht und Typografie tragen das Design.
6. **Ein Tap, überall.** In der App, im Widget, in der Dynamic Island, im Control Center, per Siri.

---

## 3. Visuelle Sprache

### 3.1 Atmosphäre statt Hintergrundfarbe
Der Hintergrund ist kein Theme, sondern das **Licht der Tageszeit** (sanfte, vertikale Verläufe, ändern sich langsam im Lauf des Tages):

| Phase | Zeit (ca.) | Verlauf | Text |
|---|---|---|---|
| Morgen | 05–11 | `#FFFAF3 → #FCEEDD → #F8DFC6` Milchschaum | Espresso `#2B1A10` |
| Tag | 11–18 | `#FBF3E8 → #F6E3CD → #EFCFAE` goldenes Licht | Espresso `#2B1A10` |
| Abend | 18–22 | Übergang Gold → Rosé-Dämmerung | wechselt bei ~19 Uhr |
| Nacht | 22–05 | `#2A2030 → #3A2833 → #523530` warme Dämmerung | Milchschaum `#F6EADF` |

Die Phase richtet sich nach Uhrzeit **und** nach der Bettzeit der Person (wer um 21 Uhr schläft, bekommt früher Dämmerung). Die System-Einstellung Hell/Dunkel bleibt respektiert: Im Dunkelmodus läuft der Tag in gedämpften, dunklen Varianten derselben Farben.

### 3.2 Farben
| Rolle | Hell | Dunkel | Einsatz |
|---|---|---|---|
| Tinte | `#2B1A10` | `#F6EADF` | Text, Zahl |
| Tinte 2 | `#6B4C38` | `#D9C3B4` | Sekundärtext (≥ 4.5:1 auf allen Verläufen geprüft) |
| Linie | `#46291A` geröstet | `#F1CBA4` Crema | die Koffeinlinie, Bohnen-Marker |
| Schlafzone | `rgba(110,80,140,.09)` + Text `#6A4F7D` | `rgba(196,170,230,.14)` + Text `#D4C0EA` | Schlafzone, Schlafdaten. Ein warmes Pflaumenlila statt kaltem Blau |
| Hinweis | `#A8402A` | `#E88B70` | nur bei Limit-Überschreitung, nur als Textfarbe |

Das Orange des Icons (`#FF9C42`) bleibt dem **Icon und dem Licht** vorbehalten. In der UI tauchen keine leuchtenden Akzentflächen auf.

### 3.3 Typografie
- **New York** (Apples Serifenschrift) für das, was die App *sagt*: die große Zahl, der Satz darunter, Überschriften. Das macht die Wärme aus, ähnlich wie in Apple Journal und Bücher.
- **SF Pro** für Bedienung: Tabs, Labels, Buttons, Uhrzeiten auf der Achse.
- Zahl 116 pt New York Regular, Satz 22 pt, Dynamic Type bis XXXL. Zahlen animieren mit `.contentTransition(.numericText())`.

### 3.4 Material (iOS 26 Liquid Glass)
- **Klares Glas, ungetönt**, nur für Steuerung: Tab-Bar, Plus, Einstellungen, Getränke-Kreise. `glassEffect(.regular.interactive())` in einem `GlassEffectContainer`. Einzige Ausnahme: die Rückmeldung über der Tab-Bar ist leicht mit der Sheet-Fläche getönt, damit Text dahinter nicht durchscheint.
- **Kein Leuchten, keine farbigen Schatten, keine Verläufe auf Buttons.** Höchstens ein Haarstrich und ein sehr weicher Schatten, wie im System.
- Primäre Aktionen (z. B. „Eintragen“) sind solide Espresso-Kapseln mit heller Schrift.
- Inhalte (Zahl, Satz, Linie) liegen direkt auf der Atmosphäre, ohne Karten.

### 3.5 Bewegung & Haptik
- **Die Linie zeichnet sich**: Beim Öffnen fährt die Linie von links bis „jetzt“, der Punkt setzt sich, die Prognose blendet ein (0,6 s).
- **Eingießen**: Tasse gedrückt halten → die Flüssigkeit steigt, die Haptik wird mit der Menge dichter (Core Haptics), beim Loslassen ein weicher Tick.
- **Nach dem Eintragen** wächst die Linie in die Zukunft, eine Bohne setzt sich auf die Linie, die Zahl zeigt „+80 im Anflug“ (Aufnahme ~45 min) und der Satz aktualisiert sich.
- Das Licht wechselt über Minuten, nie sprunghaft. Alles respektiert **Reduce Motion** und den Haptik-Schalter.

---

## 4. Informationsarchitektur

```
┌─ Jetzt ──────── Live-Status, Kurve, Schnell-Loggen
├─ Verlauf ────── Woche/Monat/Jahr, Tagesdetail (editierbar), Insights, Streak
├─ Getränke ───── Favoriten + Bibliothek (Datenbank), eigene Getränke
└─ [ + ] ──────── Hinzufügen-Sheet (Liquid-Glass-Button neben der Tab-Bar)
   Einstellungen → Sheet über den Button oben rechts auf „Jetzt“ (kein eigener Tab mehr)
```

4 Tabs → **3 Tabs + Plus-Aktion**. Einstellungen ändert man selten, deshalb bekommen sie keinen Tab mehr.

### 4.1 Kein Feature geht verloren: alt → neu

| Heute | Neu |
|---|---|
| Home: Donut + Limit | Jetzt: Tap auf die Zahl → „280 mg heute · noch 120 bis zum Limit“; Hinweis im Satz bei Überschreitung |
| Home: Favoriten-Grid | Jetzt: Getränke-Kreise (je nach Tageszeit) + Eingießen-Sheet |
| Home: Liste „heute“ | Jetzt: Bohnen auf der Linie (antippen → Eintrag) + aufgeklappter Tag im Verlauf |
| Undo-Toast | wird zur Rückmeldung für alle Aktionen mit sichtbarer Folge: Eintragen, Ändern, Löschen, koffeinfrei, Favoriten. Symbol, kurzer Titel („Eingetragen“), darunter Getränk und Menge, rechts „Rückgängig“. Löschen fragt nicht mehr nach, die Rückmeldung ersetzt die Bestätigung (wie Mail, Fotos). Steht 5 s (mit VoiceOver 10 s), lässt sich nach unten wegwischen |
| Schlaf-Bewertung (Karte 5–14 Uhr) | Morgenfrage auf Jetzt (Müde · Okay · Erholt) **+ interaktive Notification** **+ automatisch aus Apple Health** |
| Protokoll-Liste | Verlauf: eine Linie pro Tag, aufklappbar, Monat/Jahr |
| Koffeinfrei markieren | Verlauf: Tagesdetail „Koffeinfrei“ (beliebige Tage, nicht nur 4) |
| Streak | Verlauf: Streak-Pill + Meilensteine |
| Filter (5 Typen) | Monatsansicht + Filter (über Limit / koffeinfrei / spät) |
| Historisches Limit pro Eintrag | bleibt unverändert im Modell |
| Favoriten-Tab | Getränke-Tab (Favoriten oben, Bibliothek darunter) |
| Einstellungen | Sheet; Limit, Bettzeit, Empfindlichkeit, Erinnerungen, Health, Haptik, Theme |
| Siri-Intent | App Shortcuts + Controls + Widgets (gleiche Intents) |

---

## 5. Screens

### 5.1 Jetzt (Canvas: 1a Morgen · 1b Nachmittag, klickbar · 1c Abend)
Dieselbe Ansicht, drei Tageszeiten. Von oben nach unten:
1. **Kopfzeile**: „Donnerstag · 15:20“, rechts ein Glas-Button für Einstellungen. Kein großer Titel, die Zahl ist der Titel.
2. **Die Zahl**: „Koffein in dir“ – **117 mg** in New York. Direkt nach einem Getränk steht daneben „+80 im Anflug“. Ein Tap auf die Zahl wechselt zu **„280 mg heute · noch 120 bis zum Limit“**, also dem bisherigen Tageslimit.
3. **Der Satz**: zwei kurze Aussagen über die nächsten Stunden.
   - Nachmittag: „Schlafzone ab 20:20. Ein Espresso geht noch bis 15:50.“ Ist kein Kaffee mehr drin: „Für heute reicht es mit Koffein.“
   - Abend: „Schlafzone ab 23:20 – rechtzeitig vor dem Schlafen.“ oder „Du bist in der Schlafzone. Schlaf gut.“
   - Morgen: „Guten Morgen. Wie fühlst du dich?“ mit drei Antworten **Müde · Okay · Erholt**. Die Zahl zeigt dann die Schlafdauer aus Health („7:12 Std.“), siehe § 5.7.
   - Über dem Limit: „Heute 460 mg – mehr als dein Limit von 400.“
4. **Die Linie** über die volle Breite, 05–01 Uhr: bis „jetzt“ kräftig, danach als Prognose zart. Der Punkt markiert jetzt, jede Bohne ein Getränk. Unten liegt die **Schlafzone** (unter 50 mg), dort steht „Schlafzone ab 20:20“. Antippen und Wischen auf der Linie zeigt jeden Zeitpunkt („18:00 · 74 mg“) und die Getränke.
5. **Getränke-Kreise**: vier Glaskreise mit Name und mg. Sie passen sich der Tageszeit an: morgens Filterkaffee zuerst, nachmittags Espresso, **abends nur koffeinfrei** (Decaf, Kräutertee, Kakao). Ein Tap trägt sofort ein, mit „Rückgängig“ im Toast.
6. **Tab-Bar** (klares Glas) + separater Plus-Kreis.

### 5.2 Eingießen (Artboard 2)
Ein Sheet, das sich wie Eingießen anfühlt:
- Oben der Getränkename in New York, darunter eine Reihe Getränke-Kreise + „Mehr“ (Suche in der Bibliothek mit ~150 Getränken).
- In der Mitte eine **Tasse**: Gedrückt halten → sie füllt sich, die mg zählen mit (5 mg-Schritte, Haptik wird dichter). Daneben − / + für exakte Werte und für VoiceOver.
- Darunter der Satz: **„Schlafzone ab 23:20 statt 20:20.“** Du siehst die Folgen, bevor du einträgst.
- **Zeitpunkt**: Jetzt · vor 15 Min. · vor 30 Min. · Andere → Nachtragen ist möglich.
- Eine solide Kapsel „Eintragen · 80 mg“.
- Größen (Single/Doppio, 0,2/0,3/0,5 l) liegen als Startwerte am Getränk. Danach gießt man feiner nach.

### 5.3 Verlauf (Artboard 3)
- Überschrift **„Diese Woche“** und ein Satz als Zusammenfassung: „Ruhiger als letzte Woche: 18 % weniger Koffein. Nach Kaffee ab 15 Uhr schläfst du schlechter.“ Die Insights sind damit kein eigener Bereich, sondern das Erste, was man liest.
- **Eine Linie pro Tag**: sieben Zeilen, jede mit der Linie des Tages (gleicher Maßstab, Schlafzone unten), Summe in mg und Schlaf der folgenden Nacht. Muster springen sofort ins Auge: späte Buckel, koffeinfreie Tage, flache Wochenenden.
- Tap auf einen Tag klappt ihn auf: alle Getränke mit Uhrzeit, **Bearbeiten**, als koffeinfrei markieren, Schlaf ändern.
- Oben rechts die Serie („12 Tage am Stück“), Wechsel zu Monat/Jahr per Wischgeste oder Menü (Monat = Kalender, jeder Tag eine Mini-Linie).

### 5.4 Getränke (Canvas: Artboard 6, klickbar)
- Überschrift „Getränke“ in New York, Suchfeld, oben rechts „+“ für ein eigenes Getränk.
- **Favoriten**: Reihenfolge per Ziehen. Sie bestimmt die Getränke-Kreise auf „Jetzt“, die Widgets und die Controls. Der Stern entfernt ein Getränk aus den Favoriten.
- **Bibliothek** mit Kategorien (Kaffee · Tee · Mate & Softdrinks · Energy · Kakao & Schokolade): jede Zeile mit realistischem Wert und Standardgröße („Cold Brew · 200 mg · 0,3 l“). Ein Stern macht das Getränk zum Favoriten.
- **Eigenes Getränk**: Name, Symbol, Größen mit mg; die Menge wird wie beim Eingießen gesetzt (Tasse halten oder −/+), nicht per 5er-Stepper.
- Gleicher Zeilenstil wie im Verlauf: Haarlinien statt Karten, Glaskreis fürs Symbol.

### 5.5 Einstellungen (Sheet)
- **Mein Körper**: Tageslimit (Standard 400 mg; Hinweis auf EFSA-Werte), **Empfindlichkeit** = Halbwertszeit (schnell 3 h / normal 5 h / langsam 7 h, Erklärtext), Schlafgrenze (Standard 50 mg), Bettzeit (manuell oder aus dem Health-Schlafplan).
- **Apple Health**: Koffein schreiben (`dietaryCaffeine`), Schlaf lesen (`sleepAnalysis`).
- **Erinnerungen** (intelligent, einzeln schaltbar): „Letzter-Kaffee“-Hinweis 15 min vor der Deadline, Morgen-Schlaf-Check (mit Antwort-Buttons in der Notification), Tracking-Erinnerung nur, wenn bis 11 Uhr nichts geloggt wurde.
- Darstellung (System/Hell/Dunkel), Haptik, App-Icon bleibt fix.
- Daten: Export (CSV), alles löschen.
- ~~Unterstützen: Trinkgeld-Kasse~~ – gestrichen (19.12.2026): Beanline hat keine In-App-Käufe.
- Über: Version, Bewerten (`requestReview`), Datenschutz, Medizinischer Hinweis.

### 5.6 Onboarding (Canvas: Artboard 5, vier klickbare Schritte, ~30 s)
1. **Willkommen**: das echte App-Icon, „Beanline“ in New York, der Satz „Sieh, wie Koffein durch deinen Tag läuft – und wann du schlafen kannst.“ Darunter zeichnet sich eine Tageslinie mit Schlafzone von links nach rechts.
2. **Dein Rhythmus**: Bettzeit (22:00–00:00) und Abbau-Tempo (Schnell 3 Std. / Normal 5 Std. / Langsam 7 Std., in Alltagssprache erklärt). Eine Vorschau mit einem Beispieltag (Kaffee um 8 und 12 Uhr) zeigt sofort die Folgen: „Mit diesem Rhythmus geht ein Espresso noch bis 14:35.“ oder „Bei langsamem Abbau wirkt schon der Mittagskaffee bis in die Nacht.“ Hier versteht man in drei Sekunden, warum die App personalisiert.
3. **Dein Tageslimit**: große Zahl mit −/+, Schnellwahl 200 · 300 · 400 mg, ein Satz zur Einordnung (400 mg für gesunde Erwachsene, 200 mg in der Schwangerschaft) und der Ton der App: „Beanline verbietet dir nichts.“
4. **Fast fertig**: Apple Health und Mitteilungen, jeweils mit einem Satz Nutzen und eigenem „Verbinden“. Erst danach erscheint der System-Dialog. Darunter der Hinweis „kein Medizinprodukt, alle Daten bleiben auf deinem Gerät“.

Durchgehend „du“, eine Fortschrittsanzeige oben, „Zurück“ ab Schritt 2.

> Hinweis: Die Schlafzone (50 mg) und die Abbau-Stufen sind Startwerte. Vor dem Release kalibrieren wir sie anhand von Quellen (EFSA, Studien zu Halbwertszeit und Schlaf), denn bei 5 Std. Halbwertszeit fällt die Deadline schon recht früh. Die Mockups rechnen auf „Jetzt“ mit 4 Std.

### 5.7 Schlaf: Apple Health + manuell
Beide Quellen ergänzen sich und ersetzen sich nicht:

| | Mit Health-Zugriff | Ohne Health |
|---|---|---|
| **Dauer & Zeiten** | automatisch aus `sleepAnalysis` (Einschlafen, Aufwachen, Dauer) | – |
| **Gefühlte Qualität** | Müde · Okay · Erholt (Morgenfrage oder Notification) | Müde · Okay · Erholt |
| **Bettzeit fürs Modell** | aus dem Health-Schlafplan, manuell überschreibbar | manuell in den Einstellungen |
| **Insights** | Koffein ↔ Dauer **und** Qualität | Koffein ↔ Qualität |

- Die manuelle Bewertung bleibt der schnelle Kernweg und funktioniert ohne jede Berechtigung.
- Lehnt jemand Health ab, fehlt nichts Wichtiges. Die App fragt nicht erneut, der Schalter steht in den Einstellungen.
- Gespeichert wird pro Nacht ein `SleepRating` mit `quality` (manuell, optional) und `durationMinutes` / `bedtime` / `wakeTime` (aus Health, optional) sowie `source`.

---

## 6. Die App außerhalb der App (Artboard 4)

| Fläche | Inhalt | Technik |
|---|---|---|
| **Live Activity / Dynamic Island** | startet nach jedem Getränk; kompakt: Mini-Linie + „118 mg“, erweitert: die Linie, „Espresso geht noch bis“, Buttons „Espresso“ / „Eingießen …“; endet von selbst in der Schlafzone | ActivityKit, `LiveActivityIntent` |
| **Sperrbildschirm-Widgets** | rund: Gauge mit mg; rechteckig: „Schlafzone ab“ + Mini-Linie | WidgetKit `accessoryCircular/Rectangular` |
| **Home-Widgets** | klein: Zahl + Mini-Linie + Schlafzone; mittel: Satz + Linie über die volle Breite; interaktiv mit Logging-Buttons | WidgetKit + `Button(intent:)` |
| **Control Center / Aktionstaste** | „Espresso eintragen“, „Getränk wählen“ | `ControlWidget` + App Intents |
| **Siri / Spotlight** | „Hey Siri, Espresso in Beanline eintragen“, „Wie viel Koffein habe ich laut Beanline?“ (App Shortcuts müssen den App-Namen enthalten) | `AppShortcutsProvider` |
| **StandBy** | großes Widget mit Kurve, nachts automatisch rot gedimmt | WidgetKit |
| **Apple Watch** (Phase 3) | Komplikation + Schnell-Loggen | watchOS-App |

Die Timeline der Widgets lässt sich **vorab berechnen**, weil die Kurve deterministisch ist: Einträge alle 15 min bis zur Schlafzone. Die Widgets bleiben damit aktuell, ohne die App zu öffnen.

---

## 7. Das Modell (Herzstück, testbar)

- **Aufnahme**: linear über 45 min. **Abbau**: exponentiell mit Halbwertszeit *h* (Standard 5 h, persönlich 3–7 h).
  `aktiv(t) = Σ mgᵢ · min(1, Δtᵢ/0,75 h) · 0,5^(Δtᵢ/h)`
- **Schlafzone ab** = erstes *t ≥ jetzt* mit `aktiv(t) < Schlafgrenze`.
- **Letzter Kaffee bis** = spätestes *c ≤ Bettzeit* mit `aktiv(Bettzeit | + Standardgetränk um c) < Schlafgrenze`.
- Läuft als eigenes Swift-Paket `CaffeineModel` (reine Funktionen, keine UI) mit Unit-Tests. App, Widgets, Live Activity und Intents nutzen dasselbe Modell.
- Die Mockups rechnen mit 4 h (wie der heutige Code). Für die echte App ist 5 h als Standard vorgesehen.

---

## 8. Die WOW-Momente

1. **Das Licht**: Du öffnest die App abends, und sie ist in Dämmerung getaucht, während sie morgens nach Milchschaum aussieht. Man spürt die Tageszeit, bevor man liest.
2. **Die Linie zeichnet sich**: Beim Öffnen fährt sie durch deinen Tag bis „jetzt“. Die Bohnen darauf sind deine Getränke.
3. **Eingießen**: Tasse gedrückt halten, die Flüssigkeit steigt, die Haptik wird dichter, und der Satz sagt dir live „Schlafzone ab 23:20 statt 20:20“.
4. **Die Deadline**: „Ein Espresso geht noch bis 15:50“ – ein Satz, der sofort nützt.
5. **Die App denkt mit**: Abends schlägt sie nur noch Koffeinfreies vor, morgens fragt sie nach deiner Nacht.
6. **Die Linie überall**: dieselbe Linie in der Dynamic Island, auf dem Sperrbildschirm, im Widget. Ein Blick genügt, auch ohne die App zu öffnen.
7. **Die Erkenntnis**: Nach zwei Wochen steht oben im Verlauf, was Koffein mit deinem Schlaf macht, aus deinen eigenen Daten.

---

## 9. Technische Architektur

- **iOS 26 als Minimum** (Liquid Glass ohne Fallback-Ballast, aktuelle WidgetKit/Controls-APIs).
- SwiftUI + Observation (`@Observable`), Swift 6 Strict Concurrency.
- **SwiftData im App-Group-Container**: ein `ModelContainer` für App, Widgets, Intents und Live Activity (heute zwei getrennte Container, und der Intent kennt das Limit nicht).
- **`VersionedSchema` + `SchemaMigrationPlan`** vor dem ersten Release. Bestehende Modelle bleiben, neu kommen u. a.:
  - `ConsumptionEntry` + `sizeLabel`, `sourceDrinkID`, `healthKitUUID`
  - `DrinkDefinition` (ersetzt/erweitert `FavoriteDrink`: Kategorie, Größen, Farbe, `isFavorite`)
  - `SleepRating`: `quality` wird optional, neu `durationMinutes`, `bedtime`, `wakeTime`, `source` (manuell/Health/beides)
- Einstellungen in `UserDefaults(suiteName: appGroup)` statt `@AppStorage`-Standard.
- Targets (Tuist): App, `CaffeineModel` (Framework + Tests), `CaffeineWidgets` (Widgets + Live Activity + Controls), später Watch.
- HealthKit: `dietaryCaffeine` schreiben, `sleepAnalysis` lesen, alles optional.
- **Kein Backend, kein Account, kein Abo, keine In-App-Käufe.**
- Lokalisierung über String Catalog (`.xcstrings`) statt `Localizable.strings`, DE + EN.

---

## 10. Fahrplan

| Phase | Inhalt | Ergebnis |
|---|---|---|
| **0 · Fundament** | Bundle-ID, App Group, Schema-Versionierung, `CaffeineModel` + Tests, String Catalog, Repo aufräumen, Reminder-Bug | stabile Basis |
| **1 · Version 1.0** | Jetzt mit Tageslicht-Atmosphäre, Eingießen-Sheet (inkl. Nachtragen), Verlauf „eine Linie pro Tag“ + Tagesdetail, Getränke + Bibliothek, Einstellungen, Onboarding, Widgets (klein/mittel/Sperrbildschirm), **Live Activity + Dynamic Island**, App Shortcuts, HealthKit (Koffein schreiben, **Schlaf lesen**), manuelle Schlafbewertung inkl. Notification-Buttons, Privacy Manifest | **App-Store-Release** |
| **2 · 1.1** | Controls (Control Center/Aktionstaste), Monats-Heatmap, Insights, intelligente Erinnerungen | Wow-Update |
| **3 · 1.2+** | Apple Watch, iCloud-Sync, Jahresansicht, StandBy-Feinschliff | Ökosystem |

Die Live Activity ist in 1.0, weil sie der stärkste Wow-Effekt und das beste Screenshot-Motiv ist. Damit 1.0 nicht ausufert, wandern Controls und Insights nach 1.1. Insights brauchen ohnehin erst ~2 Wochen Nutzerdaten.

---

## 11. App Store & offene Entscheidungen

**App-Store-Auftritt (Vorschlag)**
- Untertitel: „Koffein live · besser schlafen“
- 5 Screenshots: ① Hero „Wie viel wirkt gerade?“ ② „Weiß, wann du schlafen kannst“ (Kurve + Deadline) ③ Dynamic Island / Widgets ④ Verlauf + Schlaf-Erkenntnis ⑤ „Ein Tap. Überall.“ (Controls, Siri)
- Datenschutz-Label: „Keine Daten erfasst“ (alles lokal, Health bleibt auf dem Gerät).
- Kategorie Gesundheit & Fitness, deutlicher Hinweis „keine medizinische Beratung“.
- Preis: **kostenlos**, ohne Werbung, ohne In-App-Käufe. „Kostenlos & ohne Tracking“ wird Teil der Store-Beschreibung.

### Entschieden
| Thema | Entscheidung | Folgen |
|---|---|---|
| Name | **Beanline** („Beanline – Koffein & Schlaf“) | Bundle-ID, App Group, Store-Eintrag, Texte, Siri-Phrasen |
| Geschäftsmodell | komplett kostenlos, ohne Trinkgeld-Kasse (19.12.2026) | keine Paywall, kein Abo, kein Backend, kein StoreKit |
| Live Activity | schon in 1.0 | Controls + Insights wandern nach 1.1 |
| Schlaf | Apple Health + manuelle Bewertung | § 5.7; Health-Lesen ist Teil von 1.0 |
| Mindestversion | iOS 26 (angenommen, nicht widersprochen) | kein Fallback für Liquid Glass |

### Name: Beanline
- **Idee**: die Bohne aus dem Icon + die Linie der Koffeinkurve, also genau die zwei visuellen Kerne der App.
- **Store**: Name „Beanline – Koffein & Schlaf“ (EN: „Beanline – Caffeine & Sleep“). Unter dem Icon steht „Beanline“.
- **Technik**: Bundle-ID `<reverse-domain>.beanline`, App Group `group.<reverse-domain>.beanline`, Target und Projekt heißen `Beanline`.
- Verworfene Alternativen: Ebb, Perk, Wane, Halbwert, Crema, Sipwise.

### Noch offen (vor dem Release, nicht vor dem Bauen)
1. **Verfügbarkeit sichern**: Namen in App Store Connect reservieren (muss im Store eindeutig sein), Markenregister prüfen (DPMA/EUIPO, Klassen 9 + 44), Domain sichern.
2. **Reverse-Domain** für die Bundle-ID festlegen (eigene Domain oder `com.<name>`).
