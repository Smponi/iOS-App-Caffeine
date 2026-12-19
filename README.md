<div align="center">

<img src="docs/assets/icon.png" width="128" alt="Beanline App-Icon" />

# Beanline

**Koffein & Schlaf – eine Linie durch deinen Tag.**

Beanline zeigt, wie viel Koffein gerade in dir wirkt, wann du in der Schlafzone ankommst<br />
und ob noch ein Espresso drin ist. Nativ für iPhone, ruhig gestaltet, komplett kostenlos.

![iOS 26+](https://img.shields.io/badge/iOS-26%2B-2A1C14?style=flat-square&logo=apple&logoColor=white)
![Swift 6](https://img.shields.io/badge/Swift-6-B5652B?style=flat-square&logo=swift&logoColor=white)
![SwiftUI](https://img.shields.io/badge/SwiftUI-Liquid%20Glass-7A6253?style=flat-square)
![SwiftData](https://img.shields.io/badge/SwiftData-App%20Group-7A6253?style=flat-square)
![Datenschutz](https://img.shields.io/badge/Daten-bleiben%20auf%20dem%20Ger%C3%A4t-5B4A7A?style=flat-square)

</div>

<br />

![Beanline im Tagesverlauf: Morgen, Mittag, Abend und Nacht](docs/assets/day.jpg)

<br />

## Die Idee

Die meisten Koffein-Apps zählen, wie viel du getrunken hast. Beanline beantwortet die Frage, die im Alltag wirklich zählt:

> **Wie viel wirkt gerade – und wann kann ich schlafen?**

Name, Icon und Funktion sind dieselbe Sache: **eine Linie**. Sie läuft durch deinen Tag, steigt mit jedem Kaffee und kommt abends sanft in der Schlafzone an. Jedes Getränk sitzt als kleine Bohne auf ihr. Dieselbe Linie begegnet dir in der App, im Widget, auf dem Sperrbildschirm und in der Dynamic Island.

Statt Kacheln und Diagrammen spricht Beanline in einem Satz:

> *„Schlafzone ab 19:20. Ein Espresso geht noch bis 13:00.“*

Und das Licht erzählt die Tageszeit: morgens Milchschaum, nachmittags goldenes Licht, abends Dämmerung und nachts Dunkelheit. Man spürt, wie spät es ist, bevor man liest.

## Funktionen

| | |
|---|---|
| **Jetzt** | Eine Zahl, ein Satz, eine Linie. Die Kurve zeichnet sich beim Öffnen durch den Tag bis „jetzt“. Ziehen liest jeden Moment ab, eine angetippte Bohne öffnet ihren Eintrag. Morgens fragt Beanline nach deiner Nacht, abends schlägt sie nur noch Koffeinfreies vor. |
| **Eingießen** | Tasse gedrückt halten: Die Flüssigkeit steigt, die Haptik wird dichter, und der Satz sagt live *„Schlafzone ab 0:15 statt 19:20“*. Mit Größen, ±5 mg, Nachtragen und Suche in der Bibliothek. |
| **Verlauf** | Eine Linie pro Tag, Wochenvergleich, Serie. Tage aufklappen, Einträge bearbeiten, Tage als koffeinfrei markieren und Nächte bewerten. |
| **Getränke** | Favoriten per Ziehen sortieren und eine Bibliothek mit 61 Getränken in Kategorien. Dazu eigene Getränke. Die Reihenfolge bestimmt die Kreise auf *Jetzt*. |
| **Schlaf** | Morgenfrage *Müde · Okay · Erholt*, interaktive Mitteilung und automatisch die Schlafdauer aus Apple Health. |
| **Einstellungen** | Tageslimit, Stoffwechsel (Halbwertszeit 3, 5 oder 7 h), Schlafgrenze, Bettzeit mit Vorschlag aus Health, Erinnerungen, Haptik, Erscheinungsbild, CSV-Export und „Alles löschen“. |
| **Onboarding** | Vier Schritte, etwa 30 Sekunden: Rhythmus, Limit und optionale Berechtigungen. Die Vorschau rechnet live mit. |

![Eingießen, Verlauf, Getränke und Onboarding](docs/assets/screens.jpg)

## Außerhalb der App

![Widgets und Live Activity in hell und dunkel](docs/assets/widgets.jpg)

| Fläche | Inhalt |
|---|---|
| **Home-Widgets** | Klein: Zahl, Mini-Linie und Schlafzone. Mittel: Satz, Linie über die volle Breite und drei Knöpfe zum direkten Eintragen. |
| **Sperrbildschirm** | Rund: Gauge mit mg. Rechteckig: „Schlafzone ab“ mit Mini-Linie. |
| **Live Activity & Dynamic Island** | Startet nach einem Getränk und zeigt die Linie und die Deadline. Ein Knopf trägt dein Lieblingsgetränk direkt ein, ein zweiter öffnet das Eingießen. Endet von selbst in der Schlafzone. |
| **Siri & Kurzbefehle** | *„Espresso in Beanline eintragen“*, *„Wie viel Koffein habe ich laut Beanline?“*, auf Deutsch und Englisch. |
| **Mitteilungen** | Schlaf-Check mit Antwort-Buttons, „Letzter Kaffee“ 15 Minuten vor der Deadline und eine Tracking-Erinnerung nur dann, wenn bis 11 Uhr nichts eingetragen ist. |
| **Apple Health** | Koffein schreiben (beim Löschen wird die Probe mit entfernt) und Schlaf lesen. Beides ist optional. |

Die Widget-Timeline wird **vorab berechnet**: Die Kurve ist deterministisch, also entstehen Einträge alle 15 Minuten bis zur Schlafzone. Die Widgets bleiben damit aktuell, ohne dass die App läuft.

## Das Modell

Das Herzstück ist ein eigenes, UI-freies Framework (`CaffeineModel`) aus reinen Funktionen mit Unit-Tests. App, Widgets, Live Activity und App Intents rechnen alle mit demselben Code.

$$
\text{aktiv}(t) = \sum_i \text{mg}_i \cdot \min\left(1, \frac{\Delta t_i}{45 \text{ min}}\right) \cdot \left(\frac{1}{2}\right)^{\Delta t_i / h}
$$

- **Aufnahme** linear über 45 Minuten, **Abbau** exponentiell mit der persönlichen Halbwertszeit *h* (Standard 5 h).
- **Schlafzone ab:** der erste Zeitpunkt ab jetzt, an dem der Wert unter die Schlafgrenze fällt (Standard 50 mg).
- **Letzter Kaffee bis:** der späteste Zeitpunkt, zu dem ein Standard-Espresso (80 mg) die Schlafgrenze zur Bettzeit noch einhält.

> [!NOTE]
> Beanline ist keine medizinische Beratung. Das Modell ist eine vereinfachte Schätzung; wie Koffein wirkt, ist individuell verschieden.

## Design

- **Die Linie ist die Oberfläche.** Keine Kacheln, keine Dashboards. Inhalte stehen direkt auf dem Hintergrund statt in Karten.
- **Das Licht erzählt die Tageszeit.** Der Hintergrund gleitet durch vier Tagesphasen, die weich ineinander übergehen, mit eigenen Verläufen im Dunkelmodus.
- **Sprechen statt beschriften.** New York für Zahlen und Sätze, SF Pro für die Bedienung.
- **Ruhig und warm.** Kein Leuchten, keine farbigen Schatten, keine Verläufe auf Buttons. Liquid Glass nur für Bedienelemente, klar und ungetönt.
- **Barrierefrei.** VoiceOver mit Zusammenfassung und Audio-Graph der Kurve, anpassbare Steuerung beim Eingießen, Dynamic Type und Reduce Motion.

Die vollständige Gestaltungsgrundlage steht in [`docs/REDESIGN.md`](docs/REDESIGN.md).

## Architektur

```mermaid
flowchart LR
    App["<b>Beanline</b><br/>App · SwiftUI"]
    Widgets["<b>BeanlineWidgets</b><br/>Widgets · Live Activity"]
    Intents["<b>Shared/Intents</b><br/>App Intents"]
    Kit["<b>BeanlineKit</b><br/>Logik · Design · Services"]
    Model["<b>CaffeineModel</b><br/>reine Funktionen"]
    Store[("SwiftData<br/>App Group")]

    App --> Kit
    Widgets --> Kit
    App -. kompiliert .-> Intents
    Widgets -. kompiliert .-> Intents
    Intents --> Kit
    Kit --> Model
    Kit --> Store
```

| Modul | Aufgabe |
|---|---|
| `CaffeineModel` | Kurve, Schlafzone, Deadline, Tagesphasen, Statistiken. Keine Abhängigkeiten, vollständig getestet. |
| `BeanlineKit` | Gemeinsame Basis für App und Extension: SwiftData-Schema mit Migration, Einstellungen im App-Group-Container, Status-Sätze, Vorschläge, Planung von Timeline und Erinnerungen, HealthKit, Design-System (Atmosphäre, Linie, Typografie). |
| `Beanline` | Die App: Screens, Navigation, Live-Activity-Steuerung, Siri-Intents, Hintergrund-Aktualisierung. |
| `BeanlineWidgets` | Home- und Sperrbildschirm-Widgets, Live Activity und Dynamic Island. |
| `Shared/Intents` | Intents, die in App und Extension laufen, etwa das Eintragen per Knopf aus Widget und Live Activity. |

**Technik:** iOS 26 als Minimum, SwiftUI mit Observation, Swift 6 mit Strict Concurrency und Warnungen als Fehlern, SwiftData mit `VersionedSchema` und Migrationsplan, WidgetKit, ActivityKit, App Intents, HealthKit, UserNotifications, Core Haptics und String Catalogs für Deutsch und Englisch. Keine Abhängigkeiten von Drittanbietern.

<details>
<summary><b>Projektstruktur</b></summary>

```
Beanline/              App-Target
  Sources/             App, Jetzt, Eingießen, Verlauf, Getränke, Einstellungen, Onboarding, Services
  Resources/           String Catalogs, Assets, Privacy Manifest
BeanlineWidgets/       Widget-Extension (Widgets, Live Activity)
BeanlineKit/           Gemeinsames Framework + Tests
CaffeineModel/         Koffein-Modell + Tests
Shared/Intents/        App Intents für App und Extension
docs/                  Konzept (REDESIGN.md), Feature-Inventar (FEATURES.md), Bilder
Project.swift          Tuist-Projektbeschreibung
```

</details>

## Loslegen

**Voraussetzungen:** macOS mit Xcode 26 oder neuer und [mise](https://mise.jdx.dev). Tuist wird in der festgelegten Version über `.mise.toml` installiert.

```bash
git clone https://github.com/Smponi/iOS-App-Caffeine.git
cd iOS-App-Caffeine
mise install
mise exec -- tuist install
mise exec -- tuist generate
```

Danach öffnet sich `Beanline.xcworkspace`. Das Schema **Beanline** baut die App samt Widget-Extension. Für ein echtes Gerät trägst du dein Team in Xcode ein. Bundle-ID und App Group leiten sich von `appBundleID` in [`Project.swift`](Project.swift) ab.

**Tests** (Modell und Kit, über 90 Tests mit Swift Testing):

```bash
xcodebuild test -workspace Beanline.xcworkspace -scheme Beanline \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

<details>
<summary><b>Debug-Startargumente für Screenshots und Reviews</b></summary>

Diese Argumente gibt es nur im Debug-Build; Release-Builds enthalten den Code nicht.

| Argument | Wirkung |
|---|---|
| `-demoData` | ersetzt alle Daten durch eine Beispielwoche |
| `-demoTime HH:mm` | verschiebt die Uhr der App auf diese Uhrzeit |
| `-skipOnboarding` / `-resetOnboarding` | überspringt das Onboarding bzw. zeigt es erneut |
| `-widgetGallery` | zeigt alle Widgets und die Live Activity in der App |

Beispiel:

```bash
xcrun simctl launch booted dev.beanline.app -demoData -demoTime 12:20 -skipOnboarding
```

</details>

## Datenschutz

Beanline hat kein Backend, keinen Account und kein Tracking. Alle Daten liegen in einem SwiftData-Store auf dem Gerät, den sich App und Widgets über eine App Group teilen. Apple Health und Mitteilungen sind optional und werden erst nach deiner Zustimmung genutzt; Health-Daten verlassen das Gerät nicht. App und Extension bringen eigene Privacy Manifests mit. Ziel für den App Store ist das Datenschutz-Label **„Keine Daten erfasst“**.

## Fahrplan

- [x] **Fundament:** Tuist-Projekt, App Group, Schema-Versionierung, `CaffeineModel` mit Tests, String Catalogs
- [x] **1.0:** alle Screens, Widgets, Live Activity und Dynamic Island, App Shortcuts, HealthKit, Schlafbewertung mit Mitteilungs-Buttons
- [ ] **1.1:** Controls (Control Center und Aktionstaste), Monats-Heatmap, Insights zu Koffein und Schlaf, intelligente Erinnerungen, optionale Trinkgeld-Kasse
- [ ] **1.2+:** Apple Watch, iCloud-Sync, Jahresansicht, Feinschliff für StandBy

## Dokumentation

- [`docs/REDESIGN.md`](docs/REDESIGN.md): Konzept, Design-Prinzipien, Screens, Modell und Fahrplan
- [`docs/FEATURES.md`](docs/FEATURES.md): Feature-Inventar der Vorgänger-App *CaffeineTracker*

<br />

<div align="center">
<sub>Mit Sorgfalt gebaut für iOS 26 · Kostenlos, ohne Werbung, ohne Tracking</sub>
</div>
