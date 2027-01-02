# ROTKAMM 4.16.0 · Nürburgring Nordschleife und Silbersee

Dieses Projekt enthält das Rennspiel für Godot 4.8, fünfzehn Blender-Arbeitsdateien und die Skripte für den Modellbau. Die getestete Blender-Version ist 4.5.9 LTS. Zum Spielen entpackst du das separate Paket `Rotkamm-Windows.zip` und startest `Rotkamm.exe`. Lass `RotkammLenkrad.dll` und den Unterordner `Online` neben dem Spiel.

## Projekt in Godot öffnen

1. Entpacke das Archiv vollständig. Importiere `game/project.godot` in Godot 4.8 und warte, bis Godot die Modelle und Texturen importiert hat.
2. Drücke F5. Die Strecke und die Benutzeroberfläche entstehen beim Start aus den Dateien in `game/assets`. Die 3D-Ansicht der Hauptszene ist im Editor anfangs leer.
3. Der **Vanta 63** ist bei einer neuen Konfiguration vorausgewählt. **Tab** wechselt das Fahrzeug. **V** wählt das Cockpit vor. Mit **I** siehst du dir den Innenraum im Menü aus der Nähe an. **Enter** startet den Lauf, **W** gibt Gas.
4. Die Nordschleife ist bei der ersten Fahrt vorausgewählt. **K** wechselt zum Silbersee und zurück. Beide Strecken haben eigene Bestzeiten und Rundenzahlen.
5. Über **F2** stellst du die Auflösung, AMD FSR (FSR 4 auf passenden Radeon-Karten, sonst FSR 2), die Kopfbewegung, den volumetrischen Nebel, die Kurvenbremse, ABS, TC, ESC, das Getriebe und die mechanischen Schäden ein. **F3** öffnet die Lenkradkalibrierung. Alle Tasten stehen in `Spielanleitung.txt`.

Für einen eigenen Windows-Export installiere die Godot-4.8-Exportvorlagen und verwende das Profil „Windows Desktop“. Die PCK-Datei wird eingebettet. Für das Eintragen der Windows-Symbole und Versionsdaten kann Godot einen eingerichteten `rcedit` verwenden. Der Zielordner `release` muss existieren. Behalte die Hinweise zu den Quellen und Lizenzen beim Projekt.

## Mit Freunden fahren

Alle sollten dieselbe Version benutzen. Das Multiplayer-Menü fragt bei GitHub nach der neuesten Veröffentlichung und bietet sie zum Laden an (siehe „Neue Version veröffentlichen“). Ab 4.12.0 stehen die Leitplanken der Nordschleife an den gemessenen Stellen. Ältere Versionen können deshalb nicht beitreten (`VERSION` 9 in `room.gd`). Auto und Lack wählst du im Hauptmenü. Als Gastgeber stellst du auch Strecke, Wetter, Rundenzahl und unter **Rennen → Gegner** die Stärke der Bots ein. Öffne **F4 → Raum erstellen**. Der Raumcode erscheint erst, wenn die neue Adresse über das Internet eine Verbindung mit dem richtigen Spielserver herstellt. Das kann bei [Cloudflare Quick Tunnels](https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/) mehrere Minuten dauern. Mit **Esc** kannst du den Aufbau beenden. Der temporäre Dienst ist für Tests vorgesehen und gibt keine Verfügbarkeitsgarantie.

Kopiere den kompletten Code und teile ihn privat. Die anderen öffnen **F4**, fügen den Code mit **Strg + V** ein und wählen **Beitreten** und **Ich bin bereit**. Das Startfeld hat sechs Plätze. Solange die Lobby offen ist, kann jeder neue Spieler einen Bot ersetzen. Die Vorschau zeigt **BOT** neben dem Namen. Als Gastgeber kannst du auch mit fünf Bots starten. Sobald alle Menschen bereit sind, startet der Gastgeber das Rennen. Nach der Ladebestätigung aller Spieler folgt ein gemeinsamer Countdown.

Auf der Strecke können alle sechs Autos miteinander kollidieren. Für den Stoß zählen Masse, Relativgeschwindigkeit und Kontaktpunkt. Ein Pfeil am seitlichen Bildrand zeigt einen Wagen direkt neben dir an. Er wechselt bei sehr geringem Abstand von Gelb zu Rot. In der automatischen Boxengasse sowie beim Reparieren, beim Zurücksetzen und kurz nach der Ausfahrt ist das Auto vor Kontakten mit anderen Fahrzeugen geschützt. Auch bei einer veralteten Position ruht der Kontakt mit diesem Auto. Die Anzeige nennt dann „NETZ“. Wenn die Position länger ausbleibt, blendet das Spiel den Wagen aus.

Das Online-Menü bremst den eigenen Wagen, während die anderen weiterfahren. Wer die Verbindung verliert, scheidet für diesen Lauf aus und kann in der nächsten Lobby wieder einsteigen. Die Bots fahren auch nach der Zielankunft des Gastgebers weiter. Sobald alle Menschen im Ziel sind, kann der Gastgeber den Raum für das nächste Rennen öffnen. Eine vorzeitige Rückkehr erfordert eine Bestätigung. Der Gastgeber bleibt während der Sitzung im Spiel.

Für den eigenen Windows-Export kopierst du zusätzlich den Ordner `game/bin/Online` neben `Rotkamm.exe`. Er enthält `cloudflared.exe` und `spiel.yml`. Die DLL `RotkammLenkrad.dll` enthält auch die Windows-Prozessverwaltung aus `native/room.hpp`. Der Dienst läuft nur beim Gastgeber und nur nach „Raum erstellen“. Der Server bindet einen freien Port auf 127.0.0.1. Windows beendet den Hilfsprozess zusammen mit dem Spiel. Es wird kein Hintergrunddienst installiert. Die Serveradresse ist temporär. Der Raumcode enthält zusätzlich ein zufälliges Geheimnis. Wer den Code kennt, kann in einer offenen Lobby beitreten.

Die Sitzung überträgt Fahrernamen, Fahrzeugwahl, Rennregeln, Positionen, Schäden, Reifenstände und Zeiten über WebSockets. Die Verbindung von Gästen verwendet WSS über Cloudflare. Der Code bleibt aus den gespeicherten Spieleinstellungen heraus. Die Zwischenablage kann eine kopierte Einladung enthalten. Jeder Fahrer steuert sein Auto mit lokaler Physik. Der Gastgeber simuliert die Bots und löst Fahrzeugkontakte für das gesamte Feld. Das Verfahren ist für verabredete Rennen mit Freunden gedacht.

