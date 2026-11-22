# JugoUI Changelog

Komplettes Änderungsprotokoll für JugoUI - Ein modernes UI Addon für World of Warcraft.
Jede Version trägt einen Namen: `vX.Y.Z "Name"`.

---

## v1.9.1 "Tracker" (2026-11-22)

### Fixed
- **Quest-Tracker lief unten aus dem Bild** (hinter die Aktionsleisten): an JugoUIs Anker verschoben rechnet
  Blizzards Tracker seine Hoehe weiter so, als sass er oben am Bildschirmrand. Eine lange Liste ("Alle Ziele"
  mit vielen Quests) ragte deshalb ueber den unteren Rand hinaus. Der Tracker bekommt jetzt einen zweiten Ankerpunkt
  (unten rechts, gleiche x-Position wie der Anker): die Hoehe ergibt sich aus den Ankern, die Liste endet
  `Abstand zum unteren Bildschirmrand` Pixel ueber dem unteren Rand (Standard 200, Einstellungen > Quality of Life >
  Quest-Tracker; 0 = Blizzards Hoehe) und Blizzards Layout passt seinen Inhalt in den Rest ein. Mindestens 120 px
  Hoehe bleiben immer. Der Abstand folgt dem Anker beim Verschieben. Im Kampf wird nichts umgehaengt (wie bisher).

### Hinweise
- Nicht im Spiel geprueft: ich kenne Blizzards interne Hoehenberechnung des Trackers nicht genau. Ist die Liste weiter zu lang
  oder zu kurz, den Abstand anpassen.

---

## v1.9.0 "Manager" (2026-11-22)

Stufe 2 des Umbaus: ein **optionaler** Skin fuer Blizzards Cooldown-Manager im Look der Aktionsleisten.
Standardmaessig AUS (Einstellungen > Quality of Life > "Cooldown-Manager (Blizzard)").

### Added
- **Cooldown-Manager-Skin** (`Modules/CooldownSkin`, nur Retail): die vier Viewer (wichtige Cooldowns, Hilfs-Cooldowns,
  verfolgte Buffs als Symbole und als Leisten) bekommen die "Zelle": matter Koerper, 1-Pixel-Ring, zugeschnittenes
  Icon, eigene Schrift (Groesse 70-150 %), flache Balkentextur; Blizzards runde Maske und Rahmen-Overlay entfallen.
  Einzeln schaltbar: jeder Viewer, Ring, Zuschnitt, "Blizzard-Rundung entfernen".
- Neues Element **Cooldown-Manager** auf der Seite "Sichtbarkeit" (nur Alpha, wie die anderen).

### Wie das Modul Blizzards Frames schont
- Es wird nichts ersetzt und keine Blizzard-Funktion ueberschrieben; Hooks sind nur `hooksecurefunc`/`HookScript`
  (laufen nach Blizzards Code) und planen nur einen Durchlauf 50 ms spaeter (viele Aufrufe = ein Durchlauf).
- Ring und Hintergrund liegen auf eigenen Kind-Frames; der Zustand liegt in einer eigenen Tabelle, nicht als Feld
  an Blizzards Frames.
- Alles, was an einem Blizzard-Bereich geaendert wird (Icon-Ausschnitt, Anker, Masken, Overlay-Alpha, Schrift,
  Balkentextur), wird vorher gemerkt und beim Ausschalten oder bei abgeschalteten Optionen exakt zurueckgegeben.
- Jedes Feld wird vor der Benutzung geprueft, jeder Schritt laeuft unter `pcall`: die Feldnamen sind keine oeffentliche
  Schnittstelle. Heisst etwas anders, gibt es einfach keinen Skin statt eines Fehlers. Groesse, Position und Anzahl der
  Symbole bleiben Sache des Bearbeitungsmodus.

### Hinweise
- Nichts davon wurde im Spiel gesehen; die Feldnamen der Viewer (`Icon`, `Bar`, `Applications`, `ChargeCount` ...)
  stammen aus dem Gedaechtnis und sind unbestaetigt. Neue Tests: `Tools/tests/cdm_test.py` (52 Pruefungen, mit
  nachgebauten Viewern).

---

## v1.8.0 "Rules" (2026-11-22)

Stufe 1 des Umbaus nach dem Vorbild der grossen Addon-Suiten (EllesmereUI & Co.: Sichtbarkeitsregeln,
Profile pro Spezialisierung, Stil-Voreinstellungen, Rueckgabe der Spieleinstellungen). Es wurde kein
Code uebernommen: die Funktionen sind nach ihrer oeffentlich beschriebenen Idee neu geschrieben.

### Added
- **Sichtbarkeitsregeln** (neue Seite "Sichtbarkeit", `Core/Visibility.lua`): fuer Spieler-, Ziel- und
  Fokus-Frame, Pet/ToT/Boss, Raid-Frames, Buffs, Chat, Minimap, Datenleiste und Ziel-Tracker legst du fest,
  wann sie zu sehen sind: immer / nur im Kampf / nur ausserhalb / nur mit Ziel / im Kampf oder mit Ziel /
  nur in Gruppe / nur in Instanzen / nicht auf dem Reittier. Sonst blendet das Element aus (Durchsichtigkeit
  0-50 %, Ueberblendzeit, optional Einblenden bei Mausberuehrung). Es wird **nur der Alpha-Wert** veraendert:
  das ist auch im Kampf und an gesicherten Frames erlaubt, nichts wird angezeigt/versteckt/verschoben und
  nichts in Blizzards Tabellen geschrieben. Ein leichter Abgleich (5x pro Sekunde, nur solange eine Regel
  aktiv ist) korrigiert Frames, deren Modul den Alpha-Wert selbst zuruecksetzt.
- **Profil pro Spezialisierung** (Seite "Profile"): beim Wechsel der Spezialisierung wird das gewaehlte,
  bereits vorhandene Profil geladen; im Kampf erst danach. Die Zuordnung liegt pro Charakter (`db.char`),
  nicht im Profil, damit ein Profilwechsel nicht ihre Bedeutung aendert.
- **Stil-Voreinstellungen** (Seite "Allgemein"): Slate (Standard), Graphite, Glass, Midnight (mit blauem
  Akzent), Contrast. Sie aendern die gemeinsamen Flaechenwerte der "Zellen" (Aktionsleisten, Auren,
  Unit-Frames ...); vollstaendig nach `/reload`.
- **CVar-Protokoll + `/jugo restore`**: jede Spieleinstellung, die JugoUI aendert (Namensplaketten, Kamera,
  Kampftext, Cooldown-Zahlen, kombinierte Taschen, Chat-Klassenfarben, DR-Anzeige), wird mit ihrem
  urspruenglichen Wert gemerkt (kontoweit). `/jugo restore` setzt alles zurueck; gibt ein Modul den Wert
  selbst zurueck, verschwindet der Eintrag.
- Dropdowns in den Einstellungen koennen `{ value, label }`-Eintraege: der gespeicherte Wert ist dann
  sprachunabhaengig (die Beschriftung wird uebersetzt).

### Hinweise
- Nichts davon wurde im Spiel gesehen. Neue Tests: `Tools/tests/stage1_test.py` (66 Pruefungen).
- Nicht uebernommen (zu gross oder ohne Spieltest zu riskant): Damage-Meter, Freundesliste, Gruppensuche,
  Loot-Council, Optionen als nachladbares Zusatz-Addon. Als Naechstes geplant: ein optionaler, abgesicherter
  Skin fuer Blizzards Cooldown-Manager.

---

## v1.7.1 "Unblocked" (2026-11-09)

Meldung von CurseForge: "JugoUI has been blocked from an action only available to the Blizzard UI"
bei jedem Mausklick und jeder Taste, die ein Fenster oeffnet oder eine Aktionsleiste ausloest; nur
WASD ging noch. Auch nach Update und Zuruecksetzen der Einstellungen.

### Fixed
- **Ursache: `Core/Midnight.lua` ersetzte `UIErrorsFrame.AddMessage`** (auf jedem Retail-12.x-Client,
  unabhaengig von den Einstellungen) durch eine eigene Funktion, um Zeilen mit "tainted by JugoUI" aus
  der Fehleranzeige zu filtern. Blizzards eigener, gesicherter Code ruft `UIErrorsFrame:AddMessage`
  nach fast jedem fehlgeschlagenen Klick oder Tastendruck ("Zauber noch nicht bereit", "zu weit
  weg" ...). Dabei lief unsere unsichere Funktion, und jeder geschuetzte Aufruf danach im selben
  Ablauf wurde blockiert. Die Ersetzung ist entfernt; es wird nichts mehr in Blizzards Frames oder
  Tabellen geschrieben.
- **`Modules/CombatFade`**: die Option "Fehlertext filtern" hat dieselbe Methode ersetzt. Sie
  nimmt jetzt `UIErrorsFrame` vom Event `UI_ERROR_MESSAGE` und leitet die nicht unterdrueckten
  Meldungen ueber einen eigenen Listener durch einen *Aufruf* von `AddMessage` weiter (nichts wird
  ersetzt). Beim Ausschalten bekommt Blizzards Frame das Event zurueck; die QoL-Option "Fehlerfenster
  ausblenden" bleibt dabei erhalten.

### Added
- **Blockierte Aktionen werden protokolliert statt verschluckt**: `ADDON_ACTION_BLOCKED` /
  `ADDON_ACTION_FORBIDDEN` von JugoUI landen mit dem Namen der geschuetzten Funktion im Fehlerprotokoll
  (Einstellungen -> Debug). Blizzards eigenes Popup bleibt unangetastet.
- **API-Lint, neue Pruefung 7**: findet Zuweisungen an Widget-Methoden (`frame.AddMessage = function`,
  `Show`, `SetPoint`, `SetScript` ...). Neuer Test `Tools/tests/taint_test.py` (14 Pruefungen); er
  schlaegt mit dem alten Code fehl und besteht mit dem neuen.

### Hinweise
- Wer noch eine aeltere Version installiert hat (die Meldung kam nach dem "Update" weiter), muss
  diese Version einspielen. Treten blockierte Aktionen weiter auf: `/jugo taint on`, `/reload`,
  Fehler ausloesen, `Logs/taint.log` schicken (nennt die genaue Stelle).
- Nichts davon wurde im Spiel nachgestellt; die Ursache ist aus dem Code und dem Fehlerbild
  abgeleitet und im Test mit einem simulierten Frame bestaetigt.

---

## v1.7.0 "Cells" (2026-11-09)

Buffs, Debuffs und Unit-Frames sind komplett nach dem Vorbild der Action-Bars neu aufgebaut: ein
gemeinsamer Aufbau, die **Zelle**, fuer alles, was ein Symbol oder ein Frame ist.

### Die Zelle (`Util.AddCell`, `Util.CellTint`, `Util.CellIcon`, `Util.CellText`)
- Mattes Fuellung (`Surface.cell`) und ein **1px-Ring** (`Surface.ring`) um das Symbol; der Inhalt
  sitzt einen Pixel vom Ring entfernt und ist wie ein Zauber-Symbol zugeschnitten.
- Der Ring traegt den Zustand: Debuff-Typ, "abziehbar", Qualitaet, Klasse, Bedrohung. Alles andere
  bleibt neutral. Kein Schatten, kein Leuchten, kein Verlauf, kein zweiter Rand.
- Die Ecktexte sind einheitlich: Stapel/Taste oben rechts, Anzahl unten rechts, Restzeit unten mittig.
- Neue Flaechen-Token: `Surface.cell`, `Surface.ring`; `Surface.frame` und `Surface.border` zeigen
  darauf, damit alle Frames dieselben Werte haben.

### Changed
- **Action-Bars** (Blizzard-Leisten und eigene Leisten): bauen die Zelle ueber den Helper statt von Hand;
  Aussehen unveraendert, die eigenen Leisten bekommen den Ring statt des schwarzen Rahmens.
- **Buffs/Debuffs**: Blizzards Buff-/Debuff-Buttons, der Aura-Container und der eigene Renderer
  (PlayerBuffs) benutzen die Zelle; Debuffs faerben den Ring (rot, oder nach Debuff-Typ).
- **Unit-Frames**: der Frame ist eine Zelle. Der Akzentstreifen oben und der Trenner neben dem
  Portrait entfallen; stattdessen traegt der **Ring die Einheitenfarbe** (Einstellung
  "Klassenfarben-Akzente", gelb beim Entsperren). Portrait-Zelle, 1px Abstand, Lebens-Zelle; darunter
  ein schmaler Power-Balken mit 1px Abstand. Das Portrait hat nur bei Elite / Selten / Boss einen
  eigenen farbigen Ring. Aura-Symbole an den Frames sitzen in der Zelle (vorher ohne sichtbaren Rand).
- **Cast-Bars** (Spieler/Ziel/Fokus und die an den Unit-Frames): gleiche Zelle, kein Trenner mehr;
  "nicht unterbrechbar" zeigt einen helleren Ring.
- Symbole der PvP-Module (Trinkets, Immunitaeten, Kick-Sperre ...), der Party-Cooldowns und der
  Raid-Frame-Auren nutzen dieselben Flaechenwerte; `Util.IconBorderColor()` gibt den neutralen Ring
  zurueck statt Schwarz.

### Hinweise
- Nichts davon wurde im Spiel gesehen. Wer das alte Aussehen der Unit-Frames mochte: "Klassenfarben-
  Akzente" ausschalten macht den Ring neutral.
- Tests: 6 neue Pruefungen fuer das Frame-Verhalten und 14 fuer den Zellen-Helper.

---

## v1.6.1 "Forever Fix" (2026-11-09)

Fehlerberichte aus WoW Forever (1.60): Taint-Fehler in Blizzards Gruppen-Frames und Gamepad-Leiste,
ein unbekanntes Event in LibRangeCheck und kaputte Schriftpfade in den Einstellungen.

### Fixed
- **Taint durch Compat** (wahrscheinlichste Ursache von "attempt to compare local 'oldR' (a secret
  number value, while execution tainted by 'JugoUI')" in `CompactUnitFrame_UpdateHealthColor` und
  von `ADDON_ACTION_FORBIDDEN ... SetPreferredGamepadInteractTarget()`): auf Nicht-Retail-Clients
  hat `Core/Compat.lua` Funktionen in Blizzards Tabellen und Globals geschrieben
  (`C_Spell.*`, `C_UnitAuras.*`, `GetSpecialization`, `GetSpecializationInfo`). Blizzards eigener
  Code findet und ruft solche unsicheren Funktionen, laeuft danach "tainted" und scheitert beim
  Vergleichen geheimer Werte bzw. beim Aufruf geschuetzter Funktionen. Compat schreibt jetzt nirgends
  mehr in fremde Tabellen: die Ersatzfunktionen liegen in `JugoUI.SpellShims` / `JugoUI.AuraShims`,
  die Module greifen ueber `JugoUI.CSpell`, `JugoUI.SafeAuras` und `JugoUI.API` darauf zu.
  Ein Test (`Tools/tests/compat_test.py`) stellt sicher, dass dabei weder Tabellen noch Globals
  veraendert werden.
- **LibRangeCheck**: `Attempt to register unknown event "LEARNED_SPELL_IN_TAB"` (Forever kennt das
  Event nicht): alle Events der Bibliothek werden jetzt einzeln und geschuetzt registriert.
- **Einstellungs-Panels** (Buffs, Minimap, Skins, Credits): `FontString:SetFont(): Invalid font asset
  (FontsFRIZQT__.TTF): file not found`. Ein einzelner Backslash im Pfad faellt in Lua weg
  ("Fonts\FRIZQT__.TTF" wird zu "FontsFRIZQT__.TTF"); 17 Pfade in `Panels1/2` und `Credits`
  nutzen jetzt `/`.

### Added
- **`/jugo taint on|off`**: schaltet Blizzards Taint-Log (`taintLog` = 2, Datei `Logs/taint.log`).
  Falls die Gruppen-Frame-Fehler nach diesem Update noch auftreten, nennt das Log die genaue
  Stelle, die den Pfad tainted hat.
- **API-Lint**: neue Pruefungen auf Schreibzugriffe in Blizzard-Tabellen/Globals (Taint) und auf
  einzelne Backslashes in Pfaden; beide Fehlerarten waeren damit sofort aufgefallen.

### Hinweise
- Die Taint-Ursache ist aus den Fehlerberichten abgeleitet, nicht im Spiel nachgestellt. Treten
  "tainted by 'JugoUI'"-Fehler weiter auf: `/jugo taint on`, `/reload`, Fehler ausloesen, `Logs/taint.log`
  schicken.

---

## v1.6.0 "Neighbours" (2026-11-09)

Verbesserungen nach dem Vergleich mit anderen Midnight-Addons (Cell, MidnightSimpleUnitFrames,
Orbit, EllesmereUI, QUI und der Liste auf vranx.com/compilations.htm) und den Entwickler-Leitfaeden
zu den 12.x-Restriktionen. Ergebnis des Vergleichs: JugoUI nutzt die von Blizzard vorgesehenen
Wege bereits durchgehend (`StatusBar:SetTimerDuration` fuer Casts, `SetAlphaFromBoolean`,
`Cooldown:SetCooldownFromDurationObject`, Farbkurven fuer Dispel-Typen, `UnitHealthPercent` mit
Kurve, `SafeAuras` fuer Aura-Abfragen, kein Combat-Log). Luecken gab es bei folgenden Punkten.

### Added
- **Addon-Compartment-Eintrag** (Retail): das Menue neben der Minimap oeffnet mit Linksklick die
  Einstellungen, Rechtsklick entsperrt / sperrt alle Elemente; Tooltip mit Version.
- **`/jugo restrict on|off`**: schaltet Blizzards vier Test-CVars (`secretCombatRestrictionsForced`,
  `secretEncounterRestrictionsForced`, `secretChallengeModeRestrictionsForced`,
  `secretPvPMatchRestrictionsForced`) und zeigt ihren Stand. So lassen sich Arena-, M+- und
  Boss-Einschraenkungen an einer Puppe ausprobieren (danach `/reload`). Auf Clients ohne diese
  CVars meldet der Befehl das.
- **Pixelgenaue Positionen**: gespeicherte Frame-Positionen werden beim Loslassen auf ganze
  Bildschirmpixel gerundet (21 Stellen); vorher konnten Text und Linien um einen halben Pixel
  versetzt und damit unscharf sein.
- **Gesundheitsfarbe mit Farbkurve** (Raid-Frames, wenn keine Klassenfarbe): rot - gelb - gruen
  wird von der Engine ausgewertet (`UnitHealthPercent` + `C_CurveUtil.CreateColorCurve`) und
  funktioniert deshalb auch bei geheimen Lebenswerten; vorher gab es dort nur ein festes Gruen.

### Fixed
- **Nameplates**: geschuetzte ("forbidden") Plates werden nicht mehr angefasst. Zugriffe darauf
  loesen aus Addon-Code Fehler aus.

### Hinweise
- Nichts davon wurde im Spiel gesehen oder getestet. Die Seite vranx.com listet nur Namen und
  Links (CurseForge) der UIs fuer WoW Forever, keine Beschreibungen; verglichen wurde deshalb
  mit den frei einsehbaren Midnight-Leitfaeden und Pull-Requests der genannten Addons.
- Nicht uebernommen: Optionen als nachladbares Zusatz-Addon (Cell-/MSUF-Stil) und eigene
  Edit-Mode-Anbindung. Beides wuerde die Struktur stark aendern, ohne eine bekannte Restriktion
  zu loesen.

---

## v1.5.1 "Crisp 2" (2026-11-09)

Fehlerkorrekturen aus einer Bug-Suche (Bytecode-Scan, Typ-Fuzz, Test-Exit-Codes).

### Fixed
- **Datenleiste, Gilde**: der Eintrag war auf englischen Clients deutsch. Ursache: in v1.5.0 wurde
  die Farbe der gedaempften Einheiten geaendert, der Uebersetzungsschluessel hatte noch die alte.
- **Aura-Tooltips** (Spieler-Buffs, Unit-Frames): `SetUnitAura` wird zuerst benutzt (die alten
  `SetUnitBuff`/`SetUnitDebuff` nur als Rueckfall) und in `pcall` gekapselt, weil Auras in
  eingeschraenktem Inhalt fuer Addons nicht lesbar sein koennen.
- **Taschen**: `BAG_OPEN` wird sicher registriert (das Event gibt es nicht auf jedem Client), sonst
  haette das Modul dort nicht starten koennen.
- **Falsche Datentypen in den Einstellungen**: `GetSetting` repariert als Text gespeicherte Zahlen
  und Nicht-Tabellen, wo eine Tabelle hingehoert. Vorher konnte eine handbearbeitete oder sehr alte
  Einstellungsdatei in 11 Modulen Lua-Fehler ausloesen (Cast-Bar, Datenleiste, XP-Leiste,
  Spieler-Buffs, Cursor-Marker, Objective-Tracker, Party-Trinkets, Combat-Fade).

### Added
- `Tools/tests/`: alle Testsuiten (Lua mit simulierter WoW-API ueber `lupa`) mit `run_all.py`;
  neu: Typ-Fuzz ueber alle Modul-Einstellungen und ein Test fuer weiche Balken / Pixel-Helfer.
- `Tools/global_scan.py`: liest den Bytecode jeder Datei und meldet verirrte Globals (fehlendes
  `local`), unbekannte API-Namen (Basis: `Tools/wow_globals.txt`) und Methodenaufrufe, die wie ein
  Tippfehler aussehen. Stand: 0 Funde.

### Hinweise
- Nichts davon wurde im Spiel gesehen oder getestet.

---

## v1.5.0 "Crisp" (2026-11-09)

Schaerfere Darstellung, weichere Bewegung und eine Pruefung gegen die API-Restriktionen.

### Added
- **Pixelgenaue Linien**: `JugoUI.Px(n)` rechnet auf echte Bildschirmpixel um. Alle Haarlinien
  (Rahmen, Teiler, Akzentlinien: 83 Stellen in Fenster, Frames, Chat, Leisten, Panels) sind
  jetzt genau 1 Pixel breit statt 1 UI-Einheit; bei UI-Skalierungen, die nicht pixelgenau sind,
  waren sie vorher unscharf oder ungleich dick.
- **Weiche Balken** (Allgemein, Standard an): Leben und Ressource der Unit-Frames gleiten zum neuen
  Wert (`Enum.StatusBarInterpolation`, laeuft in der Engine und funktioniert daher auch mit
  geheimen Werten). Nach einem Zielwechsel springt der Balken direkt, er gleitet nicht vom Wert der
  alten Einheit herueber; bei geheimer GUID wird nicht geglaettet. Clients ohne das Enum setzen den
  Wert wie bisher.
- **Gemeinsame Flaechen** (`JugoUI.Surface`: Frame, Rand, Balken-/Power-Hintergrund): Unit-, Raid-
  und Arena-Frames, Cast-Bar, Panels, Taschen und Minimap lesen sie von dort.
- **`Tools/api_lint.py`**: findet in 12.1.5 entfernte Globals (74 + 15 Helfer), Rechnen oder
  Vergleichen direkt mit Unit-Werten (geheim in eingeschraenktem Inhalt) und Aura-Abfragen am
  `JugoUI.SafeAuras` vorbei. Aktueller Stand: 0 Funde.

### Changed
- **Einstellungsfenster** passt sich kleinen Bildschirmen / hohen UI-Skalierungen an (verkleinert
  sich, bis es ganz sichtbar ist).
- **Kontrast**: gedaempfter Text (Einheiten, Hinweise) hat mindestens 4,5:1 auf den dunklen Flaechen.
- **Unit-Frames**: der Akzentstreifen oben ist jetzt einfarbig in der Einheitenfarbe (vorher
  Verlauf), passend zum flachen Stil.
- **Cooldown-Zahlen** auf Symbolen nutzen die gemeinsame Schrift.

### Fixed
- **Taschen**: "Eine Tasche" (kombinierte Taschen) wird im Kampf erst danach umgestellt (die
  Container-Frames sind geschuetzt).

### Geprueft (kein Aenderungsbedarf)
- Alle Aura-Abfragen laufen ueber `JugoUI.SafeAuras` (Ausnahmen: Private-Aura-Anker, die dafuer
  vorgesehene API; die Ziel-Aura-Cooldowns von LibActionButton sind auf Retail aus und werden nicht
  eingeschaltet).
- Chat-Nachrichten (geheime Strings werden unveraendert durchgereicht), Gesundheits-/Power-Texte
  (geheime Werte gehen nur in `SetValue`/`string.format`), geschuetzte Attribute und CVars.

### Hinweise
- Nichts davon wurde im Spiel gesehen oder getestet.

---

## v1.4.1 "Modern" (2026-11-09)

Release-Paket und Aufraeumen der Medien.

### Fixed
- **LibSharedMedia**: 14 registrierte Eintraege zeigten auf Dateien, die es nicht gibt
  (Balken-Texturen, Hintergruende, Schriften, Toene) und erschienen leer in jeder
  Medien-Auswahl. Registriert werden jetzt nur vorhandene Dateien: Balken "JugoUI Default" und
  "JugoUI Flat", Raender "JugoUI Border" und "JugoUI Glow", Schriften Arial Narrow / Friz /
  Morpheus und die vier mitgelieferten Warntoene.

### Added
- `.gitignore` (`dist/`); das Release-Paket entsteht in `dist/JugoUI-<Version>.zip`.

### Paket
- Enthaelt den Ordner `JugoUI/` mit allen TOCs, Code, Bibliotheken, Texturen (`.tga`),
  Tonen, README, CHANGELOG und LICENSE. Ausgelassen: `.git`, `Tools/` und die `.png`-Quellen,
  zu denen es jeweils eine `.tga` gibt (der Code verweist nie auf `.png`).
- Geprueft: jede Datei, die ein TOC ueber die `load.xml`-Ketten laedt, liegt im Paket; alle
  Textur- und Ton-Verweise im Code zeigen auf vorhandene Dateien.

---

## v1.4.0 "Modern" (2026-11-09)

Abschluss des Redesigns und Pruefung gegen Patch 12.1.5.

### Changed
- **Unit-Frames, Layout**: der Textblock sitzt jetzt vertikal mittig im Balken: Name links
  und Leben rechts auf einer Zeile, Stufe und kleine Lebenszeile darunter (statt oben
  festgeklebt). Niedrige Frames (unter 40 px) behalten eine einzelne Zeile in der Mitte.
- **Einrichtungs-Assistent**: gleiche Schrift und flache Akzentlinie; die Stilwahl heisst
  "Flat" (Standard) und "Classic" (aelterer Balken-Look, soweit noch vorhanden).
- **Aura-Container, Objective-Tracker, PvP-Hinweistexte, Verlust der Kontrolle, Skins**:
  nutzen die gemeinsame Schrift.

### Added
- `LICENSE` (MIT, wie in den TOCs angegeben).
- README-Abschnitt "Look".

### Geprueft (kein Aenderungsbedarf)
- `GetArenaOpponentSpec` liefert in 12.1.5 Secret-Werte: alle sechs Aufrufstellen (Arena-Frames,
  Arena-Alerts, Nameplates, Unit-Frames) filtern mit `Util.Plain` und zeigen das Fragezeichen,
  solange die Spezialisierung unbekannt ist.
- Die geaenderten Aura-Container-Methoden (`AddDispelTypeTexture` gibt keinen Index mehr zurueck)
  werden nur ohne Rueckgabewert benutzt. Die entfernten PvP-Funktionen und
  Deprecated-Addons kommen im Code nicht vor.
- Ein Syntax-Check ueber alle Lua-Dateien meldet keine Fehler.

### Hinweise
- Nichts davon wurde im Spiel gesehen oder getestet.

---

## v1.3.3 "Flat 2" (2026-11-09)

### Changed
- **Arena-Frames**: gleicher Look wie die Unit-Frames (matt, neutrale 1px-Linie, kein
  Schatten/Verlauf, flache Balken, 1px-Teiler). Ziel-Leuchten und Warnungen bleiben.
- **PvE-Panels** (M+-Dashboard, Pull-Timer, Raid-Werkzeuge ...): matt, ohne Schatten und Glanz,
  neutrale Linie, 2px-Akzentlinie, flache Balken.
- **Taschen**: Fenster matt mit Haarlinie und 2px-Akzent oben, Slots mit mattem Hintergrund und
  1px-Ring, der nach Qualitaet eingefaerbt wird (statt Leuchten); kein Schatten/Glanz.
- **XP-Leiste**: neutrale Haarlinie statt schwarzem Rand.

### Hinweise
- Bewusst unveraendert: Skins-Modul (Theme-Rahmen um Blizzard-Fenster), Objective-Tracker,
  Warn-Leuchten (Ziel, Execute, Kick, Buff-Erinnerung). Sie sind Funktion, nicht Zierde.
- Nichts davon wurde im Spiel gesehen.

---

## v1.3.2 "Flat 2" (2026-11-09)

### Changed
- **Raid-Frames**: gleicher Look wie die Unit-Frames: matter Hintergrund, neutrale 1px-Linie
  (beim Ueberfahren Theme-Farbe), Texte ohne Outline mit 1px-Schatten, Schrift eine Stufe
  groesser (Arial Narrow wirkt kleiner). Ziel-, Bedrohungs- und Dispel-Hervorhebungen bleiben.

---

## v1.3.1 "Flat 2" (2026-11-09)

Der flache Stil aus 1.3.0 gilt jetzt auch fuer Nameplates, Tooltips, Action-Bars,
Buffs und die Cast-Bar.

### Changed
- **Nameplates**: flache Balken (Textur `Flat`), kein Glanz/Verlauf, kein Schatten, kein
  Spark an der Cast-Bar; Hintergrund mattgrau, schwarzer Rand bleibt (Lesbarkeit auf
  wechselndem Untergrund). Ziel-/Execute-Leuchten und Cast-Warnung bleiben, sie sind Funktion.
