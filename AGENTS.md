# AGENTS.md

Anleitung für KI-Agents (und Menschen), die an diesem Repository arbeiten.

Dieses Repository ist das **Testprojekt der eigenen Engine** [truelymostwanted-godot-engine](https://github.com/TruelyMostWanted/truelymostwanted-godot-engine).
Jedes Feature der Engine wird hier in **GDScript und C#** geprüft, mit einem **Mono-Build** der Engine.
Der vollständige Ablauf steht in der Engine unter `truely/FEATURE-WORKFLOW.md`. Dieses Dokument beschreibt nur dieses Repository.

## Repository

| Ordner | Inhalt |
|---|---|
| `.github/` | Issue-Templates (wie in der Engine) |
| `documentation/` | Notizen für Menschen |
| `external-projects/` | Quelldateien anderer Werkzeuge |
| `godot-exports/` | Ziel der Exporte; die Builds selbst sind nicht im Repository |
| `guides/` | EIN Godot-Projekt mit den Beispielen aller Guides, `guides/<guide>/` |
| `unit-tests/<guide>/` | ein eigenes Godot-Projekt pro Wiki-Guide (Tests in GDScript und C#), benannt wie der Guide in Kleinbuchstaben mit Bindestrichen (`Audio-Bus-Settings` → `audio-bus-settings/`); Vorbild `seeds/` |
| `benchmarks/<name>/` | ein kleines Godot-Projekt pro Messung, keine Prüfung, läuft nicht mit `-All` |
| `shared/checks/` | gemeinsame Basis der Tests (`FeatureTest` in GDScript und C#), kopiert nach `unit-tests/<guide>/addons/truely_checks/` (`tools/sync-shared.ps1`) |
| `templates/` | Vorlagen `unit-test/` und `guide/` für `tools/new-feature.ps1` |
| `tools/` | `run-checks.ps1`, `run-project.ps1`, `new-feature.ps1`, `sync-shared.ps1`, `use-engine.ps1` (README, Abschnitt "Layout"); Herkunft aller Ordner in `MIGRATION.md` |

- **Engine:** eigener Build von `truely-godot-engine` (Godot 4.8 beta, Mono), C#-SDK `Godot.NET.Sdk/<version der engine>` aus dem lokalen NuGet-Ordner `../nuget-local`
  (`4.8.0-beta` aus lokalen Builds, `4.8.0-beta.5` aus Releases). `tools/use-engine.ps1 -Godot <exe>` kopiert die Pakete einer Engine dorthin und setzt die Version in jedem csproj; `run-checks.ps1` ruft es selbst auf.
- **C#:** .NET 11 (`net11.0`), Namespace-Root `TruelyInteractive`. Der Namespace eines Guide-Ordners ist sein Name in PascalCase:
  `audio-bus-settings` → `TruelyInteractive.AudioBusSettings`, Klassen `Example` und `Test`.
- **Bauen:** `tools/run-checks.ps1` baut jedes Projekt, das es ausführt; das Ergebnis hat 0 Fehler und 0 Warnungen.

## Ein Feature prüfen

1. Engine-Feature im Feature-Branch der Engine bauen: Mono-Editor, Glue, C#-Pakete in den lokalen NuGet-Ordner (`FEATURE-WORKFLOW.md`, Abschnitt 3).
2. Ordner anlegen: `./tools/new-feature.ps1 -Name <guide> -Issues <nr>` (Name des Wiki-Guides, klein mit Bindestrichen; legt `unit-tests/<guide>/` und `guides/<guide>/` an).
   Ändert ein Issue ein bestehendes Feature, die vorhandenen Ordner nehmen und die Issue-Nummer in `feature.cfg` ergänzen.
3. Beispiel und Test schreiben, je in GDScript und C# (beide Sprachen zeigen bzw. prüfen dasselbe):
   - **Beispiel** (`scripts/gd/Example.gd`, `scripts/cs/Example.cs`): genau die Snippets des Wiki-Guides, in seiner Reihenfolge,
     ein Kommentar mit der Überschrift je Snippet, `print()` des Ergebnisses, keine Asserts, am Ende `get_tree().quit()`.
   - **Test** (`scripts/gd/Test.gd` erbt von `FeatureTest`, `scripts/cs/Test.cs` von `FeatureTest`): die ganze API des Features,
     jede Methode, Property, jedes Signal und Enum, dazu Randfälle; eine Funktion je Bereich (`_test_<bereich>()`), aufgerufen aus `_run_tests()`.
   - **Stil:** weniger Code ist mehr, jede Zeile mit Grund, KISS, **ein Statement pro Zeile**. Keine Hilfsfunktionen, die nicht
     mindestens dreimal gebraucht werden. Vorbild: `seeds/`.
   - Jede neue Ressourcen-Klasse liegt als Beispiel-Datei (`.tres`, sprechender Name, sinnvolle Werte) in `resources/`,
     damit man sie im Editor anklicken und im Inspector ansehen kann.
4. Ausführen: `./tools/run-checks.ps1 -Godot <pfad zur Mono-Engine> -Feature <issue|branch|guide>` (Tests und Beispiele). Ein Beispiel besteht nur ohne `ERROR` in der Ausgabe; jede Szene hat ein Zeitlimit.
5. Ergebnis als Kommentar in das Issue der Engine schreiben. Den Abnahmepunkt „Tested in the test project …“ erst abhaken,
   wenn Beispiel und Test in beiden Sprachen bestanden haben.
6. Die Doku des Features (GDScript, C#, GDExtension) kommt ins [Wiki der Engine](https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki);
   die Snippets des Guides und `Example` bleiben gleich.

## Regeln

- **Sprache:** Issues, Titel, Commits und Code-Kommentare auf Englisch, die Unterhaltung mit dem Nutzer auf Deutsch.
- **Branches:** wie in der Engine. Pro Feature ein Branch mit demselben Namen wie in der Engine; beliebig oft committen,
  nur bei WIP oder Abschluss pushen, Squash-Merge nach `main`, **den Feature-Branch nie löschen**.
- Ein Guide-Ordner prüft nur sein Feature. Gemeinsames gehört nach `shared/checks/`, danach `tools/sync-shared.ps1`.
- Tests und Beispiele laufen headless und enden mit Exit-Code 0 (bestanden) oder 1 (fehlgeschlagen).