Die Fahrzeugmeldungen enthalten eine Rennnummer, einen Sitzplatz, 32 Schadenswerte, die verbleibende Schutzzeit und die Nummer des zuletzt angewandten Stoßes. Der Gastgeber berechnet die Positionen zum gemeinsamen Physikzeitpunkt. Für die Vorhersage auf der Strecke nutzt er bis zu 235 Millisekunden. Bei einem Treffer verschickt er eine Korrektur von Geschwindigkeit, Drehung und Position sowie den lokalen Kontaktpunkt. Ein Client übernimmt jeden Stoß einmal und bestätigt ihn mit der folgenden Positionsmeldung. Beim längeren Schieben fasst der Gastgeber kleine Folgestöße bis zur Bestätigung zusammen. Ein neuer starker Treffer wird sofort übertragen. Die animierten Arbeiten an stehenden Autos nutzen weiterhin den Zeitpuffer für die Darstellung. Bei längeren Netzunterbrechungen ist eine vorübergehende Abweichung der Ansichten möglich.

## Boxen und Reifen

Die sechs Boxen sind ein eigener Ausbau beider Strecken. Auf der Nordschleife liegt die Anlage bei T13. Im Einzelspieler wechselt **B** im Hauptmenü zwischen Box und Startaufstellung. Online startet jeder in einer eigenen Box. Beim Start bestimmst du mit dem Gas das Tempo bis 60 km/h, der Assistent lenkt bis kurz vor die Zeitmessung. **B** oder **Back** meldet auf der Strecke einen Wechsel an oder ab. Am Lenkrad kannst du „Boxenstopp“ unter **F3 → Tasten belegen** zuordnen.

Jedes Rad hat einen eigenen Verschleißwert. Die Anzeige zeigt die verbleibende Reserve. Die verkürzte Reifenlebensdauer berücksichtigt gefahrene Strecke, Querkraft und Schlupf. Ab 82 % Verschleiß an einem Rad ist der nächste mögliche Wechsel verpflichtend. Reicht die Reserve vor der letzten Runde nicht für eine weitere volle Runde, erfolgt der Stopp früher. Die Mindestabnutzung pro voller Runde beträgt 25,8 Prozentpunkte. Ab drei Runden wird spätestens am Ende der vorletzten Runde gewechselt, falls bis dahin kein vollständiger Stopp stattgefunden hat. Ein früherer Wechsel zählt. Der Assistent plant den Bremspunkt abhängig vom Tempo und führt den Wagen in die eigene Box. Schäden und Reifen sind getrennt. Zurücksetzen und Reparieren erneuern die Reifen nicht.

Der Wechsel dauert 8,6 Sekunden. Die vier Mechaniker arbeiten zeitlich versetzt. Zwei weitere Personen halten das Stoppschild und den Feuerlöscher. Das Team wartet schon, wenn der Wagen in die Box rollt, und sieht ihm nach. `src/crew.gd` berechnet jede Haltung aus der Zeit des Stopps. Blick, Hüfte und Oberkörper folgen zeitlich versetzt, jede Person hat eigene Schritte und Gewohnheiten. `test/crew_motion.gd` prüft Armlängen, Füße, Bewegungstempo und freien Weg für das Auto. Der Wagen hebt sich um 18,8 cm. Bremsscheiben, Sättel und Naben bleiben am Fahrzeug. Erst nach allen vier Rädern und dem Absenken zählt der Wechsel. Bei der Freigabe kehrt die gewählte Fahrkamera zurück.

## MOZA R3 und Schaltwippen

Die Windows-Erweiterung liest ein Lenkrad und beide Pedale an dessen Basis über DirectInput 8. Ein Hintergrundthread sucht beim ersten Bedarf und bei Änderungen der angeschlossenen HID-Geräte nach einer Basis. Er liest dabei nur Gerätekennungen. Die eigentlichen Achsen, Tasten und Lenkmomente bleiben an das aktive Spielfenster gebunden. Unter F3 kannst du die Suche jederzeit erneut starten. Zum Fahren mit dem R3 verwende den PC-Modus und denselben Drehbereich in MOZA Pit House und im Spiel. Standard sind 540°. Unter **F3** lernst du die Mittelstellung, beide Anschläge, Gas, Bremse und die gemeinsame Ruhestellung ein. Die Belegung der Achsen und ihre Richtung ergeben sich aus diesen Messungen. Erst nach einer kurzen Ruhephase werden die Werte übernommen. Kalibrierung, Tasten, Drehbereich und Totzonen werden pro Gerätemodell gespeichert.

Unter **Tasten belegen** wählst du „Hochschalten“ und drückst die rechte Schaltwippe. Weise der linken Wippe „Herunterschalten“ zu. **E** und **X** schalten mit der Tastatur. **F2 → Getriebe** schaltet zwischen Automatik und manueller Gangwahl mit automatischer Kupplung um. Die Automatik erlaubt einen Eingriff für bis zu 3,2 Sekunden. Beim Anhalten und an der Drehzahlgrenze übernimmt sie früher. Der Schutz vor zu hohen Drehzahlen prüft sowohl die Fahrgeschwindigkeit als auch die Drehzahl der Antriebsräder. **G** schaltet im Stand bei gelöstem Gaspedal den Rückwärtsgang ein und aus.

Das Spiel aktiviert Force Feedback nur auf ausdrückliche Auswahl für die laufende Sitzung. Der native Code begrenzt das Signal auf 32 % und setzt die Laufzeit eines Effekts auf 85 ms. Bei Pause und Fokusverlust wird der Effekt gestoppt. Die Softwaretests verwenden simulierte Achsen und Lenkmomente. Das Verhalten an einer physischen R3-Basis konnte bei der Erstellung nicht geprüft werden.

Die fertige x64-Bibliothek und die GDExtension-Konfiguration liegen in `game/bin`. Für einen Neubau schließt du die laufende Spiel- und Editorinstanz und startest `native\build.cmd` mit installierten Visual Studio 2022 C++ Build Tools, MSVC x64 und Windows SDK. Das Skript übersetzt die DLL, führt die nativen Prüfungen aus und verwendet die Schnittstellendefinition von Godot 4.5.1. Die DLL läuft damit auch unter Godot 4.8. Beim Windows-Export wird die Bibliothek neben die EXE kopiert.

## Modellwahl und Kamera

| Auto | GLB im Ordner game/assets/models | Radstand | Radius der Reifen | Antrieb im Spiel |
| --- | --- | --- | --- | --- |
| Vela GT | vela.glb | 2,766 m | 353 mm | Mittelmotor, Hinterräder |
| Orsa 8 | orsa.glb | 2,857 m | 353 mm | Frontmotor, Hinterräder |
| Kiro RS | kiro.glb | 2,624 m | 331 mm | Turbo, alle Räder |
| MIXAR Vanta 63 | vanta.glb | 2,950 m | 355 mm | V6 Biturbo, Hinterräder |
| LC-GT3 | lcgt3.glb | 2,700 m | 340 mm vorn, 352,5 mm hinten | V8 Frontmotor, Hinterräder |
| E-Klasse | eklasse.glb | 2,961 m | 352 mm | Sechszylinder Turbo, alle Räder |

