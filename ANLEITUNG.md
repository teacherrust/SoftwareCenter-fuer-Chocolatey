# Software-Center für Chocolatey

**Version 1.10** · © 2026 Volker Rust (mit Hilfe von KI erstellt) · MIT-Lizenz (siehe `LICENSE`)

Grafische Oberfläche im App-Store-Stil. Kollegen können damit Programme installieren, aktualisieren und entfernen, ohne die Kommandozeile zu benutzen.

## Dateien

| Datei | Zweck |
|---|---|
| `Software-Center starten.cmd` | Doppelklick startet das Programm (fragt nach Administratorrechten) |
| `Verknuepfung anlegen.cmd` | Legt „Software-Center“ auf dem Desktop und im Startmenü an |
| `SoftwareCenter.ps1` | Das eigentliche Programm |
| `programme.json` | **Deine Vorauswahl**: hier pflegst du die empfohlenen Programme |
| `LICENSE` | Lizenztext (MIT) |
| `ANLEITUNG.md`, `README.md` | Diese Anleitung und die Kurzbeschreibung (Deutsch und Englisch) |

Die beiden `.cmd`-Dateien, `SoftwareCenter.ps1` und `programme.json` müssen im selben Ordner liegen.

## Was das Programm macht

- **Empfohlen**: deine Auswahl aus `programme.json`, nach Kategorien sortiert und filterbar. Beim Start ist **nichts** angehakt. Installiert wird einzeln oder nach dem Anhaken mit „Ausgewählte installieren“. Der Knopf **„Grundausstattung auswählen“** hakt die mit `"grundausstattung": true` markierten Programme an, aber nur solche, die noch fehlen. „Alle fehlenden auswählen“ hakt alle fehlenden an. Installiert wird in beiden Fällen erst nach dem Klick auf „Ausgewählte installieren“.
- **Programme suchen**: durchsucht den Chocolatey-Katalog nach weiterer Software.
- **Installiert**: alle über Chocolatey installierten Programme, mit Filter, „Aktualisieren“ und „Entfernen“.
- **Updates**: verfügbare Updates, filterbar, einzeln oder mit „Alle aktualisieren“. „Alle aktualisieren“ nimmt genau die Programme, die gerade in der Liste stehen.
- **Systemkomponenten anzeigen** (Schalter bei „Installiert“ und „Updates“, standardmäßig **aus**): Ausgeblendet werden Windows-Updates (`KB…`), Laufzeitbibliotheken (.NET, Visual C++, WebView2), Chocolatey selbst, choco-cleaner und Hilfspakete von Metapaketen (z. B. `python315` zu „Python 3“). Neben dem Schalter steht, wie viele Einträge ausgeblendet sind.
- **Umstieg**: Programme, die früher von Hand installiert wurden, auf das Software-Center umstellen, siehe unten.
- **Details des Paketes** (grauer Info-Knopf ⓘ auf jeder Kachel und in jeder Listenzeile, außerdem im „⋯“-Menü): öffnet ein Fenster mit allen Angaben aus dem Chocolatey-Katalog:
  - Beschreibung, neueste und installierte Version, Veröffentlichungsdatum, Downloads
  - Autoren und Paketbetreuer, Freigabe, Virenscan und automatische Tests
  - Abhängigkeiten, Schlagwörter, Paketgröße und Versionshinweise
  - Links zu Projektseite, Paketseite auf chocolatey.org, Lizenz, Dokumentation, „Fehler melden“ und Quellcode. Sie öffnen sich im Standardbrowser ohne Administratorrechte.

  Installieren, Aktualisieren, Reparieren, Übernehmen und Entfernen gehen auch direkt in diesem Fenster. Steht ein Paket nicht im Katalog (z. B. aus einer eigenen Paketquelle) oder ist der Rechner offline, zeigt das Fenster die Angaben aus dem installierten Paket.
- **„⋯“ bei jedem installierten Programm**:
  - **Von Updates ausnehmen** (Schalter zum Anhaken): Das Programm wird nicht mehr aktualisiert, auch nicht automatisch. Sinnvoll z. B. für Java 8 oder eine Version, die im Unterricht gebraucht wird. Erkennbar am Schloss-Symbol und an „keine Updates“. Nochmal anklicken nimmt es wieder auf.
  - **Umsteigen auf …** bei Programmen mit Varianten (z. B. Firefox ESR ↔ Firefox aktuell).
  - **Reparieren (neu installieren)**: lädt das Programm neu herunter und schreibt alle Dateien neu, siehe unten.
  - **Details des Paketes ansehen**, **Entfernen**, **Protokoll anzeigen** und **Paket-ID kopieren**.
- **Freigabe-Prüfung**: Das Software-Center fragt für jedes Programm im Chocolatey-Katalog nach, ob das Paket von den Moderatoren **freigegeben** (approved) ist und was der Virenscan (VirusTotal) meldet. Daraus ergeben sich diese Stufen:

  | Katalog meldet | Anzeige | Automatische Updates |
  |---|---|---|
  | freigegeben, Virenscan unauffällig | keine Warnung | ja |
  | freigegeben, Virenscan „Flagged“ mit Befund „Note“ | **keine Warnung**, nur ein Satz im Tooltip: einzelne Scanner melden einen Treffer, die Moderatoren haben das bei der Freigabe geprüft (typischer Fehlalarm, z. B. bei 7-Zip, LibreOffice, FileZilla, wget) | ja |
  | „Exempted“ (von der automatischen Prüfung ausgenommen) | gelb: „Ausnahme“ | ja |
  | ernster Virenscan-Befund (mehr als „Note“) | rot: „Virenscan auffällig“ | nein |
  | noch nicht geprüft, abgelehnt, nicht im Katalog | rot: „Noch nicht geprüft“, „Abgelehnt“ usw. | nein |
  | keine Antwort (offline) | keine Warnung | ja |

  Bei Rot gehen Installieren und Aktualisieren nur nach ausdrücklicher Bestätigung. Fährt man mit der Maus über das farbige ⓘ bei der Warnung, erscheint die Erklärung. Der Status wird 3 Tage zwischengespeichert.