- **Tooltips**: Hintergrund `#0E0F11`-nah, neutrale Haarlinie statt Theme-Farbe; Klassen-,
  Qualitaets- und Zauberfarben ueberschreiben sie wie bisher.
- **Action-Bars**: Tasten mit mattem Hintergrund und 1px-Ring, kein Schatten, kein
  Theme-Leuchten (der Theme-Ton bleibt beim "gedrueckt/aktiv"-Zustand).
- **Buffs/Debuffs**: neutraler Rand fuer Buffs, Debuffs bleiben rot.
- **Cast-Bar**: kein Schatten, neutraler Rand, 1px-Akzentlinie und 1px-Teiler.

### Hinweise
- Nichts davon wurde im Spiel gesehen; Farben und Abstaende sind Erstwerte.

---

## v1.3.0 "Flat" (2026-11-09)

Neues Erscheinungsbild: **Flat Dark Minimal**. Matte Flaechen ohne Glanz, Glow und
Schatten, 1px-Haarlinien als Rand, eine Akzentfarbe (die Theme-Farbe) fuer Aktives,
ruhigere Schrift. Gilt fuer Einstellungsfenster, Unit-Frames, Datenleiste, Chat und Minimap.

### Changed
- **Design-System** (`Core/Design.lua`): neue Farbstufen (bg < panel < card < input), keine
  Verlaeufe mehr; `Gloss` malt eine flache Flaeche, `Shadow` ist nur noch ein schwacher
  Schatten, `Glow`/`Sheen` sind abgeschaltet. Die Schrift ist **Arial Narrow** (CJK-Clients
  behalten Blizzards Schrift); `JugoUI.Media.fonts.normal` zeigt jetzt ebenfalls darauf.
- **Einstellungsfenster**: flache Navigation (ein Streifen statt Verlauf, 2px-Marke), keine
  Farbbaender und kein Leuchten, Kopf mit einer Akzent-Haarlinie, Text ohne Outline.
- **Unit-Frames**: kein Schlagschatten, kein Glas/Vignette/Spark, Rand neutral (statt
  Theme-farben), duenner Akzentstreifen (2px), schmalere Power-Leiste, Schrift ohne Outline.
- **Datenleiste**: Haarlinien-Rand, Trennstriche zwischen den Werten, nur Text (die alten
  Symbole sind per `showIcons` wieder einschaltbar), gedaempfte Einheiten.
- **Chat**: flaechige Kopf-/Seiten-/Textflaechen, 1px-Akzentlinie oben, keine Eckleuchte, das
  Wasserzeichen ist standardmaessig aus.
- **Minimap**: Haarlinien-Rand, keine Ecken, kein Schatten, eine Akzentlinie oben.
- Weitere Module (Action-Bars, Buffs, Cast-Bar, Nameplates, Raid-Frames, PvP, PvE, QoL ...)
  nutzen dieselbe Schrift; Groessen eine Stufe hoeher, weil Arial Narrow kleiner wirkt.

### Hinweise
- Nichts davon wurde im Spiel gesehen oder getestet; die Tests pruefen nur Struktur und Werte
  mit simulierter WoW-API. Sizes, Abstaende und Farben sind ein erster Wurf und werden im
  Spiel nachgezogen werden muessen.
- Wer den alten Glanz moechte: Einstellung "Flat-Stil" ausschalten (betrifft Balken).

---

## v1.2.16 "Midnight 12.1.5" (2026-11-09)

Anpassung an den Stand vom 09.11.2026: Retail 12.1.5 (Interface 120105), WoW Forever 1.60.1,
Mists 5.5.4, TBC Anniversary 2.5.6, Classic Era 1.15.9 sowie Cataclysm und Wrath/Titan Reforged.

### Added
- **`JugoUI_Cata.toc`** (40402) und **`JugoUI_Wrath.toc`** (30405, 38002): beide laden das
  gemeinsame Classic-Modulset. Ohne diese Dateien wurde das Addon dort gar nicht geladen.
- Retail-TOC traegt jetzt `120105, 120107` (Live + PTR).

### Changed
- `JugoUI_Camelot.toc` heisst jetzt **`JugoUI_Forever.toc`** (Blizzard dokumentiert `Forever`
  als Alias und kuendigt an, `Camelot` zu ersetzen).

### Fixed
- Patch 12.1.5 hat 74 veraltete globale Funktionen entfernt. JugoUI benutzte noch
  `GetItemInfo`, `GetItemInfoInstant` (Tooltip), `GetZonePVPInfo` (Minimap), `tContains`
  (Minimap) und `GetItemCooldown` (LibActionButton, Spielzeug-Cooldowns): jetzt `C_Item` bzw.
  `C_PvP`, mit Rueckfall fuer aeltere Clients.

### Hinweise
- Nichts davon wurde im Spiel getestet; die Tests laufen mit simulierter WoW-API.

---

## v1.2.15 "Startprofil" (2026-11-09)

Die empfohlene Startkonfiguration (`Core/DefaultProfile.lua`) wird jetzt wirklich
eingespielt. Sie stand seit jeher im Addon, kam aber nie an: AceDB kopiert die
Standardwerte beim Start in jedes Profil, `next(profile) == nil` war deshalb nie wahr.

### Fixed
- **Neues Profil erkennen, bevor AceDB laeuft**: `Database` schaut vorher in die rohe
  SavedVariable `JugoUIDB`: gibt es fuer diesen Charakter kein gespeichertes Profil
  (oder ein leeres), bekommt er die Vorlage einmalig. Bestehende Profile -- auch ein
  gemeinsam genutztes -- bleiben unberuehrt; ein neuer Charakter eines alten Accounts
  bekommt die Vorlage.
- Die Vorlage wird **in das Profil eingemischt** (Wert fuer Wert) statt ganze Abschnitte
  zu ersetzen: Positionen und Groessen der Standardwerte bleiben erhalten.

### Changed
- `general.language` ist nicht mehr Teil der Vorlage: die Oberflaeche folgt dem
  Spielclient, bis jemand eine Sprache waehlt (vorher stand dort "en").

### Hinweise
- Neue Charaktere starten damit mit Theme, Nameplate-Groesse, Action-Bar-Groessen,
  Positionen u. a. der Vorlage. Wer das nicht will: Profil zuruecksetzen
  ("Zurücksetzen" im Fenster) setzt auf die Standardwerte, nicht auf die Vorlage.
- 7 neue Pruefungen (neues Profil, vorhandenes, leeres, anderer Charakter, geteiltes
  Profil, kein Ersetzen von Abschnitten). Alle 14 Suites gruen; nicht im Spiel getestet.

## v1.2.14 "Defaults" (2026-11-08)

Neubau Phase 15: die Standardwerte. Gespeicherte Einstellungen aendern sich nicht;
fuer jeden Wert, den ein Modul liest, bleibt der wirksame Wert gleich (vorher /
nachher verglichen, fuer ein bestehendes und ein neues Profil: einzige Ausnahme
`skins.theme`, siehe Removed).

### Changed
- **Ein Wert, eine Stelle**: ein Modul nennt seine Standardwerte in `module.defaults`
  (der Core liest sie, wenn das Profil keinen Wert hat). `JugoUI.Defaults` wiederholt sie
  nicht mehr. Wo beide verschieden waren, galt bisher still der Wert aus `JugoUI.Defaults`
  (er ueberdeckte das Modul); diese 25 Werte stehen jetzt im Modul (Action Bars,
  Castbar, Chat, Minimap, Nameplates, PvP, QoL, Tooltip, Unit Frames), das Verhalten
  bleibt. Beispiele: Nameplates 80 x 4, Castbar Player 320 x 32.
- `JugoUI.Defaults` liegt in `Core/Defaults.lua` (vorher mitten in `Constants.lua`),
  `Core/DefaultProfile.lua` ist lesbar formatiert und sortiert (vorher eine einzige Zeile).
  Die Startprofil-Vorlage nennt nur noch Werte, die von den Standardwerten abweichen.
- Die Regler und Haken im Einstellungsfenster zeigen dieselben Standardwerte wie die
  Module (24 wichen ab, u. a. Nameplate-Groesse, Castbar-Breiten, Chat-Schrift, Minimap).
- `Database:Migrate` (nackte Wahrheitswerte -> Abschnitte) kennt auch die Abschnitte
  der Module; `Database:ResetSection` setzt einen Abschnitt ohne Eintrag in den
  Standardwerten auf die Moduldefaults zurueck.

### Fixed
- Abschnitt `afkMode` in den Standardwerten hiess anders als der des Moduls (`afkmode`)
  und wirkte nie.
- Regler "Player-/Target-/Focus-Breite und -Hoehe" zeigten einen festen Standardwert
  statt der tatsaechlichen Frame-Groesse.

### Removed
- **Tote Eintraege** (kein Code liest sie): rund 130 Schluessel in den Standardwerten
  und rund 105 in der Vorlage, darunter die 39 `media.mute*`, fast alle `chat.*`-Optionen
  einer frueheren Version, `fct.*`, `skins.*` (Theme-Optionen ohne Funktion),
  `pve.pullTimer / bossAlerts / interruptTracker / combatResTracker`, die `nameplates.*`
  der alten Plates und die Abschnitte `map`, `character`, `infobar`, `blizzardui`,
  `kicktracker`, `cctracker`, `eventtracker`, `raidcontrol`, `autopvp`, `partyraid`.
  Gespeicherte Werte in bestehenden Profilen bleiben unberuehrt.
- `skins.theme` (dreimal r/g/b) aus der Vorlage: die Themenfarbe liegt in `theme`.

### Hinweise
- **Die Startprofil-Vorlage wurde bisher nie eingespielt** (Befund bei dieser Aufraeumung; die
  Pruefung `next(profile) == nil` ist mit AceDB nie wahr, weil es die Standardwerte sofort ins
  Profil kopiert). Behoben in v1.2.15.
- Die gespeicherten Positionen einiger Frames stecken weiter in den Standardwerten
  (`unitframes`, `playerBuffs`, `castbar`, `xpbar`): sie gelten fuer jedes Profil ohne
  eigene Position. Das zu aendern wuerde bestehende Layouts verschieben.
- Neuer Test (10 Pruefungen): kein unbenutzter Schluessel, keine Wiederholung von
  Moduldefaults, Fenster- und Moduldefaults gleich, Vorlage ohne Redundanz. Alle 14
  Suites gruen; nicht im Spiel getestet.

## v1.2.13 "Locales" (2026-11-08)

Neubau Phase 14: Uebersetzungen von Grund auf neu. Vorher gab es zwei Systeme
nebeneinander: `JugoUI.T` (Deutsch nach Englisch, 880 Eintraege) und die alten
`JugoUI.L`-Tabellen fuer fuenf Sprachen, die ausser einer einzigen Meldung nirgends
gelesen wurden. Jetzt gibt es eines.

### Changed
- **Ein System** (`Locales/Core.lua`): `JugoUI.T(text)` liefert die Uebersetzung fuer
  die aktive Sprache oder den Text selbst; `JugoUI.TF(format, ...)` uebersetzt erst
  und formatiert dann (die Grundlage fuer Meldungen mit Namen und Zahlen). Eine
  Sprache ist eine Tabelle: `Locales/enUS.lua` (deutscher Text -> Englisch) und
  `Locales/deDE.lua` (englischer Text -> Deutsch, fuer die wenigen englisch
  geschriebenen Tooltips). Eine weitere Sprache ist ein Aufruf
  `JugoUI.Locale.Register("fr", { ... })`; sie erscheint dann in der Sprachauswahl
  und wird vom passenden Spielclient benutzt (ohne Tabelle: Englisch).
- Die Sprachauswahl im Panel "Allgemein" bietet alle registrierten Sprachen an.
- Die Config-Meldungen ("Entsperrt: ...", Preset-Meldungen) sind Formattexte und
  uebersetzbar (vorher aus Teilen zusammengesetzt und deshalb deutsch).

### Fixed
- **Fehlende Uebersetzungen**: rund 150 Texte hatten keine englische Version -- im
  Einstellungsfenster (Suche, Export / Import, Karten, Raid-Frames, ...) und in Modulen
  (Entsperr- / Sperr-Meldungen, Chat-Leiste, Datenleiste, PvE-Dashboard, Buff-Reminder,
  AFK-Anzeige ...); sie erschienen auch im englischen Interface deutsch.
- **Umgekehrt**: der Tooltip der EP-/Ruf-Leiste, die Zusatzzeilen im Spieler-Tooltip,
  der Minimap-Tooltip und die Mover-Beschriftungen waren nur englisch; mit dem
  deutschen Interface erscheinen sie jetzt deutsch.
- "Grosse Truhe" (Great Vault) wurde mit "Large Bag" uebersetzt.
- 148 Eintraege fuer laengst entfernte Funktionen (Info-Leiste u. a.) und vier
  doppelte Schluessel sind aus der Tabelle entfernt.

### Removed
- Die ungenutzten Tabellen `frFR`, `esES`, `itIT`, `ruRU` und die alten `JugoUI.L`-
  Schluessel (60 englische Kurztexte pro Sprache, nirgends angezeigt). Sie liegen in
  der Git-Historie, falls jemand sie als Grundlage fuer eine echte Uebersetzung will.

### Hinweise
- Die Texte des Setup-Assistenten und die Hilfe der Slash-Befehle (`/jugobuffs ...`,
  `/jugo ...`) sind weiterhin englisch.
- Ein neuer Test (31 Pruefungen) stellt sicher, dass kein Tabelleneintrag veraltet ist,
  Formatplatzhalter und Farbcodes in der Uebersetzung erhalten bleiben und jeder
  deutsche Text des Einstellungsfensters eine englische Version hat. Alle 13 Suites
  gruen; nicht im Spiel getestet.

## v1.2.12 "Config" (2026-11-08)

Neubau Phase 13: das Einstellungsfenster von Grund auf neu. Gespeicherte
Einstellungen bleiben unveraendert; `JugoUI.Config:Toggle()` / `Initialize()` (von
Minimap-Button, `/jugo` und Core benutzt) sind gleich geblieben. Aus der einen
Datei `Core/Config.lua` (5460 Zeilen) wurde der Ordner `Core/Config/`:
`Config.lua` (Kategorien, Zugriff, Suche, Oeffnen), `Kit.lua` (Layout-Engine und
Widgets), `Window.lua` (Fenster), `Actions.lua` (Entsperren, Rollen-Presets,
Export / Import), `Panels1-3.lua` und `Credits.lua` (je ein Builder pro Kategorie),
`Changelog.lua` (die Daten des Changelogs im Credits-Panel).

### Changed
- **Panels ohne Koordinaten**: ein Panel beschreibt nur noch Abschnitte und Zeilen
  (`P:Header`, `P:Toggle`, `P:Slider`, `P:Segmented`, `P:Dropdown`, `P:Button`,
  `P:Cards`, `P:Custom`); die Layout-Engine stapelt, misst Texte und passt die
  Scrollhoehe an. Vorher reichte jede Zeile ihre y-Position weiter, mit einem
  Sonderweg ueber den "Ursprung" der Abschnitte und einem Timer, der die Hoehe nach
  dem Zeichnen nachmass.
- **Panels entstehen beim ersten Oeffnen** (nicht alle 20 beim Login); das Fenster
  selbst wird erst beim ersten Oeffnen gebaut. Nur die ESC-Menue-Eintraege werden
  beim Login vorbereitet.
- **Suche findet einzelne Einstellungen**: jede Zeile steht mit Name, Beschreibung
  und Abschnitt im Suchindex; die Trefferliste springt zur Einstellung, klappt den
  Abschnitt auf und laesst die Zeile kurz aufleuchten. Kategorien werden weiter ueber
  Name und Stichworte gefunden.
- **Modul-Schalter wirken sofort**: ein Haken `enabled` (und die Karten im Panel
  "Allgemein") schaltet das Modul im Spiel an oder aus (`Core:SyncModule`); nur
  aeltere Module melden "wirksam nach /reload". Die Hinweise "Reload noetig" bei
  Raid Frames, Actionbars und Buff-Anzeige entfallen. Rollen-Presets laden ueber
  `Core:UpdateAllModules()` statt einer festen Liste von sechs Modulen.
- **Themenfarbe**: `Config:ApplyTheme()` faerbt Fenster, Navigation und alle Widgets
  neu; die Skins-Module ruft nur noch diese eine Funktion auf, statt in Felder des
  Fensters zu greifen.
- Aufeinanderfolgende Buttons stehen nebeneinander, wenn sie in die Zeile passen;
  Zeilen mit Schalter sind als Ganzes klickbar.

### Fixed
- **Import fuehrte den eingefuegten Text als Lua-Code aus** (`loadstring`). Er wird
  jetzt von einem eigenen Parser gelesen, der nur Tabellen, Texte, Zahlen und
  Wahrheitswerte kennt (Tiefen- und Groessengrenze); alte Exporte lassen sich weiter
  importieren. Der Export maskiert Anfuehrungszeichen, Zeilenumbrueche und
  Backslashes korrekt und ist sortiert, also vergleichbar.
- Der **Changelog im Credits-Panel** scrollte nur bis 400 px und endete bei v1.1.11;
  er zeigt jetzt alles bis v1.2.12.
- **Tote Regler**: "HP-Prozent zeigen" der Raid Frames (das Modul liest
  `healthTextMode`) ist ein Auswahlfeld "HP-Text"; die Karte "Combat Text" schaltete
  `fct` statt `combatfeedback` und tat nichts.
- **Falsche Standardwerte** (die Anzeige wich vom Modul ab): Portrait-Stil, Zeilenabstand
  im Chat, Icon-Groesse der Immunitaeten, Nameplate-Hoehe; die Standardwerte der
  Raid Frames im Modul folgen der Blizzard-Frames-Vorgabe.
- Die Farbe der Aktions-Buttons ("... zuruecksetzen" rot, "entsperren" gruen) haengt
  nicht mehr von der Locale ab (`lower()` veraendert Umlaute).
- Fehler in einem Panel-Builder oder beim Entsperren eines Moduls brechen nicht mehr
  das ganze Fenster ab (der Fehler geht an den Error-Handler).

### Added
- Raid Frames: Auswahl "HP-Text" (Prozent / Defizit / Aus), Heilungs-Vorschau, Ziel
  hervorheben, Pets zeigen, Power-Bar nur bei Heilern (die Module kannten diese
  Optionen laengst, sie hatten keinen Schalter).

### Removed
- "Trinket/Racial zeigen" (`unitframes.showCooldownTrackers`) und "Ausblenden (Fade)"
  im Tooltip: kein Modul liest diese Werte mehr. Gespeicherte Werte bleiben.

### Hinweise
- Nur mit simulierten WoW-Funktionen getestet (192 Pruefungen fuer das Fenster, alle
  12 Suites gruen), noch nicht im Spiel. Im Spiel pruefen: Fenster oeffnen / schliessen
  / ESC, jede Kategorie einmal anklicken (Aussehen der Zeilen und Buttons), Abschnitte
  ein- und ausklappen, Suche nach "Spark" oder "Raid", Themenfarbe wechseln,
  Export und Import, Rollen-Presets, "Unlock All" / "Lock All", Module per Karte
  an- und ausschalten.
- Neue Texte der Suche und des Exports haben noch keine englische Uebersetzung
  (Phase Locales).

## v1.2.11 "PvE" (2026-11-08)

Neubau Phase 12: PvE von Grund auf neu. Gespeicherte Einstellungen bleiben
kompatibel (`pve` mit `enabled`, `mplus`, `pull`, `raidTools`, `battleRez`,
`combatTimer`, `positions`); `ApplySettings`, `TestMPlus`, `ShowPullCountdown`,
`ToggleVault` und die Befehle `/pull`, `/jugopull`, `/jugovault`, `/jugomplus`
sind unveraendert.

### Changed
- **Laeuft ueber den Core** (`CreateModule(name, true)`): Ein- und Ausschalten im
  Spiel, kein eigener Login-Timer, kein stilles Schreiben der Standardwerte in das
  Profil mehr (`EnsureDB` entfaellt). Panels werden erst gebaut, wenn sie gebraucht
  werden.
- **Ticker nur bei Bedarf**: der 0,5-s-Ticker laeuft nur, solange Dashboard,
  Raid-CD-Anzeige oder Kampf-Timer sichtbar sind (vorher dauerhaft). UNIT_AURA und
  UNIT_SPELLCAST_SUCCEEDED werden nur noch fuer `player` registriert (vorher fuer
  jede Einheit); Kampfbeginn / -ende kommen vom Core.
- **Raid-Werkzeuge** (sichere Welt-Marker-Knoepfe): gebaut, gezeigt und versteckt
  wird nur ausserhalb des Kampfes, im Kampf wartet es bis zum Kampfende.
- **Pull-Timer**: nimmt die verbleibende Zeit des Gruppen-Countdowns (vorher die
  Gesamtzeit, falsch bei spaetem Beitritt); ein abgebrochener Countdown
  (`STOP_TIMER_OF_TYPE`) blendet das Overlay aus. `/pull` sendet weiterhin den
  nativen Countdown, auch wenn das Modul aus ist -- das Overlay braucht das Modul.
- Battle-Rez- und Lust-Anzeige lesen Ladungen, Cooldown und Ablaufzeit nur, wenn sie
  nicht geheim sind (sonst allgemeiner Text statt Fehler).

### Fixed
- **Gespeicherte Panel-Positionen** wurden falsch wiederhergestellt (der Wert `x`
  landete als Ankerpunkt): jetzt `SetPoint(point, UIParent, relPoint, x, y)`.
- Der Zielzeiten-Tooltip der Timer-Leiste warf einen Fehler (`FmtTime` war zum
  Zeitpunkt der Definition noch nicht deklariert).
- Kampf-Timer: ein neuer Kampf wird nicht mehr vom Ausblenden des vorigen
  ueberholt.

### Hinweise
- Nur mit simulierten WoW-Funktionen getestet (95 Pruefungen fuer PvE, alle 11
  Suites gruen), noch nicht im Spiel. Im Spiel pruefen: M+-Dashboard in einem
  Schluesselstein (Timer, Trash, Bosse, Tode), `/pull 8`, Raid-Werkzeuge mit Gruppe
  inkl. Welt-Marker im Kampf, `/jugovault`, Battle-Rez und Lust in Dungeon / Raid,
  Kampf-Timer, Ein-/Ausschalten des Moduls.
- Die Config-Standardwerte `aggroWarning`, `pullTimer`, `interruptTracker`,
  `bossAlerts`, `combatResTracker` in der Standardprofil-Vorlage werden von keinem
  Modul gelesen; sie bleiben bis zur Bereinigung der Standardwerte stehen.

## v1.2.10 "PvP" (2026-11-08)

Neubau Phase 11: alle PvP-Module von Grund auf neu -- PvP, DRTracker, Trinkets,
Immunities, KickLockout, PartyTrinkets, EnemyCooldowns, ArenaAlerts, BuffReminder
und ArenaFrames. Gespeicherte Einstellungen bleiben kompatibel (`pvp`, `drtracker`,
`trinkets`, `immunities`, `kicklockout`, `partytrinkets`, `enemycd`, `arenaalerts`,
`buffreminder`, `arenaframes` samt gespeicherter Positionen); die oeffentlichen
Namen (`JugoUI.ArenaFrames:Unlock/Lock/ResetPosition`, `Trinkets.arenaIcons` ...)
und der Chat-Befehl `/jugoarena` sind unveraendert.

### Changed
- **Alle zehn laufen ueber den Core** (`CreateModule(name, true)`): Ein- und
  Ausschalten im Spiel (Config-Haken oder Profilwechsel) wirkt sofort, auch bei
  den Arena-Frames ("Reload noetig" entfaellt). Kein Modul startet sich mehr
  selbst mit Login-Timer und Wiederhol-Schleifen.
- **Events pro Einheit**: Aura-, Cast-, Health- und Power-Ereignisse laufen ueber
  `RegisterUnitEvent` nur noch fuer die Einheiten, die das Modul braucht (Target /
  Focus, `arenaN`, `partyN`). Vorher hoerten Immunities, ArenaAlerts, PartyTrinkets,
  ArenaFrames und die Low-HP-Warnung global auf jede Einheit im Spiel.
- **Gemeinsamer Baukasten** (`JugoUI.PvPKit`): Banner (vorher zwei getrennte),
  Icon-Slot, Einheitenframes. Der native DR-Schalter (`spellDiminishPVPEnemiesEnabled`)
  wird von DRTracker und Arena-Frames gemeinsam angefordert und beim Abschalten auf
  den Wert des Spielers zurueckgesetzt (vorher setzte DRTracker ihn hart auf 0).
- **Tab-Targeting nur auf Spieler**: statt nach dem Tab erneut `TargetNearestEnemy`
  aufzurufen, wird Tab in Arena / Schlachtfeld auf Blizzards Befehl "naechster
  gegnerischer Spieler" gelegt (Override-Binding, nur ausserhalb des Kampfes,
  verschwindet beim Verlassen oder Ausschalten).
- **Arena-Frames**: Sicherheits-Frames werden nur ausserhalb des Kampfes angelegt,
  angeordnet und ein-/ausgeschaltet (Aenderungen im Kampf warten bis zum Kampfende;
  beim Ausschalten im Kampf sind sie sofort unsichtbar). Blizzards `CompactArenaFrame`
  wird reversibel versteckt und beim Ausschalten zurueckgegeben; das geliehene
  DR-Tray geht samt Elternframe, Position, Strata und Ebene zurueck. Hoehenaenderungen
  skalieren jetzt auch Spec-Icon und Schrift. Die Castbar laeuft in Arena ueber
  `SetTimerDuration`; "nicht kickbar" (auch als geheimer Wert) faerbt grau.
- Einzelne Beobachter: EnemyCooldowns-Ticker laeuft nur, solange Cooldowns offen sind;
  das Fenster sortiert nach Ablaufzeit (vorher sprangen die Icons); BuffReminder
  fragt Waffen-Imbues nur bei Schamanen regelmaessig ab (Schurken-Gifte sind Auren).

### Fixed
- PartyTrinkets: wechselte ein Mitspieler den Platz, blieb der Trinket-Cooldown des
  Vorgaengers stehen.
- KickLockout: der Platz unter dem Trinket-Slot wurde nur beim Erzeugen bestimmt.
- DRTracker/Arena-Frames schalteten sich gegenseitig das Blizzard-DR ab.
- Unlesbare (geheime) Namen oder GUIDs konnten in Low-HP-Warnung und Gegner-CDs
  Fehler ausloesen.

### Removed
- Die Kill- und Unterbrechungs-Ansage lief nie (das Combat-Log ist auf Retail fuer
  Addons gesperrt, der Code registrierte es bewusst nicht). Sie ist jetzt nur auf den
  Classic-Clients aktiv; die zugehoerigen Config-Eintraege erscheinen nur dort.
  Gespeicherte Werte bleiben erhalten.

### Hinweise
- Nur mit simulierten WoW-Funktionen getestet (214 Pruefungen fuer PvP, alle 10
  Suites gruen), noch nicht im Spiel. Im Spiel pruefen: Tab in Arena/BG waehlt nur
  Spieler und gibt Tab beim Verlassen zurueck; Arena-Frames in Prep-Raum, Arena und
  Testmodus (`/jugoarena test`), DR-Tray an den Frames, Gegner-Castbar; Trinket-,
  Immunity- und Kick-Icons am Target/Focus; Healer-CC-, Stealth- und Queue-Warnungen;
  Ein-/Ausschalten der Module im Kampf.
- Der Gegner-Cooldown-Tracker bleibt auf Retail ab 12.0.7 gesperrt (Blizzard-Vorgabe).

## v1.2.9 "Nameplates" (2026-11-08)

Neubau Phase 10: Nameplates von Grund auf neu. Gespeicherte Einstellungen
bleiben kompatibel (`nameplates`); alle bisherigen Optionen wirken weiter,
ausser der toten "Ziel-Markierung zeigen" (siehe Removed).

### Changed
- **Laeuft ueber den Core** (`CreateModule(name, true)`): Ein- und Ausschalten im
  Spiel, kein eigener Login-Timer. Beim Einschalten werden bereits sichtbare
  Plates sofort uebernommen.
- **Events pro Plate**: jede Plate hoert per `RegisterUnitEvent` nur auf ihr
  eigenes Token (`nameplateN`) und wird beim Wiederverwenden umgehaengt. Vorher
  liefen Health / Aura / Cast / Threat fuer jede Einheit im Spiel durch den
  Verteiler. Jedes Ereignis aktualisiert nur den passenden Teil der Plate.
- **Blizzards Plate-Grafik** wird per Alpha-Pin versteckt und beim Ausschalten
  wieder freigegeben (die Pins sind danach wirkungslos).
- **CVars** (Stacking, Distanz, Insets, Zielalpha, Minions / Pets / Totems je nach
  Instanztyp): die urspruenglichen Werte des Spielers werden gemerkt und beim
  Ausschalten zurueckgesetzt; im Kampf wartet das bis zum Kampfende
  (`Util.AfterCombat`).
- Quest-Symbole (!/?) werden pro Plate zwischengespeichert und nur beim
  Aendern des Questlogs neu gelesen.
- Castbar: bei 12.x laeuft die Leiste ueber `SetTimerDuration`; Kickbarkeit
  (auch als geheimer Wert) steuert Farbe und Schild ohne Vergleich im Lua-Code.
  Ein neuer Cast ersetzt den alten sofort; schon laufende Casts werden beim
  Erscheinen der Plate uebernommen.