Vela, Orsa, Kiro und Vanta haben ein GT-Cockpit mit Carbonoberflächen, Tastenlenkrad, vier Drehreglern, zwei Bildschirmen und einem Schaltpult mit zwölf Leuchtringen. Die gemeinsamen Teile entstehen in `build/gt_station.py`, das Carbongewebe zeichnet `twill.gdshader`. Die drei Sportwagen teilen sich den Innenraum mit eigener Motorhaube und eigenem Schriftzug. Der Vanta nutzt die angepasste Fahrgastzelle aus dem bereitgestellten Modell. Seine Kamera liegt 125 mm links der Fahrzeugmitte. Der LC-GT3 behält sein Originalcockpit. Im Rennen zeigen dessen Bildschirme laufende Werte. Die Bildschirme und die Schaltleuchten verwenden aktuelle Messwerte. Die Tasten und Regler im Modell sind Ausstattung ohne Funktion. Die Seitenflächen und der Rückfahrmonitor nutzen Ausschnitte derselben Heckkamera. In der gewölbten Frontscheibe läuft der Einarmwischer über acht Zwischenformen und seine mittlere Basisform.

Die E-Klasse ist die E 220 d Limousine der Baureihe W214 mit dem Innenraum der AMG Line. Antrieb und Fahrdaten sind im Spiel die eines Sechszylinders mit Allrad. `build/eklasse` baut sie nach der Maßzeichnung und den Maßen des Herstellers, Einzelheiten nach Fotos. Beides liegt dem Projekt nicht bei. `flaeche.py` formt die Außenhaut als Fläche aus wenigen Kurven, in Metern und mit dem Ursprung am Boden zwischen den Achsen (`FOLD_I` und `FOLD_O` sind die Kanten der Motorhaube, `SECT` ist der Querschnitt der Seite), `kontur.py` und `haut.py` teilen sie in Bleche, Glas und Leuchten (Ansichten `E` und `H` sind Umrisse in Metern von vorn und hinten, `F` und `R` verzerrte Fotos, `G` und `Q` die Scheiben), `teile.py`, `anbau.py` und `rad.py` ergänzen Anbauteile und Räder, `gitter.py` das Kühlergitter nach der Maßzeichnung, `innen.py` den Innenraum, `dachkonsole.py` die Bedieneinheit am Dach und die Sonnenblenden, `lenkrad.py` das Sportlenkrad L5C. Dessen Durchmesser (370 mm) und Kranz (29 mm breit, 42 bis 44 mm tief) sind Werksangaben, die übrigen Maße sind aus mehreren Aufnahmen gemeinsam ausgeglichen. Nach einer Änderung am Kranz rechnet `handgriff.py -- c` den Griff neu, `RIM` in `src/arms.gd` enthält den Abstand des Kranzes von der Achse. `src/kombi.gd` zeichnet das Display hinter dem Lenkrad, `src/zentral.gd` den Bildschirm in der Mitte. Die Fahrdaten sind auf die GT-Wagen abgestimmt. `CREST` ist die Kante der hinteren Stoßstange, `lid` in `teile.py` setzt den Kofferraumdeckel tiefer und knickt ihn bei `FOLD` unter dem Kennzeichen. Dach, Scheiben und Säulen folgen der Maßzeichnung: `cabin` ist die halbe Breite des Dachaufbaus über der Höhe, `PILLAR` die Kante der Frontscheibe an der A-Säule, `BELT` der Absatz unter den Seitenfenstern, `BACK` in `kontur.py` der Umriss der Heckscheibe.

Die Kopfbewegung reagiert auf Längs- und Querbeschleunigung, Gierrate, Federbewegung und Stöße. Die Stärke lässt sich ausschalten oder in drei Stufen wählen. Der Fahrer nutzt den Körper der Mechaniker. `src/pilot.gd` setzt ihn je Auto in den Sitz, führt beide Hände am Lenkrad und die Füße an den Pedalen. Im Cockpit zeigt dieselbe Figur nur Hüfte und Beine. Lenkrad und Hände sind dort 9 % größer als in Wirklichkeit, im LC-GT3 4 %, in der E-Klasse in Originalgröße (`SIZE`, `SIZE_LC` und `SIZE_ROAD` in `src/cockpit.gd`). Im Cockpit halten zwei anatomische Hände den Kranz. `build/handgriff.py` berechnet den Griff jedes Fingers am echten Lenkradmodell, `build/lenkhand.py` schneidert Handschuh und Ärmel. `src/arms.gd` führt Schulter, Ellbogen, Unterarm und Finger passend zum Lenkwinkel. Der rechte Zeigefinger zieht beim Hochschalten die Wippe, der linke beim Herunterschalten. Das sichtbare Lenkrad folgt der Eingabe mit Trägheit und rüttelt auf den Randsteinen. Die Fahrphysik bleibt davon unberührt. Mit aktiver Lenkradsteuerung folgt das virtuelle Lenkrad ohne Verzögerung dem kalibrierten Drehbereich. Ab etwa einer halben Umdrehung greifen die Hände nacheinander um, eine bleibt immer am Kranz. In der E-Klasse arbeiten sie schon früher im Wechsel und folgen dem unten flachen Kranz, jede auf ihrer Seite (`src/greifen.gd`), und der rechte Fuß wechselt zwischen Gas und Bremse. Die Handfläche gibt um den Kranz bis 14 Grad nach, damit das Handgelenk nicht abknickt. Von außen trägt jedes Auto das Lenkrad aus seinem Cockpit, es dreht sich mit den Händen des Fahrers. Unter F2 lassen sich die Hände für das echte Lenkrad ausblenden.

## Fahrverhalten und Schäden

Die Simulation rechnet mit festen Teilschritten von 1/120 s. Für den Bruchteil eines Schritts bis zum aktuellen Bild berechnet die Darstellung die Position und Drehung von Fahrzeug, Rädern und Kamera aus dem letzten Bewegungszustand. Die Vorschau reicht weniger als 8,34 ms voraus. Als Grundlage für Kollisionen und Zeiten zählt weiter der feste Simulationsschritt. Position, Bewegungsrichtung und Drehung werden in der horizontalen Ebene integriert. Die Streckenkoordinaten dienen der Auswertung von Streckenbelag, Steigung, Querneigung, Randsteinen, Leitplanken und Runden. Das Spiel lenkt das Spielerauto nicht zur Streckenmitte. Hilfen für ABS, Traktion und Stabilisierung sowie die optionale Kurvenbremse können unabhängig voneinander eingestellt werden.

Bei einer Bremsung mit ABS reduziert jedes Rad seinen Bremsdruck entsprechend dem benötigten Seitenhalt. Die verfügbare Seitenkraft hängt von der erreichten Längskraft am Reifen ab. Du kannst mit der normalen Bremse gleichzeitig verzögern und einlenken. Bei ausgeschaltetem ABS bleiben blockierende Räder möglich. Die Handbremse wirkt weiter auf die Hinterräder.

