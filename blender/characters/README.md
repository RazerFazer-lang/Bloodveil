# Die vier Helden

Jede Klasse liegt hier als eigene Blender-Datei mit Kamera, Licht, gepackten Texturen und animiertem Skelett. Die Dateien in `assets/models/heroes` sind die spielbaren GLBs. Die Heldenkrypta, das Dorf und die Arena verwenden dieselben Modelle. Die Arena berechnet Bewegung und Treffer auf einer Ebene.

## Bearbeiten

Im NLA-Editor die gewünschte Spur solo schalten. Standardmäßig liegt `idle` oben. Die neun Spuren laufen mit 30 Bildern pro Sekunde. Die Umhänge verwenden drei zusätzliche Knochen, der Bogen einen weiteren für die Sehne. Der Ring folgt der rechten Hand, die Anhänger folgen der Wirbelsäule. Die drei Relikte schweben am Knochen `relic`. Godot animiert seine Position und Drehung.

Die Standardwaffe ist als Gruppe mit dem Präfix `13 ` sichtbar. Die alternativen Modelle heißen `kit_<Waffen-ID>`, einzelne Bestandteile haben ein zusätzliches Suffix nach `__`. Rüstung und Schmuck heißen `gear_<Gegenstands-ID>`. Im Outliner für die Anprobe das Auge und zum Rendern zusätzlich das Kamerasymbol einschalten. Beim Wechsel die Standardwaffe ausblenden. Bei Brustteilen die Teile 02 und 09 ausblenden, bei Stiefeln nur `05 Greaves`. Die Spielansicht schaltet diese Teile automatisch um.

Für den manuellen Export alle Wechselteile mit Alt+H einblenden und nur Armature und untergeordnete Figurenmeshes auswählen. Als GLB mit Skinning, Animationen im Modus NLA Tracks und Y nach oben exportieren. Die Figuren stehen in Blender bei Z = 0 und blicken nach −Y. Die Kameras und Lichter gehören zum Studio.

## Aus den Quellen neu erzeugen

Die folgenden Blender-5.2-Aufrufe vom Projektstamm aus überschreiben die jeweiligen Blender-Dateien und Exporte. Manuelle Änderungen vorher unter eigenem Namen sichern. Für eine einzelne Klasse nach `--portraits` etwa `--only=blood_knight` ergänzen.

```powershell
& 'C:/Program Files/Blender Foundation/Blender 5.2/blender.exe' -b --factory-startup --python-exit-code 1 -P blender/veil_party.py -- --portraits
& 'C:/Program Files/Blender Foundation/Blender 5.2/blender.exe' -b --factory-startup --python-exit-code 1 -P blender/veil_lineup.py
```

Die Skripte `veil_heads.py`, `veil_tailoring.py`, `veil_regalia.py` und `veil_motion.py` enthalten Köpfe, Kleidung, Zubehör und Bewegungen. `veil_workshop.py` erzeugt Meshes und kachelbare Stoff-, Leder- und Metalltexturen mit je 512 × 512 Pixeln. Die Gesichter nutzen Vertexfarben. Die Bilder in `docs/party` sind Studioansichten.
