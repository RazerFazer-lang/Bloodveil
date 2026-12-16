# Bloodveil – interaktive Roadmap & Übergabe

Diese Datei ist als Einstieg für einen neuen Chat gedacht. Aufgaben lassen sich mit `- [ ]` und `- [x]` abhaken. Erst `README.md`, danach diesen Plan lesen.

## Stand am 15.12.2026

- GitHub: `RazerFazer-lang/Bloodveil`, Branch `main`.
- Letzter veröffentlichter Stand: `v0.4.2`.
- Release-Pipeline: GitHub Actions importiert das Godot-Projekt, exportiert Windows x64, publiziert den selbstaktualisierenden WPF-Launcher und hängt beide ZIPs an ein GitHub-Release.
- Launcher liegt in `launcher/`; Spiel-Start, GitHub-Feed, SHA-256-Prüfung, Spielinstallation, Launcher-Selbstupdate, Patchnotes und lokales Save-Backup sind vorhanden.
- v0.4.2: Launcher-Schaltfläche „Letzte Beute ansehen“ liest `last_run_loot` aus Slot 1 und zeigt Seltenheit, Ausrüstungsplatz und Bonus. Spielinstallationen werden in unveränderliche Versionsordner entpackt; dadurch wird bei Updates kein möglicherweise laufendes Spiel überschrieben. GitHub Actions hat beide Windows-Pakete erfolgreich gebaut und veröffentlicht.
- Lokale Portrait-Experimente unter `blender/hero_portraits/` und `assets/blender_renders/portrait_*.png` sind untracked. Vor einem Commit prüfen, ob sie gewollt sind; nicht versehentlich alle Experimente einchecken.

## Als Nächstes

- [ ] Launcher-Lootfenster mit einem echten Save testen; kleine und lange Beutel sowie Seltenheitsfarben visuell prüfen.
- [ ] Weltauswahl im Spiel und Launcher visuell aufeinander abstimmen; Weltenvorschau, Wetter, Boss und empfohlene Stufe müssen aus `BiomeData.gd` stammen.
- [ ] Einen kompletten Run mit jeder Rolle durchspielen: Startausrüstung, aktive und passive Skills, Level-up, Drops, Truhen, automatische Beuteaufnahme und Endabrechnung prüfen.
- [ ] Für die vier Klassen alternative Ausrüstungsmodelle an die vorhandenen Slots binden und beim Wechsel im Hub anzeigen. Aktuell erscheinen Seltenheitssteine und Reliktkugel.
- [ ] Koop-Lootverteilung, Endtruhe und Ausrüstungswechsel in einer vollständigen Runde verifizieren.
- [ ] Klassenfähigkeiten und Evolutionspfade auf Balance, eindeutige Tooltips und lesbare Skill-Icons prüfen.
- [ ] Soundmix und Effekte mit konsistentem Lautheitsziel finalisieren.
- [ ] Tests/Smoke-Checks in CI für Launcher-Start, Save-Parsing und Godot-Hauptszene ergänzen.

## Blender-Pipeline – verbindliche Leitplanken

Alle neuen sichtbaren 3D-Inhalte (Waffen, Relikte, Rüstungen, Bäume, Felsen, Weltobjekte, Charaktere, Animationen, VFX-Grundformen und UI-Render-Icons) sollen als editierbare `.blend`-Quelldateien entstehen. Keine fertigen Bildtexturen oder Modelle aus fremden Spielen übernehmen. Godot-Code darf die Assets importieren, platzieren und zur Laufzeit Effekte zusammensetzen.

