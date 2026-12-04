# Software-Center für Chocolatey

Eine grafische Oberfläche im App-Store-Stil für den Windows-Paketmanager [Chocolatey](https://chocolatey.org), gemacht für Schulrechner. Lehrkräfte können damit Programme installieren, aktualisieren, reparieren und entfernen, ohne die Kommandozeile zu benutzen. Die Netzwerkbetreuung legt in `programme.json` fest, welche Programme empfohlen werden.

- Empfohlene Programme nach Kategorien, mit Knopf „Grundausstattung auswählen“
- Suche im Chocolatey-Katalog, mit Anzeige des Freigabe- und Virenscan-Status
- Updates einzeln oder gesammelt, auf Wunsch automatisch als geplante Aufgabe
- Erkennt geöffnete Programme vor einem Update und prüft MSI-Programme (z. B. LibreOffice) auf Beschädigung, mit „Reparieren“
- Übernahme von Hand installierter Programme in Chocolatey („Umstieg“)
- Reiter „Konsole“ für Profis: die nächsten choco-Befehle ansehen und ändern, eigene Befehle ausführen

## Voraussetzungen

Windows 10 oder 11 mit Windows PowerShell 5.1 (ist vorinstalliert) und Administratorrechte. Fehlt Chocolatey, bietet das Software-Center die Installation an.

## Loslegen

1. Den Ordner herunterladen (auf GitHub: „Code“ → „Download ZIP“). Vor dem Entpacken in den Eigenschaften der ZIP-Datei „Zulassen“ anhaken, sonst fragt Windows bei jedem Start nach.
2. `Software-Center starten.cmd` doppelklicken.
3. Optional `Verknuepfung anlegen.cmd` ausführen. Das legt „Software-Center“ auf dem Desktop und im Startmenü an.

Alles Weitere, auch wie man die Vorauswahl in `programme.json` pflegt, steht in der **[ANLEITUNG.md](ANLEITUNG.md)**.

## Hinweise

- Das Software-Center ist ein privates Schulprojekt und **kein Produkt von Chocolatey Software, Inc.** „Chocolatey“ ist eine Marke von Chocolatey Software, Inc. Für die Pakete im Chocolatey-Katalog sind deren Betreuer verantwortlich.
- `SoftwareCenter.ps1` muss als UTF-8 mit BOM und mit Windows-Zeilenenden (CRLF) gespeichert bleiben. Die Datei `.gitattributes` sorgt dafür, dass Git daran nichts ändert.

## Lizenz

MIT-Lizenz, siehe [LICENSE](LICENSE). © 2026 Volker Rust, mit Hilfe von KI erstellt. Benutzung, Weitergabe und Änderung sind ausdrücklich erlaubt, auch an anderen Schulen. Es gibt keine Gewährleistung.