Die vier Räder haben eigene Drehzahlen und Schlupfwerte. Längs- und Querkräfte teilen sich den verfügbaren Reifengrip. Lastwechsel, Antrieb, Handbremse, Nässe, Windschatten und Schäden ändern das Verhalten. Der Aufbau reagiert auf Federn, Wanken und Nicken. Bei Zusammenstößen entstehen Drehimpulse aus der Lage des Kontaktpunkts. Das ist eine Fahrdynamik für ein Spiel mit frei abgestimmten Fahrzeugdaten. Die Bewegung in der Höhe folgt der Strecke. Die Schäden kombinieren vorbereitete Verformungen mit lokalen Beulen und Materialeffekten. Die Schwere wächst stärker als das Tempo des Aufpralls: Ein Streifen kostet vor allem Lack. Die Reifenkennlinie der Hinterachse und eine Gierdämpfung halten den Wagen auch ohne ESC gutmütig, `test/handling.gd` prüft das mit sieben Störungen für alle Autos. Eine vollständige dreidimensionale Mehrkörpersimulation oder ein numerisches Crashmodell würde darüber hinausgehen.

**Esc → Fahrzeugzustand** öffnet die Inspektion. Mit A und D drehst du den Wagen. **Tab** schaltet die acht Seiten mit 32 Schadensbereichen durch. **F** repariert das Auto in 2,5 Sekunden bei laufender Rennzeit. **R** richtet es neu aus und erhält die Schäden.

## In Blender arbeiten

Öffne eine Datei in `Blender-Szenen` und drücke F12 für die vorbereitete Kamera. Die Texturen sind gepackt. Z öffnet die Auswahl für die Materialvorschau.

- `Mixar_Vanta_63.blend`, `Vela_GT_06.blend`, `Orsa_8.blend` und `Kiro_RS.blend` enthalten die jeweiligen Spielmodelle mit drehbaren Rädern, separaten Bremsen, Bauteilen, Materialien und einer Studiobeleuchtung. Die Sammlungen sortieren die Teile nach Funktion.
- `LC_GT3.blend` und `LC_GT3_Cockpit.blend` enthalten die Spielfassung des LC-GT3 mit Schadensregler und das Originalcockpit mit beweglichem Lenkrad und Wischer. Beachte die Lizenz in `game/licenses/LC-GT3.txt`.
- `Vanta_Cockpit.blend` enthält den Innenraum des Prototyps. Die Bildschirme zeigen Beispielbilder aus dem Spiel. Du kannst sie im Material der Anzeige austauschen. Die Formschlüssel des Wischers reichen von `Bogen_-4` bis `Bogen_4`. Drehe das Lenkrad um seine lokale Y-Achse.
- `Vela_Cockpit.blend` enthält das gemeinsame Sportwagen-Cockpit, den Wischer, die Außenspiegel und beide Bildschirme mit Beispielbildern. Die Schriftzüge für Orsa und Kiro sind ausgeblendet enthalten. Im fahrenden Spiel kommt jeweils die echte Haube des gewählten Autos zum Einsatz.
- `Fahrerarm.blend` enthält den rechten Arm des Fahrers mit Handschuh, Ärmel und allen Gelenken am Lenkrad. Den linken Arm spiegelt das Spiel beim Laden.
- `Boxenteam.blend` enthält den kompletten Radwechsel am Vanta in Box 06. Mit der Leertaste spielst du die Bilder 1 bis 258 ab. Die sieben Markierungen zeigen die Arbeitsschritte. Die erste Kamera folgt den Einstellungen aus dem Spiel. Zwei weitere Kameras zeigen die Gesamtansicht und die Radnabe. Jede Fahrzeugseite hat eine eigene Sammlung mit beiden Rädern und dem Mechaniker, dessen Gelenke den aufgezeichneten Bewegungen folgen.
- `Silbersee_Module.blend` enthält die Modelle für Bäume, Zuschauer, Streckenobjekte und Gebäude. Godot verteilt die Instanzen per MultiMesh.
- `Nordschleife.blend` enthält die 20,832 km lange Strecke mit Start und Ziel an T13. Sieben Kameras, zwei verformbare Autos, die bearbeiteten Gelände- und Gebäudedaten sowie Instanzen für die Vegetation und Pfosten sind enthalten. Die Vorlagen der Geometry Nodes stehen in Sammlung 80.
- `Silbersee_Rundkurs.blend` enthält drei Szenen. „01 Rundkurs“ zeigt den Kurs mit Vela und Vanta am Start. „02 Cockpit“ zeigt eine Fahrerperspektive aus dem Sportwagen. „03 Vanta 63“ zeigt die Startaufstellung aus dem Rennprototyp. Die Kameras und die Landschaft sind für Standbilder eingerichtet. Die interaktiven Wettereffekte, Instrumente und Wettrennen laufen in Godot.

### Verformungen einstellen

1. Wähle im jeweiligen Fahrzeug das Objekt **Schadensregler**. In der gemeinsamen Streckenszene gibt es zusätzlich **Schadensregler • 63** für den Vanta.
2. Öffne in den Objekteigenschaften die benutzerdefinierten Eigenschaften und ändere die Regler von 0 bis 1. Kombiniere beispielsweise `Front_L`, `Kotfluegel_L` und `LichtVL`. Blender-Treiber verteilen die Werte auf die betroffenen Meshes.
3. Für einen direkten GLB-Export stelle alle Regler auf 0, behalte die Namen der Teile und Formschlüssel bei und exportiere nur die Fahrzeug-Meshes. Verwende Y als Hochachse für glTF. Die Formschlüssel und ihre Normalen bleiben aktiv. Wende beim Export keine weiteren Modifikatoren auf die Verformungen an.
4. Zum Neuaufbau der beiden Detailstufen ist der Weg über die folgenden Skripte am einfachsten. Nach einer Änderung des Radstands oder Reifendurchmessers aktualisiere auch `spec.gd` und die zugehörigen Verformungsfelder in `build/damage.py`.

## Dateien