- CC-Icons laufen ueber den Filter `HARMFUL|CROWD_CONTROL`; DoTs ueber die
  Aura-Daten mit "nur eigene" beziehungsweise "alle Debuffs".
- Ein unlesbarer Angriffsstatus (Arena) zaehlt als Gegner.

### Fixed
- Plates behielten nach dem Ausschalten Blizzards versteckte Grafik und die
  geaenderten CVars.
- Geheime Namen / Lebenswerte konnten bei Kuerzung oder Vergleich Lua-Fehler
  ausloesen; es werden nur noch lesbare Werte gemessen.

### Removed
- Die tote Einstellung "Ziel-Markierung zeigen" (`showTargetIndicator`) im Config
  (wurde nie ausgewertet; der gespeicherte Wert bleibt in der Datenbank).

### Hinweise
- Nur mit simulierten WoW-Funktionen getestet (98 Pruefungen fuer Nameplates,
  alle 9 Suites gruen), noch nicht im Spiel. Im Spiel pruefen: Plates in
  offener Welt / Dungeon / Arena, Ziel-/Focus-Hervorhebung, Castbar-Farben,
  CC- und DoT-Icons, Ein-/Ausschalten (CVars und Blizzard-Plates zurueck).

## v1.2.8 "RaidFrames" (2026-11-08)

Neubau Phase 9: RaidFrames von Grund auf neu. Gespeicherte Einstellungen
bleiben kompatibel (`raidframes`, die Position in `JugoUICharDB.raidFramesPosition`);
die Felder, auf die andere Module zugreifen (`partyFrames`, `raidFrames`,
`petFrames` mit `unit`), sowie `ApplySettings`, `UpdateVisibility`,
`UpdateAllFrames`, `ToggleAnchor`, `Unlock` / `Lock` sind unveraendert. Die beiden
einmaligen Profil-Umstellungen (`_blizzModeV1`: Blizzards Frames als Standard,
`_auraFilterV3`: nur bannbare Debuffs, keine Buffs) laufen weiter in
`OnInitialize` -- das Modul ist daher fuer bestehende Profile weiterhin aus, bis
es im Config eingeschaltet wird.

### Changed
- **Laeuft ueber den Core** (`CreateModule(name, true)`): Ein- und Ausschalten im
  Spiel, kein eigener Login-Timer. Die 5 + 40 Frames werden einmal gebaut und
  danach nur gezeigt / versteckt; alles Geschuetzte (Einheit zuweisen, Anzeigen,
  Anordnen, Groesse) laeuft ueber `Util.AfterCombat`. Ein Rosterwechsel im Kampf
  wird nach dem Kampf nachgeholt.
- **Events pro Einheit**: jeder Frame hoert per `RegisterUnitEvent` nur auf die
  Einheit, an die er gerade gebunden ist (und wird beim Neu-Zuweisen umgehaengt).
  Vorher waren Health / Power / Aura / Threat usw. global registriert und liefen
  fuer jede Einheit im Spiel (Nameplates, Arena ...) durch den Verteiler. Jedes
  Ereignis aktualisiert nur noch den passenden Teil (Balken, Text, Status,
  Auren, Bedrohung) statt des ganzen Frames.