- **Firefox ESR oder aktuell**: Auf der Firefox-Kachel wählt der Schalter „ESR | Aktuell“ die Variante. Ist schon eine installiert, wird nach Rückfrage umgestiegen: die alte entfernen, die neue installieren. Das gilt auch, wenn eine Variante über „Ausgewählte installieren“, die Suche oder „Wiederholen“ installiert werden soll, denn beide Varianten liegen im selben Ordner. Von ESR zu „Aktuell“ bleiben Lesezeichen und Einstellungen erhalten. **Von „Aktuell“ zu ESR nicht ohne Not**: ESR ist älter und öffnet ein Profil, das schon der aktuelle Firefox benutzt hat, nicht mehr. Beim Start erscheint dann „Ältere Firefox-Version … Neues Profil erstellen“. Vorher mit einem Firefox-Konto synchronisieren oder sichern.
  - **Wenn diese Meldung schon da ist**: „Neues Profil erstellen“ **nicht** anklicken, sondern „Beenden“. Das alte Profil ist unbeschädigt. Den aktuellen Firefox in einer Admin-Konsole wieder darüber installieren: `choco install firefox --force -y`. Danach startet Firefox mit allen Lesezeichen.
- **Chocolatey und choco-cleaner** werden bei jeder Update-Prüfung mitgeprüft und ohne Rückfrage zuerst aktualisiert, auch wenn sie als Systemkomponenten ausgeblendet sind.
- **Geöffnete Programme**: Vor einem Update, einer Deinstallation oder einer Reparatur prüft das Software-Center, ob das Programm gerade läuft. Dann fragt es nach:
  - **Ja**: Programm schließen, den Vorgang ausführen und das Programm danach mit normalen Benutzerrechten wieder starten.
  - **Nein**: trotzdem fortfahren (nicht empfohlen).
  - **Abbrechen**: dieses Programm überspringen.

  Startet ein Installationsprogramm das Programm selbst (dann läuft es mit Administratorrechten), bietet das Software-Center an, es ohne Adminrechte neu zu starten. Das ist besonders bei Nextcloud wichtig.
- **Beschädigte Installationen**: Nach dem Start prüft das Software-Center alle MSI-basierten Programme (z. B. LibreOffice, Nextcloud, Java). Meldet Windows Installer fehlende Dateien, steht beim Programm „⚠ Installation beschädigt“ mit dem Knopf **„Reparieren“**, und das Software-Center fragt einmal nach, ob gleich repariert werden soll. Bei „Nein“ fragt es für diese Version nicht mehr nach. Welche Dateien fehlen, steht im Hinweis beim Darüberfahren und im Protokoll.
  - **Kein Fehlalarm bei gewollt fehlenden Dateien**: Manche Installationsprogramme löschen einen Teil ihrer eigenen Dateien absichtlich wieder, Windows Installer meldet sie aber trotzdem als fehlend. Beispiele sind der eingebaute Updater von LibreOffice (`updater.exe`, `update_service.exe`, `mar.exe`, `updater.ini`) und `tools.zip` bei Java 8. Diese bekannten Fälle zählen nicht als Schaden. Fehlen nach einer **erfolgreichen** Reparatur immer noch Dateien, kann auch eine weitere Reparatur sie nicht zurückbringen. Das Software-Center merkt sie sich dann in `C:\ProgramData\SoftwareCenter\msi-bekannt.json` und meldet sie nicht mehr. Neue Lücken in anderen Dateien werden weiter gemeldet. Wer die Liste zurücksetzen will, löscht die Datei.

### Warum LibreOffice nach einem Update manchmal nicht mehr startet

LibreOffice war während des Updates geöffnet. Der Windows-Installer darf es nicht schließen, weil es unter einem anderen Benutzerkonto läuft als die Installation mit Administratorrechten. Er verschiebt das Löschen der alten, belegten Dateien deshalb auf den nächsten Neustart. Die neue Version hält dieselben Dateien für „schon vorhanden“ und schreibt sie nicht neu. Nach dem Neustart fehlen sie dann. Bei der Analyse am 03.12.2026 fehlten z. B. `program\types.rdb`, `program\types\offapi.rdb` und die Symbolsätze, und LibreOffice stürzte in `cppu3.dll` ab. Ein erneuter Neustart hilft nicht. Ein normales `choco install --force` auch nicht, weil Windows Installer das Produkt für vollständig hält.

- **Vorbeugen**: Das Software-Center schließt geöffnete Programme vor dem Update („Ja“ wählen). Die automatischen Updates überspringen geöffnete Programme.
- **Reparieren**: Der Knopf „Reparieren“ führt `choco install <paket> --force` mit `REINSTALL=ALL REINSTALLMODE=vamus` aus. Damit schreibt Windows Installer **alle** Dateien aus dem frisch geladenen Paket neu. Einstellungen und Dokumente bleiben erhalten.
- Von Hand in einer Admin-Konsole geht dasselbe so:
  `choco install libreoffice-fresh --force -y --install-arguments="'REINSTALL=ALL REINSTALLMODE=vamus'"`
- **Aktivität**: alle Vorgänge dieser Sitzung mit Status und Laufzeit:
  - **Abbrechen**: wartende Vorgänge werden verworfen. Ein laufender Vorgang wird sofort beendet, zusammen mit dem Installationsprogramm.
  - **Wiederholen**: startet einen fehlgeschlagenen oder abgebrochenen Vorgang neu. „Fehlgeschlagene wiederholen“ startet alle auf einmal neu.
  - **Protokoll**: zeigt die Ausgabe von choco für genau dieses Programm (kopierbar).
  - Bei Fehlern steht der Grund in Klartext da, z. B. „Es läuft gerade eine andere Installation“, „Download fehlgeschlagen“ oder „Programm noch geöffnet?“.