| Unter game | Aufgabe |
| --- | --- |
| src/main.gd, src/ui.gd | Menüs, Eingaben, Rennablauf, lokale Einstellungen und Bestzeit |
| src/spec.gd, src/dynamics.gd | Fahrzeugdaten, Reifen, Lastwechsel, Antrieb, Federung und Fahrhilfen |
| src/race.gd, src/contact.gd | Gegner, Runden, Kontaktpunkte und Impulse |
| src/update.gd | Abfrage, Download und Einbau neuer Versionen |
| src/pilot.gd | Fahrerfigur im Sitz und Beine im Cockpit |
| src/gras.gd, shaders/gras.gdshader, shaders/wiese.gdshaderinc | Grashalme rund um die Kamera und gemeinsame Wiesenfarbe |
| shaders/boden.gdshaderinc, assets/boden | Fotoscans für Wiese, Waldboden, Fels, Beton und Asphalt als Texturstapel |
| src/pit.gd, src/paddock.gd, src/crew.gd | Boxengasse, Verschleiß, Hilfslenkung, Wagenheber und animierte Radwechsel |
| src/room.gd, src/session.gd, src/network_car.gd | Räume, Spieler, Bots, Startfreigabe, Zielzeiten und Darstellung fremder Fahrzeuge |
| src/traffic.gd | Positionsvorhersage, Kontaktbestätigung, Impulsübertragung und seitliche Warnungen |
| src/course.gd, src/world.gd, src/eifel.gd | Streckenprofile, Gelände, Gebäude, Streckenausstattung und Mehrfachinstanzen |
| src/wheel.gd, bin/lenkrad.gdextension | DirectInput, Kalibrierung, Tasten und Lenkmomente |
| src/vehicle.gd, src/damage.gd, src/debris.gd | Modelle, Verformung, Lichtausfälle, lose Teile und Glassplitter |
| src/chase.gd, src/head.gd | Kameras, Kopfbewegungen und Rückblick |
| src/arms.gd, src/griffe.gd, src/greifen.gd | Arme, Hände, Griffe und Schaltwippen, Nachgreifen am Kranz der E-Klasse |
| src/cockpit.gd, src/dash.gd, src/wheel_tft.gd | Lenkbewegung, Instrumente, Wischer und Heckkamera |
| src/strahlen.gd, src/strahlen_*.gd, shaders/strahlen | Raytracing: Strahlen auf der Grafikkarte für Spiegelungen, Schatten und indirektes Licht |
| src/air.gd, src/weather.gd | Fahrtwind, Luftwiderstand, Windschatten, Gischt, Nebel, Regen, SDFGI und Reflexionssonde |
| src/audio.gd, default_bus_layout.tres, src/skids.gd | Motorsound mit zehn Drehzahlstufen je Auto unter Last und im Schub, Mischung außen und im Cockpit, Umgebungsgeräusche und Reifenspuren |
| shaders/sky.gdshader, shaders/lake_mist.gdshader | Dichtefeld für Wolken und bodennahe Nebelbänke |
| shaders/paint.gdshader, shaders/wear.gdshader | Lack, Wassertropfen, lokale Beulen und Abrieb |
| shaders/asphalt.gdshader, shaders/landscape.gdshader, shaders/lake.gdshader | Wasserfilm, Fahrbahn, Gelände und See |
| shaders/windscreen.gdshader, shaders/glass.gdshader | Tropfen, Wischfeld, Fenster und Glasbruch |

Die Daten des Silbersees und der gemeinsamen Wolken liegen in `game/assets`. Unter `game/assets/eifel` stehen die Dateien der Nordschleife. `wald.dat` enthält rund 307.000 Bäume, jeden an seiner vermessenen Stelle mit Höhe, Kronenbreite, Art und Farbton. Ferne Bäume sind Karten in festen Kacheln von 256 m. Um die Kamera setzt `eifel.gd` die 32-m-Zellen je Baumart zu einem MultiMesh zusammen (nah, mittel, Schatten), die Shader blenden die Stufen Baum für Baum über. `boden.webp` ist die Bodenfarbe aus dem Luftbild mit 1 m je Pixel, ohne Bäume, Autos und Schatten. `boden_art.webp` unterscheidet Asphalt, Schotter, Acker und Wald. `umgebung.dat` enthält geparkte Fahrzeuge, Lampen, Masten, Leitungen, Zäune, Hecken, Schranken und Rastplätze. `course.dat` enthält 27.776 Messstellen und `sectors.dat` die Abschnitte. Die übrigen Dateien enthalten Streckenoberflächen, Gelände, Gebäude und Instanzdaten für die Darstellung. Die Schriften für Godot stehen als FontFile-Ressourcen in `game/assets/typography`. Die TTF-Dateien in `game/assets/fonts` dienen dem Modellbau und den Texturskripten. Die Datei `.gdignore` hält sie vom erneuten Spielimport ausgenommen.

## Daten neu erzeugen

Die spielbereiten Daten liegen bereits vollständig vor. Die folgenden Befehle ersetzen die jeweils erzeugten Daten. Arbeite bei eigenen Änderungen mit einer Kopie. Für die Python-Skripte brauchst du NumPy und Pillow. Die Blender-Aufrufe nutzen Blenders Python. Führe sie im entpackten Projektordner aus.

```text
python build/surfaces.py
python build/wear.py
python build/needles.py
python build/boot.py
python build/clouds.py
python build/landscape.py
python build/sound.py
blender --background --factory-startup --python build/vela.py -- vela
blender --background --factory-startup --python build/vela.py -- orsa
blender --background --factory-startup --python build/vela.py -- kiro
blender --background --factory-startup --python build/cockpit.py
blender --background --factory-startup --python build/handgriff.py
blender --background --factory-startup --python build/lenkhand.py
blender --background --factory-startup --python build/vanta.py -- body
blender --background --factory-startup --python build/vanta.py -- cockpit
node build/lcgt3/unpack.cjs
blender --background --factory-startup --python build/lcgt3/source.py
blender --background --factory-startup --python build/lcgt3/adapt.py -- cabin
blender --background --factory-startup --python build/lcgt3/adapt.py -- body
blender --background --factory-startup --python build/props.py
blender --background --factory-startup --python build/assembly.py -- car
blender --background --factory-startup --python build/assembly.py -- orsa
blender --background --factory-startup --python build/assembly.py -- kiro
blender --background --factory-startup --python build/assembly.py -- cockpit
blender --background --factory-startup --python build/assembly.py -- vanta
blender --background --factory-startup --python build/assembly.py -- vanta_cockpit
blender --background --factory-startup --python build/assembly.py -- lcgt3
blender --background --factory-startup --python build/assembly.py -- lc_cockpit
blender --background --factory-startup --python build/assembly.py -- kit
blender --background --factory-startup --python build/circuit.py
```

Für den LC-GT3 brauchst du zusätzlich Node.js. Die neuen Blender-Arbeitsdateien landen in `blender/Szenen`, die GLB-Exporte in `game/assets/models`. Die mitgelieferten Blender-Szenen im separaten Ordner bleiben bei diesem Ablauf erhalten. Die Streckenberechnung verwendet zusätzlich `build/silbersee.npz`. Ein Blender-Umbau des Geländes ändert die Fahrphysik erst nach einem entsprechenden Abgleich der Streckendaten.

### E-Klasse neu erzeugen

`build/eklasse/licht.py` baut Scheinwerfer und Rückleuchten. Jedes Teil ist in den Bildpunkten einer Nahaufnahme gezeichnet. Die Kamera der Aufnahme ist aus dem Lampenumriss berechnet, deshalb liegt jeder Punkt auf einem Strahl und sitzt in seiner Tiefe hinter dem Glas. Die Fotos liegen dem Projekt nicht bei. `build/eklasse/esche.py` zeichnet das dunkle Eschenholz der Zierteile (`esche_c.png`, `esche_n.png`).

```text
python build/eklasse/haut.py work/haut.npz
blender --background --factory-startup --python build/eklasse/bau.py -- aussen export work/haut.npz
blender --background --factory-startup --python build/eklasse/bau.py -- innen export work/haut.npz
python build/schaden.py eklasse eklasse_lod eklasse_cockpit
```

