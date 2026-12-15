# Performance-Budget & Asset-Weg (Phase 1)

## Ziel

| Punkt | Wert |
|---|---|
| Bildrate | **60 FPS stabil** (1%-Low ≥ 60) |
| Auflösung | 2560×1440 (Spiel rendert 1280×720-Basis, `canvas_items`-Stretch) |
| Ziel-PC | Mittelklasse: GTX 1060 / RTX 3060, 6-Kern-CPU (z. B. Ryzen 5 3600) |
| Gegner gleichzeitig | **200** (Q79). 400 ist Pool-Grenze, kein Ziel |
| Standard | VSync aus, kein Limit, Grafikstufe „Hoch“ |

Budget pro Bild: **16,6 ms**. Davon grob 10 ms Spiellogik (Gegner, Projektile, Pickups),
4 ms Rendern, 2,6 ms Reserve für Spitzen (Explosionen, Boss-Phasen).

## Grafikstufen (`autoload/GraphicsSettings.gd`)

| Stufe | Glow | Partikel | Fackel-Lichter |
|---|---|---|---|
| Niedrig | aus | 40 % | aus |
| Mittel | an | 70 % | an |
| Hoch | an | 100 % | an |

Einstellbar im Hauptmenü unter Optionen → Grafik, zusammen mit VSync, Bildraten-Limit
(30/60/120/144) und FPS-Anzeige. Die Anzeige lässt sich überall mit **F3** umschalten
(`autoload/PerfOverlay.gd`). Neue Effekte holen ihre Werte über
`GraphicsSettings.quality(...)` und `GraphicsSettings.particle_amount(...)`.

## Benchmark

```powershell
Godot_v4.8-stable_win64_console.exe --path . --resolution 2560x1440 res://tools/benchmark/Benchmark.tscn -- --preset=high --out=C:/temp/bench-high.json
```

Optionen: `--preset=low|medium|high`, `--biome=<id>`, `--stage-seconds=<s>`, `--out=<datei>`.
Er lädt die Arena mit festem Seed, hält den Helden am Leben, stoppt die normalen Wellen und
hält nacheinander 0 / 50 / 100 / 200 / 400 Gegner. Gemessen werden Durchschnitts-FPS,
1%-Low, Bildzeit, Draw Calls und Node-Anzahl. Der Spielstand wird dabei **nicht** gespeichert.

## Erste Messung — 15.12.2026

RTX 2080 SUPER, i7-10700K, Fenster ca. 1440p (2560×1421), Friedhof-Biom, Godot 4.8, Forward+.
Durchschnitts-FPS, in Klammern 1%-Low. „Hoch“ wurde dreimal gemessen.

| Gegner | Hoch (3 Läufe) | Mittel | Niedrig | Draw Calls (Hoch) |
|---:|---|---|---|---:|
| 0 | 407–425 (330–376) | 397 (330) | 642 (480) | 40 |
| 50 | 382–403 (270–330) | 381 (292) | 590 (360) | 240–266 |
| 100 | 320–360 (173–270) | 329 (220) | 348 (162) | 508–525 |
| 200 | 179–192 (114–144) | 232 (170) | 179 (120) | 757–795 |
| 400 | 84–99 (36–60) | 104 (58) | 76 (36) | 1167–1232 |

**Was das heißt:**

- Auf diesem PC (deutlich stärker als das Ziel) halten 200 Gegner 60 FPS mit Luft.
  Bei 400 Gegnern fällt das 1%-Low auf 36–60. Auf einem Mittelklasse-PC ist grob mit der
  halben Leistung zu rechnen: 200 Gegner sollten reichen, 400 nicht.
- Die Grafikstufe ändert bei vielen Gegnern fast nichts. Daraus schließe ich, dass **die CPU**
  der Engpass ist (Gegner-Logik, Node-Anzahl 4.600 → 11.600 bei 400 Gegnern) und nicht die
  Grafikkarte. Gemessen ist das nicht direkt: Godots CPU-Zeitwert war unbrauchbar und wurde
  aus dem Benchmark entfernt.
- Draw Calls wachsen mit etwa 3 pro Gegner. Jeder Gegner besteht aus 5 Zeichen-Elementen
  (Schatten, Aura-Ring, Sprite mit **eigener ShaderMaterial-Instanz** für den Hit-Flash,
  zwei HP-Balken-Rechtecke, `scenes/entities/Enemy.gd`). Vermutung: das eigene Material pro
  Gegner verhindert, dass Godot die Sprites bündelt. Prüfen, bevor man umbaut.
- Durchschnitts-FPS schwanken zwischen Läufen um etwa ±10 %, das 1%-Low deutlich mehr.
  Ein Teil ist eingebaut: der Held wählt während des Laufs automatisch Level-ups, also wachsen
  Waffen und Effekte mit der Zeit, und die Tötungsrate ist zufällig. Immer mehrere Läufe
  vergleichen.

**Nächste Messung nötig:** auf einem echten Mittelklasse-PC (GTX 1060 / RTX 3060), damit das
Budget belastbar ist.

## Blender → Spiel

Das Spiel ist **2D**. Blender liefert keine 3D-Modelle ins Spiel, sondern gerenderte PNGs:

1. Skript in `blender/generate_*.py` baut Modelle, Licht und Kamera (orthografisch) und rendert
   mit EEVEE, transparentem Hintergrund, RGBA-PNG.
2. Animierte Figuren: 12 Frames je Figur, zusammengesetzt zu einem 6×2-Spritesheet
   (`generate_3d_enemies_animated.py`).
3. Ausgabe nach `assets/blender_renders/`, Godot importiert die PNGs automatisch.
4. `autoload/SpriteFactory.gd` lädt sie (`_load_png`), Szenen nutzen `hframes`/`vframes`.
5. Die `.blend`-Dateien bleiben in `blender/` (Godot ignoriert den Ordner über `.gdignore`).

**Problem für Phase 4 (Charaktere):** die Frames sind sehr klein, z. B. Held 112×112 px,
Ghoul 96×96 px. Bei 1440p wird alles etwa 2× hochgestreckt, deshalb wirken die Figuren
matschig. Neue Renders sollten mindestens **256×256 px pro Frame** haben (danach im Spiel
herunterskalieren), plus mehr Frames pro Animation.

**Regeln für neue Assets:**

- Render-Größe: Figuren ≥ 256 px pro Frame, Requisiten ≥ 2× der Größe auf dem Bildschirm.
- Ein Material/Shader pro Gegnertyp teilen, nicht pro Instanz anlegen.
- Lichter (`PointLight2D`) sparsam: jedes Licht zeichnet alle Sprites in seinem Radius neu.
- Nach jedem großen Asset-Update den Benchmark laufen lassen und die Tabelle oben ergänzen.