- **Große Kacheln, kleine Kacheln oder Liste**: Oben rechts lässt sich die Ansicht umschalten. Die kleinen Kacheln zeigen Name, Version und Symbolknöpfe (die Erklärung erscheint beim Darüberfahren). Die Wahl wird gespeichert.
- **Aufräumen**: Nach jedem Durchlauf mit mindestens einem erfolgreichen Vorgang läuft automatisch **choco-cleaner**. Fehlt choco-cleaner, wird es vorher installiert.
- Fehlt Chocolatey ganz, bietet das Programm beim Start die Installation an.
- **Protokoll** (unten links): zeigt die Ausgaben von choco live an. Die Logdatei liegt unter `C:\ProgramData\SoftwareCenter\SoftwareCenter.log`.
- **Einstellungen** (unten links): automatische Updates, Installation auf diesem Computer, Sprache und Anzeige, siehe unten.
- **Info** (unten links): Version, Copyright und Lizenz, Chocolatey-Version und Speicherorte.
- **Tastatur**: `F5` prüft installierte Programme und Updates neu, `Strg+F` springt in Suche bzw. Filter.

### Konsole (für Profis)

Der Reiter **Konsole** in der Seitenleiste zeigt, was das Software-Center an Chocolatey schickt, und lässt es vor dem Start ändern.

- **Als Nächstes** listet die choco-Befehle für alle angehakten Programme und für die Vorgänge in der Warteschlange, z. B. `choco install "gimp" -y`.
  - **Häkchen** = wird ausgeführt. Bei angehakten Programmen ist es dasselbe Häkchen wie auf der Kachel. Bei wartenden Vorgängen wird ein abgewählter Befehl übersprungen.
  - **Befehl ändern**: einfach ins Feld schreiben, z. B. eine bestimmte Version (`--version=2.10.0`), `--ignore-checksums` oder zusätzliche `--params`. Geänderte Befehle sind gelb hinterlegt. Ein Befehl muss mit `choco` beginnen, sonst wird das Feld rot und er läuft nicht. Der geänderte Befehl gilt, egal ob danach „Ausführen“ in der Konsole oder „Ausgewählte installieren“ geklickt wird. Im Protokoll steht dann „Befehl wurde in der Konsole geändert“.
  - **Vor dem Start hier anhalten** (Schalter): Eingeschaltet startet kein Vorgang mehr von selbst. Installieren, Aktualisieren, Entfernen, Reparieren und auch das automatische Chocolatey-Update landen zuerst hier („Wartet auf ‚Ausführen‘ in der Konsole“) und laufen erst nach **„Ausführen“**. Die Zahl am Reiter zeigt, wie viele warten. Die Einstellung wird gespeichert.
  - **Änderungen zurücksetzen** stellt die Vorschläge des Software-Centers wieder her. **Alle verwerfen** entfernt wartende Vorgänge und wählt angehakte Programme ab.
- **PowerShell darunter**: zeigt dieselbe Ausgabe wie das Protokoll und führt eigene Befehle aus, z. B. `choco list`, `choco info vlc`, `choco pin list` oder `Get-Service *update*`.
  - Die Befehle laufen **mit Administratorrechten** und werden in der Logdatei protokolliert.
  - Enter führt aus, Pfeil hoch/runter holt frühere Befehle zurück, `cls` leert die Ausgabe, „Abbrechen“ beendet einen laufenden Befehl.
  - Rückfragen lassen sich nicht beantworten. Deshalb wird bei `choco install`, `upgrade` und `uninstall` automatisch `-y` ergänzt.
  - Solange das Software-Center selbst arbeitet, sind eigene Befehle gesperrt, damit sich zwei choco-Aufrufe nicht in die Quere kommen. Umgekehrt warten Vorgänge, bis ein eigener Befehl fertig ist. Danach werden die Listen „Installiert“ und „Updates“ neu eingelesen.

### Umstieg: von Hand installierte Programme übernehmen

Viele Rechner wurden bisher „von Hand“ gepflegt: Firefox, VLC, 7-Zip und andere wurden einzeln heruntergeladen und installiert. Damit auch diese Programme künftig Updates bekommen, gibt es den **Umstieg**. Für die Kollegen ist er ein Klick:

1. Beim ersten Start sucht das Software-Center in „Apps & Features“ nach bekannten Programmen, die nicht über Chocolatey installiert sind. Gefunden werden die empfohlenen Programme und rund 60 verbreitete Programme.
2. Findet es welche, fragt es einmal: **„Jetzt übernehmen?“**. Mit **Ja** werden alle auf einmal übernommen.
3. Danach (und jederzeit wieder) stehen sie unter **Umstieg**. Dort gibt es „Alle übernehmen“, einzeln „Übernehmen“ und „Neu prüfen“. In „Empfohlen“ steht bei solchen Programmen „Übernehmen“ statt „Installieren“.

Was beim Übernehmen passiert:

| Gefundene Version | Vorgehen |
|---|---|
| älter als im Katalog | Chocolatey installiert die aktuelle Version darüber. Das Programm wird also gleichzeitig aktualisiert. |
| gleich | Chocolatey installiert dieselbe Version darüber. Nichts ändert sich, aber Chocolatey verwaltet es ab jetzt. |
| neuer als im Katalog | Nur übernehmen, nichts installieren (`--skip-automation-scripts`). Das nächste Paket-Update aktualisiert es dann normal. Ist für das Programm eine Herstellerversion eingerichtet (siehe unten) und entspricht die gefundene Version genau dem Release des Herstellers, wird sie als Herstellerversion übernommen. Dann zeigt das Software-Center die richtige Version, und „Entfernen“ deinstalliert genau das gefundene Programm. |
| nur für einen Benutzer installiert | Erscheint mit Hinweis, wird bei „Alle übernehmen“ ausgelassen. Einzeln übernommen, wird es für alle Benutzer installiert. Die Benutzer-Version am besten vorher selbst deinstallieren. |