- **Blizzards Raid- / Party-Frames** werden beim Ausschalten (oder bei "Blizzard-
  Frames verstecken" aus) wieder eingeblendet; die urspruengliche Transparenz
  wird gemerkt. Weiter nur per Alpha (EditMode schuetzt Hide / SetParent).
- Der Reichweiten-Ticker (0,5 s) laeuft nur noch, solange Frames sichtbar sind
  und "Reichweiten-Check" an ist.
- Pet-Frames werden erst beim ersten Bedarf angelegt (vorher nur, wenn "Pets
  zeigen" schon beim Start an war: spaeteres Einschalten tat nichts).
- Das Einstellen von Frame-Groesse, Schriftgroessen, Power-Leiste und
  Aura-Slots laeuft ueber eine Funktion (`LayoutUnitFrame`, vorher doppelt) und
  wartet im Kampf bis zum Kampfende.
- Die Power-Leiste verschiebt den Gesundheitsbalken nur noch, wenn sich ihr
  Zustand aendert (vorher bei jedem Update zwei `SetPoint`).

### Fixed
- `ApplySettings` im Kampf warf Fehler auf den geschuetzten Frames.
- Namen: ein geheimer Name wurde mit `#` gemessen (Fehler); jetzt nur lesbare.
- "HP-Text: Defizit" ohne `UnitHealthMissing` rechnete mit geheimen Werten.

### Removed
- Das tote Kontrollpanel (`CreateControlPanel`, ca. 640 Zeilen; der Aufruf war
  laengst entfernt) und die dazugehoerigen Einstellungen (`showControlPanel`,
  `controlPanelCollapsed`, `controlPanelYOffset`); die nie ausgewerteten
  Einstellungen `texture`, `showHealthText`, `showAggro`, `showCooldowns`.
  Gespeicherte Werte bleiben in der Datenbank.

## v1.2.7 "UnitFrames" (2026-11-08)

Neubau Phase 8: UnitFrames und BigDebuffs von Grund auf neu. Gespeicherte
Einstellungen bleiben kompatibel (`unitframes` mit `positions`, `frameSize`,
`auraPositions`, `auraSizes`, `castbarPositions` / `-Width` / `-Height`,
`bigdebuffs`); die Frame-Felder, auf die andere Module zugreifen
(`frames[unit]`, `textOverlay`, `portraitFrame`, `healthBar`, `accentStripe`,
`portraitRing` ...), und `ApplySettings`, `ResizeFrame`, `UpdateAllFrames`,
`UnlockFrames` / `LockFrames`, `UnlockAuras` / `LockAuras` / `ResetAuraPositions`,
`UnlockCastbars` / `LockCastbars`, `SetToTEnabled`, `SetBossEnabled`,
`UpdateRoleIcon`, `UpdateThreat` sind unveraendert. Aufgeteilt in vier Dateien:
`UnitFrames.lua` (Frames, Updates), `UnitFrameAuras.lua` (Auras, Cast-Leisten),
`UnitFrameResources.lua` (Klassenressourcen) und `BigDebuffs.lua`.

### Changed
- **Beide laufen ueber den Core** (`CreateModule(name, true)`): Ein- und
  Ausschalten im Spiel, kein eigener Login-Timer mehr. Die Frames werden einmal
  gebaut (ausserhalb des Kampfes -- ein Reload mitten im Kampf baut sie danach
  auf) und danach nur noch gezeigt / versteckt. Alles Geschuetzte (Groesse,
  Unit-Watch, Blizzard-Frames) laeuft ueber `Util.AfterCombat`.
- **Blizzards Frames werden umkehrbar versteckt** (Player, Target, Focus, Pet,
  ToT, Boss-Container): unter einem versteckten Parent statt
  `UnregisterAllEvents` + Alpha 0. Vorher blieben sie unsichtbar, aber
  anklickbar, und liessen sich nicht zurueckholen.
- **Ein Layout-Pfad**: Erstellen und Live-Resize benutzen dieselbe `Layout`-
  Funktion (vorher zwei Kopien, die auseinanderliefen).
- **Events pro Einheit**: jeder Frame hoert nur auf `RegisterUnitEvent` seiner
  eigenen Einheit (statt auf alle Einheiten mit Verteiler); neu dabei: Namen,
  Level, Klassifikation und Fraktion aktualisieren sich von selbst. Die
  ToT-Frames, fuer die es keine verlaesslichen Events gibt, werden alle 0,25 s
  abgefragt, solange sie sichtbar sind.
- **Auras**: die Icon-Pools wachsen bei Bedarf (vorher fest auf die Maximalzahl
  zum Zeitpunkt des Erstellens: geaenderte Maximalwerte brauchten einen Reload);
  das Abschneiden ueber den Mover-Rand wird beim Zeichnen berechnet statt mit
  `GetRect`; Tooltips ueber `SetUnitAura`.
- **Cast-Leisten unter Target / Focus** gibt es nur, solange das CastBar-Modul
  aus ist, und folgen dessen Schalter sofort (vorher entschied UnitFrames das
  einmal beim Start: noetig war ein Reload). Die eigene Player-Cast-Leiste von
  UnitFrames ist entfallen -- ohne CastBar-Modul zeigt Blizzard sie wieder.
  Geheime Unterbrechbarkeit (Arena / M+) steuert den Schild ueber
  `SetAlphaFromBoolean`.
- **Verschieben**: Frames lassen sich nur noch im entsperrten Zustand ziehen
  (vorher immer, ein versehentlicher Zug beim Anklicken verschob sie). "Entsperren"
  zeigt auch leere Boss- / ToT-Frames zum Platzieren.
- **BigDebuffs** hoert pro Einheit auf `UNIT_AURA`, baut die Overlays erst, wenn
  die Frames da sind, und die Doppelungs-Pruefung mit Loss of Control liest den
  echten Modulstatus.

### Fixed
- Beim Ausschalten blieb Blizzards Unit-Frame-Satz verschwunden (Events
  abgemeldet): jetzt kommt er zurueck.
- Boss-Frames aus: Blizzards Boss-Container wird wieder angezeigt (vorher blieb
  er unsichtbar).
- `GetSpecialization` / Klassenressourcen fuehrten auf Classic-Clients zu Fehlern;
  jetzt abgesichert.
- Der Aura-Hover-Tooltip nutzte nur `SetUnitBuff` / `SetUnitDebuff` (in 12.x
  entfernt).

### Removed
- Die Cooldown-Tracker (Volks- und PvP-Trinket-Symbol) samt Rassenliste: die
  Erzeugung war schon lange auskommentiert (Dopplung zum Trinket-Tracker in den
  PvP-Modulen); ebenso `UpdateAuraDurations` / `StartAuraTimer` (No-ops) und die
  Player-Cast-Leiste von UnitFrames.

### Hinweise
- Die Hinweistexte im Config ("Reload") bleiben bis zum Config-Neubau stehen.

## v1.2.6 "ActionBars" (2026-11-08)

Neubau Phase 7: ActionBars (Blizzard-Buttons umstylen) und CustomBars (die
JugoUI-Leisten auf LibActionButton) von Grund auf neu. Gespeicherte Einstellungen
bleiben kompatibel (`actionbars`, `custombars`, die Positionsformate beider);
`ApplySettings`, `Unlock`, `Lock`, `ApplyThemeBorder` und `CustomBars.bars` sind
unveraendert.

### Changed
- **Beide laufen ueber den Core** (`CreateModule(name, true)`). CustomBars war
  bisher gar kein Core-Modul (eigener `PLAYER_LOGIN`-Start, kein `/jugo status`,
  kein Ein-/Ausschalten im Spiel); jetzt wirkt das Haekchen "Eigene Actionbars
  aktivieren" sofort.
- **Alles ist umkehrbar.** ActionBars merkt sich vor dem ersten Eingriff den
  Zustand jedes Buttons (Icon-Ausschnitt und -Anker, Hotkey / Zaehler / Makroname
  mit Schrift, Farbe, Anker und Alpha, Rahmen- / Highlight- / Pushed-Alpha,
  Checked-Farbe, Cooldown-Optionen, Groesse) sowie der Leistendekoration
  (Gryphons, Seitenzahl, Hintergrund ...) und stellt alles beim Ausschalten wieder
  her. CustomBars gibt Blizzards Leisten, Maus, Pet- und Stance-Leiste (Parent und
  Anker), den Objective-Tracker und die Tastenbelegung zurueck.
- **"Live"-Zustand fuer CustomBars**: Die geschuetzten Operationen (Leisten
  bauen, Groessen, Zustandstreiber, Override-Bindings, Pet / Stance anheften)
  laufen nur ausserhalb des Kampfes und werden sonst nach dem Kampf nachgeholt --
  auch wenn das Modul inzwischen ausgeschaltet wurde. Neu: `Util.AfterCombat(key, fn)`
  (laeuft sofort oder nach dem Kampf, gleiche Schluessel werden zusammengefasst,
  ein Fehler stoppt die uebrigen nicht).
- **ActionBars**: Buttons werden nur noch einmal gestylt (neue kommen bei
  Zonenwechsel / Kampfende dazu) statt bei jedem Aufruf; kein `Pushed`-Texture
  mehr auf `nil` und kein `SetColorTexture` auf der Checked-Textur (beides war nicht
  rueckgaengig zu machen): jetzt Alpha bzw. Theme-Farbe. Hotkeys und Makronamen
  werden ueber Alpha statt `Show` / `Hide` geschaltet (Blizzard zeigt den Hotkey
  bei jeder Reichweitenaenderung selbst wieder). Der Fade-Poller (alle 0,1 s ueber
  alle Buttons) existiert nur noch, solange "Ausserhalb des Kampfes ausblenden"
  an ist. Ein Theme-Wechsel faerbt Glow und Checked-Zustand neu.
- **Positionen** der Leisten werden zusaetzlich mit dem Referenzpunkt
  (`relPoint`) gespeichert; alte Eintraege laden weiter.
- **Pet- und Stance-Leiste** merken sich Parent und Anker und werden beim
  Ausschalten zurueckgegeben; der Pin-Hook arbeitet ueber eine Tabelle statt ueber
  Felder in Blizzards Frames.
- **Objective-Tracker**: die Originalposition wird gemerkt und beim Ausschalten
  oder wenn "Questlog weicht Bars aus" abgeschaltet wird, zurueckgesetzt (vorher blieb er versetzt).

### Fixed
- **Hotkey-Anzeige verschwand** nach jeder Aenderung an Groesse / Abstand /
  Optionen: `UpdateConfig` von LibActionButton mischt nur mit den
  Standardwerten, `keyBoundTarget` ging dabei verloren. Jede Konfiguration traegt es
  jetzt mit.
- **"Proc-Glow"** hatte keine Wirkung (`handleOverlay` war fest an): jetzt steuert
  die Option den Glow.
- Die Option "Eigene Actionbars aktivieren" brauchte einen Reload; die Leisten
  bauen sich jetzt im laufenden Spiel auf bzw. ab.
- CustomBars erzwingt `countdownForCooldowns` nicht mehr bei jedem Start (das
  gehoert dem Cooldowns-Modul und seiner Option).
- Das Icon wurde von zwei Funktionen mit verschiedenen Abstaenden (1 px / 2 px)
  eingepasst: jetzt einheitlich 1 px.

### Removed
- Wirkungslose Einstellungen von ActionBars (`buttonSpacing`, die Unterkarte `bars`
  mit `enabled` / `buttonsPerRow`): wurden nirgends ausgewertet; die gespeicherten
  Werte bleiben in der Datenbank. Die toten Funktionen `UpdateButtonVisuals`,
  `StyleBlizzardBars`, `SetupFadeSystem` u. a. sind durch die neuen ersetzt.

### Hinweise
- Der Schalter "Eigene Actionbars aktivieren" und die Hinweistexte im Config
  ("Reload") bleiben bis zum Config-Neubau unveraendert.

## v1.2.5 "Buffs und CastBar" (2026-11-08)

Neubau Phase 6: Buffs, PlayerBuffs und CastBar von Grund auf neu. Gespeicherte
Einstellungen bleiben kompatibel (`buffs`, `playerBuffs`, `castbar`, gleiche
Positionsformate); `ApplySettings`, `Unlock`, `Lock`, `ResetPositions`,
`UnlockAll` / `LockAll` / `ResetAll` und die Slash-Befehle `/jugobuffs` und
`/jugocastbar` sind unveraendert.

### Changed
- **Alle drei laufen ueber den Core** (`CreateModule(name, true)`), ohne
  Login-Timer. Ein- und Ausschalten wirkt sofort -- bisher stand dafuer im
  Config "wirksam nach Reload" (die Hinweistexte bleiben bis zum Config-Neubau
  stehen).
- **Blizzards Rahmen werden umkehrbar versteckt** (neu: `Util.HideBlizzardFrame` /
  `Util.RestoreBlizzardFrame`): Buff-, Debuff- und Cast-Leisten (Player, Target,
  Focus, Pet) liegen unter einem versteckten Parent, statt dass ihre Events
  abgemeldet und ihre Skripte (`OnEvent`, `OnShow`, `OnUpdate`) ersetzt werden.
  Das liess sich bisher nicht rueckgaengig machen; jetzt bekommt man Blizzards
  Leisten beim Ausschalten sofort zurueck. In Kampf und bei geschuetzten Frames
  wird nachgeholt, sobald der Kampf endet.
- **Buffs ist die zentrale Stelle fuer Blizzards Buff-Frames**
  (`Buffs:Evaluate()`): `hidden` (PlayerBuffs an oder "auch Blizzard-Buffs bei
  Aus ausblenden"), `styled` (PlayerBuffs aus: Mover + JugoUI-Look) oder
  `default`. PlayerBuffs ruft sie bei jeder Aenderung auf; sie funktioniert auch,
  wenn das Buffs-Modul selbst aus ist. Beim Verlassen von `styled` werden
  Position, Parent, Skalierung und das Aussehen der Aura-Buttons wiederhergestellt.
- **PlayerBuffs**: die Behaelter werden einmal gebaut und beim Ausschalten nur
  versteckt (die Blizzard-AuraContainer deaktiviert); der Ersatz-Renderer ohne
  AuraContainer (Classic) legt seine Icons erst bei Bedarf an, faltet
  `UNIT_AURA`-Schuebe zu einem Update zusammen und hoert nur auf `player`.
  "Position zuruecksetzen" speichert die Standardposition ausdruecklich, damit
  sie auch nach dem naechsten Login gilt.
- **CastBar**: jede Leiste hoert nur auf die Events ihrer eigenen Einheit
  (`RegisterUnitEvent`); ihr `OnUpdate` laeuft nur waehrend eines lesbaren Casts.
  Groessen-/Icon-/Timer-Optionen werden an einer Stelle angewendet (vorher
  doppelt, mit alten Ankern nach dem Umschalten des Icons). Die Leisten nehmen die
  Maus nur noch im entsperrten Zustand. Die Spark-Position wird einmal verankert
  statt in jedem Frame gesetzt.
- **Unterbrechbarkeit bei geheimen Werten** (Arena / M+): der rote Ton und der
  Schild werden jetzt ueber `SetAlphaFromBoolean` aus dem geheimen Wert gesteuert,
  statt dass solche Casts immer als unterbrechbar gezeigt werden. Der pulsierende
  Glow bleibt auf bekannt unterbrechbare Casts beschraenkt.
- **Theme-Wechsel** erreicht jetzt auch die Blizzard-Buff-Frames
  (`Buffs:ApplySettings`).
- "Alle Buffs/Auras entsperren / sperren / zuruecksetzen" bezieht die JugoUI-Buff-
  Anzeige jetzt mit ein (bisher nur die Mover der Blizzard-Frames, die bei
  eingeschalteter Buff-Anzeige gar nicht existieren, und die Unit-Frame-Auras).

### Fixed
- **Kanal-Ticks** (`castTicks`) waren im Config als an angezeigt, im Code aber aus
  (fehlender Standardwert): jetzt an, wie angezeigt.
- Jede Aenderung im CastBar-Panel warf einen Lua-Fehler, sobald der Flat-Stil aus
  war (`Skin` war in `ApplySettings` nicht definiert).
- Ein `STOP` / `FAILED` eines anderen Zaubers versteckt keine laufende Cast-Leiste
  mehr; das `STOP` nach einem Interrupt kuerzt den roten Blitz nicht mehr ab, und
  ein neuer Cast waehrend des Blitzes wird nicht vom alten Timer versteckt.
- Die Gruppe "Blizzard Buff-Frame" im Config: `buffSize` / `debuffSize` und die
  Mover-Groessen wirken sofort; die Mover wurden bisher nur beim Erstellen
  dimensioniert.
- "Auras auf Bereich begrenzen" liess die Auras unsichtbar, wenn man die Option
  wieder ausschaltete; der Ticker dafuer lief ausserdem ewig weiter.
- Rollen-Presets riefen `Buffs:UpdateSettings` auf, das es nicht gibt: jetzt
  `ApplySettings` (Buffs und PlayerBuffs).
- Das Schreiben in `_` (globale Variable) in der Cast-Auslese ist weg.

### Removed
- Vier wirkungslose Regler "Blizzard Buff-Frame": Buff-/Debuff-Abstand und
  Buffs/Debuffs pro Reihe (Blizzards Anordnung bleibt unangetastet; gespeicherte
  Werte bleiben in der Datenbank).
- Die tote Einstellung `separateBuffsDebuffs`, die Funktionen `FormatTime` und
  `UpdateDurations` (No-op) in PlayerBuffs.

### Hinweise
- `UnitFrames` entscheidet beim Start, ob es eine eigene Player-Castbar baut
  (`castbar.enabled`). Wer die CastBar im Spiel ein- oder ausschaltet, braucht fuer
  diese eine Entscheidung weiterhin einen Reload.

## v1.2.4 "Chat und Skins" (2026-11-08)

Neubau Phase 5: Chat und Skins von Grund auf neu. Gespeicherte Einstellungen
bleiben kompatibel (`chat`, `skins`, `theme`); die oeffentlichen Methoden
(`ApplySettings`, `ApplyThemeBorder`, `ApplyTheme`, `GetThemeColor`,
`SetThemeColor`, `ApplyPreset`, `ApplyClassColor`, `ApplyFactionColor`,
`SkinBlizzardFrames` ...) sind unveraendert.

### Changed
- **Beide laufen ueber den Core** (`CreateModule(name, true)`): kein
  `PLAYER_LOGIN`-/1-s-Timer-Start mehr, Ein- und Ausschalten wirkt sofort.
- **Chat gibt alles zurueck, wenn er aus ist**: Blizzards Chatfenster (Alpha,
  Maus, Mausrad), die Tabs, die Button-Leiste und die Eingabezeile (Position,
  Rahmenstufe, Hoehe, Schrift, Alt-Pfeil-Modus, Dekotexturen) werden beim
  Ausschalten wieder so gesetzt, wie sie vorher waren.
- **Zeitstempel**: werden nur noch in unserer Anzeige vorangestellt. Blizzards
  `CHAT_TIMESTAMP_FORMAT` und die CVar `showTimestamps` werden nicht mehr
  veraendert -- eine getaintete Chat-Verarbeitung bekommt in 12.x Probleme mit
  geheimen Nachrichten. Hat der Spieler Blizzards Zeitstempel selbst an, gibt es
  keinen doppelten. Aus der Historie nachgeladene Zeilen haben keinen (die
  Uhrzeit ist nicht bekannt).
- **Klassenfarben** (`classColors`): setzt die CVar `chatClassColorOverride`
  und stellt den Wert des Spielers beim Abschalten der Option oder des Moduls
  wieder her.
- **Geheime Nachrichten** (12.x, Begegnungen / M+): werden unveraendert
  durchgereicht, nie bearbeitet; die Kopierfunktion ueberspringt sie.
- **Fensterliste**: Tabs werden auch bei `UPDATE_CHAT_WINDOWS` /
  `UPDATE_FLOATING_CHAT_WINDOWS` neu aufgebaut (zusammengefasst, ein Timer), ein
  geschlossenes, ausgewaehltes Fenster wird nicht mehr angezeigt. Die
  Anzeige des Kampflogs wird erst beim ersten Oeffnen des Tabs angelegt.
- **Eingabezeile**: Andocken auch ueber `ChatFrameUtil` (12.x) und beim Anzeigen.
- **Fenstergroesse/-position** wird mit dem Ankerpunkt gespeichert (alte Eintraege
  laden weiter); Hintergrund-Deckkraft gilt jetzt auch fuer Kopfleiste und Leiste.
- **Skins**: ein erneutes Faerben bereits gefaerbter Blizzard-Rahmen klappt jetzt
  (vorher blieb die alte Farbe nach einem Theme-Wechsel). Das Modul schreibt keine
  Felder mehr in Blizzard-Frames, "Blizzard-Frames skinnen" schaltet live um und
  gibt die Rahmenfarbe beim Ausschalten zurueck. Ein fehlerhaftes Modul beim
  Theme-Wechsel stoppt die uebrigen nicht mehr.

### Fixed
- **URL-Erkennung** (`urlLinks`) tat nichts: http(s)- und www-Adressen sind jetzt
  anklickbare Links in der Theme-Farbe; ein Klick zeigt die Adresse zum Kopieren.
- **Suchen** in der Kopierfunktion (Lupe in der Leiste) filtert jetzt wirklich;
  die doppelte zweite Kopier-Schaltflaeche ist entfernt.
- **Item-/Spell-Links** zeigen beim Darueberfahren den Tooltip.
- **"Kopier-Button"** (`copyChat`, Setup-Assistent) blendet die Lupe aus.
- **Theme-Wechsel** erreichte den Chat nie (`ApplyThemeBorder` fehlte); Akzentlinie,
  Eckenglanz, Badge, Eingabezeile und Tabs folgen jetzt dem Theme.
- `ColorText(text)` ohne Farbe nutzte nur den Rot-Kanal des Themes.

### Removed
- Zwoelf wirkungslose Skins-Optionen im Config-Fenster (Dunkler Modus,
  Glow-Effekte, Sanfte Animationen, Schrift-Skalierung, Rahmen-/Textur-/
  Lebensbalken-Stil, Schatten-Intensitaet, Animations-Tempo, Abgerundete Ecken,
  Button-Hover-Glow, Panel-Schatten): sie wurden nirgends ausgewertet. Gespeicherte
  Werte bleiben unberuehrt in der Datenbank.
- `Skins.backgroundStyles` (nirgends verwendet), die leeren Chat-Kompatibilitaets-
  methoden (`GetFont`, `HideBlizzardButtons`, `UpdateButtonVisibility`,
  `StyleAllTabs`) und die toten Theme-Ziele `PartyRaid`, `FloatingCombatText`,
  `QoL.infoFrame`.

## v1.2.3 "Nebenmodule" (2026-11-08)

Neubau Phase 4: PrivateAuras, PartyCooldowns und CombatFeedback von Grund auf
neu; das leere Character-Modul ist entfernt. Gespeicherte Einstellungen bleiben
kompatibel (`privateauras`, `combatfeedback`, die Gruppen-CD-Optionen im
`raidframes`-Abschnitt); `ApplySettings`, `Unlock` und `Lock` sind unveraendert.

### Changed
- **Alle drei laufen ueber den Core** (`CreateModule(name, true)`): kein
  `PLAYER_LOGIN`-/1-s-Timer-Start, kein "warte bis die DB da ist". Ein- und
  Ausschalten in der Config wirkt sofort -- bisher brauchte CombatFeedback dafuer
  einen Reload, weil es beim Start abbrach, wenn es ausgeschaltet war.
- **PartyCooldowns**: der Dauer-Ticker (alle 0,5 s, immer) laeuft nur noch, solange
  ein Cooldown angezeigt wird. `UNIT_SPELLCAST_SUCCEEDED` (global, sehr haeufig)
  ist nur registriert, solange "Gruppen-CDs zeigen" an ist. Symbole stehen jetzt
  in fester Reihenfolge (aelteste zuerst) statt in `pairs()`-Reihenfolge, in der
  sie beim Aktualisieren springen konnten. Das Modul hat einen eigenen
  Ein/Aus-Schalter (`partycooldowns.enabled`); die Optionen bleiben im
  `raidframes`-Abschnitt, und Ausschalten fasst die Raidframes nicht an.
- **PrivateAuras**: beim Ausschalten werden die Anker entfernt und der Container
  versteckt; die Anker werden nur bei laufendem Modul neu gesetzt.
- **CombatFeedback**: Ausschalten gibt Blizzards Kampftext sofort zurueck (Preset
  wie bisher), Einschalten blendet ihn wieder aus. Steht das Modul von Anfang an
  auf "aus", geschieht das beim Login wie bisher. Liegt der Spieler-Frame beim
  ersten Aufbau noch nicht vor, rutscht der Anker nach dem Zonenwechsel dorthin
  (ohne gespeicherte Position).

### Removed
- **Character**: das Modul war leer ("Charakterfenster bleibt Blizzard"), hat sich
  aber trotzdem registriert. Datei, Ladeeintrag und Eintrag in `ModuleLoadOrder`
  sind weg.

### Getestet
- Lua 5.1 mit gestubbter WoW-API: Syntax aller 101 Dateien; 40 Kern-, 128
  Kleinmodul-, 215 Mittelmodul- und 90 Tests fuer diese drei Module (Anker,
  Gruppenrollen, Cooldown-Ablauf, Secret-Werte, Pool-Ueberlauf, Lock/Unlock/Drag,
  Aus-/Einschalten, Profilwechsel).
- NICHT im WoW-Client getestet.

## v1.2.2 "Mittelmodule" (2026-11-08)

Neubau Phase 3: Tooltip, Minimap, Bags und QoL von Grund auf neu geschrieben.
Gespeicherte Einstellungen bleiben kompatibel; die Methoden, die Config und
Skins aufrufen (`ApplySettings`, `SetScale`, `SetAlpha`, `SetOneBag`,
`UpdateAllButtons`), sind unveraendert.

### Changed
- **Alle vier Module laufen ueber den Core** (`CreateModule(name, true)`) und
  lassen sich in der Config sofort ein- und ausschalten. Ausgeschaltet entfernen
  sie ihre Anpassungen wieder: Tooltip-Farben/Skalierung, Bags-Skin, JugoUI-Leisten
  der Minimap, Kamera-CVars und Fehlerrahmen von QoL.
- **Haken werden nur einmal gesetzt** (Tooltip, Bags, Minimap, QoL): jeder prueft
  `active` und die aktuelle Einstellung, statt sie bei jedem Start neu zu
  verdrahten; Optionen wirken ohne Reload.
- **QoL** registriert alle Events, solange das Modul laeuft, und prueft die
  jeweilige Option erst beim Ereignis. Vorher mussten Duell-, Quest-,
  Fluester-, Auto-Release- und Easy-Delete-Haken beim Login aktiv sein.
- **Bags**: Item-Level wird synchron ueber `ItemLocation` gelesen statt mit einer
  Async-Closure pro Update; Updates nach Oeffnen/BAG_UPDATE_DELAYED werden
  zusammengefasst. "Eine Tasche" greift nur ein, wenn das Profil einen Wert dafuer
  hat (vorher setzte ein frisches Profil Blizzards Einstellung auf "aus").
- **Minimap**: `HookScript` statt `SetScript` -- Blizzards Linksklick-Ping und
  Rechtsklick-Menue bleiben erhalten. Das gespeicherte Position-Format bekommt
  den Namen des Ankers als fuenften Eintrag, alte Positionen laden weiter.
  Theme-Wechsel faerbt jetzt auch Glow, Ecken und Verlauf um.

### Fixed
- **Tooltip**: "Im Kampf ausblenden" funktioniert jetzt auch beim Kampfstart
  (`OnCombatStart` wurde nie aufgerufen). "Gilde zeigen" haengt den Gildenrang
  an Blizzards Gildenzeile an (die Option hatte keine Wirkung). Doppelte
  Zeilen werden per Daten-Identitaet und Zeilenzahl vermieden statt per
  0,5-s-Zeitfenster; ein neu aufgebauter Tooltip bekommt seine Zeilen wieder.
  "Am Cursor verankern" ist jetzt live schaltbar.
- **Minimap**: das Post-Symbol wurde bei "nicht ausblenden" immer angezeigt,
  auch ohne neue Post; Garnison-/Kalender-Buttons kommen nur zurueck, wenn
  Blizzard sie zeigte. Die Position wurde relativ zu `UIParent` gespeichert,
  obwohl Blizzard die Minimap am Cluster verankert (falsche Lage nach Reload).
  Koordinaten sind bei secret/fehlender Position `--` statt Fehler.
- **Bags**: Skalierung im Kampf wird bis zum Kampfende zurueckgestellt statt
  einen geschuetzten Frame anzufassen.
- **QoL**: "Schnelles Plündern" tat bei Standard-Autoloot nichts (falsch
  verglichenes Event-Argument). Einladungen automatisch annehmen pruefte
  Freunde mit dem Namen statt der GUID (griff praktisch nie); Gilde und
  Battle.net-Freunde zaehlen jetzt auch. Fluester-Einladung entfernte den
  Realm und scheiterte realmuebergreifend; sie prueft jetzt auch, dass man
  Leiter/Assistent ist. Gilden-Reparatur faellt auf eigenes Gold zurueck, wenn
  die Gildenbank leer ist. Auto-Quest nimmt pro Gespraech nur noch eine Quest
  (die naechste folgt mit dem naechsten Fenster) und laesst sich mit Shift
  umgehen. Verkaufen ueberspringt Items ohne Wert und gesperrte Items und
  schliesst das Reagenzientaschen-Fach ein.

### Removed
- **QoL "Verbessertes Handwerk"**: ersetzte `OnAccept` eines vermutlich
  nicht existierenden Dialogs durch eine leere Funktion (taintet
  `StaticPopupDialogs`) und hatte nie eine Wirkung.
- **QoL "Koordinaten zeigen"**: ohne Funktion (die Minimap zeigt Koordinaten
  ueber ihre eigene Option). Beide Checkboxen sind aus der Config entfernt; die
  gespeicherten Werte bleiben harmlos im Profil.
- Dauer-Ticker der Charakterblatt-Anzeige (1 s, immer): Aktualisierung jetzt
  per Ereignis und beim Oeffnen des Charakterfensters.

### Changed behaviour -- bitte beachten
- **QoL "Blizzard-Frames verschiebbar"** ist jetzt eine Option (Standard: aus).
  Vorher machte QoL Spieler-/Ziel-/Fokus-Frame und MinimapCluster immer per
  Ziehen verschiebbar und ersetzte deren `OnDragStart`/`OnDragStop`.
- Beim Abschalten von Minimap kommen die quadratische Maske und die
  Legacy-Chrome-Elemente erst nach `/reload` zurueck (Blizzard bietet kein
  Zuruecklesen).
- Tooltip-"Ausblenden (Fade)" hat weiterhin keine Wirkung (Option bleibt in der
  Config, bis die Config neu gebaut wird).

### Getestet
- Lua 5.1 mit gestubbter WoW-API: Syntax aller 102 Dateien; 40 Kern-, 128
  Kleinmodul- und 215 Mittelmodul-Tests (Config-Umschalten, Events, Secret-Werte,
  Kampf, Aus-/Einschalten ohne doppelte Haken, Profilwechsel, Aufraeumen).
- NICHT im WoW-Client getestet; Optik und Zusammenspiel mit Blizzards Frames
  (Tooltip-NineSlice, Container-Frames, Minimap-Cluster) sind nur ueber den
  Quelltext gegengelesen.

## v1.2.1 "Kleinmodule" (2026-11-08)

Neubau Phase 2: die acht kleinen Module von Grund auf neu geschrieben
(Cooldowns, CursorMarker, CombatFade, LossOfControl, Objectives, AFKMode,
DataBar, XPBar). Gespeicherte Einstellungen bleiben kompatibel, die
oeffentlichen Methoden (`ApplySettings`, `Update`, `Unlock`/`Lock`,
`Refresh`, `ResetPosition`) sind unveraendert, damit Config und Skins
weiter funktionieren.

### Changed
- **Alle acht Module laufen jetzt ueber den Core** (`CreateModule(name, true)`):
  kein eigener `PLAYER_LOGIN`-/Timer-Start mehr, kein "warte bis die DB da ist".
  Aus-/Einschalten in der Config wirkt sofort (`module:Sync()`), auch beim
  Profilwechsel. Ein ausgeschaltetes Modul ist wirklich still: Events
  abgemeldet, Frames versteckt, Timer gestoppt.
- **Core**: neue Helfer fuer verwaltete Module -- AceEvent eingebettet,
  `defaults` als Rueckfall fuer `GetSetting`, `RegisterEventSafe` (ueberspringt
  Events, die der Client nicht kennt), `Core:SyncModule`, Schutz gegen
  Re-Entrancy in `EnableModule`. `defaults.enabled = false` (CombatFade) gilt
  jetzt auch fuer den Start und erzeugt keine "Disabled:"-Meldung im Chat.
- **Weniger Dauerlast**: DataBar-Ticker, CombatFade-Poller, LossOfControl-Ticker
  und CursorMarker-OnUpdate laufen nur noch, solange das Modul aktiv und
  sichtbar ist (vorher liefen Ticker/Poller auch ausgeschaltet weiter bzw.
  wurden nie gestoppt). `BAG_UPDATE`/`QUEST_LOG_UPDATE`-Salven werden zu einem
  Update zusammengefasst (DataBar, XPBar, Objectives).
- **XPBar**: schreibt keine Standardwerte mehr ins Profil und ueberschreibt
  `module.db` nicht mehr; Zeilen-Layout wird an einer Stelle berechnet (vorher
  verteilt auf drei Funktionen); Reputation/Renown/Freundschaft in einer
  Funktion statt doppelt in Anzeige und Tooltip.
- **AFKMode**: Akzentfarbe/Klassenfarbe werden bei jedem Einblenden gesetzt
  (Theme-Wechsel wirkt ohne Reload); Model/Zeichenketten bereinigt.

### Fixed
- **LossOfControl**: der 0,1-s-Ticker lief ab dem ersten CC fuer immer weiter;
  `Lock()` rief `JugoUI.T` ohne Pruefung auf. Beides behoben.
- **Objectives**: Haken auf `SetPoint` wurde nur beim ersten Start gesetzt und
  konnte nicht mehr abgeschaltet werden -- jetzt per `active`-Flag steuerbar.
  Das Abschalten der Option **blendet den Tracker nicht mehr aus** (vorher
  `SetShown(false)`), es beendet nur das Skinning.
- **CombatFade**: der Fehlerfilter verglich bei fehlenden Konstanten mit einem
  leeren String und haette leere Meldungen verschluckt; die Liste wird jetzt
  nur aus vorhandenen Konstanten aufgebaut.
- **CursorMarker**: `GLOBAL_MOUSE_DOWN` wird nur registriert, wenn der Client das
  Event kennt (Classic-Varianten warfen sonst einen Fehler).
- **Core**: `CreateModule(name, true)` registriert das Modul selbst; ein
  vergessenes `RegisterModule` hat es vorher stillschweigend tot gelassen.

### Getestet
- Lua 5.1: Syntax aller 102 Dateien; 40 Kern-Tests und 128 Modul-Tests gegen
  eine gestubbte WoW-API (Start, Config-Umschalten, Events, Lock/Unlock,
  Drag/Position speichern, secret values, unbekannte Events, Profilwechsel,
  spaet erzeugter Objective-Tracker, Aufraeumen beim Abschalten).
- NICHT im WoW-Client getestet; Optik (Layout, Texturen) ist nur ueber den
  Code abgesichert, nicht visuell.

---

## v1.2.0 "Fundament" (2026-11-08)

Neubau Phase 1: Kern des Addons (Modul-Manager, Datenbank, Hilfsfunktionen)
von Grund auf neu geschrieben. Die Module selbst sind in dieser Version noch
unveraendert und folgen in den naechsten Phasen. Gespeicherte Einstellungen
(`JugoUIDB`) bleiben vollstaendig kompatibel.

### Changed
- **`Core/Core.lua` neu**: ein einheitlicher Modul-Lebenszyklus
  (`RegisterModule -> OnInitialize -> OnEnable -> OnDisable`).
  - Jeder Hook laeuft geschuetzt (`xpcall`): ein fehlerhaftes Modul bricht den
    Start der anderen nicht mehr ab; der Fehler steht in `/jugo status`.
  - `module.db` ist jetzt immer gesetzt. Vorher war es `nil` fuer alle Module,
    die beim Laden der Dateien registriert wurden (die DB existiert erst spaeter).
  - Neue Option `autoStart`: neue Module setzen `autoStart = true` und brauchen
    keinen eigenen `PLAYER_LOGIN`-/Timer-Start mehr. Alte Module, die sich selbst
    starten, laufen unveraendert weiter und werden nie doppelt initialisiert.
  - Neue Nachrichten (AceEvent): `JUGOUI_MODULE_ENABLED`, `JUGOUI_MODULE_DISABLED`,
    `JUGOUI_PROFILE_CHANGED`.
  - Neue Befehle: `/jugo enable|disable|toggle <modul>`, `/jugo version`.
    `/jugo status` zeigt jetzt alle Module inkl. Fehler und "self-managed".
- **`Core/Database.lua` neu**: nummerierte Migrationen, Schema-Version pro
  Profil (`profile._schema`), Migration laeuft auch beim Profilwechsel/-kopieren.
  Migration v2 wandelt alte Boolean-Abschnitte (`profile.chat = true`) in
  Tabellen um. `Export()` escaped Strings korrekt und sortiert die Schluessel.

### Fixed
- `Util.Split` baute den Trenner in ein Lua-Pattern ein: `"."` traf jedes
  Zeichen, `"%"`/`"("` warfen Fehler. Dadurch war `Database:Get/Set` mit
  Punkt-Pfaden unbrauchbar. Jetzt Plain-Suche, leere Felder bleiben erhalten.
- `Util.DeepCopy`: zyklensicher, Metatables werden geteilt statt geklont.
- `Util.Trim/FormatNumber/FormatTime/FormatMoney` vertragen `nil`/negative Werte.
- Tote Eintraege in `JugoUI.ModuleLoadOrder` ("FCT") entfernt.

### Getestet
- Lua 5.1 (wie WoW): Syntax aller 102 Lua-Dateien, 40 Verhaltenstests des
  Kerns gegen gestubbte WoW-API (Lebenszyklus, Fehlerisolation, Spaet-
  Registrierung, Migration, Export-Roundtrip, Slash-Befehle).
- NICHT im WoW-Client getestet.

---

## v1.1.11 "Forever" (2026-09-17)

### Added
- **Unterstuetzung fuer World of Warcraft: Forever (Classic+), Patch 1.60.1.**
  Der Client ist bei dieser Installation als Produkt `wow_classic_beta`
  (Build 1.60.1.69893, Flavor `wow_classic_beta`) vorhanden.
  - Neue **`JugoUI_Camelot.toc`**: Forever laedt laut Blizzards TOC-Regeln das
    Suffix `_Camelot`. Ohne diese Datei waere der Client auf die generische
    `JugoUI.toc` zurueckgefallen -- also auf die RETAIL-Modulliste. Die neue TOC
    nutzt `Modulesoad_vanilla.xml` (Vanilla-Inhalte auf modernem Client:
    keine Arena, keine Spezialisierungen, kein Edit Mode) mit
    **Interface 16001** (1.60.1 nach Blizzards Ableitungsregel).
  - **Client-Erkennung** (`JugoUI.IS_FOREVER`, `IS_VANILLA_LINE`, FLAVOR
    "Forever"): Fuer Forever ist noch keine `WOW_PROJECT_ID`-Konstante
    dokumentiert, daher wird ueber die Version erkannt -- jeder Nicht-Retail-
    Client ab 1.60 (Classic Era endete bei 1.15.x / 11509). Das greift
    unabhaengig davon, ob der Client die Classic-ID weiterverwendet oder eine
    neue meldet. PvP-/PvE-Panels blenden sich ueber `HAS_ARENA` /
    `HAS_PVE_MODULE` selbst aus.
  - Mit echtem Lua getestet (13/13): Forever mit Classic-ID, Forever mit neuer
    ID, sowie Classic Era, Retail und TBC ohne Regression.
- **Debug-Panel** zeigt jetzt oben Client, Version, Build und Interface -- damit
  auf einem neuen Flavor sofort sichtbar ist, was JugoUI erkennt.

### Hinweis
- `Core/Compat.lua` fuellt nur fehlende APIs auf und ueberschreibt nie
  vorhandene, laeuft auf dem neuen Client also gefahrlos.
- Sollte Forever eine andere Interface-Nummer erwarten, erscheint JugoUI in der
  Addon-Liste als "veraltet" (dann "Veraltete AddOns laden" aktivieren und mir
  die Ausgabe von `/dump select(4, GetBuildInfo())` schicken).

---

## v1.1.10 "Aura-Container" (2026-09-13)

Nutzer-Report: "Buffs und Debuffs gehen infight weg."

### Ursache
- In 12.1 tragen fast alle `C_UnitAuras`-Abfragen das Flag
  `RequiresUnitAuraAccess`: Addon-Code darf Auren nicht mehr lesen, sobald sie
  eingeschraenkt sind -- und das ist im Kampf auch in der offenen Welt der Fall.
  Jede selbst gezeichnete Aura-Anzeige wird im Kampf leer. Der Proxy aus v1.1.7
  hat nur die Fehler stummgeschaltet.
- Blizzards vorgesehener Weg ist das neue Addon `Blizzard_AuraContainer`: ein
  `AuraContainer`-Widget (`CustomAuraContainerTemplate`), das die Auren selbst
  liest und zuweist. Das Addon liefert nur Layout, Filter und die Regionen jedes
  Buttons (Icon, Cooldown, Stapel, Dispel-Rahmen). oUF (Basis von ElvUI u.a.)
  nutzt denselben Weg.

### Changed
- Neuer Helfer `Core/AuraContainer.lua` baut solche Container im JugoUI-Look.
  API aus Blizzards Quelltext (`Blizzard_CustomAuraContainer.lua`,
  `Blizzard_CustomAuraButton.lua`, `Blizzard_AuraContainerShared.lua`) belegt,
  mit echtem Lua gegen einen Mock getestet (16/16).
- **PlayerBuffs** (Buffs/Debuffs oben rechts) nutzt ihn als erstes Modul:
  Groesse, Icons pro Reihe, Wachstumsrichtung und Dauer-Anzeige wirken weiter
  live; Rechtsklick bricht Buffs ab; Debuffs bekommen den Dispel-Rahmen.
- Entsperren: Das Overlay faengt den Drag jetzt selbst ab, weil die
  Container-Buttons ueber dem Halter liegen.
- Classic-Clients haben das Template nicht und behalten die bisherige Anzeige
  (dort ist nichts gesperrt).

### Noch offen
- Raidframes, Unit-Frame-Auren, Nameplate-DoTs und BigDebuffs folgen nach
  demselben Muster, sobald der Pilot im Spiel bestaetigt ist.

---

## v1.1.9 "Button-Anmeldung" (2026-09-13)

### Fixed
- **Actionbars grau, kein GCD, keine Cooldowns (Retail 12.1).** Blizzards eigene
  Buttons rufen in 12.1 bei jedem Aktionswechsel
  `C_ActionBar.RegisterActionUIButton(button, action, cooldownFrame)` auf
  (`ActionBarActionButtonMixin:UpdateAction`). Der Client liefert Nutzbarkeit und
  Cooldowns offenbar nur noch an so angemeldete Buttons. LibActionButton kannte den
  Aufruf nicht: Cooldown-Abfrage, GCD-Logik, Usable-Farben und Events waren
  nachweislich identisch mit Blizzards 12.1-Code (und mit ElvUIs aktueller Lib),
  aber die Buttons waren nie angemeldet. Jetzt meldet LAB jeden Button beim
  Aktionswechsel an bzw. ab; lehnt der Client das im Kampf ab, wird es nach
  Kampfende nachgeholt.
- **Rechtsklick auf Target/Focus/Boss** setzte seit 12.0 den Fokus statt Blizzards
  Menue zu oeffnen. Fokus-per-Rechtsklick gehoert zu den Arena-Frames (dort
  unveraendert) -- Unit-Frames oeffnen wieder das Dropdown-Menue.

### Werkzeug
- Preflight prueft die Syntax jetzt inklusive `Libs/` (101 Dateien), weil
  LibActionButton ein gepatchter Fork ist.

---

## v1.1.8 "Geheime Klassen" (2026-09-13)

Zweite 12.1-Welle (~1.370 Meldungen), drei Ursachen.

### Fixed
- **Geheimes Klassen-Token** (UnitFrames 912x, Tooltip, Nameplates): `UnitClass()`
  liefert in 12.1 fuer manche fremde Einheiten (Ziel des Ziels, Ziele in
  eingeschraenkten Inhalten) ein geheimes Token. Eine Tabelle damit zu indizieren
  -- `RAID_CLASS_COLORS[class]` -- wirft. Neuer Helfer `Util.ClassColorTable(class)`
  liefert bei geheimem Token `nil`, die Aufrufer fallen auf ihre neutrale Farbe
  zurueck. Umgestellt: 11 Stellen in Nameplates, UnitFrames, Tooltip, RaidFrames,
  ArenaFrames, PartyTrinkets. Dazu `CLASS_ICON_TCOORDS` (Klassen-Portraet),
  `CLASS_DISPEL` (Arena) und `Util.GetClassColor`. Stellen, die nur das eigene
  Token lesen (AFK, Cursor, Skins, Setup, Klassenressourcen), bleiben -- das ist
  nie geheim.
- **Nameplates:1463** (87x): `GetAlpha()` auf Blizzards Nameplate-Highlight und
  -Castbar ist geheim, der Vergleich `> 0` warf. Wird jetzt nur verglichen, wenn
  lesbar; sonst wird die Alpha einfach gesetzt.
- **QoL / Haltbarkeit** (359x): Die Fehler kamen aus *Blizzards* MawBuffs-Code,
  ausgeloest von JugoUI. QoL rief bei jedem Ausruestungs-/Haltbarkeits-Event
  `Hide`, `SetScale(0.001)` und `SetPoint` auf `DurabilityFrame` auf -- einem
  Edit-Mode-Frame. Das startet Blizzards Layout-Kette (Objective Tracker ->
  MawBuffs -> Aura-Abfrage) unter JugoUIs Taint, was 12.1 blockt. Jetzt einmalig
  und nur ueber `SetAlpha(0)` -- reines Zeichnen, kein Layout.

### Hinweis
- In den betroffenen Situationen zeigen Frames die neutrale statt der
  Klassenfarbe. Das Token ist dort fuer Addons nicht lesbar.

---

## v1.1.7 "Aura-Sperre" (2026-09-13)

Nutzer-Report (Retail 12.1): Fehlerflut
`GetAuraDataByIndex() / GetBuffDataByIndex() / GetUnitAuras(): Auras cannot be
accessed when secret while tainted by 'JugoUI'` -- 102x Nameplates, 95x Unit
Frames, 19x BigDebuffs.

### Ursache
- In 12.0 lieferten die `C_UnitAuras`-Abfragen bei eingeschraenkten Auren (Arena,
  M+, Encounter) **geheime Werte** zurueck, mit denen man anzeigen konnte. **12.1
  wirft stattdessen einen Fehler**, sobald der Aufrufer ein Addon ist.
- Addon-Code ist immer "tainted", und selbst Blizzards vorgefilterte Abfragen
  (`HARMFUL|CROWD_CONTROL`, `HARMFUL|RAID`), die in 12.0 als secret-sicher galten,
  werfen -- BigDebuffs nutzt genau so einen Filter. Es gibt also keinen erlaubten
  Weg an die Daten; einzig korrekt ist "gerade nichts lesbar".
- Betroffen waren 10 Dateien, nicht nur die 3, die schon gefeuert hatten.

### Fixed
- Neuer zentraler Proxy `JugoUI.SafeAuras` (Core/Utilities.lua). Betroffene
  Dateien ueberdecken die globale Tabelle lokal:
  `local C_UnitAuras = JugoUI.SafeAuras`. Jede Funktion ist pcall-geschuetzt und
  liefert bei der Sperre nichts zurueck. Alle Aufrufstellen behandelten `nil`
  bereits als "keine Aura" (Index-Schleifen brechen ab, Listen werden geprueft)
  -- die Anzeigen bleiben in gesperrten Situationen leer statt Fehler zu werfen.
- **Nur** der Secret-Fehler wird geschluckt; alle anderen Fehler werden
  weitergereicht, damit echte Bugs in BugSack sichtbar bleiben.
- Die **globale** `C_UnitAuras` bleibt unangetastet -- ein Ersetzen wuerde Blizzards
  eigene Aura-Anzeigen fuer alle tainten.
- Eingebunden in: Nameplates, UnitFrames, BigDebuffs, RaidFrames, PlayerBuffs,
  ArenaAlerts, Immunities, BuffReminder, PvE, Utilities. PrivateAuras bewusst
  nicht -- dort nur Anker-Registrierung, bereits pcall-geschuetzt.
- Mit echtem Lua gegen eine simulierte API getestet (9/9): Sperre geschluckt,
  andere Fehler weitergereicht, Mehrfach-Rueckgaben erhalten, Funktion als Wert
  (UnitFrames-Muster), Wrapper-Cache.

### Hinweis
- Das stoppt die Fehler, macht die Auren in gesperrten Situationen aber nicht
  wieder sichtbar -- das laesst 12.1 fuer Addons offenbar nicht mehr zu.

---

## v1.1.6 "Tote Regler" (2026-08-23)

10 Einstellungen, die im UI anklickbar waren, aber nichts bewirkt haben.

### Fixed -- Minimap
- **Tracking/Kalender/Garnison/Post ausblenden** taten nichts:
  `HideBlizzardElements` blendete eine feste Liste aus und ignorierte die vier
  Schalter -- Tracking, Kalender und Garnison waren IMMER weg, das Post-Icon
  wurde sogar explizit wieder eingeblendet. Die vier sind jetzt an ihre
  Einstellung gebunden.
- Dabei wichtig: Die alte Fassung rief auf allem `UnregisterAllEvents()` auf.
  Das laesst sich ohne Reload nicht rueckgaengig machen und haette ein
  Wieder-Einschalten unmoeglich gemacht -- umschaltbare Elemente werden jetzt
  nur noch versteckt, nie entkoppelt.
- Retail hat die Minimap-Kinder in 10.0 umbenannt (`MinimapCluster.*`), Classic
  nutzt weiter die alten Globals. Beide Namen werden aufgeloest.
- Die Schalter wirken sofort (`ApplySettings` wendet sie erneut an) statt erst
  nach einem Reload.
- **Minimap-Button**: Der Schalter wirkte zwar sofort, aber der Button kam nach
  jedem Reload zurueck -- die Options schreiben `show`, das Modul las `hide`.
  Beide Schluessel werden jetzt geschrieben und gelesen.

### Added / Fixed -- Tooltip
- **Lebenswert zeigen** (neu): HP als Zahl inkl. Prozent. Secret-sicher --
  gegnerisches Leben ist in Arena/M+ ein geheimer Wert, die Zeile entfaellt dann
  statt zu fehlern.
- **Realm zeigen** (neu): Server-Name bei Spielern von anderen Realms.
- **Dunkler Hintergrund** wirkte nie: `StyleTooltip` war hinter
  `if tooltip.JugoStyled then return end` gesperrt, und `OnTooltipShow` hat die
  Farbe bei jedem Anzeigen fest ueberschrieben. Beide Stellen respektieren jetzt
  die Einstellung.
- **Gegenstandsqualitaet-Rahmen** lief bedingungslos und ignorierte seinen
  eigenen Schalter.
- Die vier Schluessel stehen jetzt explizit in den Defaults -- `GetDB` liefert
  Defaults nur zurueck, ohne sie zu speichern, sodass die Checkbox "an" zeigte
  waehrend der Wert `nil` war.

---

## v1.1.5 "Aufraeumen" (2026-08-23)

### Removed
- **Toter InfoBar-Code.** Das Modul `Modules/InfoBar/` existiert nicht mehr -- es
  wurde durch **DataBar** ersetzt (dessen Datei sich selbst als "Self-contained
  successor to the old InfoBar" bezeichnet). Zurueckgeblieben waren: die nie
  aufgerufene Panel-Funktion `CreateInfoBarPanel` (~65 Zeilen, 22 Regler), die
  ungenutzte `SetInfoBarLocked`-Hilfsfunktion, ein Positions-Eintrag der
  Rollen-Profile, ein toter Aufruf in Skins.lua, die `infobar`-Defaults in
  Constants.lua und ein Uebersetzungs-Eintrag. Insgesamt ~100 Zeilen.
- Wichtig: Das Panel war im UI **nicht erreichbar** (keine Kategorie, kein
  Aufruf) -- es war also kein sichtbarer Fehler, sondern Altlast, die das
  Auffinden echter Bugs erschwert hat.

### Changed
- Die Suchbegriffe des entfernten Panels (FPS, Latenz, Gold, Haltbarkeit,
  Speicher, "infobar") zeigen jetzt auf das **QoL-Panel**, wo die DataBar-Regler
  tatsaechlich sitzen -- vorher fuehrte die Suche ins Leere.

### Werkzeug (ausserhalb des Addons, wird nicht ausgeliefert)
- `tools/preflight.sh` prueft vor jedem Deploy: Lua-Syntax aller Dateien,
  Config-Sections ohne lesendes Modul (der InfoBar-Fall) und Config-Keys, die
  kein Modul liest. Ausserdem ist jetzt Lua 5.4 installiert -- vorher konnten
  Aenderungen nur ungeprueft deployt werden.
- Erster Lauf: 59 Dateien, 0 Syntaxfehler, keine toten Sections mehr.

---

## v1.1.4 "Patch 12.1" (2026-08-13)

### Client-Update (aus den installierten Clients gelesen)
- **Retail / Midnight 12.1.0** (Build 69273): Interface **120007 -> 120100**.
- **Classic Era 1.15.9** (69109): Interface **11508 -> 11509**.
- MoP Classic 5.5.4 (neuer Build 69155) und TBC Anniversary 2.5.6 (neuer Build
  69110) — jeweils nur neue Builds, Interface unverändert (50504 / 20506).

### Hinweis
- Die Versions-Gates im Addon sind alle `>=`-Vergleiche und greifen mit 120100
  unverändert korrekt: `IS_MIDNIGHT` (>= 120000) bleibt aktiv, ebenso die
  PvP-Offensiv-Sperre aus 12.0.7 (`>= 120007`), die Blizzard nicht zurückgenommen
  hat.
- Etwaige API-Änderungen von 12.1.0 sind hier NICHT eingearbeitet — dieser
  Eintrag hebt die Kompatibilitäts-Kennung an, damit das Addon nicht als
  „veraltet" gilt. Auftretende Lua-Fehler bitte melden.

---

## v1.1.3 "Raid-Auren" (2026-08-08)

Nutzer-Report: „buffs und debuffs fehlen bei raid frames."

### Fixed
- **Debuffs fehlten fast vollständig**: Eine einmalige Migration (`_auraFilterV3`)
  hatte `showDispellableOnly = true` gesetzt — der Filter zeigt nur Debuffs, die
  die eigene Klasse entfernen kann. Für diesen Schalter gab es **überhaupt kein
  UI**, er war also nicht rückgängig zu machen. Neue Checkbox „Nur bannbare
  Debuffs" (Standard weiterhin an, aber jetzt abschaltbar → alle Debuffs).
  Nicht zu verwechseln mit „Dispellbares hervorheben" (`showDispellable`), das
  nur die Frame-Einfärbung steuert — beide Schlüssel existierten nebeneinander.
- **Buffs waren nicht voll aktivierbar**: Dieselbe Migration setzte
  `showAllBuffs = false`; zusammen mit `showImportantBuffsOnly` (Standard an)
  blieben selbst bei aktivem „Buffs zeigen" nur die Zauber der internen
  Wichtig-Liste übrig. Beide Filter haben jetzt eigene Schalter.
- **Aura-Regler wirkten erst nach Reload**: Die Icon-Pools werden einmalig bei
  der Frame-Erstellung gebaut, `ApplySettings` fasste sie nie an — Größe und
  „Max."-Regler taten nichts, und ein erhöhtes Maximum ließ die zusätzlichen
  Slots schlicht fehlen. Neues `ApplyAuraLayout` skaliert, positioniert und legt
  fehlende Icons nach.

### Added
- Raid-Frame-Auren-Panel vervollständigt: „Max. Buffs" und „Buff-Größe" gab es
  bisher nur für Debuffs.

### Changed
- Buff- und Debuff-Icons entstehen jetzt über einen gemeinsamen `CreateAuraIcon`
  (sie waren zeichengleich dupliziert), damit Erstellung und Live-Update nicht
  auseinanderlaufen können.

---

## v1.1.2 "Empower" (2026-08-08)

Nutzer-Report (Retail): „bei retail fehlt die Castleiste für verstärkte Spells
wie z.B. Evoker."

### Added
- **Verstärkte Zauber (Empowered Casts) in der Castbar** — bisher hatte das
  Modul dafür überhaupt keine Unterstützung: Die Events
  `UNIT_SPELLCAST_EMPOWER_START/UPDATE/STOP` waren nie registriert, sodass
  Feueratem & Co. gar keine Leiste erzeugten.
  - Registrierung nur dort, wo die API existiert (`GetUnitEmpowerStageDuration`);
    ein unbekanntes Event zu registrieren wirft auf Classic einen Fehler.
  - Empowers **füllen sich auf** statt wie ein Channel zu leeren — sie laufen
    daher über den Cast-Zweig der Fortschrittsrechnung.
  - **Stufen-Marker** an den echten kumulativen Stufengrenzen
    (`GetUnitEmpowerStageDuration`, 0-indexiert wie in Blizzards eigener Leiste),
    nicht an gleichmäßigen Abschnitten — die Stufen sind unterschiedlich lang und
    die Gesamtdauer enthält zusätzlich das Halten auf Maximum.
  - **Farbe je erreichter Stufe** (I–IV) plus aufleuchtender Marker, und die
    Zeitanzeige zeigt während des Empowers die Stufe statt der Restsekunden —
    das ist die Information, auf die man beim Loslassen reagiert.
  - Gegnerische Evoker mit geheimen Castzeiten (Arena/M+): Die Leiste läuft über
    die sichere Timer-API und füllt jetzt in die richtige Richtung; Marker
    entfallen dort, weil die Stufenzeiten nicht lesbar sind.

---

## v1.1.1 "Buff-Control" (2026-07-30)

Nutzer-Report: „the buffs section in the top right is locked and I can't remove it
or drag it elsewhere. Just wish I could disable it." — beides waren echte Bugs.

### Fixed
- **Buff-Frames ließen sich nicht verschieben**: Die Aura-Icons sind mausaktive
  Buttons und decken den Container vollständig ab — im entsperrten Zustand
  schluckten sie jeden Klick, sodass `OnDragStart` des Containers nie feuerte.
  `Unlock()` schaltet die Icon-Maus jetzt ab, `Lock()` wieder an. Das
  Entsperr-Overlay liegt zudem auf einem eigenen Frame mit hohem Frame-Level
  (Kind-Frames zeichnen immer über den Texturen des Eltern-Frames, das blaue
  Highlight war vorher hinter den Auras unsichtbar).
- **Der Modul-Schalter „Buffs & Debuffs" tat nichts**: Er schrieb nach
  `profile.buffs.enabled`, das sichtbare Modul (PlayerBuffs) liest aber
  `profile.playerBuffs.enabled`. Die Karte zeigt jetzt auf den richtigen
  Namespace.
- **Größen-Regler wirkten erst nach Reload**: `ApplySettings` setzt Icon-Größe,
  Stack-Font, Countdown-Sichtbarkeit und Container-Maße jetzt auf die
  bestehenden Icon-Pools neu (vorher nur bei der Erstellung gesetzt).
- **Rollen-Profile**: `playerBuffs` fehlte in `MODULE_SETTINGS` — Buff-Position
  und -Größe wurden nie im Rollen-Preset gespeichert.

### Added
- **Eigenes Buff-Panel** für die tatsächlich sichtbare Anzeige: Aktiv-Schalter,
  Icongröße, Icons pro Reihe, Dauer-Anzeige und Wachstumsrichtung — jeweils
  getrennt für Buffs und Debuffs. Die vorhandenen Regler darunter gehörten zum
  Legacy-Modul (nur aktiv, wenn die JugoUI-Anzeige aus ist) und sind jetzt
  entsprechend beschriftet.
- **„Bei 'Aus' auch Blizzard-Buffs ausblenden"** (`hideBlizzardWhenOff`,
  Standard aus): Für Spieler, die ihre Buffs am Unit-Frame anzeigen und oben
  rechts gar nichts wollen. Standard bleibt sicher — Modul aus = Blizzards
  Buffs kommen zurück. Das Legacy-Buffs-Modul steht bei gesetzter Option
  ebenfalls still, sonst baute es Mover für einen ausgeblendeten Frame.
- **„Buff-Position zurücksetzen"**: Holt versehentlich aus dem Bild gezogene
  Frames zurück (sie nehmen ja nur im entsperrten Zustand Mauseingaben an).

---

## v1.1.0 "Bar-Taint-Fix" (2026-07-21)

### Fixed
- **Actionbar-Taint (ADDON_ACTION_BLOCKED beim Hovern)**: Auf Nicht-Retail-Clients
  (aufgetreten auf **TBC Anniversary 2.5.6**) skinnt JugoUI die Blizzard-Actionbars
  direkt statt über LibActionButton. Dabei wurde per `HookScript` ein **OnEnter/
  OnLeave-Hook** auf jeden Secure-Button gelegt — ein insecure Script-Hook
  „taintet" das OnEnter des Buttons, wodurch Blizzards eigenes `SetAttribute` in
  `UpdatePressAndHoldAction` blockiert wurde (`MultiBarLeftButton5:SetAttribute()`).
  Die Hooks sind ersatzlos entfernt: Der Border-Highlight-Code war ohnehin tot
  (`jugoUIBorder` wurde nie erzeugt), und der Fade-Recheck läuft jetzt über den
  bereits vorhandenen Fade-`OnUpdate` (throttled auf 0.1s, taint-frei).

---

## v1.0.113 "Patch 18.07" (2026-07-18)

### Client-Update (aus den installierten Clients gelesen)
- **TBC Anniversary 2.5.6** (Build 68749): Interface **20505 -> 20506**.
- Retail 12.0.7 (neuer Build 68453, Interface 120007 unverändert), Classic Era
  1.15.8 (11508) und MoP Classic 5.5.4 (50504) unverändert.

### Added (aus dem nie deployten v1.0.112)
- **Raid-Frames-Sortierung**: Gruppe (Roster-Reihenfolge), **Name** (alphabetisch)
  oder **Rolle** (Tank -> Heiler -> DD). Sort-Keys werden VOR dem Sortieren
  geplaint (kein Secret-Vergleich im Comparator). Rollenwechsel sortiert bei
  „Rolle" live neu (außerhalb des Kampfes). Neues Segmented-Control im
  Raid-Frames-Panel; `CreateSegmented` läuft jetzt durch die Übersetzung
  (fixt nebenbei Wachstumsrichtung & Co. auf Englisch).

### Optimized
- **PlayerBuffs**: Der 0.1s-OnUpdate-Timer rief seit v1.0.102 nur noch eine
  No-op (native Countdown-Zahlen aktualisieren sich selbst) -- entfernt.
- Geprüft & bereits sauber: RaidFrames-Maschinerie (Events + Range-Ticker) läuft
  im Blizzard-Modus gar nicht; Menü-OnUpdate nur bei sichtbarem Menü; der
  ESC-Watcher bleibt bewusst als taint-sicherer 0.15s-Poller.

---

## v1.0.111 "EN-Audit" (2026-06-21)

### Fixed (Übersetzungs-Audit)
- **Automatischer Abgleich** aller Config-Strings gegen das EN-Wörterbuch: 683
  Kandidaten, ~40 echte UI-Strings ohne Übersetzung gefunden (fast alle im
  Skins-Panel: Dunkler Modus, Glow-Effekte, Textur-Stil, ... plus Popups und
  Header-Button-Tooltips) -- alle ergänzt.
- **Routing-Lücken geschlossen**: `CreateHeaderButton` (Neu laden / Zurücksetzen
  + Tooltips) und die beiden Reset-Bestätigungs-Popups liefen an `JugoUI.T`
  vorbei -- Popup 2 wird zur Anzeige-Zeit übersetzt (bei Datei-Load ist die
  Sprachwahl noch nicht geladen). Ja/Nein nutzt Blizzards YES/NO-Globals.
- Bewusst nicht übersetzt: Changelog-Zeilen (Versionshistorie) und die
  zweisprachigen Such-Aliase (dienen der Suche in beiden Sprachen).

---

## v1.0.110 "Bug-Sweep-3" (2026-06-21)

### Fixed (dritter Scan-Durchgang)
- **Classic-Regression: Buff-Timer wären komplett verschwunden**: Der
  Timer-Fix aus v1.0.102 nutzt `C_UnitAuras.GetAuraDuration` +
  `SetCooldownFromDurationObject` -- beides gibt es auf Classic/MoP/TBC nicht.
  `Util.SetAuraCooldown` fiel dort auf Clear/Hide zurück, und der alte
  Custom-Text war deaktiviert -> keine Timer. Jetzt Fallback auf plain
  `SetCooldown(exp-dur, dur)` (auf Classic sind die Werte nie secret).

### Geprüft & sauber (Runde 3)
- Tabellen-Indizes mit Spell-IDs: alle Caller plainen vorher (PartyCooldowns,
  KickLockout, PartyTrinkets, Nameplates, ArenaFrames via Handler).
- Keine rohe Arithmetik/Vergleiche/format() auf Unit-Werten ohne Guard.
- `FormatHealth` ist secret-sicher; keine Konkats auf secret Strings.
- Alle `hooksecurefunc`-Ziele existieren auf den Flavors, wo sie laden;
  riskante Events (Summon/Phase/ArenaPrep) sind pcall-registriert bzw. Retail-only.

---

## v1.0.109 "Bug-Sweep-2" (2026-06-21)

### Fixed (zweiter Scan-Durchgang)
- **Execute-Glow (Nameplates)**: `UnitCanAttack` kann auf Arena-Plates SECRET
  sein -> nackter `and`-Test hätte geworfen. Jetzt `Util.Plain` (secret = kein
  Glow; Health ist dort ohnehin secret).
- **Gegner-Spec-Icon (Unit-Frames)**: `not UnitCanAttack(...)` auf Target/Focus --
  dieselbe Unit-Klasse, bei der `UnitIsUnit` schon secret war (Tooltip-Bug).
  Jetzt: nur bei LESBAR-false (freundlich) verstecken; bei secret entscheidet
  der arena1-5-Match.
- **Buff/Debuff-Timer respektieren wieder das Setting**: Die nativen Countdown-
  Zahlen (v1.0.102) waren hart aktiviert und ignorierten „Dauer anzeigen".
  `SetHideCountdownNumbers` folgt jetzt `showBuffDurations`/`showDebuffDurations`.
- Geprüft, bewusst NICHT angefasst: Trinkets/Immunities/KickLockout nutzen
  dieselben nackten Checks auf target/focus, laufen aber seit Wochen fehlerfrei
  in Arena (API liefert dort plain) -- kein blindes Umbauen funktionierenden Codes.

---

## v1.0.108 "Bug-Sweep" (2026-06-21)

### Fixed (systematischer Bug-Scan)
- **KRITISCH -- Setup-Skip ließ das Addon tot zurück**: `Core:OnEnable` übersprang
  `InitializeModules()`, solange der Setup-Assistent fällig war. „Finish" rettete
  das per Reload, aber **„Skip"** hinterließ ein leeres UI (keine Frames/Bars)
  bis zum manuellen Reload -- und mit dem neuen `setupV4Complete`-Trigger hätte
  das JEDEN beim nächsten Login getroffen. Module werden jetzt IMMER
  initialisiert; der Wizard läuft modal obendrauf.
- **Combat-Text komplett dunkel, wenn Player-Feedback deaktiviert**: Das gelöschte
  FCT-Modul hatte Blizzards FCT-CVars verwaltet; `CombatFeedback` schaltete sie
  nur AUS. Modul aus (bzw. „Blizzard only" im Setup) = beide Systeme aus. Neu:
  `RestoreBlizzardFCT()` übergibt an Blizzards natives FCT (aufgeräumtes Preset)
  bei Deaktivierung -- in Initialize UND ApplySettings.
- **Toter Raid-Mover**: `RaidFrames:Unlock` zeigte den Anker auch im
  Blizzard-Modus (JugoUI-Raidframes aus, Standard) -- ein Mover, der nichts
  bewegt (das alte Buffs-Mover-Muster). Zeigt sich jetzt nur bei aktivierten
  JugoUI-Raidframes.
- Geprüft & sauber: keine weiteren Multi-Return-Truncations (`rgba()`/`Accent()`
  mitten in Argumentlisten), Tick-Width-Guards, Setup-Layout-Maße, nil-Guards der
  neuen Icons.

---

## v1.0.107 "Setup-Weiß-Fix" (2026-06-21)

### Fixed
- **Weißer Setup-Hintergrund**: Die Gradient-Aufrufe nutzten `rgba(tbl)` mitten in
  der Argumentliste -- in Lua liefert das dort nur EINEN Wert (statt vier), also
  bekam `SetGradient` zu wenige Args, scheiterte still (pcall) und die WHITE8X8-
  Textur blieb weiß. Farben werden jetzt explizit entpackt -> dunkler Gradient.
  (Gleicher Bug bei der aktiven Kategorie-Textfarbe mitgefixt.)

---

## v1.0.106 "Setup-Politur" (2026-06-21)

### Fixed (Setup-Optik)
- **Hässliche Scrollbalken-Buttons entfernt** (die störenden Quadrate oben/unten
  rechts kamen vom UIPanelScrollFrame). Der Inhalt passt ohne Scrollen, also nur
  noch ein klares Content-Panel.
- **Content sitzt jetzt in einem definierten Panel** (mit Gradient) statt Text/
  Karten frei auf Schwarz schweben zu lassen -> deutlich ruhiger.
- Fenster kompakter (820x560), weniger Leerraum.

---

## v1.0.105 "Setup-Wizard-v4" (2026-06-21)

### Changed (Setup edler + umfassend)
- **Premium-Look + Kategorie-Leiste**: Der Setup hat jetzt eine linke
  Kategorie-Navigation (wie das echte Settings-Panel), scrollbaren Inhalt,
  Karten-Rows mit Hover, **Slider**, A/B-Auswahlkarten und das Design-System des
  Addons (Farben/Gradienten). Größeres Fenster (820x600).
- **Deckt ~90% ab**: 14 Seiten -- Welcome (Sprache/Akzent/Stil), Unit Frames
  (+Größen-Slider), Raid Frames, Action Bars (+Größe/Abstand), Cast Bars, Buffs &
  Debuffs (+Größe/pro Reihe), Nameplates, Combat Text, Chat, Interface
  (Minimap/Tooltip), Bags, PvP-Paket, PvE & QoL, Finish.
- Linke Liste ist klickbar (zu jeder Kategorie springen). Trigger über
  `setupV4Complete`.

---

## v1.0.104 "Setup-Wizard-v3" (2026-06-21)

### Changed (Setup-Assistent von Grund auf neu)
- **Modaler Vollbild-Setup**: Beim Erstinstall verdunkelt der Assistent jetzt den
  ganzen Bildschirm hinter einem großen, mittigen Panel und **fängt alle Klicks
  ab** -> man muss aktiv durchklicken (oder „Skip"). Nicht mehr übersehbar.
  Sicherheitsnetz: ESC verschiebt ihn (kein Lock), Hide entfernt den Blocker immer.
- **Umfassende Schritte (9):** Sprache (en/de/auto), Akzentfarbe (5), Flat-/Glossy-
  Stil, Core-Module (Unitframes/Bars/Chat/Nameplates/Castbar/Bags/Minimap/Tooltip),
  Combat-Text (Blizzard / +Player-Feedback), Raid-Frames (Blizzard / JugoUI),
  PvP-Paket (DR/Trinkets/Immunities/BigDebuffs/EnemyCD), Quality-of-Life,
  Fertig+Reload. Fortschritts-Punkte, größeres Panel (680x560).
- Trigger über `setupV3Complete` -> der neue Assistent zeigt sich einmalig auch bei
  bestehenden Profilen.

---

## v1.0.103 "Buff-Init-Fix" (2026-06-21)

### Fixed
- **Buffs/Debuffs (oben rechts) erschienen nach Reload erst, wenn eine neue Aura
  dazukam**: `PlayerBuffs:Initialize` läuft ~1s nach Login, also nach dem
  `PLAYER_ENTERING_WORLD`, das die erste Anzeige ausgelöst hätte -> bis zur
  nächsten `UNIT_AURA` blieb alles leer. Initialize macht jetzt sofort ein
  `UpdateBuffs/UpdateDebuffs` (+ kurzer Retry nach 0,5s, falls Auren noch nicht
  abfragbar sind).

---

## v1.0.102 "Buff-Timer-Fix" (2026-06-21)

### Fixed
- **Buff/Debuff-Timer (oben rechts) zeigten meist keine Dauer**: Der Custom-
  Timer-Text las `expirationTime`, das in 12.0.7 in Instanzen/Raids oft SECRET ist
  -> `Util.Plain` gab nil -> leer (nur nicht-geheime wie Food/Flask zeigten z.B.
  „59m"). Jetzt rendert die **native Cooldown-Zahl** über das Duration-Objekt
  (`Util.SetAuraCooldown` -> `SetCooldownFromDurationObject`), das auch bei
  geheimer Restzeit funktioniert. Der redundante Custom-Text ist deaktiviert.

---

## v1.0.101 "Raid-Frames+" (2026-06-21)

### Added (Raid-Frames -- fehlende Blizzard/ElvUI-Features)
- **Heal-Absorb-Overlay**: blockierte Heilung (z.B. Necrotic Wound) als dunkles
  Overlay auf der Lebensleiste (`UnitGetTotalHealAbsorbs`, secret-sicher).
- **Resurrection-Icon**: zeigt mittig, wer gerade wiederbelebt wird
  (`UnitHasIncomingResurrection`).
- **Summon-Icon**: pending/accepted/declined Beschwörung
  (`C_IncomingSummon`).
- **Phase-Indikator**: kleines Icon, wenn ein Mitglied in anderer Phase/Shard/
  Warmode ist (`UnitPhaseReason`).
- **Click-Casting (Clique)**: Raid-Frames werden als `ClickCastFrames` registriert,
  damit das Clique-Addon Zauber auf Klicks binden kann (Heiler casten direkt auf
  die Frames). Klicks reagieren jetzt auf Down+Up.

### Notes
- Ein VOLLER Eigenbau-Click-Cast (eigene Spell-Bindings ohne Clique) und
  Rollen-/Gruppen-Sortierung sind noch offen (größere Eigen-Features).

---

## v1.0.100 "Header-Layout" (2026-06-21)

### Fixed
- **Header-Buttons überlappten sich**: Die in v1.0.99 ergänzten „Unlock All" /
  „Lock All" landeten auf den bereits vorhandenen Header-Buttons (Zurücksetzen /
  Neu laden / Speichern). Jetzt eine saubere, überlappungsfreie Reihe (rechts ->
  links): **Unlock All · Lock All · Neu laden · Zurücksetzen**, Suchleiste schmaler
  und nach links gerückt. Der redundante „Speichern"-Button (war identisch mit
  „Neu laden", beide nur `ReloadUI`) wurde entfernt.

---

## v1.0.99 "Unlock-All" (2026-06-21)

### Added / Fixed (Layout entsperren)
- **„Unlock All" / „Lock All" sitzen jetzt oben im Settings-Header** (immer
  sichtbar, zwischen Suchleiste und Schließen-X) — nicht mehr im General-Panel
  vergraben. „Unlock All" blendet das Config-Fenster aus, damit die Mover
  erreichbar sind.
- **Raid-Frames reagieren endlich auf „Unlock All"**: `RaidFrames` hatte keine
  `Unlock`/`Lock`-Methoden und stand nicht in der Liste. Beide ergänzt (zeigt den
  bewegbaren Raid-Anker).
- **Quest-Tracker** (`Objectives`) zur Unlock-All-Liste ergänzt (hatte schon eine
  `Unlock`-Methode, war aber nicht verdrahtet).
- Alle Module mit einer `Unlock`-Methode sind jetzt in der Liste. (DataBar nutzt
  weiterhin Shift+Ziehen.)

---

## v1.0.98 "Default-Profil" (2026-06-21)

### Added
- **Empfohlenes Standard-Profil beim Erstinstall** (`Core/DefaultProfile.lua`):
  Ein frisches/leeres Profil (Neuinstallation, neuer Charakter oder nach
  vollständigem Reset) wird einmalig mit einer kuratierten Standard-Config
  befüllt — inkl. **Sprache = Englisch**, Frame-Positionen/-Größen, Modul-Toggles,
  Nameplates, Bags, Chat, Castbar, Raidframes, PvE/PvP usw. Bestehende Profile
  werden NICHT angefasst (Erkennung über `next(profile)==nil`, pcall-geschützt).
  Die großen Rollen-Presets wurden bewusst ausgelassen (keine Basis-Settings).

---

## v1.0.97 "Flat-Bars" (2026-06-21)

### Added (Actionbar-Look auf den Rest - Phase 2)
- **Flat-Stil greift jetzt auch auf Bars**: Unit-Frame-Health/Power-Bars und
  Castbars nutzen im Flat-Modus eine flache Fülltextur und blenden die Gloss-
  Overlays (Verlauf + Glanz) aus -> sauberer, einheitlicher Actionbar-Look.
  Live umschaltbar (`Util.ApplyBarStyle` für Unit-Frames; CastBar:ApplySettings
  + Skin:StyleBarGloss respektieren `Util.IsFlat`). Spark + dünne Oberkante
  bleiben. Schalter aus -> der glänzende Signature-Look kehrt zurück.
- Offen für Phase 3: Nameplates.

---

## v1.0.96 "Flat-Stil" (2026-06-21)

### Added (Actionbar-Look auf den Rest - Phase 1)
- **Flat-Stil-Schalter** (Allgemein → Frame Design, Standard an): vereinheitlicht
  Icon-Elemente auf den Actionbar-Look (schwarzer 1px-Rand statt Theme-Farbe).
  Greift in Phase 1 auf **Buff-Icons** (PlayerBuffs) und den **Trinket-Tracker**;
  semantische Ränder (Debuffs rot, Immunität-Typ, Interrupt rot) bleiben farbig.
  Shared-Helfer `Util.IsFlat` / `Util.IconBorderColor` für die weitere Ausweitung.
- Geplant für Folge-Phasen: Bars/Castbars (flache Statusbar-Textur, dünne Ränder)
  und Nameplates.

---

## v1.0.95 "WoW-Icons" (2026-06-21)

### Changed
- **Alle Menü-Icons sind jetzt echte WoW-(Blizzard-)Icons**, thematisch passend
  zum jeweiligen Namen (Buffs = Seelenstärke, Bags = Tasche, Minimap = Karte,
  PvP = PvP-Abzeichen, Nameplates = Ziel-Schuss, Castbar = Arkanschlag, usw.).
  Die Config-Nav-/Breadcrumb-Icons werden voll farbig (kein Kategorie-Tint mehr)
  und mit gecroppten Rändern gezeigt. Das Lock-Icon nutzt Blizzards Lock-Button-
  Textur. (Rollen-Preset-Icons waren bereits Blizzard-Icons.)

---

## v1.0.94 "Frame-Größe-Fix" (2026-06-21)

### Fixed
- **Unit-Frame-Größe (Player/Target/Focus) wurde scheinbar nicht gespeichert**:
  Beim Ziehen des Größen-Sliders setzte `ResizeFrame` die Breite als
  `volleBreite + 52`, während der Frame beim Reload aus `frameSize.X.width` mit
  `barWidth = volleBreite - 50` neu gebaut wurde. Live war der Frame also ~50px
  breiter als nach `/reload` -> es sah aus, als würde die Größe „zurückgesetzt".
  `ResizeFrame` rechnet die volle Breite jetzt intern auf die Bar-Breite um (wie
  bei der Erstellung), Live-Größe == Reload-Größe. (Positionen + Höhe waren
  bereits korrekt.)

---

## v1.0.93 "Kampf-Reload-Fix" (2026-06-21)

### Fixed (Reload während des Kampfes)
- **Ursache:** Beim `/reload` im Kampf bauen die Module ihre Frames neu auf, aber
  `SetAttribute` (Secure-Unit-Buttons), `RegisterUnitWatch`, `SetCVar` und das
  Erstellen secure Bars sind im Kampf **geschützt**. Folge: halb-getaintete
  Frames -> `TargetUnit()` forbidden beim Klick, Target/Focus/Boss-Frames dauerhaft
  sichtbar (RegisterUnitWatch lief nie), Actionbars „resettet".
- **`UnitFrames:Initialize`** verschiebt den KOMPLETTEN Aufbau jetzt auf
  `PLAYER_REGEN_ENABLED`, wenn es im Kampf startet (vorher nur `RegisterUnitWatch`
  deferred, aber `SetAttribute` nicht -> Taint).
- **`CustomBars:Initialize`** wartet jetzt ebenfalls sauber aufs Kampfende
  (`PLAYER_REGEN_ENABLED`) statt im 2s-Takt zu pollen -> Bars stehen nach dem
  Kampf wieder wie gespeichert.
- Nameplates waren bereits abgesichert (CVar-Re-Apply bei Kampfende); im Kampf
  selbst lassen sich die Nameplate-CVars nicht setzen -> Platten kommen direkt nach
  Kampfende zurück.

---

## v1.0.92 "Glow-Crash-Fix" (2026-06-21)

### Fixed
- **`LibActionButton-1.0:2588: attempt to call a nil value`** (durch v1.0.91): Die
  LAB-Fork ruft `LCG.ShowOverlayGlow`/`LCG.HideOverlayGlow`, die es in
  LibCustomGlow gar nicht gibt (die echte API ist `ButtonGlow_Start`/`_Stop`).
  Solange LibCustomGlow fehlte, war `LCG` nil und der Aufruf wurde übersprungen;
  mit der nachgereichten Lib lief er ins nil -> Crash **während der Button-
  Erstellung**, was das ganze Actionbar-Setup abbrach -> Bars standen nicht mehr
  wie gespeichert. Fix: LAB nutzt jetzt `ButtonGlow_Start/Stop` (pcall-geschützt).
  Damit stehen die Bars wieder korrekt UND die Proc-Glows funktionieren.

---

## v1.0.91 "Procs & Timer" (2026-06-21)

### Fixed
- **Actionbar-Procs zeigten keinen Glow**: `LibActionButton`s Overlay-Glow läuft
  über `LibCustomGlow-1.0`, die gar nicht eingebettet war (`LibStub(...)` = nil ->
  `ShowOverlayGlow` tat nichts). LibCustomGlow nachgereicht (Libs/load.xml) und
  `handleOverlay = true` in der Button-Config gesetzt.
- **Channel brach ab beim erneuten Tastendruck**: Die Button-Config erzwang
  `clickOnDown = true`. Stimmt das nicht mit dem Blizzard-CVar
  `ActionButtonUseKeyDown` überein, feuert der Cast auf Down UND Up -> der zweite
  Trigger bricht den laufenden Kanal-Zauber ab. `clickOnDown` folgt jetzt dem CVar.
- **Buff/Debuff-Timer (oben rechts) unsichtbar**: Der Countdown-Text lag hinter
  dem Cooldown-Swipe (Cooldown-Frames rendern über den Icon-Regionen). Timer +
  Stacks liegen jetzt auf einem Frame ÜBER dem Cooldown.

---

## v1.0.90 "Resize-Combat-Fix" (2026-06-21)

### Fixed
- **`ADDON_ACTION_BLOCKED: JugoUI_playerFrame:SetSize()`**: Eine Unit-Frame-
  Größenänderung (Config-Slider) im Kampf rief `SetSize` auf dem Secure-Unit-
  Button, was im Kampf geschützt ist. `ResizeFrame` puffert die Änderung jetzt
  und wendet sie bei `PLAYER_REGEN_ENABLED` (Kampfende) an.

---

## v1.0.89 "Combat-Feedback" (2026-06-21)

### Changed (Combat-Text -> TukUI-Stil)
- **JugoUIs Eigenbau-Combat-Text (1145 Zeilen) komplett gelöscht.**
- **Neues Modul `CombatFeedback`** im **TukUI-Stil**: Schaden, den DU einsteckst,
  + Heilung auf dir schweben über deinem Player-Frame (Fountain-Animation aus
  TukUIs `oUF_FloatingCombatFeedback` portiert, Schulfarben, abgekürzte Zahlen).
  Über „Unlock All" / FCT-Panel verschiebbar, Größe/Skalierung einstellbar.
- **Datenquelle UNIT_COMBAT** (nicht das Combat-Log): TukUIs Original hängt am
  `COMBAT_LOG_EVENT_UNFILTERED`, dessen Registrierung für JugoUI auf 12.0.7
  `ADDON_ACTION_FORBIDDEN` auslöst und die Actionbars zerschießt. Folge:
  **ausgeteilter** Schaden ist nicht darstellbar (nur eingehender) -- dafür gibt
  es Blizzards natives FCT.
- Blizzards natives FCT wird vom neuen Modul deaktiviert (keine Doppelung).

---

## v1.0.88 "Aufgeräumt" (2026-06-21)

### Changed
- **Blizzard-Combat-Text aufgeräumt**: Das v1.0.87-Tuning war zu viel (Streuung +
  alle Auto-Angriffe + DoT-Ticks + Pet + große Zahlen = Chaos). Neues Standard-
  Preset ist sauber: keine Streuung, keine Auto-/DoT-/Pet-Flut, gerader Float,
  kleinere Zahlen (`WorldTextScale 0.9`). Neuer Schalter „Mehr Details
  (Blizzard-FCT)" holt die ausführliche Variante zurück.

### Fixed (Arena-Doppelung)
- **Eigene CC wurde doppelt angezeigt**: `LossOfControl` (großer Mitte-Alarm) UND
  `BigDebuffs` (50px auf dem Player-Frame) zeigten denselben Stun/Fear. BigDebuffs
  überspringt jetzt den **Player**, wenn Loss-of-Control aktiv ist (dynamisch,
  keine Migration). Gegner-CC auf Target/Focus bleibt unverändert.

---

## v1.0.87 "Blizzard-Combat-Text" (2026-06-21)

### Changed (Combat-Text - ElvUI/Tukui-Weg)
- **Blizzards natives Floating Combat Text ist jetzt der Standard.** ElvUI/Tukui
  haben gar kein eigenes FCT-Modul -- sie nutzen Blizzards. JugoUI tunt dessen
  CVars für einen sauberen Look (Schaden/Heilung/Pet/Periodic/Mechanics an,
  Float-Mode 2 = sanfter Bogen, WorldTextScale 1.1). Einmalige Migration stellt
  bestehende Profile auf Blizzard-nativ um.
- JugoUIs **Eigenbau-Combat-Text** bleibt als abschaltbare Option erhalten
  (FCT → „JugoUI-Eigenbau-Combat-Text", Standard aus, Reload empfohlen).

### Fixed
- **31x `ADDON_ACTION_FORBIDDEN` (Arena-Auto-Marker)**: `SetRaidTarget` ist in
  12.0.7 eine geschützte Funktion; auf einem Timer aufgerufen löst sie das
  Taint-Event aus (das `pcall` zwar den Lua-Fehler, nicht aber das Forbidden-Event
  abfängt -> 5x pro Arena-Eintritt). Auf mainline 12.0.7+ wird der Auto-Marker
  jetzt übersprungen (kein insecurer Weg zum Markieren mehr vorhanden).

---

## v1.0.86 "Pfeil-Fix & Hover" (2026-06-21)

### Fixed
- **Grüne Vierecke an den Nameplates** (Screenshot): die in v1.0.77 ergänzten
  Ziel-Pfeile nutzten die Unicode-Dreiecke ► ◄, die NICHT in `FRIZQT__.TTF`
  enthalten sind -> sie wurden als leere „Tofu"-Boxen in Theme-Farbe (grün)
  gerendert. Jetzt ASCII `>` `<` (in jeder Schrift vorhanden). Gleiche Glyphen in
  den Config-Beschreibungen ebenfalls ersetzt.

### Added (Unit-Frame-Redesign - "Optik")
- **Mouseover-Highlight** (ElvUI-Stil): dezenter heller Schimmer, wenn die Maus
  über einem Unit-Frame ist. Nativ über die Button-Highlight-Textur (kein Skript,
  kein Konflikt mit den Secure-Handlern). Schalter: Unit-Frames ->
  „Mouseover-Highlight".

---

## v1.0.85 "Aura-Source-Fix" (2026-06-21)

### Fixed
- **Fehler** `attempt to compare local 'src' (a secret string value)`
  (`UnitFrames.lua:3440`, `UpdateAuraIcons`): Der „nur eigene Auren"-Filter
  verglich `auraData.sourceUnit`, das in 12.0.7 ein SECRET-String ist. Jetzt wird
  der plain Flag `isFromPlayerOrPlayerPet` genutzt (Fallback: `Util.Plain`-
  geschützter sourceUnit-Vergleich; unbekannte Herkunft wird durchgelassen, statt
  eigene Auren zu verstecken). RaidFrames war bereits abgesichert.

---

## v1.0.84 "Spec-Icon" (2026-06-21)

### Added (Unit-Frame-Redesign, Phase 2b - "Mehr Infos")
- **Gegner-Spec-Icon**: kleines Spec-Icon oben links am Target-/Focus-Frame in der
  Arena (aus den Arena-Opponent-Specs, kein Inspect nötig). Secret-sicher, blendet
  außerhalb der Arena / wenn unbekannt sauber aus. Schalter: Unit-Frames →
  „Gegner-Spec-Icon". Hinweis: ein Klassen-Icon gibt es bereits als Portrait-Modus
  („Klassen-Icon").

---

## v1.0.83 "Heil-Absorb" (2026-06-21)

### Added (Unit-Frame-Redesign, Phase 2 - "Mehr Infos")
- **Heal-Absorb-Anzeige**: blockierte Heilung (z.B. Necrotic Wound, Brittle)
  wird als rotes Overlay auf dem rechten Teil der gefüllten Lebensleiste gezeigt
  (`UnitGetTotalHealAbsorbs`) - eingehende Heilung muss sich erst durchfressen.
  Vervollständigt das Heal-Prediction-System aus v1.0.80 (Schalter teilt sich
  mit „Heilung-Vorschau"). Secret-sicher.

---

## v1.0.82 "Trinket-Idle-Fix" (2026-06-21)

### Fixed
- **„Komische Vierecke" am Target/Focus-Frame:** Der on-frame PvP-Trinket-Tracker
  zeigte in der Arena dauerhaft einen leeren Idle-Slot (Medaillon-Platzhalter),
  weil er immer `:Show()` rief. Jetzt wird der Slot nur noch angezeigt, solange
  der Trinket tatsächlich auf **Cooldown** ist (sichtbare Box = Gegner hat den
  Trinket gezogen, CC ist möglich); bei bereitem Trinket bleibt der Frame leer.
  Der Immunity-Slot (links) erscheint ohnehin nur bei aktivem Defensiv-Cooldown.

---

## v1.0.81 "Tooltip-Secret-Fix" (2026-06-21)

### Fixed
- **Tooltip-Fehler** `attempt to perform boolean test on a secret boolean value`
  (`Tooltip.lua:280`, `OnUnitTooltip`): Beim Anzeigen der Ziel-Zeile eines
  Mouseover-Units (z.B. Pet/Gegner) liefert 12.0.7 für `UnitIsUnit`/`UnitIsPlayer`
  und den Ziel-Namen SECRET-Werte (PvP-Schutz). Der `if`-Test darauf taintete.
  Behoben: Ziel-Zeile wird übersprungen, wenn der Name geheim ist, und alle
  Identitäts-Checks laufen über `Util.Plain`. Der zweite (Spieler-)Ziel-Block und
  der Selbst-Check (Item-Level) wurden gleich mitgehärtet.

---

## v1.0.80 "Heilung-Vorschau" (2026-06-21)

### Added (Unit-Frame-Redesign, Phase 1/3 - "Mehr Infos", additiv)
- **Heal-Prediction**: eingehende Heilung wird als grünes Overlay ab der
  aktuellen Lebenskante auf der Lebensleiste angezeigt
  (`UnitGetIncomingHeals`).
- **Absorb-Schilde**: hellblaues Overlay + helle Leitkante für aktive Absorbs
  (`UnitGetTotalAbsorbs`), Blizzard-/ElvUI-Stil.
- Secret-sicher: gegnerische Lebenswerte sind in Arena/M+ geheim -> die Overlays
  werden dort sauber ausgeblendet (Heal-Prediction ist ohnehin ein
  Freundlich-Frame-Feature). Schalter: Unit-Frames -> „Heilung-Vorschau".

Hinweis: JugoUIs Unit-Frames haben bereits ein ausgeprägtes eigenes Design
(Signature-Look). Das Redesign läuft daher additiv in Phasen (mehr Infos, dann
Layout-Feinschliff), statt den bestehenden Look gegen ElvUI-flat zu tauschen.

---

## v1.0.79 "Buff-Lock-Fix" (2026-06-21)

### Fixed (Buff/Debuff-Mover - der wiederkehrende Lock-Bug)
- **Ursache gefunden:** Zwei konkurrierende Buff-Systeme liefen gleichzeitig.
  `PlayerBuffs` rendert eigene, bewegliche Buff/Debuff-Frames und versteckt
  Blizzards `BuffFrame`; das alte `Buffs`-Modul parented dasselbe (nun versteckte)
  `BuffFrame` an einen Mover und kämpfte gegen den Edit Mode. „Unlock All" zeigte
  den toten `Buffs`-Mover, der nichts Sichtbares bewegte -> „nicht gelocked".
- **Lösung (ElvUI-Ansatz):** Auf das Eigen-Render-System (`PlayerBuffs`)
  konsolidiert. Das alte `Buffs`-Modul steht still, solange `PlayerBuffs` aktiv
  ist (Standard). „Unlock All" und die Entsperr-Buttons steuern jetzt die echten,
  sichtbaren Container -> sie locken perfekt (eigene Frames, kein Edit-Mode-Kampf).
- PlayerBuffs-Container fangen Mausklicks nur noch im entsperrten Zustand ab
  (vorher immer -> blockierte Buff-Tooltips/Rechtsklick-Abbrechen).

---

## v1.0.78 "Taschen-Sortierung" (2026-06-21)

### Added
- **Taschen: Auto-Sortieren beim Öffnen** (opt-in, Bags → „Beim Öffnen
  sortieren"). Nutzt Blizzards eigene Sortierung (`C_Container.SortBags`),
  combat-sicher.

### Notes
- Der Rest der „vollen Taschen-Funktionen" war bereits da: JugoUI skinnt
  Blizzards **kombinierte** Taschen (native Suche + Sortier-Button), plus
  Item-Level-Overlay, Müll-Münz-Icon und Qualitäts-Rand. Ein kompletter
  Eigenbau-Bag (ElvUI-Stil) wäre großes Risiko fürs Inventar ohne echten
  Mehrwert -> bewusst nicht gebaut.

---

## v1.0.77 "Ticks & Pfeile" (2026-06-21)

### Added (ElvUI-Übernahme)
- **Castbar-Kanal-Ticks**: Tick-Markierungen auf Kanal-Zaubern (kuratierte Liste:
  Mind Flay, Penance, Arcane Missiles, Eye Beam, Rapid Fire …). Opt-in
  (`castbar.castTicks`, Standard an). **Approximativ** — Haste/Talente
  verschieben die echte Tickzahl, daher abschaltbar.
- **Nameplate Ziel-Pfeile**: ► ◄ zeigen auf die Plate deines aktuellen Ziels
  (Schalter „Ziel-Pfeile").
- **Nameplate Execute-Range-Glow**: roter Glow auf der Plate, wenn der Gegner
  unter der eingestellten Execute-Health-% liegt (Standard 20 %, Schwelle
  10–35 % einstellbar).

Damit ist die ElvUI/Tukui-Adoptionsrunde abgeschlossen (Cooldown-Zahlen war schon
da, Private Auras, Castbar-Ticks, Nameplate-Extras; Aura-Sortierung/-Filter/
Dispel-Färbung/Range-Check aus den vorigen Versionen).

---

## v1.0.76 "Private Auras" (2026-06-20)

### Added (ElvUI-Übernahme)
- **Private Auras** (neues Modul): blendet Blizzards verdeckte Encounter-Auren
  (12.0, v.a. M+/Raid) ein, indem eigene Slot-Frames über die offizielle
  `C_UnitAuras.AddPrivateAuraAnchor`-API als Anker registriert werden — Blizzard
  rendert Icon + Cooldown selbst hinein (die Aura bleibt „privat", wir lesen sie
  nie). 4 Slots für die Spieler-Einheit, über „Unlock All" verschiebbar. Schalter
  + Größe unter Buffs & Debuffs → Private Auras. Anker werden nach Zonenwechsel
  neu gesetzt. Auf Clients ohne die API (Classic) inaktiv.

### Notes
- **Cooldown-Zahlen „überall"** sind bereits seit Längerem aktiv (Modul
  `Cooldowns` via CVar `countdownForCooldowns`). Ein eigener OmniCC-Renderer
  würde das Addon tainten (bereits gelernt) und wird daher NICHT gebaut.

---

## v1.0.75 "Aura-Filter" (2026-06-20)

### Added (ElvUI-Idee, JugoUI-eigene Umsetzung)
- **Aura-Filter-Listen nach SpellID** für die Unit-Frame-Auren (Player/Target/
  Focus). Modus **Blocklist** (gelistete Auren ausblenden) oder **Whitelist**
  (nur gelistete zeigen), plus „Aus". Verwaltung in den Settings (Unit Frames →
  Aura-Filter): SpellID-Eingabefeld + Buttons „Zur Blocklist" / „Zur Whitelist" /
  „Filter-Listen leeren". Secret-sicher: in Arena/M+ nicht lesbare SpellIDs werden
  durchgelassen (nicht gefiltert). Greift in der bestehenden Sammeln→Sortieren-
  Pipeline (v1.0.74).

Damit ist die ElvUI-Übernahme (Sortierung, Dispel-Färbung, Filter-Listen,
Range-Check) abgeschlossen.

---

## v1.0.74 "Sortiert & in Reichweite" (2026-06-20)

### Added (aus ElvUI/MiniCC übernommen)
- **Aura-Sortierung** auf Player/Target/Focus-Frames: Auren werden gesammelt und
  nach **Restlaufzeit** sortiert (bald auslaufende zuerst); permanente bzw. in
  Arena/M+ secret-laufzeitige Auren ans Ende, stabil nach Aura-Index. Tooltip-
  Index bleibt korrekt erhalten.
- **Genaueres Range-Fading**: Raidframes nutzen jetzt **LibRangeCheck-3.0**
  (spell-basiert, ~40yd) mit Fallback auf `UnitInRange`. Lib eingebettet.

### Notes
- Dispellbar-Färbung (nach Schule) + Purge-Highlight waren bereits vorhanden.
- Aura-Filter-Listen (Block-/Whitelist) folgen als eigener (config-lastiger)
  Schritt.

---

## v1.0.73 "Kurz-Keybinds" (2026-06-20)

### Changed
- **Keybind-Labels abgekürzt** (über LibActionButtons `postKeybind`-Hook, wie
  ElvUIs FixKeybindText): `Shift-` → `S-`, `Ctrl-` → `C-`, `Alt-` → `A-`,
  Maustaste → `M`, Mausrad → `WU`/`WD`, Numpad → `N`, Leertaste → `SPC`.

---

## v1.0.72 "Bar-Feinschliff" (2026-06-20)

### Added / Fixed (LibActionButton-Bars, aus ElvUI übernommen)
- **Keybind-Text** auf den Bars: jeder Button bekommt `config.keyBoundTarget`
  (z. B. `ACTIONBUTTON1`) — so zeigt LibActionButton den Hotkey der nativen
  Bindung an, während das Override-Binding die Funktion liefert.
- **Icons füllen den Button**: Standard-Gold-Rand (NormalTexture) ausgeblendet,
  Icon auf `(0.08–0.92)` gecroppt und randlos eingepasst; dazu ein dunkler
  Hintergrund + 1px-Rand für den JugoUI-Look.
- **Cooldowns**: werden von LibActionButton gerendert (an den Icon gekoppelt) und
  sollten mit dem korrekten Button-Styling sichtbar sein.

---

## v1.0.71 "LAB-Bars" (2026-06-20)

### Changed (großer Umbau)
- **Custom-Actionbars laufen jetzt auf LibActionButton-1.0** (die Lib, die
  ElvUI/Bartender nutzen; ElvUI-Fork eingebettet als `LibActionButton-1.0-JugoUI`).
  Der vorherige selbstgerenderte Secure-Button-Ansatz konnte das 12.0.7-Paging
  (Vehicle/Override/Bonus/**Skyriding**) nicht zuverlässig — die erste Bar hing
  z. B. auf der Flug-Seite. Jetzt erledigt die Lib das Secure-Button- und
  Paging-Handling über einen `SecureHandlerStateTemplate`-Header + State-Driver
  (kein `RefreshPaging`-Workaround mehr nötig).
- Keybinds: die bestehenden Action-Bar-Tasten werden per Override-Binding auf die
  LAB-Buttons gelegt. Blizzard-Bars bleiben versteckt + maus-deaktiviert,
  Pet/Stance-Halter, Tracker-Offset und Lock/Unlock unverändert.

### Notes
- **Optik:** Die Buttons nutzen vorerst den Blizzard-Standard-Look (ActionButton-
  Template). Der dunkle JugoUI-Skin + Hotkey-Text-Feinschliff folgen als nächster
  Schritt.
- Greift nur auf Retail; Classic/MoP/TBC nutzen weiterhin die Blizzard-Bars.

---

## v1.0.70 "Kein Grün mehr" (2026-06-20)

### Fixed
- **Grüne/permanente Unit- & Boss-Frames nach Reload im Kampf.** Wird ein
  Secondary-Frame (Target/Focus/Boss) im Kampf erzeugt (z. B. `/reload` mitten im
  Bossfight), ist `RegisterUnitWatch` geschützt und wurde übersprungen — der Frame
  blieb dann leer/grün dauerhaft sichtbar. Die Registrierung wird jetzt bei
  `PLAYER_REGEN_ENABLED` (Kampfende) nachgeholt und der Frame versteckt, wenn die
  Einheit nicht existiert.

---

## v1.0.69 "Combat-Log-Bann" (2026-06-20)

### Fixed
- **Gruppen-Cooldowns lösten 28×ADDON_ACTION_FORBIDDEN aus.** Das frische
  PartyCooldowns-Modul registrierte `COMBAT_LOG_EVENT_UNFILTERED` — das ist in
  12.0.7 eine geschützte Aktion (FCT/PvP wissen das bereits und meiden es). Es
  läuft jetzt über `UNIT_SPELLCAST_SUCCEEDED` (per-Unit, gefiltert auf Party/Raid)
  — dieselbe Quelle wie die Referenz-Implementierung, secret-sicher.
- **Buffs oben rechts verschwanden zeitweise.** Der Buff-/Debuff-Mover lag auf
  Strata `BACKGROUND` (hinter anderem UI) → jetzt `MEDIUM`. Zusätzlich werden die
  Frames bei Kampfende/Weltbetreten erneut an den Mover gepinnt (der SetPoint-Hook
  überspringt den Kampf).

### Added
- **Mehr Englisch.** Arena-Banner („Healer in CC", „Precog", „Feign", „Stealth",
  Queue-Countdown …) und das ESC → Optionen → AddOns-Panel sind jetzt übersetzt.
  Banner laufen zentral durch `JugoUI.T`. Die gesamte Config-Oberfläche war
  bereits vollständig abgedeckt.

---

## v1.0.68 "Precog-Rückkehr" (2026-06-20)

### Added (12.0.7-Anpassung)
- **Precog-Anzeige wieder aktiviert** — auf Retail 12.0.7 jetzt secret-sicher
  „erraten" statt per Namen gelesen (Lesen ist gesperrt). Technik: für jede
  HELPFUL-Aura des Gegners wird ein überlappender `PRECOG!`-Tag gestapelt, dessen
  Alpha aus dem secret UND von `C_Spell.IsSpellImportant` und einer Step-Curve auf
  der Aura-Gesamtdauer (`GetAuraDuration` → `EvaluateTotalDuration`, 1 nur bei
  ~4s bzw. 3s Evoker) kommt — kombiniert via
  `C_CurveUtil.EvaluateColorValueFromBoolean`. Das Ergebnis wird nie gelesen
  (kein Taint), nur als Alpha gesetzt. Vollständig pcall-gekapselt. Auf
  Classic/MoP/TBC weiterhin der bisherige Namens-Weg + Banner. Schalter:
  Arena-Warnungen → „Precog-Anzeige".

---

## v1.0.67 "Wichtig-Glow" (2026-06-20)

### Added (12.0.7-Anpassung)
- **Gold-Glow auf „wichtigen" Auren.** Da Filtern nach SpellID seit 12.0.7
  gesperrt ist, nutzt JugoUI jetzt den erlaubten secret-sicheren Weg:
  `C_Spell.IsSpellImportant` liefert einen Secret-Boolean, der direkt an
  `SetAlphaFromBoolean` geht → nur die vom Spiel als wichtig geflaggten Auren
  (z. B. Gegner-Cooldowns, die wir nicht mehr per SpellID erkennen dürfen)
  leuchten gold auf den Unit-Frame-Auren. Neue Util-Helfer `Util.IsSpellImportant`
  und `Util.SetAlphaFromBoolean` (mit Classic-Fallback).

### Fixed
- **Gruppen-Cooldowns secret-sicher.** Combat-Log-SpellIDs (und Quell-GUIDs)
  können in restricted content Secret-Werte sein; sie werden jetzt vor dem
  Tabellen-Index `Util.Plain()`-geprüft (kein Fehler/Fehlverhalten in Arena/M+).

### Checked
- Aura-Filter `CROWD_CONTROL` / `BIG_DEFENSIVE` / `EXTERNAL_DEFENSIVE` /
  `HARMFUL|RAID` sind unter 12.0.7 weiterhin gültig (Referenz: MiniCC nutzt
  dieselben) — kein Filter-Bruch in JugoUI.

---

## v1.0.66 "Gruppen-CDs" (2026-06-19)

### Added
- **Gruppen-Cooldown-Tracker** (neues Modul `PartyCooldowns`, MiniCC-Stil). Zeigt
  wichtige Defensiv-/Immunitäts-/Utility-Cooldowns deiner Gruppenmitglieder als
  kleine Icon-Reihe auf deren JugoUI-Raidframe. Erkennung über das Combat-Log
  (`SPELL_CAST_SUCCESS`), kuratierte Spell-Liste (alle Klassen). **Nur in kleinen
  Gruppen** (Standard max. 10 Spieler), nicht in großen Raids. Schalter +
  Größe + Max-Gruppengröße unter Raid Frames → „Gruppen-Cooldowns".
  Benötigt aktive JugoUI-Raidframes (im Blizzard-Modus ohne Wirkung).

---

## v1.0.65 "Festgepinnt" (2026-06-19)

### Fixed
- **Buffs-/Debuffs-/Stance-/Pet-Mover entkoppelt.** Diese Blizzard-Frames sind in
  12.0 Edit-Mode-verwaltet; Blizzard verankerte sie wieder an ihren Slot, sodass
  das Mover-Fenster sich bewegte, die Icons aber nicht. Jetzt per
  `hooksecurefunc`-Re-Pin fest am Mover/Halter (recursion- und combat-geschützt).
  Unsere eigenen Frames waren nie betroffen.
- **Nameplates nach Reload im Kampf weg.** Ein Reload während des Kampfes
  blockiert die geschützten Nameplate-`SetCVar`-Aufrufe → Plates kamen falsch/
  fehlend zurück. Werden jetzt bei `PLAYER_REGEN_ENABLED` einmal neu angewandt.
- **Skyriding/Mount-Paging der ersten Bar** erneut angegangen: `RefreshPaging`
  jetzt entprellt und zusätzlich an `UPDATE_BONUS_ACTIONBAR` /
  `UPDATE_VEHICLE_ACTIONBAR` / `UPDATE_OVERRIDE_ACTIONBAR` / `UPDATE_POSSESS_BAR`
  (statt nur Mount-Display). Entprellung verhindert das frühere Flackern.

### Added
- **Reichweiten-Anzeige der Custom-Actionbars an/abschaltbar**
  (Action Bars → „Reichweiten-Anzeige"). Default an.
- **Nameplates: „Nur eigene DoTs" umschaltbar** (Default an). Aus = alle Debuffs.
- **Arena-Auto-Marker** (ArenaAlerts): markiert beim Arena-Betreten automatisch
  die freundlichen Spieler mit Raid-Symbolen (Solo-Shuffle / 2v2 / 3v3),
  pcall-/permission-sicher.
- **Grünes Heiler-Kreuz über dem Kopf** für Heiler — Freund **und** Feind —
  auf den Nameplates (Gegner via Arena-Spec, Freund via Gruppenrolle).

---

## v1.0.64 "Kick-Klarheit" (2026-06-19)

### Changed
- **Unterbrechbare Casts klar erkennbar** (PvE & PvP). Auf Target-/Focus-Castbars
  und Nameplates: **grün = kickbar**, **rot + Schild = nicht kickbar**. Eigene
  Spieler-Castbar behält Gold/Blau. (Blizzard-Konzept „nicht unterbrechbar =
  Schild", deutlich gemacht.)
- **Aggro-% ist nicht mehr bei 255% gedeckelt.** Der Wert wird jetzt
  gruppen-relativ aus den Bedrohungs-WERTEN berechnet (deine Bedrohung ÷ höchster
  anderer Gruppenwert × 100), wie dedizierte Threat-Meter — geht beliebig über
  100%. Fällt auf den (gedeckelten) API-Prozentwert zurück, wenn Werte fehlen
  (solo / secret).
- **Raidframes zeigen jetzt nur bannbare Debuffs und KEINE Buffs.** „Nur
  dispellbar" nutzt den `HARMFUL|RAID`-Filter (genau die von dir entfernbaren
  Debuffs, secret-sicher). Einmalige Migration (`_auraFilterV3`) stellt
  bestehende Profile um; Buffs default aus.

### Fixed
- **Boss-Frames hingen leer sichtbar.** Frisch erzeugte Frames sind standardmäßig
  sichtbar und `RegisterUnitWatch` versteckte sie erst beim nächsten
  Encounter-Event. Sie starten jetzt versteckt und erscheinen nur, wenn die
  Boss-Einheit (boss1-5) tatsächlich existiert.

---

## v1.0.63 "Aufgeräumt" (2026-06-19)

### Fixed
- **Unnötige Trinket-Icons in PvE entfernt.** Die eigenen Racial-/PvP-Trinket-
  Tracker am Player-Frame (UnitFrames) **und** die Gruppen-Trinkets
  (PartyTrinkets) werden jetzt nur noch in echtem PvP-Content (Arena/
  Schlachtfeld) angezeigt. In Dungeons/M+/Open World sind sie ausgeblendet.
- **Flug-/Skyriding-Leiste blieb hängen.** Nach dem Abmounten oder einem
  Instanz-Teleport zeigten die Custom-Actionbars teils noch die Flug-Aktionen,
  weil die secure „page"-Auswertung nach dem Ladebildschirm nicht neu lief. Neue
  `RefreshPaging()` registriert den State-Driver bei
  `PLAYER_MOUNT_DISPLAY_CHANGED`, `UPDATE_BONUS_ACTIONBAR` und nach dem
  Weltbetreten neu (out of combat) → korrekte Seite.

### Changed
- **Raidframes filtern wie die Blizzard-UI:** nur **dispellbare** Debuffs +
  **Boss-Auren** (statt aller Debuffs) und nur **wichtige** Buffs (statt aller
  Charakter-Buffs). Einmalige Migration (`_auraFilterV2`) stellt bestehende
  Profile entsprechend um; per Config weiter anpassbar.
- *Target/Focus* bewusst NICHT zwangsgefiltert (würde gegnerische CC/Cooldowns
  verstecken). Die Option „Nur eigene Debuffs/DoTs" deckt die Debuff-Seite ab.

### Added
- **Modul-Chat-Meldungen lokalisiert.** Lock/Unlock/Reset/Status-Ausgaben laufen
  jetzt durch `JugoUI.T` bzw. das zentral übersetzte `Util.Print` → Englisch bei
  englischer Sprache.

---

## v1.0.62 "Vollenglisch" (2026-06-19)

### Added
- **Alle Tooltip-Beschreibungen des Einstellungs-Fensters übersetzt** (~245
  Einträge): die langen Checkbox-Hilfetexte sowie alle Sektions-Beschreibungen
  (`CreateDesc`) und Kategorie-Beschreibungen. Damit ist die komplette
  Config-Oberfläche (Header, Labels, Buttons, Beschreibungen, Sidebar) auf
  Englisch verfügbar, wenn die aktive Sprache Englisch ist.

### Notes
- Noch deutsch (folgt bei Bedarf): Modul-Ausgaben/Banner im Chat
  (z.B. „Actionbars entsperrt") und die ESC→AddOns-Weiterleitung.

---

## v1.0.61 "English ahoi" (2026-06-19)

### Added
- **Englische Lokalisierung des Einstellungs-Fensters.** Neuer, tatsächlich
  verdrahteter Übersetzungspfad: `JugoUI.T(deutscherString)` liefert Englisch,
  wenn die aktive Sprache Englisch ist, sonst den deutschen Originaltext
  (fehlende Einträge fallen sauber auf Deutsch zurück). Die Config-Helfer
  (`CreateHeader/Checkbox/Slider/Button/Dropdown`) schicken ihren Text zentral
  durch `JugoUI.T` — d.h. **alle** Header, Labels und Buttons werden übersetzt,
  ohne hunderte Einzeländerungen. Auch die Sidebar-Kategorien (Name/Gruppe/
  Beschreibung) sind übersetzt.
- **Sprach-Auswahl** unter Allgemein → Sprache: `auto` (richtet sich nach der
  Client-Sprache: Deutsch → Deutsch, sonst Englisch), `de`, `en`. Änderung fragt
  nach Reload.
- Übersetzungs-Wörterbuch in `Locales/Translate.lua` (lädt vor Core).

### Notes
- Dies ist der erste Lokalisierungs-Durchgang: **Header, Labels und Buttons**
  sind übersetzt. Die langen **Tooltip-Beschreibungen** (~220) sowie Modul-
  Ausgaben/Banner folgen in weiteren Schritten und bleiben bis dahin auf Deutsch.

---

## v1.0.60 "Menü unten" (2026-06-19)

### Changed
- **ESC-JugoUI-Button sitzt jetzt unten am Spielmenü** (unter den anderen
  Addon-Buttons), statt oben mittig. Taint-sicher: die Menü-Geometrie wird nur
  gelesen (`GetBottom`/`GetCenter`) und der UIParent-Button an diese Koordinaten
  gesetzt – der geschützte GameMenuFrame wird weiterhin nicht angefasst. Folgt
  automatisch Position/Größe des Menüs (Skalierung berücksichtigt).

---

## v1.0.59 "Retail-Parität" (2026-06-19)

### Added
- **Boss-Frames** (`boss1`–`boss5`) im JugoUI-Stil, rechts gestapelt. Auto
  Show/Hide über `RegisterUnitWatch`, Health/Power/Auren über die generische
  Update-Pipeline, Refresh bei `INSTANCE_ENCOUNTER_ENGAGE_UNIT`. Blizzards
  Boss-Frames werden ausgeblendet (Container + einzelne `BossNTargetFrame`;
  nur wenn unsere aktiv sind). Schalter: Unit Frames → Boss-Frames. Auf Clients
  ohne Boss-Units (Classic Era) erscheinen sie einfach nicht.
- **Reichweiten-Anzeige auf den Custom-Actionbars.** Buttons werden rot getönt,
  wenn das Ziel außer Reichweite ist (Priorität: außer Reichweite > kein Mana >
  nicht nutzbar). Eigener 0,2s-Poller, nur aktiv mit Ziel.
- **Loss-of-Control-Alert** (neues Modul): großes CC-Icon + Spruchname +
  Countdown mittig, wenn DU kontrolliert wirst (Stun/Fear/Silence/…). Nutzt
  `C_LossOfControl` (deine eigenen Daten – NICHT die 12.0.7-gesperrte
  Gegner-Offensive). Blizzards eigener Alert wird unterdrückt. Verschiebbar über
  „Unlock All", Schalter im PvP-Panel.
- **Statustext-Optionen für Health/Power.** Neu: HP „aktuell/max", HP-Prozent
  (Schalter ergänzt), Power-Text an/aus, Power „aktuell/max", Power-Prozent.
  Secret-sicher (fällt auf Prozent zurück, wenn Rohwerte nicht lesbar sind).

---

## v1.0.58 "Feinschliff" (2026-06-19)

### Changed
- **Aggro-% zeigt jetzt Werte über 100%.** Statt des von Blizzard auf 0–100
  skalierten Wertes wird der RAW-Threat-Prozentwert (`rawThreatPct`) angezeigt –
  du kannst weit mehr Bedrohung halten als die Pull-Schwelle. Fällt auf den
  skalierten Wert zurück, wenn raw nicht verfügbar ist.

### Added
- **Cooldown-Sekunden auf den Custom-Actionbars** wieder sichtbar. Bei lesbaren
  Cooldowns rendert weiterhin der eigene (gethemte) Zahlentext; bei
  Secret-/Duration-Object-Cooldowns (12.0.7 macht eigene Action-CDs teils secret,
  in Lua nicht lesbar) übernehmen Blizzards native Cooldown-Zahlen. Dafür wird
  der CVar `countdownForCooldowns` beim Init aktiviert.
- **Option „Nur eigene Debuffs/DoTs"** (Unit Frames → Debuff-Filter). Zeigt am
  Target/Focus nur von dir (bzw. Pet/Fahrzeug) gecastete Debuffs/DoTs und blendet
  die anderer Spieler aus Gruppe/Raid/Welt aus. Standard: aus.
- **JugoUI-Button wieder im ESC-Menü.** Erscheint, während das Spielmenü offen
  ist (oben mittig). Taint-sicher umgesetzt: eigener UIParent-Button, Sichtbarkeit
  per reinem `GameMenuFrame:IsShown()`-Poller, Klick öffnet nur die Config (fasst
  den geschützten GameMenuFrame nicht an – genau das hatte früher den
  callback()-Taint ausgelöst). Die Config wird über dem Menü angezeigt.

---

## v1.0.57 "Threat am Ziel" (2026-06-18)

### Changed
- **Aggro-/Threat-% sitzt jetzt am Target-/Focus-Frame** statt am Player-Frame —
  wie die Blizzard-Standard-UI (numerischer Threat am Ziel). Farbcodiert
  (grau/gelb/orange/rot), mit "% AGGRO" wenn du die Aggro hast. Der dünne
  Threat-Balken bleibt zusätzlich am Ziel (eigener Schalter).
- Der **Player-Frame** behält die pulsierende **Aggro-Warnung** (Glow), wenn du
  als Nicht-Tank in der Gruppe Aggro ziehst.

### Fixed
- Beim Verstecken der Blizzard-Bars (Custom Action Bars, Retail) wurde
  versehentlich auch die Maus der Retail-Zusatzbars 6–8 (`MultiBar5/6/7`)
  deaktiviert, die JugoUI gar nicht ersetzt. Maus-Deaktivierung jetzt exakt nur
  auf den 5 ersetzten Leisten — wer Bars 6–8 nutzt, behält sie funktionsfähig.

---

## v1.0.56 "Geisterleisten" (2026-06-18)

### Fixed (nur Retail, Custom Action Bars)
- **Spells ließen sich nicht/falsch in den Leisten verschieben.** Ursache: die
  Blizzard-Originalleisten wurden bei aktiven Custom-Bars nur auf `SetAlpha(0)`
  gesetzt — also unsichtbar, aber **mausaktiv**. Die unsichtbaren Original-Buttons
  (v.a. die rechten MultiBars unter unseren Bars 4/5) fingen das Drag&Drop ab.
- Fix: zusätzlich `EnableMouse(false)` auf allen Original-Action-Buttons
  (ActionButton, MultiBar*). `EnableMouse` ist keine geschützte/secure-Operation
  → out of combat taint-frei (kein `Hide`/`SetParent`). Wird beim Kampfende
  re-appliziert, falls Blizzard die Maus wieder aktiviert. In restricted PvP /
  bei deaktivierten Custom-Bars bekommen die Originale ihre Maus zurück.

---

## v1.0.55 "Blizzard-Sperre" (2026-06-18)

### Removed (nur Retail 12.0.7+)
Blizzard hat mit Patch 12.0.7 das Anzeigen/Verfolgen **gegnerischer
Offensiv-Zauber und deren Cooldowns** API-seitig gesperrt (gilt für alle
Addons). Betroffene JugoUI-Features werden auf Retail 12.0.7+ jetzt sauber
deaktiviert statt leer/kaputt anzuzeigen:

- **Gegner-Cooldown-Tracker** (`EnemyCooldowns`): On-Screen-Fenster **und**
  Nameplate-Icons komplett aus. Config-Sektion zeigt einen Sperrhinweis.
- **Precognition-Alert** (`ArenaAlerts`): Warnung/Tag deaktiviert, Schalter aus
  der Config ausgeblendet.

Steuerung über neues Flag `JugoUI.PVP_OFFENSIVE_BLOCKED`
(`IS_MAINLINE and WOW_VERSION >= 120007`).

### Unverändert
- **Classic Era / MoP / TBC**: alle diese Features bleiben voll verfügbar
  (dort greift Blizzards Sperre nicht).
- Defensiv-/Immunitäts-Tracker, BigDebuffs (CC), Kick-Lockout, Healer-CC-/
  Stealth-/Feign-/Queue-Alerts laufen weiter — sie nutzen Blizzard-sanktionierte
  Aura-Filter, keine gegnerischen Offensiv-SpellIDs.

---

## v1.0.54 "Mitternacht 12.0.7" (2026-06-18)

### Changed
- **Retail-TOC auf Patch 12.0.7 angehoben** (`## Interface: 120007`,
  Client-Build 12.0.7.68235). Addon wird nicht mehr als „veraltet" markiert.
- Stale `X-Version-Name` in allen TOCs auf den jeweils aktuellen Release-Namen
  korrigiert.

---

## v1.0.53 "Stiller Start" (2026-06-18)

### Changed
- **ESC-Menü-Button entfernt.** Jede Berührung des secure `GameMenuFrame`
  (Kind-Frame, Hook, Anchor, Skin) tainted dessen `callback()` und löste beim
  Ausloggen `ADDON_ACTION_FORBIDDEN` aus – auf allen Clients nicht sauber
  lösbar.
- **Login-Chat ist still.** Keine Versions-/Bug-/Warn-Zeilen mehr beim Einloggen.

### Added
- **JugoUI unter ESC → Optionen → AddOns.** Eigener Eintrag mit Button
  „JugoUI-Einstellungen öffnen“, der das Settings-Fenster aufruft. Nutzt die
  offizielle `Settings`-/`InterfaceOptions`-API (taint-frei). Alternativ wie
  gehabt `/jugo`.

---

## v1.0.52 "Standardtreu" (2026-06-14)

### Changed
- **Classic/MoP/TBC nutzen die Blizzard-Standard-Actionbars.** Die eigenen secure
  Custom-Bars verwenden Retail-Action-Paging, das auf diesen Clients falsch mappt
  (Drag in falsche Slots) und nicht zuverlässig zu fixen war ohne Test-Zugang.
  **Retail behält die JugoUI-Custom-Bars.** Ein Classic-nativer Bar-Umbau bleibt
  als optionales späteres Projekt offen.

---

## v1.0.51 "Verschiebbar" (2026-06-14)

### Fixed
- **Action Bars per „Unlock" wieder verschiebbar**: Das Drag-Overlay liegt jetzt
  ÜBER den Buttons (vorher schluckten die Buttons den Drag → Bar unbeweglich).
- Damit lassen sich die Reihen auseinanderziehen – das behebt auch das
  „Spell landet im falschen Slot", wenn es von überlappenden Reihen kam (eine
  obenliegende Reihe fing den Drop ab).

---

## v1.0.50 "Slot-Treffer" (2026-06-14)

### Fixed (Classic/MoP)
- **Custom-Bar-Buttons mappten den falschen Action-Slot** (Drag/Klick landete auf
  einem anderen Button – auf allen Leisten). Ursache: die Buttons setzten
  `useparent-actionpage`, aber nicht das `action`-Attribut (1–12). Retail fällt
  auf die Button-ID zurück, Classic/MoP nicht. Jetzt explizit gesetzt.
- Action-Bars erhalten **eigene Frame-Level**, damit bei überlappenden Reihen der
  Drop eindeutig den obersten/richtigen Button trifft.

---

## v1.0.49 "Eigenbau" (2026-06-14)

### Changed
- **Custom Action Bars wieder auf allen Versionen aktiv** (auch Classic/MoP/TBC).
  Das SetParent-Umhängen der Pet-/Stance-Bars bleibt auf Classic übersprungen
  (Taint-Vermeidung).
- **Fix MoP**: Pet-/Stance-Bar wurde mitversteckt, weil sie Kinder der
  MainMenuBar sind (deren Alpha auf 0 gesetzt wird) – sie werden jetzt auf
  Classic explizit wieder eingeblendet.

> Bekannt/in Arbeit: Drag-auf-Slot-Verhalten der Custom-Bars auf MoP wird anhand
> von Testfeedback weiter justiert.

---

## v1.0.48 "Standfest" (2026-06-14)

### Fixed (Classic/MoP)
- **Action Bars auf Classic/MoP wieder Blizzard-Standard** (bewegbar, korrektes
  Slot-Mapping, Pet-/Stance-Bar vorhanden). Die eigenen secure Custom-Bars nutzen
  Retail-Action-Paging und mappten auf MoP falsch (Drag landete im falschen Slot,
  Petbar fehlte) – ein verlässlicher Classic-nativer Bar-Umbau folgt separat.
- **PvP-Module MoP/TBC-tauglicher**: Arena-Events (`ARENA_COOLDOWNS_UPDATE`,
  `ARENA_CROWD_CONTROL_SPELL_UPDATE`) werden flavor-sicher registriert (skip wenn
  nicht vorhanden, kein Init-Abbruch). DR-Tracker (`C_SpellDiminish`) bleibt
  retail-only und schaltet sich dort von selbst ab; C_PvP-Aufrufe sind bereits
  existenz-geguardet.

---

## v1.0.47 "Dreigleisig" (2026-06-14)

### Changed (flavor-genaue Trennung)
- **Eigene Modul-Listen pro Classic-Flavor** statt einer gemeinsamen:
  - `load_vanilla.xml` (Classic Era 1.x): **kein Arena-PvP, kein PvE** – Era hat keine Arena.
  - `load_classic.xml` (TBC 2.5): **PvP/Arena**, kein PvE (TBC hat keine Challenge Modes).
  - `load_mists.xml` (MoP 5.5): **PvP/Arena + PvE** (Challenge Modes).
- **`JugoUI.HAS_ARENA`** (Era=nein, ab TBC=ja) und **`HAS_PVE_MODULE`** (MoP/Retail).
- **Settings** zeigen die Kategorien **PvP** und **PvE** nur dort, wo die Module
  geladen sind (PvP nicht auf Era, PvE nur MoP/Retail).

> Hinweis: Die PvP-/PvE-Module sind weiterhin retail-API-lastig – auf TBC/MoP
> werden retail-only Aufrufe iterativ gegated (Fehler-Logs vom Client nötig).

---

## v1.0.46 "Zweigleisig" (2026-06-14)

### Changed (Classic/Retail-Trennung – ein Ordner, sauberer Cut)
- **Eigene reduzierte Modul-Liste für Classic/MoP** (`Modules/load_classic.xml`):
  Die Classic-TOCs (Vanilla/TBC/Mists) laden das retail-only **PvE-Modul**
  (M+ Dashboard, Wochen-Vault, Challenge/Scenario-UI) **nicht** mehr.
- **Settings-Sidebar blendet retail-only Kategorien auf Classic aus**
  (Kategorien können per `retail = true` markiert werden; aktuell: PvE).
- **Fix**: `Blizzard_SpellDiminishUI`-Ladeversuch (nativer DR-Tray) nur noch auf
  Retail – auf Classic/MoP verschwindet der „Wrong game type"-Popup.

> Weiterer Feinschliff (retail-only Optionen *innerhalb* von Panels, weitere
> Module) folgt iterativ anhand der Fehler-Logs vom jeweiligen Client.

---

## v1.0.45 "Heimisch" (2026-06-14)

### Changed / Fixed
- **Game-Menu-Button** sitzt jetzt **direkt unter „Return to Game"** (an der
  Continue-Schaltfläche verankert, mit Fallback) statt oben überlappend – auf
  allen Versionen, auch Classic/MoP.
- **Classic/MoP: Rechtsklick auf Unit-Frames öffnet wieder das volle Blizzard-
  Unit-Menü** (Set Focus, Markierung, Flüstern …). Der Secure-Focus-Workaround
  bleibt nur auf Retail (wo das Menü-FocusUnit taintet).
- **Custom Action Bars laufen wieder auf Classic/MoP.** Der vorherige
  `MainActionBar:SetShownBase`-Taint kam vom Umhängen der geschützten Pet-/
  Stance-Bars – das wird auf Classic übersprungen (Pet/Stance bleiben Blizzard-
  Standard), die eigenen Haupt-/Multi-Bars funktionieren.

---

## v1.0.44 "Pandaria-Brücke" (2026-06-14)

### Fixed (Classic/MoP)
- **Grüne, leere Unit-Frames** auf Classic/MoP: Unbekannte (retail-only) Events
  brachen `RegisterEvents` ab. Registrierung läuft jetzt über `JugoUI.RegEvent`
  (überspringt nicht vorhandene Events via `C_EventUtils.IsEventValid`, sonst
  pcall). Betrifft Unit Frames, XP-Bar (`MAJOR_FACTION_RENOWN_LEVEL_CHANGED`)
  und Arena-Frames (`PVP_MATCH_STATE_CHANGED`).
- **ADDON_ACTION_BLOCKED `MainActionBar:SetShownBase()`**: Die eigenen Action
  Bars (die Blizzards geschützte Bars verstecken/umhängen) sind auf Classic/MoP
  nun **deaktiviert** – dort werden die Standard-Blizzard-Bars genutzt, kein
  Taint mehr.

---

## v1.0.43 "Brückenschlag" (2026-06-14)

### New (Cross-Compat – Fundament / Phase 1)
- **Flavor-Erkennung**: `JugoUI.IS_MAINLINE / IS_CLASSIC_ERA / IS_TBC / IS_WRATH /
  IS_CATA / IS_MISTS` + `JugoUI.FLAVOR` (über `WOW_PROJECT_ID`).
- **Per-Flavor-TOCs**: `JugoUI_Vanilla.toc` (1.15.8 / 11508), `JugoUI_TBC.toc`
  (2.5.5 / 20505), `JugoUI_Mists.toc` (5.5.4 / 50504) neben dem Retail-`JugoUI.toc`.
- **Compat-Shim** (`Core/Compat.lua`, lädt nur auf Classic): defensive Polyfills
  für fehlende APIs (`C_Spell.GetSpellTexture/Info/Charges`, `C_UnitAuras`-Aura-
  Zugriffe über das alte `UnitAura`, Spec-Stubs). Füllt nur Lücken – Retail bleibt
  unverändert (dort No-op).

> Hinweis: Das ist das **Fundament**. JugoUI ist stark auf Retail-12.0-APIs gebaut;
> der vollständige Port auf Classic/TBC/MoP ist iterativ und braucht Fehler-Logs
> vom jeweiligen Client, um Module gezielt zu gaten/anzupassen.

---

## v1.0.42 "Aggro-Alarm" (2026-06-14)

### New
- **Threat-Balken** an Target- und Focus-Frame: dünne Leiste am unteren Rand,
  zeigt deine Bedrohung auf der Einheit, farbcodiert (grau/gelb/orange/rot =
  niedrig/mittel/hoch/Aggro). Nur im Kampf. Abschaltbar.
- **Aggro-Warnung**: pulsierender roter Glow am Player-Frame, wenn du als
  **Nicht-Tank in einer Gruppe** Aggro ziehst. Abschaltbar.
- Beides unter *Settings > Unit Frames > Bedrohung (Threat)*. Die
  **Nameplate-Aggro-Färbung** gab es bereits (Option „Bedrohungsfarben nutzen").

---

## v1.0.41 "Fokustreu" (2026-06-14)

### Fixed
- **„Set Focus" über das Rechtsklick-Menü warf ADDON_ACTION_FORBIDDEN**
  (`FocusUnit()`): Das Blizzard-Unit-Menü ruft die geschützte Funktion im
  getainteten Addon-Kontext auf → Fokus wurde nicht gesetzt + Fehlerspam.
  Rechtsklick auf Target/Focus/Pet/ToT setzt jetzt den **Fokus direkt & sicher**
  (secure `focus`-Attribut, wie bei den Arena-Frames). Das volle Blizzard-Unit-
  Menü bleibt per **Shift+Rechtsklick** erreichbar. Der Player-Frame behält das
  normale Rechtsklick-Menü.

---

## v1.0.40 "Sparsam" (2026-06-14)

### Performance (Instanzen)
- **Raidframes deutlich CPU-schonender** (3–5 % in Inis → spürbar weniger):
  - Der **Aura-Rescan** (Debuffs/Buffs/Dispel/CC pro Mitglied) lief bei *jedem*
    `UNIT_HEALTH`/`UNIT_POWER`/Absorb-Event – im Raid Dauerfeuer. Jetzt nur noch
    bei echten `UNIT_AURA`-Änderungen; Health/Power/Absorb aktualisieren nur die
    Balken/Icons.
  - Der **0.5s-Range-Ticker** rief bisher einen vollen Refresh *aller* Mitglieder
    (inkl. Aura-Scan) auf. Jetzt aktualisiert er nur noch die Reichweiten-Deckkraft.

---

## v1.0.39 "Reduziert" (2026-06-14)

### Changed
- **Auto-PvP-Profil entfernt** (war v1.0.36). Auf Wunsch: die UI verändert sich
  beim Betreten von Arena/Schlachtfeld nicht mehr automatisch. Alle Features
  bleiben einzeln in den Einstellungen schaltbar – sie werden nur nicht mehr
  selbsttätig umgeschaltet.

---

## v1.0.38 "Aufgeräumt" (2026-06-14)

### Fixed
- **EP-/Ruf-Leiste überlappte die Action Bars**: Die Standard-Position lag unten
  mittig – genau in der Action-Bar-Zone. Default jetzt am **oberen Bildschirm-
  rand** (überlappt nichts; weiter per Shift+Ziehen verschiebbar).
- **Maxlevel**: Die sinnlose Platzhalter-Anzeige „XP: 0 / 100.00M (0.0%)" wird
  jetzt grundsätzlich ausgeblendet (vorher nur mit aktivierter Auto-Ausblenden-
  Option). Die Ruf-Leiste nutzt dann die volle Höhe.

---

## v1.0.37 "Geheimsicher" (2026-06-14)

### Fixed
- **Combat-Text-Crash in Arena** (tausendfacher Fehlerspam): Beim Anheften von
  Schaden/Heilung an Nameplates wurde `UnitGUID()` von Gegner-Plates verglichen –
  in 12.0 ist das ein *secret* String, und `==`/Tabellen-Index darauf wirft
  („attempt to compare a secret string value"). Alle GUID-Vergleiche im FCT sind
  jetzt secret-sicher (`GuidEq` + `IsSecret`-Guards); ist ein GUID geheim, wird
  einfach nicht angeheftet (Text erscheint im normalen Bereich).

---

## v1.0.36 "Kampfbereit" (2026-06-14)

### New
- **Auto-PvP-Profil** (*Settings > PvP*, opt-in): Beim Betreten von Arena/
  Schlachtfeld werden automatisch PvP-relevante Optionen aktiviert – Große
  Debuffs (CC), Gegner-Castbar-Alarm, Healer-/Arena-Marker auf Nameplates,
  Nicht-Ziele abdunkeln, Gegner-CD-Fenster + Nameplate-CDs, Buff-Reminder und
  Mitspieler-Trinkets. Beim Verlassen wird **exakt der vorherige Stand**
  wiederhergestellt (Snapshot/Restore). Nur Live-Optionen (kein Reload),
  Anwendung kombat-sicher (wird ggf. bis nach dem Kampf verschoben).

---

## v1.0.35 "Arenaschliff" (2026-06-14)

### Performance (PvP)
- **Nameplate-Castbar-Suppression entschlackt**: Der teure Voll-Sweep (alle
  Children + Regions iterieren, mit pcall + Tabellen-Allokation) lief bisher
  **jeden Frame pro Plate**. Jetzt läuft er nur noch auf OnShow/OnEvent; das
  per-Frame-OnUpdate ist leichtgewichtig und auf ~7×/s gedrosselt.
- **Periodischer 0.5s-Pass** nutzt eine schlanke `SuppressBlizzardLight`
  (kein Timer, keine Children/Regions-Iteration) statt des vollen
  `SuppressBlizzard`. Spürbar weniger CPU in Schlachtfeldern mit vielen Plates.

---

## v1.0.34 "Rahmenwerk" (2026-06-14)

### New
- **Eigener Settings-Look**: Das Einstellungsfenster kann jetzt einen gemalten
  **Hintergrund + Rahmen** aus eigenen Texturen bekommen
  (`Textures/Config/Window_BG.tga` + `Window_Border.tga`, über das Skin-System).
  Opt-in über *Settings > Skins > „Eigener Settings-Rahmen"* (+ `/reload`), damit
  der Standard-Look unverändert bleibt, bis eigene Kunst vorliegt. Platzhalter-
  Texturen liegen bereits, sodass das Umschalten sofort funktioniert.

---

## v1.0.33 "Schmiede" (2026-06-14)

### Changed / New
- **Skin-System (`Core/Skin.lua`)**: Die zusammengesetzten Frames (Unit Frames,
  Cast Bars, Class Resources) beziehen ihre Texturen jetzt aus zentralen
  **Kunst-Slots** statt aus verstreuten Direkt-Pfaden. Ein Frame entsteht aus
  klar benannten Teilen (Panel, Health-/Power-Fill, Spark, Shadow, Portrait-Ring,
  Border-Overlay) – wie bei den Wayfarer-Frames.
- **Re-Theming an EINER Stelle**: Texturdatei am Slot-Pfad überschreiben (oder
  Slot umbiegen) – kein Frame-Code mehr anfassen. Vorbereitung, damit gemalte
  Custom-Kunst direkt einrastet.
- Geteilte Bau-Helfer (`StyleBarGloss`, `AddBorderOverlay`) → einheitlicher Look,
  weniger Duplikat-Code. Ornate gemalte Border-Overlays sind vorbereitet
  (`Skin.useOrnateBorder`), bis echte hohle Border-Art vorliegt.

---

## v1.0.32 "Taktiker" (2026-06-14)

### New
- **M+ Dashboard erweitert**: Affix-Icons zeigen beim Überfahren Name +
  Beschreibung; die Dungeon-Wertung (Season-Best) steht jetzt im Titel.
- **Raid-Cooldowns-Widget** (ehem. Battle-Rez): zeigt verfügbare Kampf-
  Wiederbelebungen *und* den Bloodlust-Status (aktiv mit Restzeit / verbraucht /
  bereit) – über `C_UnitAuras`, kein Combat-Log.
- **Kampf-/Encounter-Timer**: laufende Kampfdauer; setzt sich beim Boss-Pull
  (`ENCOUNTER_START`) zurück und bleibt nach Kampfende kurz stehen.

### Changed
- **PvE-Design auf den JugoUI-„Signature"-Look** gehoben: weicher Schlagschatten,
  glänzender Gradient-Hintergrund, Akzent-Linie mit Fade, Titel mit Punkt +
  Divider und glänzende Statusbalken (statt flacher Kästen).

---

## v1.0.31 "Schlüsselstein" (2026-06-14)

### New
- **PvE-Modul mit Leben gefüllt** (vorher Platzhalter). Alles auf taint-sicheren
  Public-APIs – kein Combat-Log:
  - **Mythic+ Dashboard**: Keystone-Level + Affix-Icons, Dungeon-Timer mit +2/+3-
    Schwelle (farbcodiert), Gegnerkräfte-% (Trash) und Tode + Zeitverlust.
    Erscheint automatisch im aktiven M+. Vorschau über Config-Button.
  - **Pull-Timer**: `/pull 8` zeigt einen großen animierten Countdown und löst
    die native Gruppen-Ansage aus (`C_PartyInfo.DoCountdown`); `/pull 0` bricht ab.
    Reagiert auch auf von anderen gestartete Gruppen-Countdowns.
  - **Raid-Werkzeuge**: Bereit-Prüfung, Rollen-Abfrage, In-Raid-umwandeln und
    8 Welt-Marker + Löschen (secure `/wm`-Buttons, kampftauglich). Auto-Anzeige
    in der Gruppe.
  - **Große-Truhe-Vorschau** (`/jugovault`): wöchentliche Belohnungs-Slots je
    Kategorie auf einen Blick (`C_WeeklyRewards`).
  - **Battle-Rez-Anzeige**: verfügbare Kampf-Wiederbelebungen in Raid/M+ über die
    Ladungen deines eigenen Rez-Zaubers (kein CLEU nötig).
- Alle PvE-Frames per **Shift+Ziehen** frei platzierbar; jedes Feature einzeln in
  *Settings > PvE* schaltbar.

---

## v1.0.30 "Fokusziel" (2026-06-14)

### New
- **Focus-Target-of-Target-Frame**: zeigt, wen dein Fokus gerade angreift
  (HP%-Anzeige, klickbar, verankert unter dem Focus-Frame). Ideal im PvP, um das
  Kill-Ziel oder Peels zu erkennen. Standardmäßig aus.
- **Beide ToT-Frames einzeln schaltbar** unter *Unit Frames > PvP*: „ToT vom
  Target" (an) und „ToT vom Focus" (aus). Umschalten wirkt live (außerhalb des
  Kampfes), Positionen über „Frames entsperren" frei verschiebbar.

---

## v1.0.29 "Klartext" (2026-06-14)

### Changed
- **Einstellungs-Menü komplett auf Deutsch**: alle Panels (Unit Frames, Cast Bars,
  Action Bars, Buffs/Auras, Chat, Minimap, Tooltip, Nameplates, Combat Text/FCT,
  Info-Leiste, EP-/Ruf-Leiste, QoL, PvP, PvE, Profile, Taschen, Skins) durchgängig
  übersetzt – Überschriften, Optionen, Buttons, Hinweise und Chat-Meldungen.
- **Aufgeräumte Abschnitte**: lose Hinweis-Texte laufen jetzt über das einheitliche
  Beschreibungs-Widget (`CreateDesc`), saubere Abstände statt frei platzierter Strings.
- Dropdown-Werte (intern gespeichert) bleiben unverändert – nur die Anzeige wurde
  übersetzt, bestehende Profile funktionieren weiter.

---

## v1.0.28 "Combat Fade" (2026-06-13)

### New
- **Combat Fade**: blendet Action Bars, Taschen und Mikromenü außerhalb des
  Kampfes aus; im Kampf oder bei Mouseover sofort wieder voll sichtbar. Reines
  SetAlpha (kein Taint), respektiert den Edit-Modus. Config in QoL.
- **Treffer-Blitz ausblenden** (Hit-Indicator am Player-Frame) + **Fehlertext-
  Filter** (rote Spam-Meldungen wie „außer Reichweite", „nicht bereit" weg).
- Eigene Cooldown-Zahlen auf den Action Bars (ersetzen den entfernten globalen
  Cooldown-Hook, kein Taint).

---

## v1.0.27 "FCT Icons Safe" (2026-06-13)

### Action Bars repariert + Icons ohne Taint
- Combat-Log-Registrierung **komplett entfernt**: sie war für JugoUI verboten
  (ADDON_ACTION_FORBIDDEN) und das Flag **brach die Action Bars** (Secure-Calls
  wurden danach blockiert). Datenquelle ist jetzt dauerhaft UNIT_COMBAT.
- **Spell-Icons neben den Combat-Text-Zahlen** kommen jetzt aus dem zuletzt
  gecasteten Zauber (UNIT_SPELLCAST_SUCCEEDED, nicht geschützt) — Icon erscheint
  neben ausgehendem Schaden/Heilung. Kein Combat Log, kein Taint, Action Bars
  bleiben heil.

---

## v1.0.26 "Spell Icons" (2026-06-13)

### Combat Text mit Icons + DoTs
- Der globale Cooldown-Text-Hook (Taint-Quelle) ist raus — Cooldown-Zahlen
  kommen jetzt aus Blizzards `countdownForCooldowns`-CVar (Zahlen auf allen
  Cooldowns, **null Taint**). Dadurch lässt sich der Combat Log wieder sauber
  registrieren.
- Combat-Text nutzt jetzt primär den **Combat Log**: volle Daten mit
  **Spell-Icons**, **DoT/HoT-Erkennung**, Krit, Schule, Min-Schwellen.
- **UNIT_COMBAT bleibt als automatischer Fallback** (falls die Combat-Log-
  Registrierung in einer getainteten Session doch verweigert wird) — gedeckelt,
  kein Forbidden-Spam.

---

## v1.0.25 "Combat Text Fixed" (2026-06-13)

### Combat Text: richtige 12.0-Methode
- `COMBAT_LOG_EVENT_UNFILTERED` ist auf Retail/12.0 für Addons gesperrt.
  Umgestellt auf **UNIT_COMBAT** — die retail-sichere Quelle. Kein Combat-Log,
  kein Taint, **kein ADDON_ACTION_FORBIDDEN-Spam mehr**.
- Schaden an dir/Target/Focus/Pet, Heilung, Krits, Min-Schwellen, Pet-Toggle.
- Neu: **Verfehlt/Ausweichen/Pariert/Geblockt/Widerstanden/Immun/Absorbiert**.
- Grenze: UNIT_COMBAT liefert keine Spell-Icons/-Namen (API-bedingt).

---

## v1.0.24 "Scrolling Text" (2026-06-13)

### Combat Text neu (scrollend)
- Eigener **scrollender Combat-Text** statt Blizzards Standard: das Kampflog
  (COMBAT_LOG_EVENT_UNFILTERED) wird wieder ausgelesen und JugoUI rendert die
  Zahlen selbst (Krit-Pop 1.5×, Spell-Icons, mehrere Scroll-Stile, Slot-System
  gegen Überlappung, getrennte Schaden-/Heilungs-Seiten).
- **Secret-safe**: alle Beträge sind Plain-geguardet — in eingeschränkten
  Instanzen (Arena/M+ mit geheimen Werten) werden Events übersprungen statt
  Fehler zu werfen; im offenen PvP/BG/Welt erscheinen die Zahlen.
- Blizzards eigenes FCT wird abgeschaltet, solange unser Modul aktiv ist
  (kein doppelter/hässlicher Text mehr).

---

## v1.0.23 "Elite Plates" (2026-06-13)

### New
- **HD-Nameplate-Balken**: neue glatt geglänzte 256×256-Health-Bar-Textur.
- **Elite/Rare/Boss-Marker neu**: deutlich größer (26px), mit farbigem Glow
  hinterlegt (Gold = Elite, Silber/Blau = Rare, Rot = Boss). Boss-Marker
  pulsiert. Nutzt WoW-Drachen-/Skull-Atlanten, mit Fallbacks.

---

## v1.0.22 "HD Frames" (2026-06-13)

### Fixes
- **Action-Bar-Klicks (rechte Bars)**: Der vorige Hit-Fix vergrößerte die Klick-
  fläche in alle Richtungen und blutete bei den vertikalen Bars 4/5 in die
  Nachbar-Bar → man traf den Spell der parallelen Leiste. Jetzt wächst die
  Klickfläche nur entlang der Bar-Achse (vertikal: oben/unten, horizontal: L/R).

### New
- **HD-Texturen für Unitframe-Balken**: neue, glatt geglänzte 256×256-Status-
  bar-Texturen (Health/Power) — sichtbar schärfer und hochwertiger.

---

## v1.0.21 "Clarity" (2026-06-13)

### Fixes
- **Cursor-Markierung**: verwaschener Glow ersetzt durch eine eigene, hoch-
  auflösende anti-aliased Ring-Textur (256×256). Mitte ist frei, dünner Akzent-
  Innenring + scharfer Klick-Ping.
- **Combat-Text** war verpixelt, weil WorldTextScale eine gebackene Textur hoch-
  skalierte. Jetzt native Vektor-Schriftgröße (immer scharf), Scale = 1.
- **Kyrillische Namen** waren auf Westclients unlesbar (FRIZQT hat keine
  Cyrillic-Glyphen). Namen (Nameplates, Unit-/Arena-Frames, Combat-Text) nutzen
  jetzt ARIALN.TTF mit vollem Cyrillic-Satz.

### Info
- Das Addon ist in 6 Sprachen lokalisiert: enUS, deDE, frFR, itIT, ruRU, esES.

---

## v1.0.20 "Precision" (2026-06-13)

### Fixes
- **Action-Bar-Klickflächen**: Buttons hatten zwischen den Icons Totzonen, in
  denen Klicks nicht oder auf den Nachbar gingen. Klickbereich wächst jetzt um
  die halbe Lücke (SetHitRectInsets), Buttons kacheln nahtlos — kein Treffen
  der Mitte mehr nötig.
- **Combat-Text**: Nameplate-FCT-Unterdrückung entfernt + vollständiger
  Blizzard-FCT-CVar-Satz wird erzwungen (Login, Zonenwechsel, nach Kampf) inkl.
  Settings-API-Fallback. Ausgehender Schaden schwebt wieder vom Ziel auf.

### New
- **Cursor-Markierung**: leuchtender Ring um den Mauszeiger (Größe/Farbe/Puls
  konfigurierbar, optional nur im Kampf). QoL → Maus-Markierung.

---

## v1.0.19 "Refinement" (2026-06-13)

### New Features
- **Buff-Reminder** (PvP): pulsierende Icons für fehlende Buffs — Klassen-
  Raidbuff, Schamanen-Selbstschild, Waffen-Imbues/Gifte. Polling-Re-Scan, da
  Waffenverzauberungen kein Aura-Event auslösen. Shift+Ziehen verschiebt.
- **Proc-Glow** auf den eigenen Action Bars: Buttons leuchten, wenn ein Zauber
  proct/aktivierbar wird (über SPELL_ACTIVATION_OVERLAY + FindSpellActionButtons,
  secret-safe). Toggle in Action Bars.

### Removed (Duplikate)
- **CC Tracker** (UnitFrames) entfernt — von Big Debuffs abgedeckt (CC groß auf
  dem Portrait, Player/Target/Focus, mit Puls).
- **Kick Tracker** (UnitFrames) entfernt — von Enemy Cooldowns abgedeckt
  (Interrupts + CC + Defensives, Fenster + Nameplates).

---

## v1.0.18 "Toolkit" (2026-06-13)

### New Features
- **Cooldown-Text**: Countdown-Zahlen auf ALLEN Cooldowns (Action Bars, Items,
  Auren, eigene Frames) per Metatable-Hook — Farbschwellen, Dezimalstellen,
  größenabhängige Schrift, secret-safe. Config in QoL → Cooldown-Text.
- **Daten-Leiste**: bewegliche Leiste (Shift+Ziehen) mit Gold, Haltbarkeit,
  FPS, Latenz, freien Taschenplätzen, Freunden, Gilde, Koordinaten, Uhrzeit —
  je mit Tooltip und Klick-Aktion. Sauberer InfoBar-Nachfolger.
- **Event-Tracker**: Countdown-Liste für wiederkehrende Weltevents (Community
  Feast, Dragonbane Keep, Researchers, Time Rift, Superbloom, Big Dig, Theater
  Troupe, Stormarion Assault) — reine Timestamp-Mathematik, "läuft!"-Anzeige,
  Klick öffnet die Karte.
- **Quest-Tracker-Skin**: Blizzards Objective-Tracker im JugoUI-Look (Akzent-
  Überschriften, eigene Fonts, beweglicher Anker, optionales Combat-Fade,
  Slide-in).

---

## v1.0.17 "Arena Suite" (2026-06-13)

### New Features

- **Eigene Arena-Enemy-Frames** (arena1–3): Spec-Icon, klassengefärbte HP-Bar, HP-Prozent,
  Power-Bar, Arena-Nummer, Stealth-Anzeige, Prep-Raum-Support, Klick-Targeting
  (links = Target, rechts = Focus, secure & kampffähig)
  - **Trinket-CD** am Frame (secret-safe über C_PvP-DurationObjects)
  - **Racial-CD** neben dem Trinket inkl. Shared-Cooldown-Logik (Trinket ↔ Racial)
  - **Enemy-Dispel-CD**: vorbefülltes Dispel-Icon je Klasse/Spec, Cooldown beim Cast
  - **Natives DR-Tray** (Stun/Incap/Silence/Disorient) direkt unter jedem Frame
  - **Mini-Castbar** pro Frame (orange = kickbar, blau = Channel, grau = nicht unterbrechbar)
  - **Absorb-Overlay** auf der HP-Bar (skaliert mit echter Schild-Menge)
  - **Target-of-Target**: Klassen-Icon des Ziels; rot pulsierend = DU bist das Ziel,
    Kreuz = euer Healer wird angegriffen
  - Test-Modus: `/jugoarena test`
- **CC-Overlay auf Raidframes**: großes zentriertes CC-Icon mit Timer (secret-safe)
- **Big Debuffs v2**: auch auf dem eigenen Frame, pulsierender Alarm-Glow
- **Interrupt-Alarm-Glow** auf Target-/Focus-Castbars (grau = nicht kickbar)
- **Settings-Redesign**: Klapp-Sektionen (Accordion) auf allen Panels, farbige
  Aktions-Buttons (grün/orange/rot nach Funktion), eigenes flaches Icon-Set
  (21 generierte Glyphen, pro Kategorie eingefärbt), Credits-Style-Sektionsboxen

### Improvements

- **Große CPU-Optimierung**: Nameplate-Loop von 60 FPS auf event-getrieben
  (~5400 API-Calls/s eingespart), tote Poll-Timer entfernt, Action-Bar-Renders
  auf 50ms-Fenster gebündelt, Leerlauf-Ticker übersprungen
- Settings: dynamische Scroll-Höhe, Scroll-Reset bei Kategoriewechsel, Dropdowns
  mit Live-Callback, korrekte Dezimal-Slider, hellere Texte, volle Inhaltsbreite

### Bug Fixes

- DR-Tray bekam keine Daten (Member-Frames jetzt über CompactArenaFrame.memberUnitFrames,
  CVar-Absicherung, Arena-Ticker für spät erstellte Trays)
- Sidebar-Icons verloren ihre Farbe nach Kategoriewechsel
- Suche: Lua-Error bei genau einem Treffer; kaputte Aktiv-Markierung
- Role-Presets speicherten Castbar-Positionen nie (falscher Feldname)
- Texte lagen hinter den Sektions-Hintergründen (Frame-Layering)

---

## v1.0.16 - Comprehensive High-Quality Textures

### New Features

- **36 New High-Quality TGA Textures**: Professional custom textures for all modules (~6.78MB total)
  - **AFK Panel**: Background, Vignette, Frame Border, Corner textures (512x512)
  - **Unit Frames**: Health Bar, Power Bar, Border, Portrait Ring textures (256x64, 256x256)
  - **Action Bars**: Button Normal, Button Hover, Button Pushed, Cooldown Overlay (128x128)
  - **Minimap**: Border, Ring, Compass textures (512x512)
  - **Buffs**: Buff Border, Debuff Border, Timer Ring textures (128x128)
  - **Cast Bar**: Background, Fill, Spark, Border textures (512x64, 64x64)
  - **Nameplates**: Health Bar, Border, Threat Glow textures (256x32, 256x64)
  - **Config Panel**: Background, Header, Divider, Checkbox, Slider textures
  - **XP Bar**: Bar and Rested textures (1024x32)
  - **Tooltip**: Background and Border textures (256x256)

- **Texture Integration**: All modules now use the new high-quality textures
  - AFK Mode uses custom vignette effect
  - Cast Bars use custom fill and spark textures
  - Nameplates use custom health bar textures
  - XP Bar uses custom bar textures with rested overlay
  - Action Bars use custom button textures
  - Tooltips use custom border textures

### Technical Improvements

- All textures registered in Constants.lua for centralized management
- Textures organized in subdirectories by module
- Blizzard-like design aesthetic maintained throughout
- Fallback to built-in textures if custom textures unavailable

---

## v1.0.15 - Custom Class Resource Textures

### New Features

- **High-Quality Class Resource Textures**: Custom 128x128 TGA textures for all class resources
  - **Combo Points** (Rogue/Druid): Red glowing orbs
  - **Holy Power** (Paladin): Golden/yellow glowing orbs
  - **Soul Shards** (Warlock): Purple crystalline shards
  - **Chi** (Monk): Jade green glowing orbs
  - **Arcane Charges** (Mage): Blue arcane orbs
  - **Essence** (Evoker): Teal/cyan glowing orbs
  - **Runes** (Death Knight): Red runic symbols
- Each resource has Active and Inactive textures for proper visual feedback
- Textures designed to look similar to Blizzard's default resource icons
- Larger icon sizes (18-26px) for better visibility

---

## v1.0.14 - One Bag Feature

### New Features

- **One Bag (Combined Bags)**: New option to combine all bags into one window
  - Toggle in JugoUI Settings → Bags → Layout → "One Bag (Combined)"
  - Works like Blizzard's built-in "Combine Bags" option
  - Uses modern C_Container API

---

## v1.0.13 - Class Resources Overhaul

### New Features

- **Paladin Holy Power**: Yellow/Gold combo points display above player frame
- **Windwalker Monk Chi**: Green combo points for Chi resource
- **Brewmaster Monk Stagger**: New stagger bar with color-coded severity (green/yellow/red)
- **Arcane Mage Arcane Charges**: Blue combo points for Arcane Charges
- **Evoker Essence**: Teal combo points in Evoker class color
- **All Class Resources**: Now use simple colored textures for better visibility and reliability
- **Alternate Mana Bar**: Shows for Paladin (Ret/Prot), Druid (non-Resto), Enhancement Shaman

### Bug Fixes

- Fixed class resources not showing for Paladin, Monk, Mage, and Evoker
- Fixed atlases that weren't displaying properly (replaced with colored textures)
- Added glow effects to active resource points
- Stagger bar updates properly on damage taken

---

## v1.0.12 - Whisper & Search Fixes

### Bug Fixes

- **Outgoing Whispers Now Displayed**:
  - Sent whispers now show in the Whispers window
  - Displayed as "To [Recipient]: message" with pink color for clarity
  - Both incoming and outgoing whispers are now fully tracked

- **Chat Search Improved**:
  - Search results now properly display all matching messages
  - Shows result count in title (e.g., "Search: hello (5 results)")
  - History frame stays open when viewing search results
  - Filter windows now show message count in title

---

## v1.0.11 - Chat Slider Overhaul & World Markers Fix

### New Features

- **Chat Slider Completely Rewritten**:
  - Dynamic title at top that changes based on which window is open
  - Only one window can be open at a time (clicking another closes the current)
  - **Whispers**: Shows all whisper messages with saved history
  - **Party/Raid**: Shows only /i and /p chat messages
  - **Guild**: Shows only /g guild chat messages
  - **Search Chat**: Search bar at top of chat to find messages
  - Slider never goes outside screen bounds
  - New Lock/Unlock button to move the slider anywhere

- **World Markers Fixed**:
  - Now uses SetRaidTargetCursor for proper marker placement
  - Left-click to place, Right-click to clear
  - Works like Blizzard's built-in system

- **Setup Wizard Updated**:
  - Added Raid Control Panel module description
  - Updated all module descriptions with new features
  - Updated "What's Next" section with new tips
  - Version updated to 1.0.11

---

## v1.0.10 - Ready Check & Floor Markers Fix

### Bug Fixes

- **Ready Check Icons Now Working**:
  - Checkmark (green) shows when player is ready
  - X (red) shows when player is not ready
  - Question mark shows while waiting for response
  - Icons are now larger (36x36) and on higher frame level for visibility
  - Works on both party and raid frames

- **Role Check Fixed**:
  - Updated to use C_PartyInfo.InitiateRolePoll() for modern WoW API
  - Fallback to legacy InitiateRolePoll() if needed

- **Floor Markers Now Work Like Blizzard UI**:
  - Left-click: Enters placement mode, click on ground to place marker
  - Right-click: Clears the marker
  - Uses proper "worldmarker" SecureActionButton type

- **Difficulty Dropdown Simplified**:
  - Only shows Normal, Heroic, Mythic (like Blizzard's right-click menu)
  - Sets both dungeon and raid difficulty appropriately

---

## v1.0.9 - API Fixes

### Bug Fixes

- **Fixed PlaceRaidMarker() taint error completely**:
  - Removed direct PlaceRaidMarker() API call that was still causing ADDON_ACTION_FORBIDDEN
  - Now uses only macro-based approach (/wm and /cwm commands) via SecureActionButtonTemplate
  - Shift+Click to clear markers also uses macro approach

- **Fixed ConvertToRaid nil error**:
  - Changed deprecated `ConvertToRaid()` to `C_PartyInfo.ConvertToRaid()`
  - Convert to Raid button now works properly

---

## v1.0.8 - Raid Control Panel Overhaul & Balance Druid Fix

### New Features

- **Raid Control Panel Redesign** (like Blizzard's Raid Manager):
  - Tabbed interface with "Unit" and "Floor" tabs
  - **Unit Tab**:
    - Raid target markers row (8 icons + clear)
    - Ready Check, Role Check, Pull Timer, Countdown buttons
    - World Marker, Convert to Raid, Lock Frames, Toggle Blizzard buttons
    - Difficulty dropdown (Normal/Heroic/Mythic/Mythic+)
    - Ping restriction dropdown (None/Leader/Assistants/Tanks/Healers)
    - Leave Group button
    - Leave Instance Group button
  - **Floor Tab**:
    - World floor markers (8 colored markers in 2x4 grid)
    - Clear All Markers button
    - Uses SecureActionButtonTemplate to avoid taint
  - Panel vertically draggable along left screen edge
  - Member count display (e.g., "5/5" or "20/40")
  - All text in English

- **Buff/Debuff Tooltips on Raid Frames**:
  - Mouseover buff/debuff icons to see spell tooltip
  - SpellID stored for accurate tooltip display

- **Target Highlight on Party/Raid Frames**:
  - Bright green border when unit is your current target
  - Toggleable via showTargetHighlight setting
  - Updates instantly on PLAYER_TARGET_CHANGED

- **Show All Buffs Toggle**:
  - New showAllBuffs option to display all buffs (not just important ones)
  - Works alongside showImportantBuffsOnly toggle

- **Balance Druid Mana Bar**:
  - Added alternate mana bar for druids using non-mana primary power
  - Shows below player frame when in Balance/Feral/Guardian spec
  - Displays mana percentage
  - Also works for Enhancement Shamans

### Bug Fixes

- **Fixed PlaceRaidMarker() taint error**:
  - World markers now use SecureActionButtonTemplate
  - Can place markers without causing ADDON_ACTION_FORBIDDEN

### Technical

- Added PLAYER_TARGET_CHANGED event handling for raid frames
- UpdateAllTargetHighlights() for efficient target border updates
- UpdateAlternateManaBar() called on power updates and spec changes

---

## v1.0.7 - RaidFrames Module & Warlock Soul Shards

### New Features
- **RaidFrames Module** (Cell-inspired):
  - Complete Party & Raid frame replacement
  - Control Panel on left screen edge with:
    - Ready Check button
    - Role Check button
    - Unlock/Lock frames button
    - Pull Timer with 5,4,3,2,1 countdown
    - World Marker button
    - Convert to Raid button
  - Collapsible panel with always-visible arrow
  - All WoW Interface Options implemented:
    - Incoming heals display
    - Power bar (healer only option)
    - Threat highlighting
    - Class colors
    - Pets display
    - Main Tank/Assist indicators
    - Debuff display (dispellable filter)
    - Health text modes (None/Health/Percent/Deficit/Both)
  - Important buff/cooldown tracking (70+ spells):
    - External defensives (Pain Suppression, Ironbark, etc.)
    - Raid cooldowns (Rallying Cry, Spirit Link, etc.)
    - Personal defensives (Divine Shield, Ice Block, etc.)
    - Healing HoTs
  - Absorb shield overlay
  - Range check with alpha fade
  - Ready check display on frames

- **Warlock Soul Shards Fix**:
  - Custom Soul Shards display like combo points
  - Purple colored textures for shards
  - Works with Enum.PowerType.SoulShards

### Bug Fixes
- Fixed TargetUnit taint error during combat (InCombatLockdown checks)
- Fixed CompactRaidFrameContainer taint (safe hide method)
- Fixed RegisterUnitWatch taint errors
- Deferred visibility updates to after combat

### Technical
- Uses C_UnitAuras API for WoW 11.x compatibility
- Proper SecureUnitButtonTemplate handling
- PLAYER_REGEN_ENABLED for deferred updates

---

## v1.0.6 - Chat Sidebar & Quality of Life

### New Features
- **Chat Sidebar Independent Movement**:
  - Sidebar can now be moved independently from chat frame
  - New "Stick to Chat" toggle button in sidebar
  - Position saved per character
  - Config option under Chat > Sidebar & Controls

### Changes
- Reorganized Chat config panel with new "Sidebar & Controls" section

---

## v1.0.5 - FCT Overhaul & Skins Fixes

### New Features
- **Combat Text (FCT) Complete Overhaul**:
  - Damage numbers now bound to spell icons - move together during animations
  - Icons always visible when "Attach to Nameplates" is enabled
  - Configurable area dimensions for normal mode (Width & Height)
  - Configurable area dimensions for nameplate-attached mode (Width, Height, X/Y Offset)
  - Animation Speed control (how fast text moves)
  - Animation Duration control (how long text stays visible)
  - Circular spread positioning around nameplates
  - Container-based icon+text binding for smooth animations

### Bug Fixes
- **Skins Module**:
  - Fixed duplicate scrollbar in Skins config panel
  - Fixed all skin options not working (textureStyle, healthBarStyle, shadowIntensity, etc.)
  - Skins:Initialize() now properly loads all default values
- **AFK Panel**:
  - Fixed Scale animation API (SetFromScale → SetScaleFrom/SetScaleTo)
- **Code Optimization**:
  - Removed duplicate ApplySettings functions in FCT.lua and PvP.lua
  - Added missing ApplySettings to XPBar.lua and QoL.lua
  - All modules now properly connected to Config.lua

---

## v1.0.4 - Combat Text & AFK Panel Enhancements

### New Features
- **AFK Panel Visual Overhaul**:
  - Added 120 floating particles with smooth fade animations
  - Added 40 sparkle effects with random bright flashes
  - Added 6 energy orbs floating around character model
  - Added vignette effect for cinematic look
  - Added scanning line effect across screen
  - Added shimmer animations on all gradient accent bars
  - Added pulsing glow animations on panels
  - Added rotating halo rings behind character model (theme + class color)
  - Added pulsing hint text animation

- **Combat Text Improvements**:
  - Slot-based positioning prevents text overlap (8 slots, 35px spacing)
  - Damage numbers now appear closer to target nameplates
  - New color scheme: Yellow for normal damage, Red for crits, Green for healing only
  - Option to hide Blizzard's default floating combat text
  - Option to attach damage to nameplates/targets

- **InfoBar Enhancements**:
  - Compact mode: Only labels shown on bar, data in dropdown menus
  - Labels display in theme color for better visibility
  - Improved dropdown switching: Hover over another section to switch instantly
  - Better text label abbreviations

### Bug Fixes
- Fixed InfoBar compact mode syntax error
- Fixed tooltip showing when switching between dropdowns
- Fixed combat text numbers appearing too far from targets

---

## v1.0.3 - Role Presets & InfoBar Overhaul

### New Features
- **Role Presets**: Save and load your complete UI layout for Tank, Healer, and DPS roles
  - Save button captures all current settings and frame positions
  - Load button instantly switches your entire UI to the saved layout
  - Perfect for players who switch between roles frequently
- **Unlock All / Lock All**: New buttons in Settings > General to unlock or lock all movable UI elements at once
- **InfoBar Improvements**:
  - Hover-to-switch: When a dropdown is open, hover over other sections to switch instantly
  - Lock/Unlock button on the InfoBar for easy repositioning
  - Live data updates while dropdown menus are open (1 second refresh)
  - Click anywhere outside to close dropdown menus
- **Custom Icons**: All Settings categories now have custom-designed icons
- **New Module Icons**: Added icons for CastBar, Combat Text, XP/Rep Bar, PvP, PvE, and Credits

### Bug Fixes
- Fixed dropdown content overlap where old text was still visible
- Fixed missing click handlers for Speed, Durability, Coords, and Latency sections
- Improved Chat module design and functionality
- Fixed dropdown menus not clearing properly when switching between sections

---

## v1.0.2 - UI Polish & Clean Design

### New Features
- Removed all hard borders from UI elements for a cleaner look
- Clean minimal design applied across all modules:
  - UnitFrames
  - Nameplates
  - Settings panel
  - Chat frames
- Redesigned AFK panel with modern aesthetic

### Changes
- Removed shadow/glow effects for a cleaner appearance

### Bug Fixes
- Fixed ActionBars bright line appearing at top of buttons

---

## v1.0.1 - Bags & Fixes

### New Features
- **Bags Module Improvements**:
  - Improved item level display system
  - Quality border colors for items
  - Junk icon indicator on poor quality items
  - Scale and transparency options

### Changes
- Removed empty Media placeholder folder
- Removed CC Tracker chat spam on login

### Bug Fixes
- Fixed startup messages visibility
- Simplified bag config options

---

## v1.0.0 - Initial Release

### Core Modules

#### Unit Frames
- Modern, clean design with gradient health bars
- Player, Target, Target of Target, Focus, Pet frames
- Threat percentage display
- Class-colored health bars
- Power bar with resource type colors
- Castbar integration
- Aura display with duration timers
- Movable and scalable

#### Nameplates
- Stylish enemy and friendly nameplates
- Health percentage display
- Cast bar on nameplates
- DoT tracking icons
- CC (Crowd Control) tracking
- Threat coloring
- Class colors for players
- Target highlight

#### Action Bars
- Clean button styling
- Button size customization
- Stance bar and pet bar support
- Fade out of combat option
- Hide macro text option
- Keybind text customization

#### Chat
- Modern chat frame styling
- Copy button for easy text copying
- URL detection and clickable links
- Class-colored names
- Short channel names ([R], [G], [P], etc.)
- Timestamps
- Message history
- Filter tabs (All, Whisper, Guild, Loot, Combat)
- Emote panel
- Search functionality

#### Tooltip
- Enhanced item tooltips
- Item level display
- Spec and role information
- Guild information
- Target of target
- Health and mana values

#### Minimap
- Clean, borderless design
- Zone text customization
- Clock display
- Coordinates display
- Tracking button styling

#### Bags
- All-in-one bag view
- Item level display on gear
- Quality colored borders
- Junk item indicator
- Search functionality
- Sort button

#### InfoBar
- Top screen information bar
- FPS and Latency display
- Memory usage
- Durability
- Gold
- Coordinates
- Speed
- Spec and talents
- Friends and guild online

#### XP/Reputation Bar
- Combined XP and reputation bar
- Rested XP display
- Reputation standing colors
- Mouseover information

#### CastBar
- Movable player cast bar
- Target cast bar
- Spell icon display
- Cast time text
- Interrupt highlight

#### Combat Text (FCT)
- Floating combat text
- Damage and healing numbers
- Crit animations
- Icon display
- Nameplate attachment option

#### PvP Module
- Trinket tracker
- Cooldown tracking
- Enemy frames

#### PvE Module
- Boss frames
- Dungeon utilities

#### AFK Panel
- Cinematic AFK screen
- Character model display
- Time and date
- Server information
- Animated effects

#### Skins
- Theme color selection (8 preset colors)
- Custom RGB color picker
- Blizzard frame skinning
- Consistent styling across UI

#### Quality of Life
- Auto repair
- Auto sell junk
- Fast loot
- Auto screenshot on achievements

### Settings System
- Comprehensive settings panel (/jugo or /jugoui)
- Real-time preview
- Profile system
- Character-specific options
- Role presets (Tank, Healer, DPS)

---

## v0.9.0 - Beta

### Features
- Initial beta release for testing
- Core module system implementation
- Basic settings panel
- Profile saving/loading

### Known Issues
- Some Blizzard frame conflicts
- Occasional positioning bugs after reload

---

## v0.5.0 - Alpha

### Features
- Early development version
- Basic Unit Frames implementation
- Basic Nameplates implementation
- Core addon structure

### Notes
- Not recommended for general use
- Testing and development only

---

## Installation

1. Download JugoUI
2. Extract to `World of Warcraft/_retail_/Interface/AddOns/`
3. Restart WoW or `/reload`
4. Type `/jugo` or `/jugoui` to open settings

## Commands

- `/jugo` or `/jugoui` - Open settings panel
- `/jugo unlock` - Unlock all movable frames
- `/jugo lock` - Lock all movable frames
- `/jugo reset` - Reset to default settings

## Support

Report issues at: https://github.com/JugoBetrugoTV/JugoUI

---

*JugoUI - Made with love for the WoW community*