Lege den Ordner `work` vorher an. Die Skripte speichern dort auch `roh.blend` und `innen.blend`. `build/eklasse/szene.py` macht daraus die Arbeitsdateien `E_Klasse.blend` und `E_Klasse_Cockpit.blend` mit Kamera, Licht und Schadensregler.

### Verformungen, Wiese und Fahreranzug neu erzeugen

`build/schaden.py` schreibt die Verformungsfelder aus `build/damage.py` in alle fertigen GLB-Dateien, ohne die Autos neu zu bauen. Danach importiert Godot die Modelle neu. Die mitgelieferten Blender-Szenen enthalten noch die Verformungen und Boxenbewegungen von Version 4.5.0.

```text
python build/schaden.py
python build/fahrer_farbe.py
godot --headless --path game --script ../build/gras.gd
```

`build/gras.gd` misst den Boden neben beiden Strecken und speichert ihn in `game/assets/gras0.dat` und `gras1.dat`. Starte es nach jeder Änderung an Asphalt, Boxengasse oder Gelände neu. `fahrer_farbe.py` färbt den Anzug der Mechaniker für den Fahrer um.

### Oberflächen neu erzeugen

Zehn Fotoscans in 4096 Pixeln bilden Wiese, Laub, Moos, Schotter, Acker, Fels, Beton, Asphalt, alten Asphalt und Granit. `scans_holen.py` lädt sie von Poly Haven und ambientCG, `scans_packen.py` fasst je Scan zwei Bilder zusammen und `scans_packen.gd` speichert sie mit BC7 in `game/assets/boden`. Die Reihenfolge steht in `weather.gd` und `boden.gdshaderinc` und muss übereinstimmen.

`oberflaechen.py` berechnet Leder, Mikrofaser, Lack, Metall und Carbon, `eklasse/esche.py` das Eschenholz. Alle Autos teilen sich diese Bilder aus `game/assets/surface`. Blender bettet sie beim Export wieder ein. Starte deshalb nach jedem GLB-Export `texturen_teilen.py`.

```text
python build/scans_holen.py geo/scans
python build/scans_packen.py geo/scans geo/scans/pack
godot --headless --path game --script ../build/scans_packen.gd -- ABSOLUTER_PFAD/geo/scans/pack
python build/oberflaechen.py
python build/texturen_teilen.py
```

### Boxenteam und Reifenwechsel neu erzeugen

Die spielbereiten Dateien liegen bereits bei. Nach einer Änderung der Fahrzeugmodelle erzeugt `box_wheels.py` aus den sechs GLB-Dateien die getrennten Felgen, Reifen und Bremsscheiben des Boxenstopps. Die Radmaterialien übernimmt das Spiel vom jeweiligen Fahrzeug. `schneiderei.py` legt den Rennanzug per Stoffsimulation über den Grundkörper, `mechaniker.py` baut daraus mit Helm, Ausrüstung, Bemalung (`bemalung.py`) und Gelenken die Figur. `boxenteam.py` erstellt Werkstatt, Schlagschrauber und Luftheber. Die Requisiten liegen in `build/source/werkstatt`. Die Bewegungen kommen aus `crew.gd`. `box_show.py` überträgt die exportierten Gelenkpositionen in eine eigene Blender-Szene. Die aufgezeichneten 258 Bilder liegen in `build/box_moves.json`.

```text
python build/werkzeug.py
python build/box_wheels.py
blender --background --factory-startup --python build/schneiderei.py
blender --background --factory-startup --python build/mechaniker.py
blender --background --factory-startup --threads 2 --python build/boxenteam.py
godot --headless --path game --import
godot --headless --path game --script ../test/box_movie.gd -- ../build/box_moves.json
blender --background --factory-startup --threads 2 --python build/box_show.py
blender --background --factory-startup --threads 2 --python test/crew_blend.py
```

Die Filmaufnahme verwendet das Spiel mit automatisierten Eingaben. Sie zeigt die Ausfahrt und springt dann zum Ende der zweiten Runde. Erstelle vorher die Ordner `captures` und `release`. Der Recorder begrenzt die tatsächliche Renderlast, die Ausgabe läuft mit 30 Bildern pro Sekunde.

```text
godot --path game --windowed --resolution 1152x648 --fixed-fps 30 --script ../test/box_movie.gd --write-movie ../captures/service4.avi
blender --background --factory-startup --threads 2 --python build/service_movie.py -- convert
blender --background --factory-startup --threads 2 --python build/service_movie.py -- verify
```

### Multiplayer-Vorschau aufnehmen

Die kurze Vorschau verwendet ein lokales WebSocket-Spiel mit zwei automatisch gesteuerten Fahrern und vier Bots. Die Einladung bleibt in der Aufnahme verdeckt. Die Eingaben sind festgelegt. Zwei Schnitte versetzen das Feld aus der Boxengasse auf die Döttinger Höhe und von der Cockpitfahrt zum Auffahrunfall. Die Physik und die Schäden entstehen im Spiel.

```text
godot --path game --windowed --resolution 1152x648 --fixed-fps 30 --script ../test/race_clip.gd --write-movie ../captures/party41.avi
blender --background --factory-startup --threads 2 --python build/service_movie.py -- party convert
blender --background --factory-startup --threads 2 --python build/service_movie.py -- party verify
```

### Nordschleife in Blender neu aufbauen

Du kannst `Blender-Szenen/Nordschleife.blend` ohne Vorbereitung öffnen. Die folgenden Befehle sind nur für den Neuaufbau gedacht. Sie verwenden die fertigen Streckendaten und brauchen keine Netzverbindung. Erzeuge vorher wie oben beschrieben die Blender-Modelle für Vela, Vanta und die Silbersee-Module. Installiere für `editable.py` zusätzlich SciPy und zstandard in deiner normalen Python-Umgebung.

```text
blender --background --factory-startup --python build/eifel/props.py
blender --background --factory-startup --python build/eifel/silhouettes.py
python build/eifel/editable.py
blender --background --factory-startup --python build/eifel/scene.py
```

### Optionaler Neuaufbau der Strecke aus Vermessungsdaten

`build/eifel/route.json` enthält den verwendeten Streckenauszug. `tiles.json` führt die 134 Kacheln des Landesamts für Vermessung und Geobasisinformation Rheinland-Pfalz mit URL, Größe und SHA-256 auf. Der Download umfasst rund 1,84 GB. Für Arbeitsraster und Zwischenergebnisse sind mehrere weitere Gigabyte nötig. Diese Rohdaten werden für die Fahrt und den normalen Godot-Import nicht benötigt. Der Anbieter kann Kacheln aktualisieren. Bei einer Abweichung der Prüfwerte meldet das Skript die betreffende Datei.

Dafür brauchst du Python 3.11 oder neuer mit NumPy, Pillow, SciPy, pyproj, rasterio mit JPEG-2000-Unterstützung, lxml, Shapely ab 2.1 und zstandard. Die Skripte rechnen in ETRS89 / UTM 32N. Der lokale Ursprung liegt bei Ost 355000, Nord 5580500 und Höhe 450 m.