Einstellungen, Lesezeichen und Daten bleiben dabei erhalten. Die Installer schreiben über die vorhandene Installation. Ist ein Programm geöffnet, fragt das Software-Center wie bei Updates nach, ob es geschlossen werden soll. Programme aus dem Microsoft Store und unbekannte Programme bleiben unverändert.

Eigene Programme erkennt das Software-Center über `"erkennung"` in `programme.json` (siehe unten).

Wird für ein Programm die Herstellerversion angeboten (nächster Abschnitt), vergleicht der Umstieg mit ihr statt mit der Version im Katalog.

### Herstellerversion: wenn ein Chocolatey-Paket nicht mehr gepflegt wird

Chocolatey-Pakete werden von Freiwilligen gepflegt. Meist erscheint eine neue Version wenige Tage nach dem Hersteller. Manchmal bleibt ein Paket aber dauerhaft stehen, etwa weil der Betreuer aufgehört hat. Für solche Programme kann das Software-Center die Version direkt vom Hersteller installieren. Das wird in `programme.json` je Programm eingeschaltet (`"hersteller"`, siehe unten). Es geht für Programme, die ihre Windows-Installer als Release auf GitHub veröffentlichen, z. B. FreeCAD.

So läuft es:

1. Beim Start schaut das Software-Center höchstens einmal am Tag nach dem neuesten Release des Herstellers. Vorabversionen zählen nicht.
2. Angeboten wird die Herstellerversion erst, wenn sie neuer ist als das Paket im Chocolatey-Katalog **und** schon länger als die Wartezeit erschienen ist (Standard: 14 Tage). Hängt das Paket nur ein paar Tage hinterher, ändert sich nichts. Ist das Paket gar nicht (mehr) im Katalog, gibt es keine Wartezeit.
3. Dann steht beim Programm „Version 26.3 · vom Hersteller“, unter „Updates“ entsprechend „1.1.4.1 → 26.3 · vom Hersteller“. Installieren, Aktualisieren und Übernehmen gehen wie gewohnt mit einem Klick. Der Tooltip erklärt, warum die Herstellerversion kommt.
4. Das Protokoll nennt jede neu gefundene Herstellerversion und das Datum, ab dem sie angeboten wird, falls das Paket bis dahin nicht nachzieht.

Was dabei passiert:

- Das Software-Center erzeugt ein kleines Chocolatey-Paket mit **derselben Paket-ID** und der Version des Herstellers (z. B. `freecad 26.3`). Es enthält nur ein Installationsskript. Das lädt die Datei des Herstellers von GitHub und prüft sie mit der SHA256-Prüfsumme, die GitHub zu der Datei angibt. Gibt es keine Prüfsumme, wird die Herstellerversion nicht angeboten.
- Chocolatey verwaltet das Programm damit weiter. Es steht unter „Installiert“ und lässt sich wie jedes andere entfernen und reparieren.
- Zieht das Paket im Katalog nach, kommen die Updates wieder von dort. Umstellen muss man nichts.
- Die automatischen Updates installieren keine Herstellerversionen, lassen eine installierte aber in Ruhe (das Paket im Katalog ist ja älter). Kommt beim Hersteller eine weitere Version, erscheint sie nach derselben Wartezeit unter „Updates“.
- Das „⋯“-Menü des Programms hat dazu den Eintrag „Release beim Hersteller ansehen“.
- Das erzeugte Paket liegt nur während der Sitzung im TEMP-Ordner und wird beim Beenden gelöscht. Chocolatey behält seine eigene Kopie.
- Das zuletzt gefundene Release steht in `C:\ProgramData\SoftwareCenter\hersteller.json`. Wer die Datei löscht, lässt beim nächsten Start neu nachsehen.
- GitHub beantwortet ohne Anmeldung 60 Abfragen pro Stunde je Internetanschluss, also für die ganze Schule. Weil jeder Rechner höchstens einmal am Tag je Programm fragt, reicht das in der Regel. Ist das Limit erreicht, steht ein Hinweis im Protokoll und das Software-Center fragt beim nächsten Start wieder.

### Automatische Updates

Unter **Einstellungen → Automatische Updates** lässt sich einstellen, dass alle Programme regelmäßig im Hintergrund aktualisiert werden: täglich oder wöchentlich zu einer festen Uhrzeit, auch wenn niemand angemeldet ist. Nach „Übernehmen“ legt das Software-Center in der Windows-Aufgabenplanung die Aufgabe `\Software-Center\Automatische Updates` an. Sie läuft als SYSTEM.

- **Geöffnete Programme** werden übersprungen und beim nächsten Mal aktualisiert. Systemkomponenten werden immer mit aktualisiert, von Updates ausgenommene Programme nie.
- **Chocolatey und choco-cleaner** werden zuerst und für sich aktualisiert.
- **Nicht freigegebene Pakete** (siehe Freigabe-Prüfung) werden übersprungen und im Ergebnis aufgeführt.
- **Beschädigte Installationen** (siehe oben) werden dabei automatisch repariert, sofern das Programm nicht geöffnet ist.
- **Verpasste Termine nachholen**: War der Rechner zur geplanten Zeit aus, laufen die Updates, sobald er wieder an ist (empfohlen für Schulrechner).
- **Auch im Akkubetrieb**: standardmäßig aus, damit Laptops nicht im Unterricht leer laufen.
- **Jetzt ausführen** startet die Updates sofort. Unter dem Knopf steht das Ergebnis des letzten Laufs: was aktualisiert, übersprungen oder fehlgeschlagen ist.
- Laufen gerade automatische Updates, warten Aufträge im Software-Center, bis sie fertig sind. Umgekehrt wartet die automatische Aktualisierung, solange ein choco-Vorgang läuft.
- Das Skript liegt unter `C:\Program Files\SoftwareCenter\AutoUpdate.ps1`. Dort können es nur Administratoren ändern. Das Software-Center hält es automatisch auf dem neuesten Stand.
- Ergebnisse stehen in der Logdatei (`[Auto-Update]`) und in `C:\ProgramData\SoftwareCenter\autoupdate-status.json`.