- [ ] Pro Asset-Kategorie eine Quelldatei unter `blender/` pflegen; sprechende Namen und reproduzierbare Export-Skripte verwenden.
- [ ] Modelle sauber skalieren, Origins/Pivots setzen, Modifier anwenden und Low-/Mid-Poly-Aufwand passend zur Bildschirmgröße halten.
- [ ] Materialien in Blender mit Principled BSDF anlegen; Texturen selbst in Blender erzeugen/baken (Base Color, Normal, Roughness, Metallic/AO nach Bedarf). Auflösung, Farbmanagement und Export pro Asset dokumentieren.
- [ ] Für Godot bevorzugt glTF 2.0 (`.glb`) exportieren. Meshes, Materialnamen, Animationen, Maßstab, Achsen und transparente Materialien nach dem Import kontrollieren.
- [ ] Animationen als benannte Actions/Clips anlegen (z. B. `idle`, `attack`, `cast`, `hit`, `death`, `open`), Root Motion nur bewusst nutzen und Übergänge/Loops in Godot prüfen.
- [ ] Waffen/Relikte: eindeutiger Silhouetten-Test bei Icon-Größe, lesbare Materialkontraste, Varianten je Seltenheit; keine Seltenheit nur über Farbton codieren.
- [ ] Bäume/Felsen: Varianten aus einer Blender-Quelle erzeugen, Silhouette und Maßstab im Spiel testen, übermäßige Polygone/Transparenz vermeiden.
- [ ] Auren/Blitz/Heilung: Blender für wiederverwendbare Meshes und Flipbooks nutzen; Timing, Leuchten, Partikel und Trefferfeedback bei Bedarf in Godot animieren und auf Performance prüfen.
- [ ] UI-Icons und Charakterportraits mit konsistenter Kamera, Lichtsetzung, Crop und transparentem Hintergrund rendern. Blender-Szene plus Render-Skript mit ablegen.
- [ ] Exporte nie als einzige Quelle behandeln: `.blend` und nötige Skripte versionieren, Godot-Importe nicht manuell als Ersatz für die Quelle bearbeiten.
- [ ] Vor Commit prüfen: Blender-Datei öffnet ohne Fehler, Export reproduzierbar, Assets im Godot-Import sichtbar, keine riesigen unnötigen Render- oder Cache-Dateien.

## Bereits im Spiel / Launcher

- [x] Eigenständiger Windows-Launcher mit GitHub-Updateprüfung und SHA-256-Verifikation.
- [x] Installation und Start des Spiels über den Launcher; lokaler Entwicklerstart bleibt verfügbar.
- [x] Windows-Spiel und selbstständiger Launcher als GitHub-Release v0.4.2 veröffentlicht.
- [x] Koop-Runs mit mehreren Helden, Welten, Schwierigkeitsgraden und Weltbossen.
- [x] Heldeninventar, Ausrüstung, Seltenheitsstufen, Truhen und automatische Beuteaufnahme am Run-Ende.
- [x] Weltbezogene Blender-Landmarken, Partikel und Wettereffekte.
- [x] 16.12.2026 · Vier spielbare 3D-Helden mit je 16 getrennten Meshes und neun Clips in der Heldenkrypta und der Arena dargestellt. [Gruppenbild](docs/party/Bloodveil.png) und [Blender-Workflow](blender/characters/README.md).
- [x] Aktive und passive Skills mit Icons sowie sichtbare Skill-Leiste im Run.
- [x] Launcher zeigt Update-/Installationsstatus, Profilwerte, Patchnotes und bietet Save-Backup.
- [x] Launcher-Ansicht für die Beute des letzten Runs.

## Übergabehinweise für neue Chats

1. Erst `git status --short`, `ROADMAP.md`, `README.md` und relevante `AGENTS.md` prüfen.
2. Untracked Hero-Portraits sind lokale Experimente. Nur bei ausdrücklichem Bezug in Scope aufnehmen.
3. Godot-Projekt nutzt Godot 4.8. Lokal installierte Export-Templates können abweichen; der verlässliche Windows-Export läuft aktuell über GitHub Actions.
4. Vor Versions-Tag Release-Workflow und `launcher/Bloodveil.Launcher.csproj` prüfen. Tags `v*` lösen den Windows-Build und GitHub-Release aus.
5. Launcher-Profil liest Godots Slot 1 unter `%APPDATA%/Godot/app_userdata/Bloodveil/saves/slot_1.json`.