```text
python build/eifel/fetch.py
python build/eifel/fetch.py --verify
python build/eifel/prepare.py
python build/eifel/survey.py
python build/eifel/leitplanken.py
python build/eifel/terrain.py
python build/eifel/track.py
python build/eifel/flaechen.py
python build/eifel/buildings.py
python build/eifel/planting.py
python build/eifel/instances.py
python build/eifel/baumstand.py
python build/eifel/kronen.py
python build/eifel/baumart.py
python build/eifel/bodenbild.py
python build/eifel/wald.py
python build/eifel/fahrzeuge.py
python build/eifel/umbau.py
python build/eifel/textures.py
python build/eifel/pitlane.py --apply
```

Zum Schluss misst `godot --headless --path game --script ../build/gras.gd -- 1` den Boden für die Grashalme. `leitplanken.py` sucht Leitplanken und Zäune im Höhenmodell, `kronen.py` und `baumart.py` bestimmen jede Baumkrone und trennen Nadel- von Laubbäumen (in der Gegenprobe rund 90 % richtig). `fahrzeuge.py` findet geparkte Fahrzeuge im Luftbild, `fahrzeuge_hand.json` ergänzt verdeckte. `umgebung.json` ist der dafür verwendete Auszug aus OpenStreetMap. `baeume_bild.py`, `baeume.py` und `parkplatz.py` bauen die Modelle in Blender. `Nordschleife.blend` zeigt noch die frühere Bepflanzung.

Danach kannst du die vier Befehle aus dem Abschnitt zum Blender-Neuaufbau wiederholen. Höhen und Vegetationsdichte basieren auf den Rastern des Landes. Aus den Gebäudehüllen des LoD2-Modells entstehen vereinfachte Wände und Dachflächen. Fahrbahn, Querneigung, Leitplanken, Streckenobjekte und das Karussell wurden für das Spiel ausgearbeitet. Die Breite des befahrbaren Bereichs, der Höhenverlauf und die Randsteine wirken auf die Räder.

## Prüfungen

Nach dem ersten Godot-Import kannst du im Projektordner diese Tests starten. Die Tests für den Mehrspielerbetrieb verwenden hier nur lokale Verbindungen. `rooms.gd` prüft mit `motion` eine Folge bewegter Autos und eine Pause im Datenstrom. `friends.gd` lädt zwei Spielinstanzen mit Menü, Rennen, Zieleinlauf und erneutem Start. Die langen Rundenprüfungen benötigen einige Minuten.

```text
godot --headless --path game --script ../test/native_room.gd
godot --headless --path game --script ../test/pit_rules.gd
godot --headless --path game --script ../test/pit_sound.gd
godot --headless --path game --script ../test/sound.gd
python test/sound_probe.py
godot --headless --path game --script ../test/box_scene.gd
godot --headless --path game --script ../test/pit_network.gd
godot --headless --path game --script ../test/multiplayer_grid.gd
godot --headless --path game --script ../test/rooms.gd -- motion
godot --headless --path game --script ../test/friends.gd
godot --headless --path game --script ../test/bot_grid.gd
godot --headless --path game --script ../test/traffic.gd
godot --headless --path game --script ../test/relay.gd
godot --headless --path game --script ../test/latency.gd
godot --headless --path game --script ../test/league.gd
godot --headless --path game --script ../test/trail_braking.gd
godot --headless --path game --script ../test/brake_controls.gd
godot --headless --path game --script ../test/pit_endurance.gd -- 1 3 party
godot --headless --path game --script ../test/pit_endurance.gd -- 0 3 grid
godot --headless --path game --script ../test/pit_endurance.gd -- 1 3 grid
godot --headless --path game --script ../test/physical.gd
godot --headless --path game --script ../test/traction.gd
godot --headless --path game --script ../test/grip.gd
godot --headless --path game --script ../test/motion.gd
godot --headless --path game --script ../test/aids.gd
godot --headless --path game --script ../test/paddles.gd
godot --headless --path game --script ../test/sim.gd
godot --headless --path game --script ../test/ring.gd -- 0 1 2 3 4 grid levels
godot --headless --path game --script ../test/ring.gd -- 0 1 2 3 4 wheel manual
godot --headless --path game --script ../test/wheel.gd
godot --headless --path game --script ../test/gt3.gd
godot --path game --script ../test/nord.gd
godot --path game --script ../test/playtest.gd
godot --path game --script ../test/crash.gd
godot --path game --script ../test/pilot.gd
godot --path game --script ../test/keys.gd
godot --path game --script ../test/benchmark.gd
```

Mit `gt3.gd` prüfst du die Cockpits aller sechs Autos. `arms.gd` misst die Arme und die Lenkbewegung: Griff am Kranz, Nachgreifen von Anschlag zu Anschlag, Pedale unter dem Fuß, Gelenkgrenzen, Reaktionszeit, Schaltwippen und gleiche Bewegung bei 30, 60 und 180 Bildern pro Sekunde. `hand_show.gd` nimmt Bilder der Hände auf, `saloon.gd` Menü, Regen und Lacke der E-Klasse. `schaerfe.gd` misst das Flimmern feiner Kanten. `suite.py` startet die Tests parallel gegen eine exportierte EXE. Mit Godot 4.8 exportierte Spiele beachten `--script` nicht. Lege deshalb die Godot-Konsolenversion als `tools/pruefer/Pruefer.exe` mit `RotkammLenkrad.dll` daneben ab, sie lädt das Paket aus der EXE. `umgebung.gd` prüft, dass die Umgebung der Nordschleife vollständig ist und nichts zwischen den Leitplanken steht. `strahlen.gd` prüft das Raytracing, `strahlen_probe.gd` einzelne Treffer, `strahlen_bild.gd` nimmt Vergleichsbilder auf. Mit `brake_controls.gd` prüfst du das Bremsen beim Lenken mit Tastatur und simulierten R3-Achsen. `trail_braking.gd` misst die Drehung beim Einlenken, das Gegenlenken und den Schlupf der Vorderräder auf trockener und nasser Fahrbahn. `bot_grid.gd` prüft freie und belegte Boxen mit mehreren Teilnehmern. `traffic.gd` und `relay.gd` prüfen Kollisionen zwischen Gastgeber, Gästen und Bots. `latency.gd` variiert die Zustellzeiten und das Bildintervall. `league.gd` fährt einen vollständigen Lauf über drei Runden am Silbersee mit zwei Spielinstanzen und vier Bots in Echtzeit. Mit `pit_endurance.gd -- 1 3 party` fährst du auf der Nordschleife ein Rennen mit fünf Bots. Diese Prüfungen nutzen lokale Verbindungen.

Mit `motion.gd` prüfst du die zurückgelegte Strecke von Karosserie und Kamera bei 60, 72, 90, 120, 144, 165, 240 Hz und unregelmäßigen Bildzeiten. `native/discovery_test.cpp` misst den Zeitbedarf der Gerätesuche im aufrufenden Thread, einschließlich Abbruch und Neustart.