### Auf diesem Computer installieren

Unter **Einstellungen → Software-Center auf diesem Computer** kopiert der Knopf **„Auf diesem Computer installieren“** das Software-Center nach `C:\Program Files\SoftwareCenter`. Danach gilt:

- „Software-Center“ steht für alle Benutzer im Startmenü und auf dem Desktop. Die Verknüpfungen starten es mit Administratorrechten.
- Es erscheint unter **Windows-Einstellungen → Apps → Installierte Apps** und lässt sich dort deinstallieren.
- Kopiert werden `SoftwareCenter.ps1`, `programme.json`, `LICENSE`, `ANLEITUNG.md` und `README.md`. Liegt dort schon eine andere `programme.json`, fragt das Software-Center, ob sie ersetzt werden soll (die alte wird als `programme.json.bak` gesichert) oder bleibt.
- Verknüpfungen aus `Verknuepfung anlegen.cmd`, die auf eine andere Kopie zeigen, werden entfernt. So steht „Software-Center“ nicht doppelt im Startmenü.
- Einstellungen und automatische Updates bleiben, wie sie sind. Zum Schluss bietet das Software-Center an, gleich die installierte Version zu starten.
- **Neue Version einspielen**: geht ab Version 1.9 von selbst, siehe „Neue Version des Software-Centers“. Von Hand: die neue Kopie (z. B. aus dem heruntergeladenen ZIP) starten und **„Installierte Version aktualisieren“** klicken.
- **Deinstallieren** (in den Einstellungen oder unter Apps) entfernt die Programmdateien, die Verknüpfungen und den Eintrag unter Apps. Programme, die mit Chocolatey installiert wurden, bleiben. Sind automatische Updates eingerichtet, fragt das Software-Center, ob sie mit entfernt werden sollen. Bei „Nein“ laufen sie weiter, auch ohne Software-Center.

Wer den Ordner zentral auf einem Netzlaufwerk ablegt (siehe „Verteilen“), braucht die Installation nicht.

### Neue Version des Software-Centers

Beim Start schaut das Software-Center höchstens einmal am Tag auf GitHub nach, ob es eine neue Version gibt. Maßgeblich ist das neueste **Release** auf der Projektseite, nicht jede einzelne Änderung im Code. Die Prüfung läuft im Hintergrund und hält nichts auf. Ohne Internet passiert einfach nichts.

- Gibt es eine neue Version, fragt das Software-Center einmal nach, ob es sie jetzt übernehmen soll. Es fragt erst, wenn gerade nichts installiert oder aktualisiert wird. Bei „Nein“ fragt es für diese Version nicht noch einmal.
- Danach zeigt die Statuszeile unten den Knopf **„Version … verfügbar“**. Unter **Einstellungen → Software-Center auf diesem Computer** stehen die Knöpfe **„Was ist neu?“** (öffnet die Release-Seite), **„Nach neuer Version suchen“** (prüft sofort) und **„Jetzt aktualisieren“**.
- Beim Aktualisieren lädt das Software-Center das Release herunter, prüft es (Skript fehlerfrei lesbar, Versionsnummer passt, `programme.json` gültig) und spielt es in `C:\Program Files\SoftwareCenter` ein. Danach startet es neu. Einstellungen und automatische Updates bleiben, wie sie sind.
- **`programme.json`**: Wurde die Vorauswahl nicht verändert, wird sie durch die neue ersetzt (die alte wird als `programme.json.bak` gesichert). Wurde sie angepasst, bleibt sie, wie sie ist. Die neue Vorauswahl liegt dann als `programme.json.neu` daneben und kann von Hand übernommen werden.
- Aktualisiert wird immer die **installierte** Version (siehe oben). Ist das Software-Center auf dem Computer nicht installiert (z. B. Ordner auf einem Netzlaufwerk), bietet es stattdessen an, die Download-Seite zu öffnen.
- Wann zuletzt geprüft wurde und für welche Version schon gefragt wurde, steht in `C:\ProgramData\SoftwareCenter\selbstupdate.json`. Wer die Datei löscht, bekommt beim nächsten Start wieder die Frage.
- Version 1.8 und älter kennen das noch nicht. Dort einmal von Hand auf 1.9 aktualisieren (siehe oben), danach geht es von selbst.

**Für die Betreuung des Projekts:** Eine neue Version erreicht die Rechner erst, wenn es dazu ein Release gibt. Dafür in `SoftwareCenter.ps1` `$AppVersion` erhöhen, Änderungen hochladen und auf GitHub ein Release mit dem Tag `v` + Versionsnummer anlegen (z. B. `v1.9`). Tag und `$AppVersion` müssen genau übereinstimmen, sonst lehnt das Software-Center den Download ab. Jede Version braucht ihr eigenes Release, denn daran erkennt das Software-Center, ob `programme.json` auf einem Rechner verändert wurde.

### Sprache · Language

Unter **Einstellungen → Anzeige → Sprache · Language** lässt sich die Oberfläche auf **Englisch** umstellen. Standard ist Deutsch. Das Software-Center startet dafür neu. Die Wahl gilt für das jeweilige Benutzerkonto.

- Umgestellt werden die ganze Oberfläche, alle Meldungen, das Protokoll und das Protokoll der automatischen Updates. Die automatischen Updates schreiben in der Sprache, in der das Software-Center zuletzt geöffnet war.
- Die Knöpfe der Windows-Meldungsfenster („Ja“, „Nein“) kommen von Windows und folgen der Windows-Sprache.
- Für einen Start in einer bestimmten Sprache: `SoftwareCenter.ps1 -Language en` bzw. `-Language de`.
- Texte aus `programme.json` bekommen ihr englisches Gegenstück mit der Endung `_en`, siehe unten.

