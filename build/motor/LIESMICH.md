# Der Motor hinter ROTKAMM

Rotkamm.exe läuft auf Godot 4.8 mit einer Ergänzung: AMD FSR 4. Das Projekt selbst lässt sich
mit dem normalen Godot 4.8 öffnen, dort rechnet FSR 2 statt FSR 4.

- Grundlage: https://github.com/godotengine/godot, Stand `4.8-stable` (6b1d9928daae)
- `fsr4.patch`: die Ergänzung. Sie stammt aus https://github.com/burntfaceman001/godot-4-8-0-FSR4-XeSS
  (MIT, die zwei Änderungen zu Vulkan und FSR 4) und ist für den Microsoft-Compiler angepasst.
  Dazu kommt eine eigene Änderung: Der Motor übernimmt den Sonnenschatten des Raytracings,
  statt ihn mit dem eigenen Kontaktschatten zu überschreiben.
- `game/bin/FSR`: zwei von AMD signierte Dateien aus dem FidelityFX SDK v2.4.0. Sie liegen neben der EXE.

Bauen mit Visual Studio 2022 und `pip install scons`:

    git clone --depth 1 --branch 4.8-stable https://github.com/godotengine/godot.git
    cd godot
    git apply ../fsr4.patch
    scons platform=windows arch=x86_64 target=template_release production=yes lto=none d3d12=no angle=no accesskit=no debug_symbols=no

Die fertige Datei aus `bin` gehört als `windows_release_x86_64.exe` in den Ordner der Exportvorlagen.