Die grafischen Tests nutzen ein Fenster im Format 16 zu 9 und speichern ihre Bilder unter `captures`. `sim.gd` prüft am Silbersee sechs Modelle, drei Schwierigkeitsstufen und zwei Fahrbahnzustände. `ring.gd` prüft die Nordschleife. Die Zahlen wählen die sechs Fahrzeugmodelle aus. Mit `grid levels` treten fünf Gegner an. Mit `wheel manual` simuliert der Test ein kalibriertes R3 mit beiden Pedalen und den Wippen. Er gibt keine physischen Kräfte aus. `wheel.gd` prüft die Windows-Erweiterung, Kalibrierung, Tasten, Verbindungsabbruch und Rückkehr zur Tastatur. `pilot.gd` prüft die Kamerafederung bei 30, 60 und 144 Hz.

Die Vorschau zeigt 65 Sekunden automatisierte Fahrt in ausgewählten Streckenabschnitten mit 60 Bildern pro Sekunde. Lege vor der Aufnahme die Ordner `captures` und `release` an. Für die Zwischenaufnahme im AVI-Format sollte ausreichend Platz frei sein.

```text
godot --path game --windowed --resolution 1920x1080 --fixed-fps 60 --script ../test/preview.gd --write-movie ../captures/rotkamm3.avi
blender --background --factory-startup --python build/movie.py -- convert
```

## Neue Version veröffentlichen

Beim Start und im Multiplayer-Menü liest das Spiel die neueste Veröffentlichung des GitHub-Repositorys, das in `game/project.godot` unter `config/repository` steht. Ist dort nichts eingetragen, bleibt die Abfrage aus. Das Repository muss öffentlich sein, damit das Spiel ohne Anmeldung laden kann. `update.gd` vergleicht die Version, lädt das passende Teilpaket `Rotkamm-Teil-VERSION.zip` und setzt daraus mit den vorhandenen Dateien die neue Version zusammen. Jede Datei muss ihre SHA-256-Summe treffen. Passt etwas nicht oder fehlt das Teilpaket, lädt das Spiel `Rotkamm-Windows.zip`. Nach einer abgebrochenen Verbindung versucht es das Spiel nach 5, 15, 45 und 120 Sekunden erneut. Der Austausch passiert beim Beenden oder sofort über „Neu starten“. Ist „Updates automatisch laden“ unter F2 aus, wartet das Spiel auf einen Klick im Multiplayer-Menü oder auf den Update-Knopf im Hauptmenü (Taste U). Der Knopf sucht, lädt, bricht ab und startet mit der neuen Version neu (`press` in `update.gd`). Die Teilpakete baut `teil_update.py` aus den älteren Veröffentlichungen, `veroeffentlichen.py` ruft es auf. Scheitert der Austausch, stellt es die alten Dateien wieder her.

1. Erhöhe `config/version` in `game/project.godot` und die beiden Versionsangaben in `game/export_presets.cfg`. Ändert sich das Netzwerkprotokoll, erhöhe auch `VERSION` in `room.gd`.
2. Exportiere das Spiel und lass die Tests laufen.
3. Erzeuge die Pakete mit `pack.py` und `player_pack.py`.
4. `python veroeffentlichen.py "Kurze Beschreibung"` überträgt den Quellcode und legt die Veröffentlichung mit beiden Archiven an. Dafür brauchst du Git und die angemeldete [GitHub CLI](https://cli.github.com).

Die großen Blender-Szenen liegen nur in `Rotkamm-Projekt.zip`, weil GitHub Dateien ab 100 MB im Repository ablehnt.

## Quellen

Der Windows-Transport enthält [cloudflared 2026.12.2](https://github.com/cloudflare/cloudflared/releases/tag/2026.12.2) von Cloudflare unter Apache 2.0. Der Lizenztext steht in `game/licenses/Cloudflared-Apache-2.0.txt`. Spiel und Windows-Paket erwarten genau diese Programmdatei und die mitgelieferte `spiel.yml`. Die Prüfsummen stehen in `game/src/room.gd`. [Cloudflare beschreibt die Grenzen temporärer Tunnel](https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/).

Der MIXAR Vanta 63 beruht auf dem vom Nutzer bereitgestellten Projekt `race-car-from-code-main`. Der Originalordner mit den Quelldateien liegt unter `build/source`. Die Anpassung für die Spielversion wird in `vanta.py`, `vanta_cabin.py`, `vanta_source.py` und `suit.py` aufgebaut. Für den Originalgenerator nennt seine Anleitung Blender 5 oder neuer. Der Adapter nutzt die geometrischen Funktionen des Generators auch unter Blender 4.5.9 LTS. Details zur Herkunft und den Rechten stehen in `build/source/MIXAR-VANTA-63.txt`.

Der LC-GT3 ist ein Modell von [LibreCorsa](https://librecorsa.org). **LC-GT3 by LibreCorsa**, © 2026 Alp Yalay, AGPL-3.0-or-later mit zusätzlichen Bedingungen. Die Spielfassung wurde verändert. Ausgangsmodell, Skripte und Lizenztexte liegen in `build/lcgt3`, die Liste der Änderungen steht in `game/licenses/LC-GT3.txt`. Wer das Windows-Paket weitergibt, stellt dieses Projektarchiv derselben Version ebenfalls bereit und behält die Namensnennung bei.

Die E-Klasse wurde für ROTKAMM nach Fotos gebaut. Die Fotos liegen dem Projekt nicht bei. Mercedes-Benz, der Stern, AMG, E-Klasse und MBUX sind Marken der Mercedes-Benz Group AG. Es besteht keine Verbindung zu Mercedes-Benz, siehe `game/licenses/E-Klasse.txt`.

Die Nordschleife ist eine freie Nachbildung. Der Straßenverlauf basiert auf [OpenStreetMap, Relation 38566](https://www.openstreetmap.org/relation/38566). Gelände, Gebäude und Vegetationsdaten stammen aus dem [Open-Data-Angebot von Rheinland-Pfalz](https://lvermgeo.rlp.de/geodaten-geoshop/open-data). Vollständige Quellen und Bearbeitungshinweise stehen in `game/licenses/Nordschleife.txt`.

© OpenStreetMap-Mitwirkende, [ODbL 1.0](https://www.openstreetmap.org/copyright)

©GeoBasis-DE / LVermGeoRP 2026, dl-de/by-2-0, www.lvermgeo.rlp.de [Daten bearbeitet]

Die Requisiten der Werkstatt und die Fotoscans der Böden stammen von [Poly Haven](https://polyhaven.com) und [ambientCG](https://ambientcg.com), der Grundkörper der Mechaniker aus den [Human Base Meshes von Blender Studio](https://www.blender.org/download/demo-files/). Alles davon steht unter CC0. Die Liste steht in `game/licenses/Box-CC0.txt`.

Die Godot- und Barlow-Lizenztexte befinden sich ebenfalls in `game/licenses`. Vela, Orsa, Kiro und E-Klasse, der Silbersee, die Spielgeräusche und die Spiellogik wurden für ROTKAMM erstellt.