### Wenn ein Vorgang lange dauert

In der Statuszeile und bei jedem Programm steht die Laufzeit. Kommt 5 Minuten lang keine Rückmeldung von choco, erscheint ein gelber Hinweis. Große Programme (z. B. LibreOffice) brauchen manchmal so lange. Manchmal wartet das Installationsprogramm aber auch, etwa weil das Programm noch geöffnet ist. Dann das Programm schließen oder über „Abbrechen“ (Statuszeile oder Aktivität) beenden und später „Wiederholen“.

## Vorauswahl bearbeiten (`programme.json`)

Ein Eintrag sieht so aus:

```json
{ "id": "FirefoxESR", "name": "Firefox ESR", "kategorie": "Internet & Kommunikation",
  "beschreibung": "Webbrowser von Mozilla (Langzeitversion).", "grundausstattung": true,
  "parameter": "/NoAutoUpdate" }
```

- `id`: der Chocolatey-Paketname (wie bei `choco install <id>`)
- `name`, `beschreibung`, `kategorie`: was die Kollegen sehen. Kategorien erscheinen in der Reihenfolge der Datei.
- `grundausstattung`: gehört zur Grundausstattung (`true` / `false`). Wird nur über den Knopf „Grundausstattung auswählen“ angehakt, nie automatisch. Der frühere Name `vorausgewaehlt` wird weiter verstanden.
- `parameter` *(optional)*: Paket-Parameter, entspricht `--params`
- `installArgumente` *(optional)*: entspricht `--install-arguments`
- `keineUpdates` *(optional)*: `true` = nach der Installation automatisch von Updates ausnehmen (z. B. für Prüfungssoftware in fester Version)
- `erkennung` *(optional)*: regulärer Ausdruck für den Namen in „Apps & Features“, mit dem der Umstieg ein von Hand installiertes Programm erkennt, z. B. `"^GeoGebra Classic"`
- `hersteller` *(optional)*: Herstellerversion, falls das Chocolatey-Paket nicht mehr gepflegt wird (siehe „Herstellerversion“ oben). Beispiel FreeCAD:

  ```json
  "hersteller": { "github": "FreeCAD/FreeCAD", "datei": "FreeCAD_*-Windows-x86_64*-installer.exe", "installArgumente": "/S", "wartezeit": 14 }
  ```
  - `github`: das Projekt auf GitHub als `Besitzer/Projekt`. Die ganze Adresse geht auch, z. B. `https://github.com/FreeCAD/FreeCAD`.
  - `datei`: Muster für den Dateinamen im Release. `*` steht für beliebige Zeichen. Das Muster muss auf `.exe` oder `.msi` enden. Die erste passende Datei zählt. Am besten so allgemein, dass es auch zu künftigen Releases passt, und so genau, dass keine andere Datei passt (z. B. die ARM-Version).
  - `installArgumente`: Parameter für die Installation ohne Rückfragen. Bei `.exe` Pflicht, meist `/S` (NSIS-Installer) oder `/VERYSILENT /NORESTART` (Inno Setup). Bei `.msi` ist `/qn /norestart` voreingestellt.
  - `wartezeit` *(optional)*: Tage nach dem Erscheinen beim Hersteller, ab denen die Herstellerversion angeboten wird, wenn das Paket nicht nachgezogen hat. Standard: 14.

  Ist eine Angabe falsch, steht beim Start ein Hinweis im Protokoll, und das Programm bleibt beim Paket aus dem Katalog.
- `varianten` *(optional)*: mehrere Pakete auf einer Kachel mit Umschalter, so wie bei Firefox:

  ```json
  { "id": "FirefoxESR", "name": "Firefox", "kategorie": "Internet & Kommunikation", "grundausstattung": true, "parameter": "/NoAutoUpdate",
    "varianten": [
      { "id": "FirefoxESR", "bezeichnung": "ESR", "name": "Firefox ESR", "beschreibung": "…", "hinweis": "Text beim Umstieg auf diese Variante" },
      { "id": "Firefox", "bezeichnung": "Aktuell", "name": "Firefox", "beschreibung": "…" } ] }
  ```
  Angaben in einer Variante (`name`, `beschreibung`, `parameter` …) haben Vorrang vor denen des Eintrags. Angezeigt wird die installierte Variante, sonst die zuletzt gewählte bzw. die erste.
- `geschuetzt` (oben in der Datei): Pakete ohne „Entfernen“-Knopf
- `systemkomponenten` (oben in der Datei, optional): weitere Pakete, die als Systemkomponente gelten und ausgeblendet werden, z. B. `[ "wget", "nodejs.*" ]`. Der Platzhalter `*` ist erlaubt. Empfohlene Programme werden nie ausgeblendet.
- **Englische Texte** *(optional)*: Für die englische Oberfläche gibt es zu jeder Angabe ein Gegenstück mit der Endung `_en`:
  - bei Programmen `name_en`, `beschreibung_en` und `kategorie_en`
  - bei Varianten `bezeichnung_en`, `beschreibung_en` und `hinweis_en`
  - oben in der Datei `titel_en` und `untertitel_en`

  Fehlt `beschreibung_en`, zeigt die englische Oberfläche die Beschreibung aus dem Chocolatey-Katalog. Die üblichen Kategorien („Internet & Kommunikation“ usw.) übersetzt das Software-Center selbst. Sonst gilt der deutsche Text.

  ```json
  { "id": "vlc", "name": "VLC Media Player", "kategorie": "Grafik, Audio & Video",
    "beschreibung": "Spielt nahezu alle Video- und Audioformate ab.",
    "beschreibung_en": "Plays almost every video and audio format." }
  ```

