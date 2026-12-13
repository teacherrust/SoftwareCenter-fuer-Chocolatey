# Software-Center für Chocolatey

*[English version below](#english)*

Eine grafische Oberfläche im App-Store-Stil für den Windows-Paketmanager [Chocolatey](https://chocolatey.org), gemacht für Schulrechner. Lehrkräfte können damit Programme installieren, aktualisieren, reparieren und entfernen, ohne die Kommandozeile zu benutzen. Die Netzwerkbetreuung legt in `programme.json` fest, welche Programme empfohlen werden.

- Empfohlene Programme nach Kategorien, mit Knopf „Grundausstattung auswählen“
- Suche im Chocolatey-Katalog, mit Anzeige des Freigabe- und Virenscan-Status
- „Details des Paketes ansehen“: alle Angaben aus dem Katalog mit Links und Versionshinweisen
- Updates einzeln oder gesammelt, auf Wunsch automatisch als geplante Aufgabe
- Erkennt geöffnete Programme vor einem Update und prüft MSI-Programme (z. B. LibreOffice) auf Beschädigung, mit „Reparieren“
- Übernahme von Hand installierter Programme in Chocolatey („Umstieg“)
- Herstellerversion für Programme, deren Chocolatey-Paket nicht mehr gepflegt wird: direkt aus dem GitHub-Release, mit Prüfsumme, weiter über Chocolatey verwaltet
- Reiter „Konsole“ für Profis: die nächsten choco-Befehle ansehen und ändern, eigene Befehle ausführen
- Oberfläche auf Deutsch oder Englisch
- „Auf diesem Computer installieren“: Programme-Ordner, Startmenü und Eintrag unter Windows-Einstellungen → Apps
- Findet neue Versionen (Releases) auf GitHub und aktualisiert sich nach Rückfrage selbst

## Voraussetzungen

Windows 10 oder 11 mit Windows PowerShell 5.1 (ist vorinstalliert) und Administratorrechte. Fehlt Chocolatey, bietet das Software-Center die Installation an.

## Loslegen

1. Den Ordner herunterladen (oben „Code“ → „Download ZIP“). Vor dem Entpacken in den Eigenschaften der ZIP-Datei „Zulassen“ anhaken, sonst fragt Windows bei jedem Start nach.
2. `Software-Center starten.cmd` doppelklicken.
3. Unter **Einstellungen** auf **„Auf diesem Computer installieren“** klicken. Das Software-Center steht dann für alle Benutzer im Startmenü und auf dem Desktop. Wer den Ordner lieber zentral auf einem Netzlaufwerk ablegt, führt stattdessen `Verknuepfung anlegen.cmd` aus.

Alles Weitere, auch wie man die Vorauswahl in `programme.json` pflegt, steht in der **[ANLEITUNG.md](ANLEITUNG.md)**.

## Hinweise

- Das Software-Center ist ein privates Freizeitprojekt und **kein Produkt von Chocolatey Software, Inc.** „Chocolatey“ ist eine Marke von Chocolatey Software, Inc. Für die Pakete im Chocolatey-Katalog sind deren Betreuer verantwortlich.
- `SoftwareCenter.ps1` muss als UTF-8 mit BOM und mit Windows-Zeilenenden (CRLF) gespeichert bleiben. Die Datei `.gitattributes` sorgt dafür, dass Git daran nichts ändert.
- Neue Versionen erreichen installierte Software-Center nur über ein GitHub-Release. Der Tag muss `v` + `$AppVersion` lauten (z. B. `v1.9`).

## Lizenz

MIT-Lizenz, siehe [LICENSE](LICENSE). © 2026 Volker Rust, mit Hilfe von KI erstellt. Benutzung, Weitergabe und Änderung sind ausdrücklich erlaubt, auch an anderen Schulen. Es gibt keine Gewährleistung.

---

<a id="english"></a>

# Software-Center for Chocolatey (English)

An app-store-style graphical front end for the Windows package manager [Chocolatey](https://chocolatey.org), made for school computers. Teachers can install, update, repair and remove programs without using the command line. The IT administrator decides in `programme.json` which programs are recommended.

- Recommended programs by category, with a “Select basic set” button
- Search the Chocolatey catalog, showing each package's approval and virus scan status
- “See detailed package information”: everything the catalog knows about a package, with links and release notes
- Updates one by one or all at once, optionally automatic as a scheduled task
- Detects open programs before an update and checks MSI programs (e.g. LibreOffice) for damaged installations, with “Repair”
- Takes over programs that were installed by hand into Chocolatey
- Vendor version for programs whose Chocolatey package is no longer maintained: straight from the GitHub release, checksum-verified, still managed by Chocolatey
- “Console” tab for experts: view and edit the next choco commands, run your own commands
- User interface in German or English
- “Install on this computer”: Program Files folder, Start menu and an entry under Windows Settings → Apps
- Finds new versions (releases) on GitHub and updates itself after asking

## Requirements

Windows 10 or 11 with Windows PowerShell 5.1 (preinstalled) and administrator rights. If Chocolatey is missing, the Software-Center offers to install it.

## Getting started

1. Download the folder (“Code” → “Download ZIP” at the top). Before extracting, open the ZIP file's properties and tick “Unblock”, otherwise Windows asks every time it starts.
2. Double-click `Software-Center starten.cmd`.
3. Switch the language under **Settings → Sprache · Language** to **English**. The Software-Center restarts.
4. Under **Settings**, click **“Install on this computer”**. The Software-Center then appears in the Start menu and on the desktop for all users. If you prefer to keep the folder on a network share, run `Verknuepfung anlegen.cmd` instead.

The detailed manual ([ANLEITUNG.md](ANLEITUNG.md)) is in German. For English texts in `programme.json`, add a field with the suffix `_en` next to the German one: `name_en`, `beschreibung_en` and `kategorie_en` for programs; `bezeichnung_en`, `beschreibung_en` and `hinweis_en` for variants; `titel_en` and `untertitel_en` at the top of the file. Without `beschreibung_en`, the English interface shows the description from the Chocolatey catalog.

## Notes

- The Software-Center is a private spare-time project and **not a product of Chocolatey Software, Inc.** “Chocolatey” is a trademark of Chocolatey Software, Inc. The packages in the Chocolatey catalog are the responsibility of their maintainers.
- `SoftwareCenter.ps1` must stay saved as UTF-8 with BOM and with Windows line endings (CRLF). The `.gitattributes` file makes sure Git does not change that.
- New versions only reach installed copies through a GitHub release. Its tag must be `v` + `$AppVersion` (e.g. `v1.9`).

## License

MIT License, see [LICENSE](LICENSE). © 2026 Volker Rust, created with the help of AI. You are expressly allowed to use, share and modify it, including at other schools. There is no warranty.