Die Datei als UTF-8 speichern (z. B. mit Notepad++). Bei einem Tippfehler im JSON zeigt das Software-Center beim Start einen Hinweis.

## Verteilen

Es gibt zwei Wege:

- **Auf jedem Rechner installieren**: Den Ordner auf den Rechner kopieren, das Software-Center starten und unter Einstellungen **„Auf diesem Computer installieren“** klicken (siehe oben). Der heruntergeladene Ordner kann danach gelöscht werden.
- **Zentral auf einem Netzlaufwerk**: Den Ordner auf ein Netzlaufwerk legen (UNC-Pfad wie `\\server\freigabe\...`) und auf jedem Rechner einmal `Verknuepfung anlegen.cmd` ausführen. Änderungen an `programme.json` wirken dann sofort bei allen Kollegen.

## Hinweise

- Voraussetzung: Windows 10/11 mit Windows PowerShell 5.1 (ist vorinstalliert). Es muss nichts zusätzlich installiert werden.
- `SoftwareCenter.ps1` muss als **UTF-8 mit BOM** gespeichert bleiben, sonst zeigt Windows PowerShell die Umlaute falsch an.
- Namen, Beschreibungen, neueste Version und Freigabestatus kommen aus dem Chocolatey-Katalog und werden 3 Tage unter `C:\ProgramData\SoftwareCenter\paketinfo.json` zwischengespeichert.
- Die persönlichen Einstellungen (Sprache, Ansicht, Systemkomponenten anzeigen, gewählte Varianten, Umstieg schon angeboten, Konsole „Vor dem Start hier anhalten“) liegen unter `%LOCALAPPDATA%\SoftwareCenter\einstellungen.json`.
- Geöffnete Programme werden über ihren Programmordner und den Produktnamen der `.exe` erkannt. Bei sehr exotischen Installationen kann die Erkennung ein Programm übersehen. Dann greift wie bisher der Stillstands-Hinweis mit „Abbrechen“.
- Zur Fehlersuche lässt sich das Programm mit sichtbarer Konsole starten:
  `powershell -ExecutionPolicy Bypass -File SoftwareCenter.ps1 -ShowConsole`

## Lizenz

MIT-Lizenz, © 2026 Volker Rust (mit Hilfe von KI erstellt). Das Software-Center darf frei benutzt, kopiert, verändert und weitergegeben werden, auch an andere Schulen. Der Copyright-Hinweis und der Lizenztext (Datei `LICENSE`) müssen dabei erhalten bleiben. Es gibt keine Gewährleistung.

## Änderungen

### 1.10
- **Herstellerversion**: Wird ein Chocolatey-Paket nicht mehr gepflegt, installiert das Software-Center die Version direkt vom Hersteller (Release auf GitHub, mit Prüfsumme) als Paket mit derselben ID. So bleibt das Programm in Chocolatey, und zieht das Paket nach, geht es dort weiter. Angeboten wird sie erst nach einer Wartezeit (Standard: 14 Tage). Einzuschalten je Programm mit `"hersteller"` in `programme.json`.
- **FreeCAD** in der Vorauswahl (Unterricht & Naturwissenschaft), mit Herstellerversion. Der Umstieg erkennt von Hand installiertes FreeCAD.
- Die automatische Reparatur installiert immer genau die installierte Version neu.

### 1.9
- **Neue Version des Software-Centers**: Beim Start wird höchstens einmal am Tag auf GitHub nach einem neuen Release gesucht. Das Software-Center fragt dann einmal, ob es die neue Version übernehmen soll, und zeigt einen Hinweis in der Statuszeile. In den Einstellungen gibt es dazu „Was ist neu?“, „Nach neuer Version suchen“ und „Jetzt aktualisieren“.
- Eine angepasste `programme.json` bleibt beim Aktualisieren erhalten. Die neue Vorauswahl liegt dann als `programme.json.neu` daneben.

### 1.8
- **Englische Oberfläche**: Unter Einstellungen → „Sprache · Language“ lässt sich auf Englisch umstellen (Standard: Deutsch). Das gilt für Oberfläche, Meldungen, Protokoll und automatische Updates. Englische Texte in `programme.json` stehen in Feldern mit der Endung `_en`. Neuer Startparameter `-Language de|en`.
- **Auf diesem Computer installieren**: kopiert das Software-Center nach `C:\Program Files\SoftwareCenter` und legt es für alle Benutzer im Startmenü und auf dem Desktop an. Es erscheint unter Windows-Einstellungen → Apps und lässt sich dort oder in den Einstellungen wieder deinstallieren.
- **Details des Paketes ansehen**: Info-Knopf auf jeder Kachel und im „⋯“-Menü. Zeigt alle Angaben aus dem Chocolatey-Katalog mit Links, Versionshinweisen und den passenden Aktionsknöpfen.
- **VeraCrypt** neu in der Vorauswahl (Büro & Werkzeuge).
- Neue Projektseite auf GitHub: https://github.com/teacherrust/SoftwareCenter-fuer-Chocolatey

### 1.7
- **Neuer Reiter „Konsole“ (für Profis)**: zeigt die choco-Befehle, die als Nächstes laufen – für angehakte Programme und wartende Vorgänge. Sie lassen sich vor dem Start ändern oder per Häkchen abwählen. Mit „Vor dem Start hier anhalten“ startet nichts, bevor „Ausführen“ geklickt wird. Darunter eine PowerShell-Konsole (Administrator) für eigene Befehle, mit Verlauf, Abbrechen und Protokollierung.

### 1.6
- **Behoben: „Installation beschädigt“ nach erfolgreicher Reparatur von LibreOffice.** Das LibreOffice-Setup löscht die Dateien seines eingebauten Updaters bei jeder Installation und Reparatur selbst wieder. Windows Installer meldet sie trotzdem als fehlend. Die Prüfung schaut jetzt auf die einzelnen fehlenden Dateien. Bekannte, gewollt fehlende Dateien (LibreOffice-Updater, `tools.zip` bei Java 8, .NET-Assemblies ohne Dateipfad) zählen nicht mehr als Schaden. Was nach einer erfolgreichen Reparatur weiterhin fehlt, merkt sich das Software-Center. Das gilt auch für die automatischen Updates, die so nicht bei jedem Lauf erneut reparieren.
- Die Warnung nennt die fehlenden Dateien (Hinweis beim Darüberfahren und Protokoll).
- Info zeigt Copyright und **MIT-Lizenz** statt „Autor“. Neue Datei `LICENSE`.

### 1.5
- **Behoben: Firefox ESR konnte über den aktuellen Firefox installiert werden.** Dann öffnet Firefox das Profil nicht mehr („Ältere Firefox-Version“). Die Installation einer Variante läuft jetzt immer über den Umstieg mit Rückfrage, auch über „Ausgewählte installieren“, die Suche und „Wiederholen“. Solange die Suche nach selbst installierten Programmen noch läuft, wird um ein paar Sekunden Geduld gebeten. Anlass war eine ältere Kopie des Software-Centers (vor 1.4), die „vorausgewählte“ Programme noch automatisch anhakte.
- **Warnung bei unvollständiger Deinstallation**: Meldet Chocolatey „already uninstalled by other means“, steht beim Programm „Nur aus Chocolatey entfernt“ und am Ende erscheint ein Hinweis. Bisher hieß das „erfolgreich“, obwohl das Programm noch installiert war (z. B. beim Paket FirefoxESR 153.8).
- Die Rückfrage beim Umstieg auf eine Variante mit Hinweis (Firefox ESR) erscheint als Warnung. Der Hinweistext in `programme.json` beschreibt das Verhalten von Firefox jetzt richtig.

### 1.4
- **Kleine Kacheln** als dritte Ansicht neben großen Kacheln und Liste.
- **Freigabe-Prüfung**: Nicht freigegebene Pakete bekommen eine farbige Warnung mit Erklärung (ⓘ), verlangen eine Bestätigung und werden von den automatischen Updates übersprungen.
- **Von Updates ausnehmen** als Schalter im „⋯“-Menü (ersetzt „Anheften“), mit Schloss-Symbol auf der Kachel und der neuen Vorgabe `keineUpdates` in `programme.json`.
- **Firefox ESR / aktuell** per Umschalter auf der Kachel, allgemein als `varianten` in `programme.json`.
- **Umstieg** für von Hand installierte Programme, mit Ansicht „Umstieg“ und einmaligem Angebot beim Start.
- **Chocolatey und choco-cleaner** werden immer und ohne Rückfrage zuerst aktualisiert.
- Behoben: Bei der Prüfung auf geöffnete Programme wurde der Windows-Editor fälschlich als „Notepad++“ erkannt.
- Virenscan abgestuft: Geprüfte Fehlalarme freigegebener Pakete (Befund „Note“) erzeugen keine rote Warnung mehr und blockieren keine automatischen Updates.
- Keine automatische Vorauswahl mehr in „Empfohlen“. Neu ist der Knopf „Grundausstattung auswählen“, der Schlüssel in `programme.json` heißt jetzt `grundausstattung`.

### 1.3
- **Behoben: LibreOffice startet nach einem Update nicht mehr.** Ursache und Abhilfe stehen oben unter „Warum LibreOffice nach einem Update manchmal nicht mehr startet“.
- Beschädigte MSI-Installationen werden erkannt (Windows Installer meldet fehlende Dateien) und mit **„Reparieren“** vollständig neu geschrieben. Auch das „⋯“-Menü repariert jetzt so.
- Automatische Updates reparieren beschädigte Programme selbstständig.
- Der Hinweis bei geöffneten Programmen erklärt jetzt, warum Schließen wichtig ist.

### 1.2
- Schalter **Systemkomponenten anzeigen** (Standard: aus). „Installiert“ und „Updates“ zeigen damit nur Programme für Benutzer. Weitere Muster lassen sich über `systemkomponenten` in `programme.json` festlegen.
- **Filter** jetzt auch in „Empfohlen“ und „Updates“.
- **Anheften** und **Neu installieren** über das „⋯“-Menü.
- **Geöffnete Programme** werden vor Update oder Deinstallation erkannt, auf Wunsch geschlossen und danach ohne Adminrechte wieder gestartet. Programme, die ein Installer mit Adminrechten gestartet hat, lassen sich normal neu starten.
- **Automatische Updates** über die Aufgabenplanung, mit eigener Ansicht „Einstellungen“.

### 1.1
- **Behoben: Updates blieben hängen** (z. B. Nextcloud). Startet ein Installationsprogramm nach dem Update das Programm neu, hielt dieses die Ausgabe offen. Das Software-Center wartete dann, bis das Programm beendet wurde. Jetzt zählt das Ende von choco selbst.
- Neue Ansicht **Aktivität** mit Abbrechen (auch laufender Vorgänge), Wiederholen, Laufzeit und Protokoll je Programm.
- Hinweis bei längerem Stillstand, Fehlergründe in Klartext.
- **Listenansicht** als Alternative zu den Kacheln.
- Fortschritt in der Taskleiste, Info-Dialog mit Version und Autor, Tastenkürzel F5 und Strg+F.
- Behoben: Die Updates-Liste blieb manchmal leer, wenn die Update-Prüfung schneller fertig war als die Liste der installierten Programme.
- Abfragen und Aufräumen haben jetzt ein Zeitlimit, damit nichts endlos hängen kann.
- Beim Schließen während eines Vorgangs wird dieser sauber abgebrochen.

### 1.0
- Erste Version: Empfohlen, Suche, Installiert, Updates, Protokoll, automatisches Aufräumen mit choco-cleaner.
