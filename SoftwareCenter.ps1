#Requires -Version 5.1
<#
.SYNOPSIS
    Software-Center: Grafische Oberfläche im App-Store-Stil für Chocolatey.

.DESCRIPTION
    - "Empfohlen":         Programmauswahl aus programme.json, einzeln oder gesammelt installierbar
    - "Programme suchen":  durchsucht den Chocolatey-Katalog nach weiterer Software
    - "Installiert":       alle über Chocolatey installierten Programme (aktualisieren / entfernen)
    - "Updates":           verfügbare Updates, einzeln oder alle auf einmal
    - "Aktivität":         laufende, wartende und erledigte Vorgänge – abbrechen, wiederholen, Protokoll ansehen
    - "Konsole":           für Profis – die choco-Befehle, die als Nächstes laufen, vor dem Start ändern oder abwählen;
                           eigene PowerShell-Befehle ausführen
    - "Einstellungen":     automatische Updates (Aufgabenplanung, als SYSTEM) und Anzeige-Optionen
    Alle Programmlisten lassen sich als Kacheln oder als kompakte Liste anzeigen und filtern.
    Systemkomponenten (Windows-Updates, .NET, Visual C++, WebView2, Chocolatey ...) sind standardmäßig ausgeblendet.
    Vor Updates/Deinstallationen werden geöffnete Programme erkannt und auf Wunsch geschlossen und danach
    ohne Administratorrechte wieder gestartet. Programme lassen sich anheften (keine Updates mehr).
    Beschädigte MSI-Installationen (z. B. LibreOffice nach einem Update bei geöffnetem Programm) werden
    erkannt und lassen sich mit "Reparieren" vollständig neu schreiben.
    Nach jedem Durchlauf (Installieren / Aktualisieren / Entfernen) räumt automatisch choco-cleaner auf.

    Start: Doppelklick auf "Software-Center starten.cmd" (fordert Administratorrechte an).

    Version 1.4: kleine Kacheln, Freigabe-Prüfung (approved) mit Warnung, Programme von Updates ausnehmen,
    Varianten (Firefox ESR / aktuell), Umstieg für selbst installierte Programme, Chocolatey immer aktuell.

    Version 1.5: Eine Variante (z. B. Firefox ESR) wird nie mehr stillschweigend über eine andere installierte
    Variante installiert; Warnung, wenn eine Deinstallation das Programm gar nicht entfernt hat.

    Version 1.6: Die Prüfung auf beschädigte Installationen nennt die fehlenden Dateien und ignoriert Dateien,
    die das Installationsprogramm selbst entfernt (z. B. den LibreOffice-Updater) – kein Fehlalarm mehr nach
    einer Reparatur. Keine automatische Vorauswahl unter „Empfohlen“ mehr. Lizenz: MIT.

    Version 1.7: Reiter „Konsole“ für Profis – Befehle vor dem Start ansehen, ändern, abwählen, auf Wunsch erst
    nach „Ausführen“ starten; eigene PowerShell-Befehle mit Administratorrechten.

.NOTES
    Version: 1.7
    Copyright (c) 2026 Volker Rust (mit Hilfe von KI erstellt)
    Lizenz:  MIT – siehe Datei LICENSE

.PARAMETER CreateShortcut
    Legt eine Verknüpfung auf dem Desktop und im Startmenü an und beendet sich.

.PARAMETER ShowConsole
    Blendet das Konsolenfenster nicht aus (zur Fehlersuche).
#>
[CmdletBinding()]
param(
    [switch]$CreateShortcut,
    [switch]$ShowConsole
)

$ErrorActionPreference = 'Continue'
$AppDir     = Split-Path -Parent $MyInvocation.MyCommand.Path
$ScriptPath = $MyInvocation.MyCommand.Path
$PsExe      = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$AppName    = 'Software-Center'
$AppVersion = '1.7'
$AppAuthor  = 'Volker Rust (mit Hilfe von KI erstellt)'
$AppCopyright = '© 2026 ' + $AppAuthor
$AppLicense = 'MIT-Lizenz'

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Xaml
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }

function Show-Message {
    param([string]$Text, [string]$Buttons = 'OK', [string]$Icon = 'Information', $Owner = $null)
    $b = [System.Windows.MessageBoxButton]$Buttons
    $i = [System.Windows.MessageBoxImage]$Icon
    if ($Owner) { return [System.Windows.MessageBox]::Show($Owner, $Text, $AppName, $b, $i) }
    return [System.Windows.MessageBox]::Show($Text, $AppName, $b, $i)
}

#region ---------- App-Symbol (wird zur Laufzeit gezeichnet) ----------
function New-AppIconBitmap {
    param([int]$Size = 64)
    $dv = New-Object System.Windows.Media.DrawingVisual
    $dc = $dv.RenderOpen()
    $c1 = [System.Windows.Media.Color]::FromRgb(0x2B, 0x88, 0xD8)
    $c2 = [System.Windows.Media.Color]::FromRgb(0x00, 0x4E, 0x9A)
    $bg = New-Object System.Windows.Media.LinearGradientBrush($c1, $c2, 90.0)
    $radius = $Size * 0.22
    $dc.DrawRoundedRectangle($bg, $null, (New-Object System.Windows.Rect(0, 0, $Size, $Size)), $radius, $radius)
    $typeface = New-Object System.Windows.Media.Typeface('Segoe MDL2 Assets')
    $ft = New-Object System.Windows.Media.FormattedText(([string][char]0xE719), [Globalization.CultureInfo]::InvariantCulture,
        [System.Windows.FlowDirection]::LeftToRight, $typeface, ($Size * 0.58), [System.Windows.Media.Brushes]::White)
    $dc.DrawText($ft, (New-Object System.Windows.Point((($Size - $ft.Width) / 2), (($Size - $ft.Height) / 2))))
    $dc.Close()
    $bmp = New-Object System.Windows.Media.Imaging.RenderTargetBitmap($Size, $Size, 96, 96, [System.Windows.Media.PixelFormats]::Pbgra32)
    $bmp.Render($dv)
    return $bmp
}

function Save-AppIcon {
    param([string]$Path)
    $sizes = @(16, 24, 32, 48, 256)
    $pngs = New-Object System.Collections.Generic.List[byte[]]
    foreach ($s in $sizes) {
        $enc = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
        $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create((New-AppIconBitmap $s)))
        $ms = New-Object System.IO.MemoryStream
        $enc.Save($ms)
        $pngs.Add($ms.ToArray())
    }
    $fs = [System.IO.File]::Create($Path)
    $bw = New-Object System.IO.BinaryWriter($fs)
    try {
        $bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$sizes.Count)
        $offset = 6 + 16 * $sizes.Count
        for ($i = 0; $i -lt $sizes.Count; $i++) {
            $dim = if ($sizes[$i] -ge 256) { 0 } else { $sizes[$i] }
            $bw.Write([byte]$dim); $bw.Write([byte]$dim); $bw.Write([byte]0); $bw.Write([byte]0)
            $bw.Write([uint16]1); $bw.Write([uint16]32)
            $bw.Write([uint32]$pngs[$i].Length); $bw.Write([uint32]$offset)
            $offset += $pngs[$i].Length
        }
        foreach ($data in $pngs) { $bw.Write($data) }
    } finally { $bw.Close() }
}
#endregion

#region ---------- Verknüpfung anlegen (-CreateShortcut) ----------
if ($CreateShortcut) {
    try {
        $iconDir = Join-Path $env:LOCALAPPDATA 'SoftwareCenter'
        if (-not (Test-Path -LiteralPath $iconDir)) { New-Item -ItemType Directory -Path $iconDir -Force | Out-Null }
        $iconPath = Join-Path $iconDir 'SoftwareCenter.ico'
        try { Save-AppIcon $iconPath } catch { $iconPath = $null }

        $wsh = New-Object -ComObject WScript.Shell
        $targets = @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs'))
        foreach ($dir in $targets) {
            $lnkPath = Join-Path $dir "$AppName.lnk"
            $lnk = $wsh.CreateShortcut($lnkPath)
            $lnk.TargetPath       = $PsExe
            $lnk.Arguments        = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$ScriptPath`""
            $lnk.WorkingDirectory = $AppDir
            $lnk.Description      = 'Programme installieren, aktualisieren und entfernen'
            $lnk.WindowStyle      = 7
            if ($iconPath) { $lnk.IconLocation = "$iconPath,0" }
            $lnk.Save()
            # Häkchen "Als Administrator ausführen" setzen
            $bytes = [System.IO.File]::ReadAllBytes($lnkPath)
            $bytes[0x15] = $bytes[0x15] -bor 0x20
            [System.IO.File]::WriteAllBytes($lnkPath, $bytes)
        }
        [void](Show-Message 'Die Verknüpfung "Software-Center" wurde auf dem Desktop und im Startmenü angelegt.')
    } catch {
        [void](Show-Message ('Die Verknüpfung konnte nicht angelegt werden:' + "`n`n" + $_.Exception.Message) -Icon Error)
    }
    return
}
#endregion

#region Elevation
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    try {
        if ($ShowConsole) {
            Start-Process -FilePath $PsExe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -NoExit -File `"$ScriptPath`" -ShowConsole" | Out-Null
        } else {
            Start-Process -FilePath $PsExe -Verb RunAs -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$ScriptPath`"" | Out-Null
        }
    } catch {
        [void](Show-Message ('Das Software-Center benötigt Administratorrechte.' + "`n" + 'Bitte die Abfrage der Benutzerkontensteuerung mit "Ja" bestätigen.') -Icon Warning)
    }
    return
}
#endregion Elevation

try {

#region ---------- Datenklasse (C#) ----------
$CSharp = @'
using System;
using System.Collections;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

namespace ChocoGui
{
    public static class Native
    {
        [DllImport("kernel32.dll")]
        public static extern IntPtr GetConsoleWindow();
        [DllImport("user32.dll")]
        public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
        [DllImport("advapi32.dll", SetLastError = true)]
        private static extern bool OpenProcessToken(IntPtr process, uint access, out IntPtr token);
        [DllImport("advapi32.dll", SetLastError = true)]
        private static extern bool GetTokenInformation(IntPtr token, int infoClass, out int info, int length, out int returnLength);
        [DllImport("kernel32.dll")]
        private static extern bool CloseHandle(IntPtr handle);

        // 1 = läuft mit Administratorrechten, 0 = ohne, -1 = unbekannt
        public static int IsProcessElevated(int pid)
        {
            IntPtr h = OpenProcess(0x1000, false, pid);   // PROCESS_QUERY_LIMITED_INFORMATION
            if (h == IntPtr.Zero) return -1;
            try
            {
                IntPtr t;
                if (!OpenProcessToken(h, 0x0008, out t)) return -1;   // TOKEN_QUERY
                try
                {
                    int elevated, len;
                    if (!GetTokenInformation(t, 20, out elevated, 4, out len)) return -1;   // TokenElevation
                    return elevated != 0 ? 1 : 0;
                }
                finally { CloseHandle(t); }
            }
            finally { CloseHandle(h); }
        }
    }

    // Startet ein Programm, liest seine Ausgabe asynchron mit und kann es samt Unterprozessen beenden.
    // Das Ende wird am Prozess selbst erkannt, nicht am Ende der Ausgabe: Startet ein Installer nebenbei
    // ein Programm (z. B. Nextcloud), erbt dieses die Ausgabe-Kanäle und hält sie offen, solange es läuft.
    public class ProcRunner
    {
        private Process _p;
        private readonly ConcurrentQueue<string> _lines = new ConcurrentQueue<string>();
        private volatile bool _outClosed;
        private volatile bool _errClosed;
        private long _lastOutput;
        private DateTime _exitSeen = DateTime.MinValue;
        private int _exitCode = -1;
        private bool _exitRead;

        public string ErrorPrefix = "FEHLER: ";
        public DateTime StartTime { get; private set; }
        public int Pid { get; private set; }
        public bool Killed { get; private set; }
        public string StartError { get; private set; }

        public bool Start(string file, string arguments, IDictionary env)
        {
            ProcessStartInfo psi = new ProcessStartInfo(file, arguments ?? "");
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
            psi.RedirectStandardOutput = true;
            psi.RedirectStandardError = true;
            psi.RedirectStandardInput = true;
            Encoding enc = Encoding.GetEncoding(CultureInfo.CurrentCulture.TextInfo.OEMCodePage);
            psi.StandardOutputEncoding = enc;
            psi.StandardErrorEncoding = enc;
            if (env != null)
                foreach (DictionaryEntry e in env) psi.EnvironmentVariables[Convert.ToString(e.Key)] = Convert.ToString(e.Value);

            Process p = new Process();
            p.StartInfo = psi;
            p.OutputDataReceived += delegate(object s, DataReceivedEventArgs e) { if (e.Data == null) _outClosed = true; else Push(e.Data); };
            p.ErrorDataReceived += delegate(object s, DataReceivedEventArgs e)
            {
                if (e.Data == null) _errClosed = true;
                else if (e.Data.Trim().Length > 0) Push(ErrorPrefix + e.Data);
            };
            try { p.Start(); }
            catch (Exception ex) { StartError = ex.Message; _outClosed = true; _errClosed = true; return false; }
            _p = p;
            StartTime = DateTime.Now;
            Interlocked.Exchange(ref _lastOutput, DateTime.Now.Ticks);
            try { Pid = p.Id; } catch { }
            try { p.StandardInput.Close(); } catch { }
            p.BeginOutputReadLine();
            p.BeginErrorReadLine();
            return true;
        }

        private void Push(string line)
        {
            _lines.Enqueue(line);
            Interlocked.Exchange(ref _lastOutput, DateTime.Now.Ticks);
        }

        public bool HasExited
        {
            get { if (_p == null) return true; try { return _p.HasExited; } catch { return true; } }
        }

        // Fertig, sobald der Prozess beendet ist und die Ausgabe zu Ende gelesen wurde –
        // spätestens aber 3 Sekunden nach Prozessende (falls ein gestartetes Programm die Ausgabe offen hält).
        public bool IsFinished
        {
            get
            {
                if (_p == null) return true;
                if (!HasExited) return false;
                if (_outClosed && _errClosed) return true;
                if (_exitSeen == DateTime.MinValue) _exitSeen = DateTime.Now;
                return (DateTime.Now - _exitSeen).TotalSeconds >= 3;
            }
        }

        public bool OutputLeftOpen { get { return !(_outClosed && _errClosed); } }

        public int ExitCode
        {
            get
            {
                if (_p == null) return -1;
                if (!_exitRead) { try { if (_p.HasExited) { _exitCode = _p.ExitCode; _exitRead = true; } } catch { } }
                return _exitCode;
            }
        }

        public double SecondsRunning { get { return _p == null ? 0 : (DateTime.Now - StartTime).TotalSeconds; } }
        public double SecondsSinceOutput { get { return (DateTime.Now - new DateTime(Interlocked.Read(ref _lastOutput))).TotalSeconds; } }

        public string[] Drain(int max)
        {
            List<string> list = new List<string>();
            string s;
            while (list.Count < max && _lines.TryDequeue(out s)) list.Add(s);
            return list.ToArray();
        }

        // Beendet den Prozess mitsamt allen Unterprozessen (Installer, Setup-Programme ...).
        public void Kill()
        {
            if (_p == null || HasExited) return;
            Killed = true;
            try
            {
                ProcessStartInfo psi = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "taskkill.exe"), "/PID " + Pid + " /T /F");
                psi.UseShellExecute = false;
                psi.CreateNoWindow = true;
                using (Process k = Process.Start(psi)) { k.WaitForExit(5000); }
            }
            catch { }
            try { if (!_p.HasExited) _p.Kill(); } catch { }
        }
    }

    // Eine Variante eines Programms (z. B. Firefox ESR / Firefox aktuell) – für den Umschalter auf der Kachel
    public class VariantOption : INotifyPropertyChanged
    {
        public event PropertyChangedEventHandler PropertyChanged;
        public VariantOption(string groupKey, string id, string label, string tip)
        {
            GroupKey = groupKey; Id = id; Label = label; Tip = tip;
        }
        public string GroupKey { get; private set; }
        public string Id { get; private set; }
        public string Label { get; private set; }
        public string Tip { get; private set; }
        private bool _current;
        public bool IsCurrent
        {
            get { return _current; }
            set { if (_current == value) return; _current = value; PropertyChangedEventHandler h = PropertyChanged; if (h != null) h(this, new PropertyChangedEventArgs("IsCurrent")); }
        }
    }

    // Ein Befehl in der Konsole unter „Als Nächstes“: wartender Vorgang (Op) oder angehaktes Programm (nur Item)
    public class CmdEntry : INotifyPropertyChanged
    {
        public event PropertyChangedEventHandler PropertyChanged;
        private void Raise(string name)
        {
            PropertyChangedEventHandler h = PropertyChanged;
            if (h != null) h(this, new PropertyChangedEventArgs(name));
        }
        public CmdEntry(string key, string title, string original)
        {
            Key = key; Title = title; _original = original ?? ""; _command = _original; _include = true;
        }
        public string Key { get; private set; }
        public string Title { get; set; }
        public string Action { get; set; }
        public object Op { get; set; }
        public PkgItem Item { get; set; }

        private string _info = "";
        public string Info { get { return _info; } set { if (_info == value) return; _info = value ?? ""; Raise("Info"); } }

        private string _original;
        public string Original
        {
            get { return _original; }
            set
            {
                value = value ?? "";
                if (_original == value) return;
                bool edited = IsEdited;
                _original = value;
                if (!edited) _command = value;   // nicht geänderte Befehle folgen dem aktuellen Stand
                Raise("Original"); Raise("Command"); Raise("IsEdited");
            }
        }

        private string _command;
        public string Command
        {
            get { return _command; }
            set { value = value ?? ""; if (_command == value) return; _command = value; Raise("Command"); Raise("IsEdited"); Raise("IsValid"); }
        }
        public bool IsEdited { get { return _command.Trim() != _original.Trim(); } }

        // Nur choco-Befehle: sie laufen als Vorgang des Software-Centers (Fortschritt, Abbrechen, Protokoll)
        public bool IsValid
        {
            get
            {
                string c = _command.Trim();
                return System.Text.RegularExpressions.Regex.IsMatch(c, "^(?i)choco(\\.exe)?\\s+\\S");
            }
        }
        public string Arguments
        {
            get { return System.Text.RegularExpressions.Regex.Replace(_command.Trim(), "^(?i)choco(\\.exe)?\\s+", ""); }
        }

        // Häkchen: bei angehakten Programmen dasselbe wie das Häkchen am Programm selbst
        private bool _include;
        public bool Include
        {
            get { return (Op == null && Item != null) ? Item.IsSelected : _include; }
            set
            {
                if (Op == null && Item != null) Item.IsSelected = value; else _include = value;
                Raise("Include");
            }
        }
        public void RefreshInclude() { Raise("Include"); }
    }

    public class PkgGroup
    {
        public PkgGroup(string name)
        {
            Name = name;
            Items = new System.Collections.ObjectModel.ObservableCollection<PkgItem>();
        }
        public string Name { get; private set; }
        public System.Collections.ObjectModel.ObservableCollection<PkgItem> Items { get; private set; }
    }

    public class PkgItem : INotifyPropertyChanged
    {
        public event PropertyChangedEventHandler PropertyChanged;

        private static readonly string[] Palette = new string[] {
            "#0F6CBD", "#C239B3", "#D13438", "#038387", "#498205", "#8764B8",
            "#CA5010", "#00838F", "#4F6BED", "#B4009E", "#107C10", "#986F0B" };

        public PkgItem(string id)
        {
            _id = id ?? "";
            _status = "";
            _statusColor = "#5F5F5F";
            _phase = "";
            _progress = -1;
            Category = "";
            PackageParams = "";
            InstallArgs = "";
        }

        private void Raise(string name)
        {
            PropertyChangedEventHandler h = PropertyChanged;
            if (h != null) h(this, new PropertyChangedEventArgs(name));
        }

        private void RaiseState()
        {
            if (_selected && !CanSelect) { _selected = false; Raise("IsSelected"); }
            string[] names = { "IsInstalled", "HasUpdate", "IsQueued", "IsRunning", "IsBusy", "IsFailed", "CanInstall",
                               "CanUpdate", "CanUninstall", "CanRetry", "ShowInstall", "ShowUpdate", "ShowUninstall",
                               "ShowInstalledMark", "ShowMore", "CanRepair", "CanAdopt", "ShowExcluded", "IsUpToDate",
                               "CanSelect", "SubLine", "ToolTipText" };
            foreach (string n in names) Raise(n);
        }

        private readonly string _id;
        public string Id { get { return _id; } }
        public string Key { get { return _id.ToLowerInvariant(); } }

        private string _title;
        public string Title
        {
            get
            {
                if (!string.IsNullOrEmpty(_title)) return _title;
                if (_id.Length == 0) return _id;
                return char.ToUpper(_id[0], CultureInfo.InvariantCulture) + _id.Substring(1);
            }
            set { _title = value; Raise("Title"); Raise("Initial"); Raise("ToolTipText"); }
        }
        public bool HasCustomTitle { get { return !string.IsNullOrEmpty(_title); } }

        private string _description;
        public string Description
        {
            get { return _description ?? ""; }
            set { _description = value; Raise("Description"); Raise("ToolTipText"); }
        }
        public bool HasDescription { get { return !string.IsNullOrEmpty(_description); } }

        public string Category { get; set; }
        public int SortIndex { get; set; }
        public bool IsRecommended { get; set; }
        public bool Preselect { get; set; }

        // Systemkomponente (Windows-Update, Laufzeitbibliothek, Chocolatey, Hilfspaket) – standardmäßig ausgeblendet
        private bool _system;
        public bool IsSystem { get { return _system; } set { if (_system == value) return; _system = value; Raise("IsSystem"); } }

        // Laut Windows Installer fehlen Dateien (typisch: Programm war während eines Updates geöffnet)
        private bool _broken;
        public bool IsBroken { get { return _broken; } set { if (_broken == value) return; _broken = value; Raise("IsBroken"); RaiseState(); } }
        public string RepairId { get; set; }   // Paket, das die MSI-Installation besitzt (z. B. xyz.install)
        public string BrokenFiles { get; set; }   // die ersten fehlenden Dateien (für den Hinweis)
        public bool IsMsi { get; set; }
        public string PackageParams { get; set; }
        public string InstallArgs { get; set; }

        private bool _protected;
        public bool IsProtected { get { return _protected; } set { _protected = value; RaiseState(); } }

        private bool _known;
        public bool StateKnown { get { return _known; } set { if (_known == value) return; _known = value; RaiseState(); } }

        private string _installed;
        public string InstalledVersion
        {
            get { return _installed; }
            set { if (_installed == value) return; _installed = value; Raise("InstalledVersion"); RaiseState(); }
        }

        private string _available;
        public string AvailableVersion
        {
            get { return _available; }
            set { if (_available == value) return; _available = value; Raise("AvailableVersion"); RaiseState(); }
        }

        private bool _pinned;
        public bool IsPinned { get { return _pinned; } set { if (_pinned == value) return; _pinned = value; RaiseState(); } }

        private string _latest;
        public string LatestVersion { get { return _latest; } set { _latest = value; Raise("LatestVersion"); Raise("SubLine"); } }

        private long _downloads;
        public long Downloads { get { return _downloads; } set { _downloads = value; Raise("Downloads"); Raise("SubLine"); } }

        // Phase: "" | queued | running | done | error | cancelled
        private string _phase;
        public string Phase { get { return _phase; } set { _phase = value ?? ""; Raise("Phase"); RaiseState(); } }
        public bool IsQueued { get { return _phase == "queued"; } }
        public bool IsRunning { get { return _phase == "running"; } }
        public bool IsBusy { get { return IsQueued || IsRunning; } }
        public bool IsFailed { get { return _phase == "error" || _phase == "cancelled"; } }

        // Zuletzt angestoßener Vorgang: install | update | uninstall
        private string _lastAction = "";
        public string LastAction
        {
            get { return _lastAction; }
            set { _lastAction = value ?? ""; Raise("LastAction"); Raise("ActionLabel"); RaiseState(); }
        }
        public string ActionLabel
        {
            get
            {
                if (_lastAction == "install") return "Installation";
                if (_lastAction == "update") return "Update";
                if (_lastAction == "uninstall") return "Deinstallation";
                if (_lastAction == "repair") return "Reparatur";
                if (_lastAction == "adopt") return "Übernahme";
                return "";
            }
        }

        private string _status;
        public string StatusText
        {
            get { return _status; }
            set { _status = value ?? ""; Raise("StatusText"); Raise("HasStatus"); Raise("ShowDescription"); Raise("ToolTipText"); }
        }
        public bool HasStatus { get { return _status.Length > 0; } }
        public bool ShowDescription { get { return _status.Length == 0; } }

        private string _elapsed = "";
        public string ElapsedText { get { return _elapsed; } set { _elapsed = value ?? ""; Raise("ElapsedText"); Raise("HasElapsed"); } }
        public bool HasElapsed { get { return _elapsed.Length > 0; } }

        // Ausgaben aller Vorgänge zu diesem Paket (für "Protokoll anzeigen")
        private readonly StringBuilder _log = new StringBuilder();
        public void AppendLog(string text)
        {
            if (string.IsNullOrEmpty(text)) return;
            bool had = _log.Length > 0;
            _log.Append(text);
            if (_log.Length > 400000) _log.Remove(0, _log.Length - 300000);
            if (!had) { Raise("HasLog"); Raise("ShowMore"); }
        }
        public string LogText { get { return _log.ToString(); } }
        public bool HasLog { get { return _log.Length > 0; } }

        private string _statusColor;
        public string StatusColor { get { return _statusColor; } set { _statusColor = value ?? "#5F5F5F"; Raise("StatusColor"); } }

        private double _progress;
        public double ProgressValue
        {
            get { return _progress < 0 ? 0 : _progress; }
            set { _progress = value; Raise("ProgressValue"); Raise("IsIndeterminate"); }
        }
        public bool IsIndeterminate { get { return _progress < 0; } }

        private bool _selected;
        public bool IsSelected
        {
            get { return _selected; }
            set { bool v = value && CanSelect; if (v != _selected) _selected = v; Raise("IsSelected"); }
        }

        public bool IsInstalled { get { return !string.IsNullOrEmpty(_installed); } }
        public bool HasUpdate { get { return IsInstalled && !string.IsNullOrEmpty(_available) && !_pinned; } }
        public bool CanInstall { get { return _known && !IsInstalled && !IsBusy; } }
        public bool CanUpdate { get { return _known && HasUpdate && !IsBusy; } }
        public bool CanUninstall { get { return _known && IsInstalled && !IsBusy && !_protected; } }
        public bool IsUpToDate { get { return _known && IsInstalled && !HasUpdate && !IsBusy; } }
        public bool CanSelect { get { return CanInstall || CanUpdate; } }

        public bool CanRetry
        {
            get
            {
                if (!IsFailed || !_known || IsBusy) return false;
                if (_lastAction == "install") return true;
                if (_lastAction == "update") return IsInstalled;
                if (_lastAction == "uninstall") return IsInstalled && !_protected;
                if (_lastAction == "repair") return IsInstalled;
                if (_lastAction == "adopt") return !IsInstalled;
                return false;
            }
        }
        public bool CanRepair { get { return _broken && _known && IsInstalled && !IsBusy && !CanRetry; } }
        public bool CanAdopt { get { return _foreign && CanInstall && !CanRetry; } }
        public bool ShowInstall { get { return CanInstall && !CanRetry && !_foreign; } }
        public bool ShowUpdate { get { return CanUpdate && !CanRetry && !CanRepair; } }
        public bool ShowUninstall { get { return CanUninstall && !IsFailed && !_broken; } }
        public bool ShowInstalledMark { get { return IsUpToDate && !IsFailed && !_broken; } }
        public bool ShowMore { get { return _known && !IsBusy && (IsInstalled || HasLog || HasVariants); } }
        public bool ShowExcluded { get { return IsInstalled && _pinned; } }

        // ---- Freigabe durch die Chocolatey-Moderatoren (PackageStatus / Virenscan) ----
        private string _approval = "";
        private string _scan = "";
        private string _flag = "";
        public void SetApproval(string status, string scan) { SetApproval(status, scan, ""); }
        public void SetApproval(string status, string scan, string flagResult)
        {
            _approval = status ?? ""; _scan = scan ?? ""; _flag = flagResult ?? "";
            string[] names = { "ApprovalStatus", "ApprovalLevel", "ShowApprovalWarning", "ApprovalText", "ApprovalTip", "ApprovalColor", "ApprovalBack", "HasScanNote", "ToolTipText" };
            foreach (string n in names) Raise(n);
        }
        public string ApprovalStatus { get { return _approval; } }

        private static bool Is(string a, string b) { return string.Equals(a, b, StringComparison.OrdinalIgnoreCase); }
        private bool IsApprovedStatus { get { return Is(_approval, "Approved") || Is(_approval, "Exempted"); } }
        private bool IsFlagged { get { return Is(_scan, "Flagged"); } }
        // Befund des Virenscans: "Note" = nur einzelne Treffer, von den Moderatoren bei der Freigabe gesehen
        private bool IsMinorFlag { get { return _flag.Length == 0 || Is(_flag, "None") || Is(_flag, "Note") || Is(_flag, "Unknown"); } }
        private bool IsSevereFlag { get { return IsFlagged && !IsMinorFlag; } }

        // 0 = freigegeben (auch mit geprüftem Fehlalarm) oder unbekannt (offline)
        // 1 = Ausnahme (Exempted): zugelassen, aber nicht alle Tests liefen
        // 2 = nicht freigegeben, abgelehnt, nicht im Katalog oder ernster Virenscan-Befund
        public int ApprovalLevel
        {
            get
            {
                if (IsSevereFlag) return 2;
                if (_approval.Length == 0 || Is(_approval, "Approved")) return 0;
                if (Is(_approval, "Exempted")) return 1;
                return 2;
            }
        }
        // Freigegeben, aber einzelne Virenscanner schlagen an (Fehlalarm, von den Moderatoren geprüft) – nur ein Hinweis im Tooltip
        public bool HasScanNote { get { return IsFlagged && !IsSevereFlag && IsApprovedStatus; } }
        public bool ShowApprovalWarning { get { return ApprovalLevel > 0; } }
        public string ApprovalText
        {
            get
            {
                if (IsSevereFlag) return "Virenscan auffällig";
                if (ApprovalLevel == 1) return "Ausnahme";
                if (string.Equals(_approval, "Rejected", StringComparison.OrdinalIgnoreCase)) return "Abgelehnt";
                if (string.Equals(_approval, "Submitted", StringComparison.OrdinalIgnoreCase)) return "Noch nicht geprüft";
                if (string.Equals(_approval, "NotFound", StringComparison.OrdinalIgnoreCase)) return "Nicht im Katalog";
                return "Nicht freigegeben";
            }
        }
        public string ApprovalTip
        {
            get
            {
                if (IsSevereFlag)
                    return "Der Virenscan von Chocolatey (VirusTotal) meldet bei diesem Paket einen ernsten Befund (Stufe „" + _flag + "“) – nicht nur einzelne Fehlalarme. Nur installieren, wenn Sie der Quelle sicher vertrauen.";
                if (string.Equals(_approval, "NotFound", StringComparison.OrdinalIgnoreCase))
                    return "Dieses Paket wurde im Chocolatey-Katalog nicht gefunden (z. B. zurückgezogen oder aus einer anderen Quelle). Ob es von den Moderatoren freigegeben ist, lässt sich nicht prüfen.";
                if (ApprovalLevel == 1)
                    return "Dieses Paket ist von der automatischen Prüfung ausgenommen (Status „Exempted“). Die Chocolatey-Moderatoren haben es zugelassen, aber nicht alle Tests konnten laufen. In der Regel unbedenklich.";
                return "Dieses Paket ist nicht von den Chocolatey-Moderatoren freigegeben (Status „" + (_approval.Length > 0 ? _approval : "unbekannt") + "“). " +
                       "Freigegebene Pakete werden von Menschen und automatischen Tests geprüft: Download von der Herstellerseite, Prüfsummen, Virenscan. " +
                       "Ohne Freigabe kann das Paket fehlerhaft sein oder im schlimmsten Fall Schadsoftware enthalten. Nur installieren, wenn Sie der Quelle vertrauen.";
            }
        }
        public string ApprovalColor { get { return ApprovalLevel == 1 ? "#8A5300" : "#B3261E"; } }
        public string ApprovalBack { get { return ApprovalLevel == 1 ? "#FFF4CE" : "#FDE7E9"; } }

        // ---- Programm ist vorhanden, aber nicht über Chocolatey installiert (Umstieg) ----
        private bool _foreign;
        public bool IsForeign { get { return _foreign; } set { if (_foreign == value) return; _foreign = value; Raise("IsForeign"); RaiseState(); } }
        public string ForeignVersion { get; set; }
        public string ForeignName { get; set; }
        public string ForeignMode { get; set; }    // upgrade | same | register | user
        public string ForeignScope { get; set; }   // machine | user
        public string DetectPattern { get; set; }  // eigenes Erkennungsmuster aus programme.json ("erkennung")
        public string ForeignHint
        {
            get
            {
                if (!_foreign) return "";
                string v = string.IsNullOrEmpty(ForeignVersion) ? "" : " " + ForeignVersion;
                if (ForeignMode == "register") return "Version" + v + " vorhanden (ohne Software-Center) – wird ohne Neuinstallation übernommen";
                if (ForeignMode == "user") return "Version" + v + " nur für einen Benutzer installiert – wird für alle neu installiert";
                if (ForeignMode == "same") return "Version" + v + " vorhanden (ohne Software-Center) – wird übernommen";
                return "Version" + v + " vorhanden (ohne Software-Center) – wird übernommen und aktualisiert";
            }
        }
        public void RaiseForeign() { Raise("ForeignHint"); Raise("SubLine"); Raise("ToolTipText"); RaiseState(); }

        // ---- Varianten (z. B. Firefox ESR / aktuell) und Vorgaben aus programme.json ----
        public System.Collections.ObjectModel.ObservableCollection<VariantOption> Variants { get; set; }
        public bool HasVariants { get { return Variants != null && Variants.Count > 1; } }
        public bool HasNoVariants { get { return !HasVariants; } }
        public bool NoUpdates { get; set; }        // nach der Installation automatisch von Updates ausnehmen

        public string SubLine
        {
            get
            {
                if (HasUpdate) return "Version " + _installed + "  →  " + _available;
                if (IsInstalled && _pinned) return "Version " + _installed + "  ·  keine Updates";
                if (IsInstalled) return "Version " + _installed;
                if (_foreign) return "Version " + (string.IsNullOrEmpty(ForeignVersion) ? "?" : ForeignVersion) + "  ·  ohne Software-Center";
                string s = string.IsNullOrEmpty(_latest) ? "" : "Version " + _latest;
                if (_downloads > 0) s += (s.Length > 0 ? "  ·  " : "") + FormatDownloads(_downloads);
                return s.Length > 0 ? s : _id;
            }
        }

        private static string FormatDownloads(long d)
        {
            CultureInfo de = new CultureInfo("de-DE");
            if (d >= 1000000) return (d / 1000000.0).ToString("0.#", de) + " Mio. Downloads";
            if (d >= 1000) return (d / 1000.0).ToString("0", de) + " Tsd. Downloads";
            return d.ToString(de) + " Downloads";
        }

        public string Initial
        {
            get
            {
                foreach (char c in Title)
                    if (char.IsLetterOrDigit(c)) return char.ToUpper(c, CultureInfo.CurrentCulture).ToString();
                return "?";
            }
        }

        public string AvatarColor
        {
            get { int h = 0; foreach (char c in Key) h = (h * 31 + c) & 0x7FFFFFFF; return Palette[h % Palette.Length]; }
        }

        public string ToolTipText
        {
            get
            {
                string t = Title + "\nPaket-ID: " + _id;
                if (HasDescription) t += "\n\n" + _description;
                if (ApprovalLevel > 0) t += "\n\n⚠ " + ApprovalText + ": " + ApprovalTip;
                else if (HasScanNote)
                    t += "\n\nVirenscan: Einzelne Scanner (VirusTotal) melden einen Treffer. Die Chocolatey-Moderatoren haben das bei der Freigabe geprüft – ein typischer Fehlalarm, z. B. bei Packprogrammen oder Download-Werkzeugen.";
                if (_foreign) t += "\n\n" + ForeignHint + (string.IsNullOrEmpty(ForeignName) ? "" : "\nGefunden: " + ForeignName);
                if (_pinned && IsInstalled)
                    t += "\n\nVon Updates ausgenommen" + (string.IsNullOrEmpty(_available) ? "." : " (verfügbar wäre Version " + _available + ").");
                if (_broken)
                    t += "\n\nInstallation beschädigt: Windows Installer meldet fehlende Dateien" +
                         (string.IsNullOrEmpty(BrokenFiles) ? "" : " (" + BrokenFiles + ")") +
                         ". „Reparieren“ lädt das Programm neu herunter und schreibt alle Dateien neu – Einstellungen bleiben erhalten.";
                if (!string.IsNullOrEmpty(_status)) t += "\n\nStatus: " + _status;
                return t;
            }
        }
    }
}
'@
if (-not ('ChocoGui.PkgItem' -as [type])) { Add-Type -TypeDefinition $CSharp -Language CSharp }
#endregion

if (-not $ShowConsole) {
    try {
        $hwnd = [ChocoGui.Native]::GetConsoleWindow()
        if ($hwnd -ne [IntPtr]::Zero) { [void][ChocoGui.Native]::ShowWindow($hwnd, 0) }
    } catch { }
}

#region ---------- Gemeinsame Funktionen (Oberfläche, Hintergrund-Arbeiter, automatische Updates) ----------
$SharedCode = @'
function Find-Cleaner {
    param([string]$Root)
    $dirs = New-Object System.Collections.Generic.List[string]
    foreach ($scope in 'Process', 'Machine', 'User') {
        $v = [Environment]::GetEnvironmentVariable('ChocolateyToolsLocation', $scope)
        if ($v -and -not $dirs.Contains($v)) { $dirs.Add($v) }
    }
    $dirs.Add((Join-Path $env:SystemDrive 'tools'))
    foreach ($d in $dirs) {
        $p = Join-Path $d 'BCURRAN3\choco-cleaner.ps1'
        if (Test-Path -LiteralPath $p) { return $p }
    }
    if ($Root) {
        $p = Join-Path $Root 'bin\choco-cleaner.ps1'
        if (Test-Path -LiteralPath $p) { return $p }
        $bat = Join-Path $Root 'bin\choco-cleaner.bat'
        if (Test-Path -LiteralPath $bat) {
            $m = [regex]::Match([System.IO.File]::ReadAllText($bat), "'([^']*choco-cleaner\.ps1)'", 'IgnoreCase')
            if ($m.Success -and (Test-Path -LiteralPath $m.Groups[1].Value)) { return $m.Groups[1].Value }
        }
    }
    return $null
}

function Get-NormName([string]$Text) {
    # Kleinbuchstaben, nur Buchstaben/Ziffern (+ und # bleiben: "Notepad++" ist nicht "Notepad"), durch Leerzeichen getrennt
    if (-not $Text) { return '' }
    return (($Text.ToLowerInvariant() -replace '[^\p{L}\p{Nd}+#]+', ' ').Trim())
}

function Test-SystemId([string]$Id, [string[]]$Extra) {
    # Systemkomponenten: Windows-Updates, Laufzeitbibliotheken, Chocolatey selbst – keine Programme für Benutzer
    $k = $Id.ToLowerInvariant()
    $patterns = '^kb\d{6,8}$', '^(vcredist|vc_?redist|vcruntime|msvc|visualcpp)', '^(dotnet|netfx)', 'webview2',
                '^directx', '^microsoft-(vclibs|ui-xaml|windowsappruntime)', '^windows-?app-?runtime', '^vstor',
                '^chocolatey', '\.extension$', '^choco-', '^powershell$'
    foreach ($p in $patterns) { if ($k -match $p) { return $true } }
    foreach ($p in $Extra) { if ($p -and $k -like $p.ToLowerInvariant()) { return $true } }
    return $false
}

function Get-PkgMetaDir([string]$Root, [string]$Id, $List = $null) {
    # Neuester Ordner .chocolatey\<id>.<version> (enthält .registry, .files, .deploymentLocation)
    if ($null -eq $List) {
        $metaRoot = Join-Path $Root '.chocolatey'
        if (-not (Test-Path -LiteralPath $metaRoot)) { return $null }
        $List = @(Get-ChildItem -LiteralPath $metaRoot -Directory -ErrorAction SilentlyContinue)
    }
    $prefix = $Id + '.'
    return ($List | Where-Object { $_.Name.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -and $_.Name.Substring($prefix.Length) -match '^\d' } |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1)
}

if (-not ('ChocoGui.MsiCheck' -as [type])) {
    Add-Type -Language CSharp -TypeDefinition '
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
namespace ChocoGui
{
    public static class MsiCheck
    {
        [DllImport("msi.dll", CharSet = CharSet.Unicode)]
        private static extern int MsiQueryProductState(string product);
        [DllImport("msi.dll", CharSet = CharSet.Unicode)]
        private static extern int MsiEnumFeatures(string product, int index, StringBuilder feature, StringBuilder parent);
        [DllImport("msi.dll", CharSet = CharSet.Unicode)]
        private static extern int MsiQueryFeatureState(string product, string feature);
        [DllImport("msi.dll", CharSet = CharSet.Unicode)]
        private static extern int MsiUseFeatureEx(string product, string feature, int installMode, int reserved);
        [DllImport("msi.dll", CharSet = CharSet.Unicode)]
        private static extern int MsiGetProductInfo(string product, string property, StringBuilder value, ref int len);
        [DllImport("msi.dll", CharSet = CharSet.Unicode)]
        private static extern int MsiGetComponentPath(string product, string component, StringBuilder path, ref int len);
        [DllImport("msi.dll", CharSet = CharSet.Unicode)]
        private static extern int MsiOpenDatabase(string path, IntPtr persist, out IntPtr db);
        [DllImport("msi.dll", CharSet = CharSet.Unicode)]
        private static extern int MsiDatabaseOpenView(IntPtr db, string query, out IntPtr view);
        [DllImport("msi.dll")]
        private static extern int MsiViewExecute(IntPtr view, IntPtr record);
        [DllImport("msi.dll")]
        private static extern int MsiViewFetch(IntPtr view, out IntPtr record);
        [DllImport("msi.dll", CharSet = CharSet.Unicode)]
        private static extern int MsiRecordGetString(IntPtr record, int field, StringBuilder value, ref int len);
        [DllImport("msi.dll")]
        private static extern int MsiCloseHandle(IntPtr handle);

        // Lokal installierte Features, bei denen Windows Installer fehlende Dateien meldet (INSTALLSTATE_BROKEN = 0)
        public static string[] BrokenFeatures(string product)
        {
            List<string> res = new List<string>();
            if (MsiQueryProductState(product) != 5) return res.ToArray();
            for (int i = 0; i < 100000; i++)
            {
                StringBuilder f = new StringBuilder(80);
                StringBuilder p = new StringBuilder(80);
                if (MsiEnumFeatures(product, i, f, p) != 0) break;
                string name = f.ToString();
                if (MsiQueryFeatureState(product, name) != 3) continue;
                if (MsiUseFeatureEx(product, name, 0, 0) == 0) res.Add(name);
            }
            return res.ToArray();
        }

        static string RecString(IntPtr rec, int field)
        {
            int len = 512;
            StringBuilder sb = new StringBuilder(len);
            if (MsiRecordGetString(rec, field, sb, ref len) == 234) { len++; sb = new StringBuilder(len); MsiRecordGetString(rec, field, sb, ref len); }
            return sb.ToString();
        }

        // Fehlende Komponenten eines Produkts als "Komponente<TAB>Pfad der Schlüsseldatei".
        // Nur die Komponenten der beschädigten Features werden geprüft (Liste aus dem zwischengespeicherten MSI).
        // Ist das MSI nicht lesbar, steht stattdessen "Feature:<Name>" in der Liste.
        public static string[] MissingComponents(string product)
        {
            List<string> res = new List<string>();
            string[] broken = BrokenFeatures(product);
            if (broken.Length == 0) return res.ToArray();
            HashSet<string> bf = new HashSet<string>(broken);
            int len = 1024;
            StringBuilder lp = new StringBuilder(len);
            IntPtr db = IntPtr.Zero, view = IntPtr.Zero;
            bool ok = false;
            try
            {
                if (MsiGetProductInfo(product, "LocalPackage", lp, ref len) == 0 && lp.Length > 0 &&
                    MsiOpenDatabase(lp.ToString(), IntPtr.Zero, out db) == 0 &&
                    MsiDatabaseOpenView(db, "SELECT `FeatureComponents`.`Feature_`, `Component`.`Component`, `Component`.`ComponentId` FROM `FeatureComponents`, `Component` WHERE `FeatureComponents`.`Component_` = `Component`.`Component`", out view) == 0 &&
                    MsiViewExecute(view, IntPtr.Zero) == 0)
                {
                    ok = true;
                    HashSet<string> seen = new HashSet<string>();
                    IntPtr rec;
                    while (MsiViewFetch(view, out rec) == 0)
                    {
                        try
                        {
                            if (!bf.Contains(RecString(rec, 1))) continue;
                            string comp = RecString(rec, 2);
                            string cid = RecString(rec, 3);
                            if (cid.Length == 0 || !seen.Add(comp)) continue;
                            int pl = 1024;
                            StringBuilder path = new StringBuilder(pl);
                            int st = MsiGetComponentPath(product, cid, path, ref pl);
                            if (st == -3) { pl++; path = new StringBuilder(pl); st = MsiGetComponentPath(product, cid, path, ref pl); }
                            if (st == 2) res.Add(comp + "\t" + path.ToString());
                        }
                        finally { MsiCloseHandle(rec); }
                    }
                }
            }
            catch { ok = false; }
            finally
            {
                if (view != IntPtr.Zero) MsiCloseHandle(view);
                if (db != IntPtr.Zero) MsiCloseHandle(db);
            }
            if (!ok || res.Count == 0) { res.Clear(); foreach (string f in broken) res.Add("Feature:" + f + "\t"); }
            return res.ToArray();
        }
    }
}
'
}

function Get-PackageMsiCodes([string]$Root, [string]$Id, $List = $null) {
    # Produktcodes der MSI-Installationen eines Pakets (aus .chocolatey\<id>.<version>\.registry)
    $codes = New-Object System.Collections.Generic.List[string]
    $meta = Get-PkgMetaDir $Root $Id $List
    if ($meta) {
        $f = Join-Path $meta.FullName '.registry'
        if (Test-Path -LiteralPath $f) {
            try {
                $x = New-Object System.Xml.XmlDocument
                $x.Load($f)
                foreach ($k in $x.SelectNodes('//key')) {
                    if ($k.GetAttribute('installerType') -ne 'Msi') { continue }
                    $kp = $k.SelectSingleNode('KeyPath')
                    if ($kp -and $kp.InnerText -match '(\{[0-9A-Fa-f-]{36}\})\s*$' -and -not $codes.Contains($matches[1])) { $codes.Add($matches[1]) }
                }
            } catch { }
        }
    }
    return ,$codes.ToArray()
}

# Dateien, die das Installationsprogramm selbst wieder entfernt – ihr Fehlen ist kein Schaden.
# (Windows Installer meldet sie trotzdem als fehlend; eine Reparatur bringt sie nie zurück.)
$MsiByDesign = @(
    # LibreOffice: Die Dateien des Online-Updaters löscht das Setup bei Installation und Reparatur wieder
    'auto_brand_exe_updater__libreoffice_program', 'auto_brand_exe_update_service__libreoffice_program',
    'auto_brand_exe_mar__libreoffice_program', 'auto_brand_pkg_updater_ini__libreoffice_program',
    # Oracle Java 8 JDK: tools.zip wird nach dem Entpacken gelöscht
    'st.cab'
)

function Get-MsiKnownPath([string]$DataDir) { return (Join-Path $DataDir 'msi-bekannt.json') }

function Read-MsiKnown([string]$DataDir) {
    # Pro Paket die Komponenten, die nach einer erfolgreichen Reparatur weiterhin fehlten (= gewollt)
    $h = @{}
    try {
        $f = Get-MsiKnownPath $DataDir
        if (Test-Path -LiteralPath $f) {
            $j = [IO.File]::ReadAllText($f) | ConvertFrom-Json
            foreach ($p in $j.PSObject.Properties) { $h[$p.Name.ToLowerInvariant()] = @($p.Value | ForEach-Object { [string]$_ }) }
        }
    } catch { }
    return $h
}

function Add-MsiKnown([string]$DataDir, [string]$Id, [string[]]$Components) {
    $h = Read-MsiKnown $DataDir
    $k = $Id.ToLowerInvariant()
    $h[$k] = @(@($h[$k]) + @($Components) | Where-Object { $_ } | Sort-Object -Unique)
    $o = [ordered]@{}
    foreach ($key in ($h.Keys | Sort-Object)) { $o[$key] = @($h[$key]) }
    try { [IO.File]::WriteAllText((Get-MsiKnownPath $DataDir), ($o | ConvertTo-Json -Depth 3), (New-Object System.Text.UTF8Encoding $false)) } catch { }
}

function Get-BrokenMsiPackages([string]$Root, [string[]]$Ids, $Known = $null) {
    # Für jedes MSI-basierte Paket: Meldet Windows Installer fehlende Dateien?
    # (Typischer Fall: Das Programm war während eines Updates geöffnet – nach dem Neustart fehlen Dateien.)
    # Nicht gezählt werden Komponenten ohne Dateipfad (z. B. .NET-Assemblies im GAC), bekannte gewollte Lücken
    # ($MsiByDesign) und Komponenten, die nach einer erfolgreichen Reparatur weiterhin fehlten ($Known).
    if ($null -eq $Known) { $Known = @{} }
    $res = New-Object System.Collections.Generic.List[object]
    $metaRoot = Join-Path $Root '.chocolatey'
    $list = @(Get-ChildItem -LiteralPath $metaRoot -Directory -ErrorAction SilentlyContinue)
    foreach ($id in $Ids) {
        $codes = Get-PackageMsiCodes $Root $id $list
        if ($codes.Count -eq 0) { continue }
        $ignore = @($MsiByDesign) + @($Known[$id.ToLowerInvariant()])
        $all = @(); $missing = @()
        foreach ($c in $codes) { $all += @([ChocoGui.MsiCheck]::MissingComponents($c)) }
        foreach ($m in $all) {
            $comp, $path = $m -split "`t", 2
            if (-not $path -and -not $comp.StartsWith('Feature:')) { continue }
            if ($ignore -contains $comp) { continue }
            $missing += [pscustomobject]@{ Component = $comp; Path = $path }
        }
        $files = @($missing | ForEach-Object { if ($_.Path) { Split-Path -Leaf $_.Path } else { $_.Component } } | Select-Object -Unique)
        $res.Add([pscustomobject]@{ Id = $id; Broken = ($missing.Count -gt 0); Components = @($missing | ForEach-Object { $_.Component }); Files = $files })
    }
    return ,$res.ToArray()
}

function Get-PkgMatchInfo([string]$Root, [string]$Id, [string]$Title) {
    # Programmordner und Anzeigenamen eines Pakets – damit lassen sich laufende Programme zuordnen
    $cand  = New-Object System.Collections.Generic.List[string]
    $names = New-Object System.Collections.Generic.List[string]
    if ($Title) { $names.Add($Title) }
    $metaRoot = Join-Path $Root '.chocolatey'
    if (Test-Path -LiteralPath $metaRoot) {
        $meta = Get-PkgMetaDir $Root $Id
        if ($meta) {
            $f = Join-Path $meta.FullName '.deploymentLocation'
            if (Test-Path -LiteralPath $f) { try { $cand.Add([System.IO.File]::ReadAllText($f)) } catch { } }
            $f = Join-Path $meta.FullName '.registry'
            if (Test-Path -LiteralPath $f) {
                try {
                    $x = New-Object System.Xml.XmlDocument
                    $x.Load($f)
                    foreach ($k in $x.SelectNodes('//key')) {
                        $dn = $k.GetAttribute('displayName')
                        if ($dn) { $names.Add($dn) }
                        foreach ($tag in 'InstallLocation', 'DisplayIcon', 'UninstallString') {
                            $n = $k.SelectSingleNode($tag)
                            if ($n -and $n.InnerText) { $cand.Add($n.InnerText) }
                        }
                        $kp = $k.SelectSingleNode('KeyPath')
                        if ($kp -and $kp.InnerText) {
                            try {
                                $live = Get-ItemProperty -LiteralPath ('Registry::' + $kp.InnerText) -ErrorAction Stop
                                foreach ($v in $live.InstallLocation, $live.DisplayIcon) { if ($v) { $cand.Add([string]$v) } }
                            } catch { }
                        }
                    }
                } catch { }
            }
        }
    }
    $cand.Add((Join-Path $Root ('lib\' + $Id)))

    $winDir = $env:windir.TrimEnd('\')
    $dirs = New-Object System.Collections.Generic.List[string]
    foreach ($c in $cand) {
        $d = ([string]$c).Trim()
        if (-not $d -or $d -match '(?i)msiexec') { continue }
        $m = [regex]::Match($d, '(?i)^"?([a-z]:\\[^"]*?\.(exe|ico|dll))"?')
        if ($m.Success) { $d = Split-Path -Parent $m.Groups[1].Value }
        $d = $d.Trim('"').TrimEnd('\')
        if ($d -notmatch '^(?i)[a-z]:\\') { continue }
        if ((Split-Path -Leaf $d) -match '^(?i)(uninstall|uninst|_uninst)$') { $d = Split-Path -Parent $d }
        $depth = @($d.Substring(3).Split('\') | Where-Object { $_ }).Count
        if ($depth -lt 2 -or $d.StartsWith($winDir, [StringComparison]::OrdinalIgnoreCase)) { continue }
        if ((Split-Path -Leaf $d) -match '^(?i)(common files|microsoft|windowsapps)$') { continue }
        if (-not (Test-Path -LiteralPath $d -PathType Container)) { continue }
        if (-not $dirs.Contains($d)) { $dirs.Add($d) }
    }
    $norm = New-Object System.Collections.Generic.List[string]
    foreach ($n in $names) { $nn = Get-NormName $n; if ($nn.Length -ge 3 -and -not $norm.Contains($nn)) { $norm.Add($nn) } }
    return [pscustomobject]@{ Id = $Id; Dirs = $dirs.ToArray(); Names = $norm.ToArray() }
}

function Find-PackageProcesses {
    # Laufende Programme (in Benutzersitzungen), die zu den Paketen gehören: über den Programmordner
    # oder über den Produktnamen der .exe (z. B. "Nextcloud", "Mozilla Firefox").
    param($Infos, $StartedAfter = $null, [switch]$ElevatedOnly)
    $result = New-Object System.Collections.Generic.List[object]
    $winDir = $env:windir.TrimEnd('\') + '\'
    $products = @{}
    $procs = @(Get-CimInstance Win32_Process -Property ProcessId, Name, ExecutablePath, CreationDate, SessionId -ErrorAction SilentlyContinue)
    foreach ($p in $procs) {
        $path = [string]$p.ExecutablePath
        if (-not $path -or $p.SessionId -eq 0 -or $p.ProcessId -eq $PID) { continue }
        if ($path.StartsWith($winDir, [StringComparison]::OrdinalIgnoreCase)) { continue }
        if ($StartedAfter -and $p.CreationDate -and $p.CreationDate -lt $StartedAfter) { continue }
        foreach ($info in @($Infos)) {
            if (-not $info) { continue }
            $hit = $false
            foreach ($d in $info.Dirs) { if ($path.StartsWith($d + '\', [StringComparison]::OrdinalIgnoreCase)) { $hit = $true; break } }
            if (-not $hit -and $info.Names.Count -gt 0) {
                if (-not $products.ContainsKey($path)) {
                    $pn = ''
                    try { $pn = Get-NormName ([System.Diagnostics.FileVersionInfo]::GetVersionInfo($path).ProductName) } catch { }
                    $products[$path] = $pn
                }
                $pn = $products[$path]
                if ($pn.Length -ge 4) {
                    foreach ($n in $info.Names) { if ((' ' + $n + ' ').Contains(' ' + $pn + ' ')) { $hit = $true; break } }
                }
            }
            if ($hit) {
                $elev = -1
                if ('ChocoGui.Native' -as [type]) { $elev = [ChocoGui.Native]::IsProcessElevated([int]$p.ProcessId) }
                if (-not $ElevatedOnly -or $elev -eq 1) {
                    $result.Add([pscustomobject]@{ Id = $info.Id; Pid = [int]$p.ProcessId; Name = [string]$p.Name; Path = $path; Elevated = ($elev -eq 1) })
                }
                break
            }
        }
    }
    return ,$result.ToArray()
}

function Stop-PackageProcesses([int[]]$Pids, [int]$WaitSec = 8) {
    # Erst höflich schließen (wie Klick auf X), dann beenden
    $procs = @(foreach ($id in $Pids) { try { [System.Diagnostics.Process]::GetProcessById($id) } catch { } })
    $asked = @()
    foreach ($p in $procs) { try { if ($p.CloseMainWindow()) { $asked += $p } } catch { } }
    $until = (Get-Date).AddSeconds($WaitSec)
    while ($asked.Count -gt 0 -and (Get-Date) -lt $until) {
        if (-not ($asked | Where-Object { -not $_.HasExited })) { break }
        Start-Sleep -Milliseconds 250
    }
    $closed = 0; $killed = 0; $failed = 0
    foreach ($p in $procs) {
        if ($p.HasExited) { $closed++; continue }
        try { $p.Kill(); [void]$p.WaitForExit(5000); $killed++ } catch { $failed++ }
    }
    return [pscustomobject]@{ Closed = $closed; Killed = $killed; Failed = $failed }
}

function Get-ShortText {
    param([string]$Text)
    if (-not $Text) { return '' }
    $t = $Text -replace '!\[[^\]]*\]\([^)]*\)', '' -replace '\[([^\]]+)\]\([^)]*\)', '$1' -replace '[*#>`]+', ''
    $first = $t -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -notmatch '^-{3,}$' } | Select-Object -First 1
    if (-not $first) { return '' }
    if ($first.Length -gt 220) { $first = $first.Substring(0, 217) + '...' }
    return $first
}

function Get-Url {
    param([string]$Url, [int]$Timeout = 25000)
    $req = [System.Net.HttpWebRequest]::Create($Url)
    $req.Timeout = $Timeout
    $req.ReadWriteTimeout = $Timeout
    $req.UserAgent = 'ChocoGui-SoftwareCenter'
    if ($req.Proxy) { $req.Proxy.Credentials = [System.Net.CredentialCache]::DefaultNetworkCredentials }
    $resp = $req.GetResponse()
    try {
        $sr = New-Object System.IO.StreamReader($resp.GetResponseStream(), [System.Text.Encoding]::UTF8)
        return $sr.ReadToEnd()
    } finally { $resp.Close() }
}

function Read-Feed {
    param([string]$Text)
    $xml = New-Object System.Xml.XmlDocument
    $xml.LoadXml($Text)
    $ns = New-Object System.Xml.XmlNamespaceManager($xml.NameTable)
    $ns.AddNamespace('a', 'http://www.w3.org/2005/Atom')
    $ns.AddNamespace('m', 'http://schemas.microsoft.com/ado/2007/08/dataservices/metadata')
    $ns.AddNamespace('d', 'http://schemas.microsoft.com/ado/2007/08/dataservices')
    $out = New-Object System.Collections.Generic.List[object]
    foreach ($e in $xml.SelectNodes('/a:feed/a:entry', $ns)) {
        $idNode = $e.SelectSingleNode('a:title', $ns)
        if (-not $idNode) { continue }
        $pr = $e.SelectSingleNode('m:properties', $ns)
        $title = ''; $version = ''; $downloads = 0; $desc = ''; $status = ''; $scan = ''; $flag = ''
        if ($pr) {
            $n = $pr.SelectSingleNode('d:Title', $ns);             if ($n) { $title = $n.InnerText }
            $n = $pr.SelectSingleNode('d:Version', $ns);           if ($n) { $version = $n.InnerText }
            $n = $pr.SelectSingleNode('d:DownloadCount', $ns);     if ($n) { [long]::TryParse($n.InnerText, [ref]$downloads) | Out-Null }
            $n = $pr.SelectSingleNode('d:Description', $ns);       if ($n) { $desc = $n.InnerText }
            $n = $pr.SelectSingleNode('d:PackageStatus', $ns);     if ($n) { $status = $n.InnerText }
            $n = $pr.SelectSingleNode('d:PackageScanStatus', $ns); if ($n) { $scan = $n.InnerText }
            $n = $pr.SelectSingleNode('d:PackageScanFlagResult', $ns); if ($n) { $flag = $n.InnerText }
        }
        $sumNode = $e.SelectSingleNode('a:summary', $ns)
        $summary = if ($sumNode) { $sumNode.InnerText.Trim() } else { '' }
        if (-not $summary) { $summary = Get-ShortText $desc }
        $out.Add([pscustomobject]@{ Id = $idNode.InnerText; Title = $title; Summary = $summary; Version = $version; Downloads = $downloads; Status = $status; Scan = $scan; Flag = $flag })
    }
    return $out
}

function Get-CatalogInfo([string]$Id) {
    # Neueste Version, Titel und Freigabestatus eines Pakets im Chocolatey-Katalog (wirft bei Netzwerkfehlern)
    $q = [Uri]::EscapeDataString($Id.ToLowerInvariant().Replace("'", "''"))
    $entries = @(Read-Feed (Get-Url "https://community.chocolatey.org/api/v2/Packages()?`$filter=IsLatestVersion%20and%20tolower(Id)%20eq%20'$q'" 15000))
    if ($entries.Count -gt 0) { return $entries[0] }
    return $null
}

function Test-Approved($Info) {
    # Freigegeben = Status "Approved" oder "Exempted" und kein ernster Virenscan-Befund.
    # Befund "Note" = einzelne Treffer, von den Moderatoren bei der Freigabe geprüft (typischer Fehlalarm) – kein Sperrgrund.
    # Unbekannt (offline) gilt ebenfalls nicht als Sperrgrund.
    if (-not $Info) { return $true }
    $minor = [string]$Info.Flag -in '', 'None', 'Note', 'Unknown'
    if ($Info.Scan -eq 'Flagged' -and -not $minor) { return $false }
    return ([string]$Info.Status -in 'Approved', 'Exempted', '')
}
'@
. ([scriptblock]::Create($SharedCode))
#endregion

#region ---------- Hintergrund-Arbeiter (läuft in eigenem Runspace) ----------
$WorkerBody = @'
$ErrorActionPreference = 'Continue'

function Invoke-Proc {
    # Führt ein Programm aus. Ende = Prozessende (nicht Ende der Ausgabe), optional mit Zeitlimit.
    param([string]$File, [string]$Arguments, [hashtable]$EnvVars, [switch]$Stream, [int]$TimeoutSec = 0)
    $runner = New-Object ChocoGui.ProcRunner
    if (-not $runner.Start($File, $Arguments, $EnvVars)) {
        if ($Log) { $Log.Enqueue("FEHLER: $File konnte nicht gestartet werden: $($runner.StartError)") }
        return [pscustomobject]@{ ExitCode = -1; Lines = @(); Error = $runner.StartError }
    }
    $prefix = $runner.ErrorPrefix
    $lines  = New-Object System.Collections.Generic.List[string]
    $errors = New-Object System.Collections.Generic.List[string]
    $timedOut = $false
    while ($true) {
        $finished = $runner.IsFinished
        foreach ($l in $runner.Drain(5000)) {
            if ($Stream) { $Log.Enqueue($l) }
            elseif ($l.StartsWith($prefix)) { $errors.Add($l.Substring($prefix.Length)) }
            else { $lines.Add($l) }
        }
        if ($finished) { break }
        if ($TimeoutSec -gt 0 -and $runner.SecondsRunning -gt $TimeoutSec) {
            if ($Log) { $Log.Enqueue("FEHLER: Zeitüberschreitung nach $TimeoutSec Sekunden – der Vorgang wird beendet.") }
            $runner.Kill()
            $timedOut = $true
            $TimeoutSec = 0
        }
        Start-Sleep -Milliseconds 100
    }
    $code = $runner.ExitCode
    if ($timedOut) { $code = -2 }
    return [pscustomobject]@{ ExitCode = $code; Lines = $lines.ToArray(); Error = ($errors -join "`n") }
}

function Search-Api {
    param([string]$Term)
    $q = [Uri]::EscapeDataString($Term.Replace("'", "''"))
    $url = "https://community.chocolatey.org/api/v2/Search()?`$filter=IsLatestVersion&`$orderby=DownloadCount%20desc&`$top=60&searchTerm='$q'&targetFramework=''&includePrerelease=false"
    return (Read-Feed (Get-Url $url))
}

switch ($Kind) {
    'query' { return (Invoke-Proc -File $P.File -Arguments $P.Args -TimeoutSec 900) }

    'search' {
        $items = New-Object System.Collections.Generic.List[object]
        $apiError = $null
        try {
            foreach ($x in (Search-Api $P.Term)) { $items.Add($x) }
        } catch {
            $apiError = $_.Exception.Message
            if ($_.Exception.InnerException) { $apiError = $_.Exception.InnerException.Message }
        }
        if ($apiError -and $P.File) {
            $term = $P.Term -replace '["\\]', ''
            $r = Invoke-Proc -File $P.File -Arguments ("search `"$term`" -r --page-size=50") -TimeoutSec 180
            foreach ($l in $r.Lines) {
                if ($l -match '^([^|\s]+)\|([^|\s]+)$') {
                    $items.Add([pscustomobject]@{ Id = $matches[1]; Title = ''; Summary = ''; Version = $matches[2]; Downloads = 0 })
                }
            }
        }
        return [pscustomobject]@{ Items = $items.ToArray(); Error = $apiError }
    }

    'catalog' {
        # Katalogdaten je Paket: Titel, Kurzbeschreibung, neueste Version und Freigabestatus (wird zwischengespeichert)
        $res = New-Object System.Collections.Generic.List[object]
        $fails = 0
        foreach ($id in $P.Ids) {
            try {
                $x = Get-CatalogInfo ([string]$id)
                if ($x) {
                    $res.Add([pscustomobject]@{ Id = [string]$id; Found = $true; Title = $x.Title; Summary = $x.Summary; Version = $x.Version; Status = $x.Status; Scan = $x.Scan; Flag = $x.Flag })
                } else {
                    $res.Add([pscustomobject]@{ Id = [string]$id; Found = $false; Title = ''; Summary = ''; Version = ''; Status = 'NotFound'; Scan = '' })
                }
            } catch {
                $fails++
                if ($fails -ge 2) { break }
            }
        }
        return [pscustomobject]@{ Items = $res.ToArray() }
    }

    'foreign' {
        # Programme in "Apps & Features", die NICHT über Chocolatey installiert wurden (für den Umstieg)
        $managed = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach ($f in (Get-ChildItem -LiteralPath (Join-Path $P.Root '.chocolatey') -Filter '.registry' -Recurse -Force -ErrorAction SilentlyContinue)) {
            try {
                $x = New-Object System.Xml.XmlDocument; $x.Load($f.FullName)
                foreach ($kp in $x.SelectNodes('//key/KeyPath')) { if ($kp.InnerText) { [void]$managed.Add((Split-Path -Leaf $kp.InnerText)) } }
            } catch { }
        }
        $res = New-Object System.Collections.Generic.List[object]
        $roots = @(
            @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'machine'),
            @('HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall', 'machine'),
            @('HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'user'))
        foreach ($r in $roots) {
            foreach ($k in (Get-ChildItem -LiteralPath $r[0] -ErrorAction SilentlyContinue)) {
                try {
                    $v = Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction Stop
                    if (-not $v.DisplayName -or $v.SystemComponent -eq 1 -or $v.ParentKeyName -or $v.ReleaseType) { continue }
                    if ($managed.Contains($k.PSChildName)) { continue }
                    $res.Add([pscustomobject]@{ Name = [string]$v.DisplayName; Version = [string]$v.DisplayVersion; Publisher = [string]$v.Publisher; Key = $k.PSChildName; Scope = $r[1] })
                } catch { }
            }
        }
        return [pscustomobject]@{ Items = $res.ToArray() }
    }

    'cleanup' {
        $cleaner = Find-Cleaner -Root $P.Root
        if (-not $cleaner) {
            $Log.Enqueue('choco-cleaner ist noch nicht installiert und wird jetzt eingerichtet ...')
            [void](Invoke-Proc -File $P.File -Arguments 'install choco-cleaner -y --no-progress' -Stream -TimeoutSec 900)
            $cleaner = Find-Cleaner -Root $P.Root
        }
        if (-not $cleaner) {
            $Log.Enqueue('FEHLER: choco-cleaner wurde nicht gefunden – Aufräumen übersprungen.')
            return [pscustomobject]@{ ExitCode = -1; Lines = @(); Error = 'choco-cleaner nicht gefunden' }
        }
        $envVars = @{}
        $parent = Split-Path -Parent $cleaner
        if ((Split-Path -Leaf $parent) -eq 'BCURRAN3') { $envVars['ChocolateyToolsLocation'] = Split-Path -Parent $parent }
        if ($P.Root) { $envVars['ChocolateyInstall'] = $P.Root }
        $Log.Enqueue("> $cleaner")
        return (Invoke-Proc -File $P.PsExe -Arguments ("-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$cleaner`"") -EnvVars $envVars -Stream -TimeoutSec 900)
    }

    'bootstrap' {
        $cmd = "[System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072; iex ((New-Object System.Net.WebClient).DownloadString('https://community.chocolatey.org/install.ps1'))"
        $encoded = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($cmd))
        return (Invoke-Proc -File $P.PsExe -Arguments "-NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand $encoded" -Stream -TimeoutSec 1200)
    }

    'deps' {
        # Abhängigkeiten aller installierten Pakete aus den .nuspec-Dateien ("paket|abhängigkeit")
        $res = New-Object System.Collections.Generic.List[string]
        foreach ($d in (Get-ChildItem -LiteralPath (Join-Path $P.Root 'lib') -Directory -ErrorAction SilentlyContinue)) {
            $n = Join-Path $d.FullName ($d.Name + '.nuspec')
            if (-not (Test-Path -LiteralPath $n)) { continue }
            try {
                foreach ($m in [regex]::Matches([System.IO.File]::ReadAllText($n), '<dependency\s+id="([^"]+)"', 'IgnoreCase')) { $res.Add($d.Name + '|' + $m.Groups[1].Value) }
            } catch { }
        }
        return [pscustomobject]@{ Items = $res.ToArray() }
    }

    'procs' {
        # Laufende Programme zu den Paketen finden
        $infos = @(foreach ($pk in @($P.Pkgs)) { Get-PkgMatchInfo $P.Root $pk.Id $pk.Title })
        $found = Find-PackageProcesses -Infos $infos -StartedAfter $P.StartedAfter -ElevatedOnly:([bool]$P.ElevatedOnly)
        return [pscustomobject]@{ Items = $found }
    }

    'closeprocs' { return (Stop-PackageProcesses -Pids $P.Pids -WaitSec 8) }

    'health' { return [pscustomobject]@{ Items = (Get-BrokenMsiPackages $P.Root $P.Ids (Read-MsiKnown $P.DataDir)) } }

    'taskinfo' {
        $t = Get-ScheduledTask -TaskName $P.TaskName -TaskPath $P.TaskPath -ErrorAction SilentlyContinue
        if (-not $t) { return [pscustomobject]@{ Exists = $false } }
        # Das Auto-Update-Skript aktuell halten (z. B. nach einer neuen Version des Software-Centers)
        $updated = $false
        try {
            $cur = $(if (Test-Path -LiteralPath $P.ScriptPath) { [System.IO.File]::ReadAllText($P.ScriptPath) } else { '' })
            if ($cur -ne $P.ScriptText) {
                if (Test-Path -LiteralPath $P.ScriptPath) { Remove-Item -LiteralPath $P.ScriptPath -Force }
                [System.IO.File]::WriteAllText($P.ScriptPath, $P.ScriptText, (New-Object System.Text.UTF8Encoding($true)))
                $updated = $true
            }
        } catch { }
        $i = $null
        try { $i = $t | Get-ScheduledTaskInfo -ErrorAction Stop } catch { }
        return [pscustomobject]@{
            Exists = $true; State = [string]$t.State; ScriptUpdated = $updated
            NextRun = $(if ($i) { $i.NextRunTime } else { $null }); LastRun = $(if ($i) { $i.LastRunTime } else { $null })
        }
    }

    'task' {
        # Aufgabe für automatische Updates anlegen/ändern (als SYSTEM) oder entfernen
        try {
            if ($P.Enable) {
                $dir = Split-Path -Parent $P.ScriptPath
                if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
                if (Test-Path -LiteralPath $P.ScriptPath) { Remove-Item -LiteralPath $P.ScriptPath -Force }
                [System.IO.File]::WriteAllText($P.ScriptPath, $P.ScriptText, (New-Object System.Text.UTF8Encoding($true)))
                $action = New-ScheduledTaskAction -Execute $P.PsExe -Argument ('-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $P.ScriptPath + '"')
                if ($P.Weekly) { $trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek $P.Day -At $P.Time }
                else { $trigger = New-ScheduledTaskTrigger -Daily -At $P.Time }
                $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable:([bool]$P.CatchUp) -AllowStartIfOnBatteries:([bool]$P.Battery) `
                            -DontStopIfGoingOnBatteries:([bool]$P.Battery) -ExecutionTimeLimit (New-TimeSpan -Hours 4) -MultipleInstances IgnoreNew
                $principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
                Register-ScheduledTask -TaskName $P.TaskName -TaskPath $P.TaskPath -Action $action -Trigger $trigger -Settings $settings `
                    -Principal $principal -Description $P.Description -Force -ErrorAction Stop | Out-Null
            } else {
                if (Get-ScheduledTask -TaskName $P.TaskName -TaskPath $P.TaskPath -ErrorAction SilentlyContinue) {
                    Unregister-ScheduledTask -TaskName $P.TaskName -TaskPath $P.TaskPath -Confirm:$false -ErrorAction Stop
                }
            }
            return [pscustomobject]@{ Ok = $true; Error = '' }
        } catch {
            return [pscustomobject]@{ Ok = $false; Error = $_.Exception.Message }
        }
    }

    'taskrun' {
        try { Start-ScheduledTask -TaskName $P.TaskName -TaskPath $P.TaskPath -ErrorAction Stop; return [pscustomobject]@{ Ok = $true; Error = '' } }
        catch { return [pscustomobject]@{ Ok = $false; Error = $_.Exception.Message } }
    }
}
'@
$WorkerScript = 'param([string]$Kind, [hashtable]$P, $Log)' + "`r`n" + $SharedCode + "`r`n" + $WorkerBody
#endregion

#region ---------- Skript für automatische Updates (wird nach "Programme\SoftwareCenter" geschrieben) ----------
$AutoUpdateBody = @'
$ErrorActionPreference = 'Continue'
if (-not $DataDir) { $DataDir = Join-Path $env:ProgramData 'SoftwareCenter' }
if (-not (Test-Path -LiteralPath $DataDir)) { New-Item -ItemType Directory -Path $DataDir -Force | Out-Null }
$logFile    = Join-Path $DataDir 'SoftwareCenter.log'
$statusFile = Join-Path $DataDir 'autoupdate-status.json'
$utf8       = New-Object System.Text.UTF8Encoding($false)
$psExe      = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'

function Write-AutoLog([string]$Message) {
    $line = '[{0:yyyy-MM-dd HH:mm:ss}] [Auto-Update] {1}' -f (Get-Date), $Message
    try { [System.IO.File]::AppendAllText($logFile, $line + "`r`n", $utf8) } catch { }
}

function Save-AutoStatus($S) {
    try { [System.IO.File]::WriteAllText($statusFile, ($S | ConvertTo-Json -Depth 4), $utf8) } catch { }
}

function Invoke-Logged([string]$Exe, [string]$Arguments, [int]$TimeoutSec, [switch]$NoLog) {
    # Ausgabe in Dateien umleiten: so kann ein vom Installer gestartetes Programm nichts blockieren
    $out = Join-Path $DataDir 'autoupdate-ausgabe.txt'
    $err = Join-Path $DataDir 'autoupdate-fehler.txt'
    $p = Start-Process -FilePath $Exe -ArgumentList $Arguments -RedirectStandardOutput $out -RedirectStandardError $err -NoNewWindow -PassThru
    $null = $p.Handle
    if (-not $p.WaitForExit($TimeoutSec * 1000)) {
        Write-AutoLog "Zeitüberschreitung nach $TimeoutSec Sekunden – der Vorgang wird beendet."
        & (Join-Path $env:SystemRoot 'System32\taskkill.exe') /PID $p.Id /T /F | Out-Null
        [void]$p.WaitForExit(10000)
    }
    $enc = [System.Text.Encoding]::GetEncoding([System.Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage)
    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($f in $out, $err) {
        if (-not (Test-Path -LiteralPath $f)) { continue }
        try {
            $fs = New-Object System.IO.FileStream($f, 'Open', 'Read', 'ReadWrite')
            $sr = New-Object System.IO.StreamReader($fs, $enc)
            foreach ($l in ($sr.ReadToEnd() -split "`r?`n")) { if ($l.Trim() -and $l -notmatch '^\s*Progress:') { $lines.Add($l) } }
            $sr.Close()
        } catch { }
        Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue
    }
    if ($lines.Count -gt 0 -and -not $NoLog) { try { [System.IO.File]::AppendAllText($logFile, ($lines -join "`r`n") + "`r`n", $utf8) } catch { } }
    return [pscustomobject]@{ ExitCode = $p.ExitCode; Lines = $lines.ToArray() }
}

function Get-ExtraArgs([string]$Id, [string]$InstallArgs) {
    # Paket-Parameter aus programme.json (z. B. /NoAutoUpdate) übernehmen
    $pp = ''; $ia = $InstallArgs
    $cfg = $PkgParams[$Id.ToLowerInvariant()]
    if ($cfg) {
        if ($cfg[0]) { $pp = $cfg[0] }
        if ($cfg[1]) { $ia = ($cfg[1] + ' ' + $ia).Trim() }
    }
    $a = ''
    if ($pp) { $a += ' --params="''' + $pp.Replace('"', '') + '''"' }
    if ($ia) { $a += ' --install-arguments="''' + $ia.Replace('"', '') + '''"' }
    return $a
}

$status = [ordered]@{
    laeuft = $true; pid = $PID; start = (Get-Date).ToString('s'); ende = ''; ergebnis = ''
    aktualisiert = @(); repariert = @(); fehlgeschlagen = @(); uebersprungen = @(); version = $AutoVersion
}
Save-AutoStatus $status
Write-AutoLog "==== Automatische Updates gestartet (Software-Center $AutoVersion) ===="
try {
    if (-not $ChocoExe) {
        foreach ($r in @([Environment]::GetEnvironmentVariable('ChocolateyInstall', 'Machine'), (Join-Path $env:ProgramData 'chocolatey'))) {
            if (-not $r) { continue }
            foreach ($c in (Join-Path $r 'choco.exe'), (Join-Path $r 'bin\choco.exe')) { if (Test-Path -LiteralPath $c) { $ChocoExe = $c; break } }
            if ($ChocoExe) { break }
        }
    }
    if (-not $ChocoExe) { throw 'Chocolatey wurde nicht gefunden.' }
    $root = Split-Path -Parent $ChocoExe
    if ((Split-Path -Leaf $root) -eq 'bin') { $root = Split-Path -Parent $root }

    # Läuft gerade ein anderer choco-Vorgang (z. B. im Software-Center)? Dann bis zu 30 Minuten warten.
    $until = (Get-Date).AddMinutes(30)
    while ((Get-Process -Name choco -ErrorAction SilentlyContinue) -and (Get-Date) -lt $until) { Start-Sleep -Seconds 15 }

    $r = Invoke-Logged $ChocoExe 'outdated -r --ignore-pinned --ignore-unfound' 900
    $ids = New-Object System.Collections.Generic.List[string]
    foreach ($l in $r.Lines) { if ($l -match '^([^|\s]+)\|[^|]*\|[^|\s]+\|false\s*$') { $ids.Add($matches[1]) } }

    # Beschädigte MSI-Installationen finden (z. B. LibreOffice, das während eines Updates geöffnet war).
    # Hat ein solches Paket ohnehin ein Update, schreibt das Update alle Dateien neu – dann ist keine Reparatur nötig.
    $r2 = Invoke-Logged $ChocoExe 'list -r' 300 -NoLog
    $installed = @(foreach ($l in $r2.Lines) { if ($l -match '^([^|\s]+)\|') { $matches[1] } })
    $brokenInfo = @(Get-BrokenMsiPackages $root $installed (Read-MsiKnown $DataDir) | Where-Object { $_.Broken })
    foreach ($b in $brokenInfo) { Write-AutoLog ('Beschädigte Installation erkannt: {0} – fehlende Dateien: {1}' -f $b.Id, ((@($b.Files) | Select-Object -First 5) -join ', ')) }
    $broken = @($brokenInfo | ForEach-Object { $_.Id })
    $repair = @($broken | Where-Object { -not ($ids -contains $_) })
    if ($ids.Count -eq 0 -and $repair.Count -eq 0) { $status.ergebnis = 'Alle Programme sind aktuell.'; return }

    # Geöffnete Programme überspringen – sie kommen beim nächsten Mal dran (Systemkomponenten immer bearbeiten)
    $cand = @(@($ids) + $repair)
    $infos = @(foreach ($id in $cand) { if (-not (Test-SystemId $id $ExtraSystem)) { Get-PkgMatchInfo $root $id '' } })
    $skip = [ordered]@{}
    foreach ($pr in @(Find-PackageProcesses -Infos $infos)) {
        $base = $pr.Id -replace '(?i)\.(install|portable)$', ''
        foreach ($x in $cand) {
            if (($x -ieq $base -or $x -ieq "$base.install" -or $x -ieq "$base.portable") -and -not $skip.Contains($x)) { $skip[$x] = $pr.Name }
        }
    }
    $status.uebersprungen = @(foreach ($k in $skip.Keys) { "$k (geöffnet: $($skip[$k]))" })
    foreach ($s in $status.uebersprungen) { Write-AutoLog "Übersprungen: $s" }
    $todo = @($ids | Where-Object { -not $skip.Contains($_) })
    $todoRepair = @($repair | Where-Object { -not $skip.Contains($_) })

    # Chocolatey und choco-cleaner immer zuerst und für sich aktualisieren
    $selfIds = @($todo | Where-Object { $_ -in 'chocolatey', 'choco-cleaner' })
    $todo = @($todo | Where-Object { $_ -notin 'chocolatey', 'choco-cleaner' })

    # Nur Pakete installieren, die von den Chocolatey-Moderatoren freigegeben sind
    $blocked = @()
    $todo = @(foreach ($id in $todo) {
        $info = $null
        try { $info = Get-CatalogInfo $id } catch { }
        if (Test-Approved $info) { $id } else { $blocked += "$id (nicht freigegeben: $($info.Status) $($info.Scan))".Trim() }
    })
    foreach ($b in $blocked) { Write-AutoLog "Übersprungen: $b" }
    $status.uebersprungen = @($status.uebersprungen) + $blocked
    if ($selfIds.Count -eq 0 -and $todo.Count -eq 0 -and $todoRepair.Count -eq 0) { $status.ergebnis = 'Nichts erledigt – die betroffenen Programme waren geöffnet oder nicht freigegeben.'; return }

    $ok = @(); $bad = @(); $rep = @()
    foreach ($batch in @(, $selfIds) + @(, $todo)) {
        if (@($batch).Count -eq 0) { continue }
        Write-AutoLog ('Aktualisiere: ' + ($batch -join ', '))
        $r = Invoke-Logged $ChocoExe ('upgrade ' + (($batch | ForEach-Object { '"' + $_ + '"' }) -join ' ') + ' -y --no-progress') 10800
        foreach ($l in $r.Lines) {
            if ($l -match '(?i)The upgrade of (\S+) was successful') { $ok += $matches[1] }
            elseif ($l -match '^\s*-\s+(\S+)\s+\(exited\s+(-?\d+)\)') { $bad += "$($matches[1]) (Code $($matches[2]))" }
        }
    }
    foreach ($id in $todoRepair) {
        # Erzwungene Neuinstallation; REINSTALL=ALL REINSTALLMODE=vamus schreibt bei MSI alle Dateien neu
        Write-AutoLog "Repariere: $id"
        $rr = Invoke-Logged $ChocoExe ('install "' + $id + '" -y --force --no-progress' + (Get-ExtraArgs $id 'REINSTALL=ALL REINSTALLMODE=vamus')) 7200
        if ($rr.ExitCode -in 0, 1641, 3010) {
            $rep += $id
            # Fehlen nach der erfolgreichen Reparatur immer noch Dateien, entfernt das Setup sie selbst – künftig ignorieren
            $after = @(Get-BrokenMsiPackages $root @($id) (Read-MsiKnown $DataDir) | Where-Object { $_.Broken })
            foreach ($a in $after) {
                Add-MsiKnown $DataDir $a.Id $a.Components
                Write-AutoLog ('Nach der Reparatur fehlen bei {0} weiterhin: {1} – das Installationsprogramm entfernt diese Dateien offenbar selbst. Sie gelten künftig nicht mehr als Schaden.' -f $a.Id, (@($a.Files) -join ', '))
            }
        } else { $bad += "$id (Reparatur, Code $($rr.ExitCode))" }
    }
    $status.aktualisiert = $ok
    $status.repariert = $rep
    $status.fehlgeschlagen = $bad
    if ($ok.Count -gt 0 -or $rep.Count -gt 0) {
        $cleaner = Find-Cleaner $root
        if ($cleaner) {
            Write-AutoLog 'Aufräumen mit choco-cleaner …'
            [void](Invoke-Logged $psExe ('-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $cleaner + '"') 900)
        }
    }
    $parts = @("$($ok.Count) aktualisiert")
    if ($rep.Count -gt 0)  { $parts += "$($rep.Count) repariert" }
    if ($bad.Count -gt 0)  { $parts += "$($bad.Count) fehlgeschlagen" }
    if (@($status.uebersprungen).Count -gt 0) { $parts += "$(@($status.uebersprungen).Count) übersprungen" }
    $status.ergebnis = ($parts -join ', ') + '.'
} catch {
    $status.ergebnis = 'Fehler: ' + $_.Exception.Message
    Write-AutoLog $status.ergebnis
} finally {
    $status.laeuft = $false
    $status.ende = (Get-Date).ToString('s')
    Save-AutoStatus $status
    Write-AutoLog ('==== Automatische Updates beendet: ' + $status.ergebnis + ' ====')
}
'@

function Get-AutoUpdateScriptText {
    $extra = (@($script:ExtraSystem) | Where-Object { $_ } | ForEach-Object { "'" + ([string]$_).Replace("'", "''") + "'" }) -join ', '
    # Paket-Parameter der empfohlenen Programme (für Reparaturen bei automatischen Updates)
    $params = (@($script:RecList) | Where-Object { $_.PackageParams -or $_.InstallArgs } | ForEach-Object {
        "'{0}' = @('{1}', '{2}')" -f $_.Key.Replace("'", "''"), ([string]$_.PackageParams).Replace("'", "''"), ([string]$_.InstallArgs).Replace("'", "''")
    }) -join '; '
    $head = @(
        "# Automatische Updates für Chocolatey – erzeugt vom Software-Center $AppVersion ($AppCopyright, $AppLicense).",
        '# Wird von der Aufgabenplanung als SYSTEM ausgeführt. Bitte nicht von Hand ändern – das Software-Center überschreibt die Datei.',
        'param([string]$ChocoExe = '''', [string]$DataDir = '''')',
        "`$AutoVersion = '$AppVersion'",
        "`$ExtraSystem = @($extra)",
        "`$PkgParams = @{$params}"
    ) -join "`r`n"
    return ($head + "`r`n" + $SharedCode + "`r`n" + $AutoUpdateBody)
}
#endregion

#region ---------- Oberfläche (XAML) ----------
$Xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Software-Center" Width="1200" Height="800" MinWidth="900" MinHeight="560"
        WindowStartupLocation="CenterScreen" Background="#F3F3F3"
        FontFamily="Segoe UI" FontSize="13" Foreground="#1B1B1B"
        UseLayoutRounding="True" SnapsToDevicePixels="True">
  <Window.Resources>
    <SolidColorBrush x:Key="Accent" Color="#005FB8"/>
    <SolidColorBrush x:Key="AccentHover" Color="#196EBF"/>
    <SolidColorBrush x:Key="AccentPressed" Color="#004A91"/>
    <SolidColorBrush x:Key="TextPrimary" Color="#1B1B1B"/>
    <SolidColorBrush x:Key="TextSecondary" Color="#5F5F5F"/>
    <SolidColorBrush x:Key="Stroke" Color="#E0E0E0"/>
    <FontFamily x:Key="IconFont">Segoe Fluent Icons, Segoe MDL2 Assets</FontFamily>
    <BooleanToVisibilityConverter x:Key="B2V"/>

    <Style x:Key="Icon" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="{StaticResource IconFont}"/>
      <Setter Property="FontSize" Value="16"/>
      <Setter Property="VerticalAlignment" Value="Center"/>
    </Style>

    <Style x:Key="PrimaryButton" TargetType="Button">
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="Background" Value="{StaticResource Accent}"/>
      <Setter Property="Padding" Value="16,6"/>
      <Setter Property="MinHeight" Value="32"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="5" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" RecognizesAccessKey="False"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="{StaticResource AccentHover}"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="bd" Property="Background" Value="{StaticResource AccentPressed}"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="bd" Property="Background" Value="#C4C4C4"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="SecondaryButton" TargetType="Button">
      <Setter Property="Foreground" Value="{StaticResource TextPrimary}"/>
      <Setter Property="Background" Value="White"/>
      <Setter Property="BorderBrush" Value="#D0D0D0"/>
      <Setter Property="Padding" Value="14,6,16,6"/>
      <Setter Property="MinHeight" Value="32"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="1" CornerRadius="5" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" RecognizesAccessKey="False"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#F4F4F4"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#EAEAEA"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter Property="Foreground" Value="#A0A0A0"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="SubtleButton" TargetType="Button">
      <Setter Property="Foreground" Value="{StaticResource TextSecondary}"/>
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Padding" Value="10,6"/>
      <Setter Property="MinHeight" Value="32"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="5" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" RecognizesAccessKey="False"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#EFEFEF"/>
                <Setter Property="Foreground" Value="{StaticResource TextPrimary}"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#E5E5E5"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="DarkButton" TargetType="Button">
      <Setter Property="Foreground" Value="#CCCCCC"/>
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Padding" Value="10,4"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="4" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" RecognizesAccessKey="False"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#3A3A3A"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter Property="Opacity" Value="0.35"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="SegButton" TargetType="RadioButton">
      <Setter Property="Foreground" Value="{StaticResource TextSecondary}"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="bd" Background="Transparent" CornerRadius="4" Width="36" Height="28">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#EFEFEF"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#E1ECF7"/>
                <Setter Property="Foreground" Value="{StaticResource Accent}"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Ein/Aus-Schalter im Windows-11-Stil -->
    <Style x:Key="Switch" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="{StaticResource TextPrimary}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <StackPanel Orientation="Horizontal" Background="Transparent">
              <Border x:Name="track" Width="40" Height="20" CornerRadius="10" BorderThickness="1" BorderBrush="#8A8A8A" Background="White"
                      VerticalAlignment="Center">
                <Ellipse x:Name="knob" Width="12" Height="12" Fill="#5F5F5F" HorizontalAlignment="Left" Margin="4,0,0,0"/>
              </Border>
              <ContentPresenter Margin="10,0,0,0" VerticalAlignment="Center" RecognizesAccessKey="False"/>
            </StackPanel>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="track" Property="BorderBrush" Value="#444444"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="track" Property="Background" Value="{StaticResource Accent}"/>
                <Setter TargetName="track" Property="BorderBrush" Value="{StaticResource Accent}"/>
                <Setter TargetName="knob" Property="Fill" Value="White"/>
                <Setter TargetName="knob" Property="HorizontalAlignment" Value="Right"/>
                <Setter TargetName="knob" Property="Margin" Value="0,0,4,0"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter Property="Opacity" Value="0.45"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Panel" TargetType="Border">
      <Setter Property="Background" Value="White"/>
      <Setter Property="BorderBrush" Value="#E3E3E3"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="CornerRadius" Value="8"/>
      <Setter Property="Padding" Value="22,18"/>
      <Setter Property="Margin" Value="0,0,0,12"/>
    </Style>

    <!-- Quadratische Symbolknöpfe (kleine Kacheln) -->
    <Style x:Key="IconSubtle" TargetType="Button" BasedOn="{StaticResource SubtleButton}">
      <Setter Property="Width" Value="30"/>
      <Setter Property="Height" Value="30"/>
      <Setter Property="MinHeight" Value="30"/>
      <Setter Property="Padding" Value="0"/>
    </Style>
    <Style x:Key="IconPrimary" TargetType="Button" BasedOn="{StaticResource PrimaryButton}">
      <Setter Property="Width" Value="30"/>
      <Setter Property="Height" Value="30"/>
      <Setter Property="MinHeight" Value="30"/>
      <Setter Property="Padding" Value="0"/>
      <Setter Property="Margin" Value="2,0,0,0"/>
    </Style>

    <!-- Umschalter für Varianten (z. B. Firefox ESR / aktuell) -->
    <Style x:Key="VariantButton" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="{StaticResource TextSecondary}"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="Transparent" CornerRadius="4" Padding="10,3">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" RecognizesAccessKey="False"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#EFEFEF"/>
              </Trigger>
              <DataTrigger Binding="{Binding IsCurrent}" Value="True">
                <Setter TargetName="bd" Property="Background" Value="{StaticResource Accent}"/>
                <Setter Property="Foreground" Value="White"/>
              </DataTrigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <DataTemplate x:Key="VariantSwitch">
      <Border Background="White" BorderBrush="#D0D0D0" BorderThickness="1" CornerRadius="5" Padding="1" HorizontalAlignment="Left">
        <ItemsControl ItemsSource="{Binding Variants}">
          <ItemsControl.ItemsPanel>
            <ItemsPanelTemplate>
              <StackPanel Orientation="Horizontal"/>
            </ItemsPanelTemplate>
          </ItemsControl.ItemsPanel>
          <ItemsControl.ItemTemplate>
            <DataTemplate>
              <Button Tag="variant" Style="{StaticResource VariantButton}" Content="{Binding Label}" ToolTip="{Binding Tip}"/>
            </DataTemplate>
          </ItemsControl.ItemTemplate>
        </ItemsControl>
      </Border>
    </DataTemplate>

    <!-- Warnschild "nicht freigegeben" mit Erklärung beim Darüberfahren -->
    <DataTemplate x:Key="ApprovalBadge">
      <Border Background="{Binding ApprovalBack}" CornerRadius="9" Padding="7,0,5,0" Height="18" VerticalAlignment="Center"
              ToolTipService.InitialShowDelay="150" ToolTipService.ShowDuration="60000">
        <Border.ToolTip>
          <ToolTip MaxWidth="380">
            <TextBlock Text="{Binding ApprovalTip}" TextWrapping="Wrap"/>
          </ToolTip>
        </Border.ToolTip>
        <StackPanel Orientation="Horizontal">
          <TextBlock Text="{Binding ApprovalText}" Foreground="{Binding ApprovalColor}" FontSize="11" FontWeight="SemiBold" VerticalAlignment="Center"/>
          <TextBlock Text="&#xE946;" FontFamily="{StaticResource IconFont}" FontSize="12" Foreground="{Binding ApprovalColor}"
                     Margin="5,0,0,0" VerticalAlignment="Center"/>
        </StackPanel>
      </Border>
    </DataTemplate>

    <Style x:Key="NavItem" TargetType="ToggleButton">
      <Setter Property="Foreground" Value="{StaticResource TextPrimary}"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="Margin" Value="0,1"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ToggleButton">
            <Border x:Name="bd" Background="Transparent" CornerRadius="6" Padding="12,9">
              <Grid>
                <Border x:Name="ind" Width="3" Height="16" CornerRadius="2" Background="{StaticResource Accent}"
                        HorizontalAlignment="Left" Margin="-12,0,0,0" Visibility="Hidden"/>
                <ContentPresenter VerticalAlignment="Center" HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}"/>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#EAEAEA"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#E3E3E3"/>
                <Setter TargetName="ind" Property="Visibility" Value="Visible"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="SearchBox" TargetType="TextBox">
      <Setter Property="Height" Value="36"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TextBox">
            <Border x:Name="bd" Background="White" BorderBrush="#CFCFCF" BorderThickness="1" CornerRadius="5">
              <Grid Margin="10,0">
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="Auto"/>
                  <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>
                <TextBlock Text="&#xE721;" FontFamily="{StaticResource IconFont}" FontSize="14" Foreground="#707070"
                           VerticalAlignment="Center" Margin="0,0,8,0"/>
                <ScrollViewer x:Name="PART_ContentHost" Grid.Column="1" VerticalAlignment="Center"/>
                <TextBlock x:Name="ph" Grid.Column="1" Foreground="#8A8A8A" VerticalAlignment="Center" Margin="3,0,0,0"
                           IsHitTestVisible="False" Visibility="Collapsed"
                           Text="{Binding Tag, RelativeSource={RelativeSource TemplatedParent}}"/>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="Text" Value="">
                <Setter TargetName="ph" Property="Visibility" Value="Visible"/>
              </Trigger>
              <Trigger Property="IsKeyboardFocused" Value="True">
                <Setter TargetName="bd" Property="BorderBrush" Value="{StaticResource Accent}"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="CardCheck" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Border x:Name="box" Width="22" Height="22" CornerRadius="5" BorderThickness="1.5" BorderBrush="#8A8A8A" Background="White">
              <TextBlock x:Name="mark" Text="&#xE73E;" FontFamily="{StaticResource IconFont}" FontSize="13" Foreground="White"
                         HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Hidden"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="box" Property="BorderBrush" Value="#444444"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="box" Property="Background" Value="{StaticResource Accent}"/>
                <Setter TargetName="box" Property="BorderBrush" Value="{StaticResource Accent}"/>
                <Setter TargetName="mark" Property="Visibility" Value="Visible"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Card" TargetType="Border">
      <Setter Property="Width" Value="280"/>
      <Setter Property="Margin" Value="6"/>
      <Setter Property="Padding" Value="16,14,16,12"/>
      <Setter Property="Background" Value="White"/>
      <Setter Property="BorderBrush" Value="#E3E3E3"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="CornerRadius" Value="8"/>
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True">
          <Setter Property="BorderBrush" Value="#C2C2C2"/>
        </Trigger>
        <DataTrigger Binding="{Binding IsSelected}" Value="True">
          <Setter Property="BorderBrush" Value="{StaticResource Accent}"/>
          <Setter Property="Background" Value="#F3F8FD"/>
        </DataTrigger>
        <DataTrigger Binding="{Binding ApprovalLevel}" Value="1">
          <Setter Property="BorderBrush" Value="#E6C35C"/>
        </DataTrigger>
        <DataTrigger Binding="{Binding ApprovalLevel}" Value="2">
          <Setter Property="BorderBrush" Value="#E39A9A"/>
          <Setter Property="Background" Value="#FFFBFB"/>
        </DataTrigger>
      </Style.Triggers>
    </Style>

    <Style x:Key="SmallCard" TargetType="Border">
      <Setter Property="Width" Value="272"/>
      <Setter Property="MinHeight" Value="58"/>
      <Setter Property="Margin" Value="4"/>
      <Setter Property="Padding" Value="10,8,8,8"/>
      <Setter Property="Background" Value="White"/>
      <Setter Property="BorderBrush" Value="#E3E3E3"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="CornerRadius" Value="6"/>
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True">
          <Setter Property="BorderBrush" Value="#C2C2C2"/>
        </Trigger>
        <DataTrigger Binding="{Binding IsSelected}" Value="True">
          <Setter Property="BorderBrush" Value="{StaticResource Accent}"/>
          <Setter Property="Background" Value="#F3F8FD"/>
        </DataTrigger>
        <DataTrigger Binding="{Binding ApprovalLevel}" Value="1">
          <Setter Property="BorderBrush" Value="#E6C35C"/>
        </DataTrigger>
        <DataTrigger Binding="{Binding ApprovalLevel}" Value="2">
          <Setter Property="BorderBrush" Value="#E39A9A"/>
          <Setter Property="Background" Value="#FFFBFB"/>
        </DataTrigger>
      </Style.Triggers>
    </Style>

    <Style x:Key="Row" TargetType="Border">
      <Setter Property="Margin" Value="6,0,6,4"/>
      <Setter Property="Padding" Value="12,8"/>
      <Setter Property="MinHeight" Value="58"/>
      <Setter Property="Background" Value="White"/>
      <Setter Property="BorderBrush" Value="#E3E3E3"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="CornerRadius" Value="6"/>
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True">
          <Setter Property="BorderBrush" Value="#C2C2C2"/>
        </Trigger>
        <DataTrigger Binding="{Binding IsSelected}" Value="True">
          <Setter Property="BorderBrush" Value="{StaticResource Accent}"/>
          <Setter Property="Background" Value="#F3F8FD"/>
        </DataTrigger>
      </Style.Triggers>
    </Style>

    <ItemsPanelTemplate x:Key="WrapPanelTpl">
      <WrapPanel/>
    </ItemsPanelTemplate>
    <ItemsPanelTemplate x:Key="StackPanelTpl">
      <StackPanel/>
    </ItemsPanelTemplate>

    <!-- Aktionsknöpfe, gemeinsam für Kachel- und Listenansicht -->
    <DataTemplate x:Key="ActionButtons">
      <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
        <Button Tag="more" Style="{StaticResource SubtleButton}" Padding="9,6" Margin="0,0,2,0"
                ToolTip="Weitere Aktionen: anheften, neu installieren, Protokoll …"
                Visibility="{Binding ShowMore, Converter={StaticResource B2V}}">
          <TextBlock Text="&#xE712;" Style="{StaticResource Icon}" FontSize="14"/>
        </Button>
        <Button Tag="cancel" Content="Abbrechen" Style="{StaticResource SecondaryButton}" Padding="12,6"
                Visibility="{Binding IsBusy, Converter={StaticResource B2V}}"/>
        <Button Tag="uninstall" Content="Entfernen" Style="{StaticResource SubtleButton}" Margin="0,0,6,0"
                Visibility="{Binding ShowUninstall, Converter={StaticResource B2V}}"/>
        <Button Tag="install" Content="Installieren" Style="{StaticResource PrimaryButton}"
                Visibility="{Binding ShowInstall, Converter={StaticResource B2V}}"/>
        <Button Tag="update" Content="Aktualisieren" Style="{StaticResource PrimaryButton}"
                Visibility="{Binding ShowUpdate, Converter={StaticResource B2V}}"/>
        <Button Tag="adopt" Content="Übernehmen" Style="{StaticResource PrimaryButton}"
                ToolTip="Das vorhandene Programm wird übernommen und künftig über das Software-Center aktualisiert"
                Visibility="{Binding CanAdopt, Converter={StaticResource B2V}}"/>
        <Button Tag="retry" Style="{StaticResource PrimaryButton}" Padding="12,6" ToolTip="Den fehlgeschlagenen oder abgebrochenen Vorgang erneut starten"
                Visibility="{Binding CanRetry, Converter={StaticResource B2V}}">
          <StackPanel Orientation="Horizontal">
            <TextBlock Text="&#xE72C;" Style="{StaticResource Icon}" FontSize="12"/>
            <TextBlock Text="Wiederholen" Margin="7,0,0,0"/>
          </StackPanel>
        </Button>
        <Button Tag="repair" Style="{StaticResource PrimaryButton}" Padding="12,6" Margin="6,0,0,0"
                ToolTip="Programm neu herunterladen und alle Dateien neu schreiben (Einstellungen bleiben erhalten)"
                Visibility="{Binding CanRepair, Converter={StaticResource B2V}}">
          <StackPanel Orientation="Horizontal">
            <TextBlock Text="&#xE90F;" Style="{StaticResource Icon}" FontSize="12"/>
            <TextBlock Text="Reparieren" Margin="7,0,0,0"/>
          </StackPanel>
        </Button>
      </StackPanel>
    </DataTemplate>

    <!-- Aktionen als Symbolknöpfe für die kleinen Kacheln -->
    <DataTemplate x:Key="SmallActions">
      <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
        <TextBlock Text="&#xE73E;" Style="{StaticResource Icon}" FontSize="13" Foreground="#0F7B0F" Margin="0,0,6,0" ToolTip="Installiert"
                   Visibility="{Binding ShowInstalledMark, Converter={StaticResource B2V}}"/>
        <Button Tag="cancel" Style="{StaticResource IconSubtle}" ToolTip="Abbrechen" Visibility="{Binding IsBusy, Converter={StaticResource B2V}}">
          <TextBlock Text="&#xE711;" Style="{StaticResource Icon}" FontSize="12"/>
        </Button>
        <Button Tag="install" Style="{StaticResource IconPrimary}" ToolTip="Installieren" Visibility="{Binding ShowInstall, Converter={StaticResource B2V}}">
          <TextBlock Text="&#xE896;" Style="{StaticResource Icon}" FontSize="13"/>
        </Button>
        <Button Tag="adopt" Style="{StaticResource IconPrimary}" ToolTip="Übernehmen: künftig über das Software-Center aktualisieren"
                Visibility="{Binding CanAdopt, Converter={StaticResource B2V}}">
          <TextBlock Text="&#xE8AB;" Style="{StaticResource Icon}" FontSize="13"/>
        </Button>
        <Button Tag="update" Style="{StaticResource IconPrimary}" ToolTip="Aktualisieren" Visibility="{Binding ShowUpdate, Converter={StaticResource B2V}}">
          <TextBlock Text="&#xE895;" Style="{StaticResource Icon}" FontSize="13"/>
        </Button>
        <Button Tag="retry" Style="{StaticResource IconPrimary}" ToolTip="Wiederholen" Visibility="{Binding CanRetry, Converter={StaticResource B2V}}">
          <TextBlock Text="&#xE72C;" Style="{StaticResource Icon}" FontSize="13"/>
        </Button>
        <Button Tag="repair" Style="{StaticResource IconPrimary}" ToolTip="Reparieren" Visibility="{Binding CanRepair, Converter={StaticResource B2V}}">
          <TextBlock Text="&#xE90F;" Style="{StaticResource Icon}" FontSize="13"/>
        </Button>
        <Button Tag="more" Style="{StaticResource IconSubtle}" ToolTip="Weitere Aktionen" Margin="2,0,0,0" Visibility="{Binding ShowMore, Converter={StaticResource B2V}}">
          <TextBlock Text="&#xE712;" Style="{StaticResource Icon}" FontSize="13"/>
        </Button>
        <CheckBox Style="{StaticResource CardCheck}" Margin="6,0,0,0" VerticalAlignment="Center" IsChecked="{Binding IsSelected}"
                  Visibility="{Binding CanSelect, Converter={StaticResource B2V}}" ToolTip="Auswählen"/>
      </StackPanel>
    </DataTemplate>

    <!-- Kleine Kacheln: Symbol, Name, Version/Status und Symbolknöpfe -->
    <DataTemplate x:Key="SmallCardTemplate">
      <Border Style="{StaticResource SmallCard}" ToolTipService.InitialShowDelay="800">
        <Border.ToolTip>
          <ToolTip MaxWidth="440">
            <TextBlock Text="{Binding ToolTipText}" TextWrapping="Wrap"/>
          </ToolTip>
        </Border.ToolTip>
        <Grid>
          <Grid.RowDefinitions>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
          </Grid.RowDefinitions>
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
          </Grid.ColumnDefinitions>
          <Border Width="32" Height="32" CornerRadius="7" Background="{Binding AvatarColor}" VerticalAlignment="Center">
            <TextBlock Text="{Binding Initial}" Foreground="White" FontSize="14" FontWeight="SemiBold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
          </Border>
          <StackPanel Grid.Column="1" Margin="10,0,6,0" VerticalAlignment="Center">
            <DockPanel>
              <TextBlock DockPanel.Dock="Right" Text="&#xE7BA;" FontFamily="{StaticResource IconFont}" FontSize="13" Margin="4,0,0,0"
                         Foreground="{Binding ApprovalColor}" VerticalAlignment="Center" ToolTipService.InitialShowDelay="150" ToolTipService.ShowDuration="60000"
                         Visibility="{Binding ShowApprovalWarning, Converter={StaticResource B2V}}">
                <TextBlock.ToolTip>
                  <ToolTip MaxWidth="380">
                    <TextBlock Text="{Binding ApprovalTip}" TextWrapping="Wrap"/>
                  </ToolTip>
                </TextBlock.ToolTip>
              </TextBlock>
              <TextBlock DockPanel.Dock="Right" Text="&#xE72E;" FontFamily="{StaticResource IconFont}" FontSize="11" Margin="4,0,0,0" Foreground="#8A5300"
                         VerticalAlignment="Center" ToolTip="Von Updates ausgenommen" Visibility="{Binding ShowExcluded, Converter={StaticResource B2V}}"/>
              <TextBlock Text="{Binding Title}" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
            </DockPanel>
            <Grid Margin="0,1,0,0">
              <TextBlock Text="{Binding SubLine}" FontSize="11.5" Foreground="{StaticResource TextSecondary}" TextTrimming="CharacterEllipsis"
                         Visibility="{Binding ShowDescription, Converter={StaticResource B2V}}"/>
              <TextBlock Text="{Binding StatusText}" FontSize="11.5" Foreground="{Binding StatusColor}" TextTrimming="CharacterEllipsis"
                         Visibility="{Binding HasStatus, Converter={StaticResource B2V}}"/>
            </Grid>
          </StackPanel>
          <ContentControl Grid.Column="2" Content="{Binding}" ContentTemplate="{StaticResource SmallActions}" Focusable="False"/>
          <ProgressBar Grid.Row="1" Grid.ColumnSpan="3" Height="3" Margin="0,6,0,0" Minimum="0" Maximum="100"
                       Value="{Binding ProgressValue, Mode=OneWay}" IsIndeterminate="{Binding IsIndeterminate, Mode=OneWay}"
                       Foreground="{StaticResource Accent}" Background="#E6E6E6" BorderThickness="0"
                       Visibility="{Binding IsRunning, Converter={StaticResource B2V}}"/>
        </Grid>
      </Border>
    </DataTemplate>

    <DataTemplate x:Key="CardTemplate">
      <Border Style="{StaticResource Card}" ToolTipService.InitialShowDelay="800">
        <Border.ToolTip>
          <ToolTip MaxWidth="440">
            <TextBlock Text="{Binding ToolTipText}" TextWrapping="Wrap"/>
          </ToolTip>
        </Border.ToolTip>
        <Grid>
          <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
          </Grid.RowDefinitions>
          <Grid>
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="Auto"/>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <Border Width="42" Height="42" CornerRadius="9" Background="{Binding AvatarColor}">
              <TextBlock Text="{Binding Initial}" Foreground="White" FontSize="19" FontWeight="SemiBold"
                         HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <StackPanel Grid.Column="1" Margin="12,0,8,0" VerticalAlignment="Center">
              <TextBlock Text="{Binding Title}" FontSize="15" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
              <DockPanel Margin="0,2,0,0">
                <TextBlock DockPanel.Dock="Right" Text="&#xE72E;" FontFamily="{StaticResource IconFont}" FontSize="11" Margin="5,0,0,0"
                           Foreground="#8A5300" VerticalAlignment="Center" ToolTip="Von Updates ausgenommen"
                           Visibility="{Binding ShowExcluded, Converter={StaticResource B2V}}"/>
                <TextBlock Text="{Binding SubLine}" FontSize="12" Foreground="{StaticResource TextSecondary}" TextTrimming="CharacterEllipsis"/>
              </DockPanel>
            </StackPanel>
            <CheckBox Grid.Column="2" Style="{StaticResource CardCheck}" VerticalAlignment="Top"
                      IsChecked="{Binding IsSelected}"
                      Visibility="{Binding CanSelect, Converter={StaticResource B2V}}"
                      ToolTip="Auswählen, um mehrere Programme auf einmal zu installieren"/>
          </Grid>
          <Grid Grid.Row="1" Height="36" Margin="0,10,0,0">
            <TextBlock Text="{Binding Description}" Foreground="#454545" TextWrapping="Wrap"
                       TextTrimming="WordEllipsis" LineHeight="18" LineStackingStrategy="BlockLineHeight"
                       Visibility="{Binding HasNoVariants, Converter={StaticResource B2V}}"/>
            <StackPanel Orientation="Horizontal" VerticalAlignment="Center" Visibility="{Binding HasVariants, Converter={StaticResource B2V}}">
              <TextBlock Text="Variante" Foreground="{StaticResource TextSecondary}" FontSize="12" VerticalAlignment="Center" Margin="0,0,8,0"/>
              <ContentControl Content="{Binding}" ContentTemplate="{StaticResource VariantSwitch}" Focusable="False"/>
            </StackPanel>
          </Grid>
          <DockPanel Grid.Row="2" Height="18" Margin="0,6,0,0">
            <ContentControl DockPanel.Dock="Left" Content="{Binding}" ContentTemplate="{StaticResource ApprovalBadge}" Focusable="False" Margin="0,0,6,0"
                            Visibility="{Binding ShowApprovalWarning, Converter={StaticResource B2V}}"/>
            <TextBlock Text="{Binding StatusText}" Foreground="{Binding StatusColor}" FontSize="12" TextTrimming="CharacterEllipsis" VerticalAlignment="Center"/>
          </DockPanel>
          <Grid Grid.Row="3" Margin="0,4,0,0" Height="32">
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <StackPanel Orientation="Horizontal" VerticalAlignment="Center"
                        Visibility="{Binding ShowInstalledMark, Converter={StaticResource B2V}}">
              <TextBlock Text="&#xE73E;" Style="{StaticResource Icon}" FontSize="13" Foreground="#0F7B0F"/>
              <TextBlock Text="Installiert" Foreground="#0F7B0F" Margin="6,0,0,0" VerticalAlignment="Center"/>
            </StackPanel>
            <ProgressBar Height="4" VerticalAlignment="Center" Minimum="0" Maximum="100" Margin="0,0,10,0"
                         Value="{Binding ProgressValue, Mode=OneWay}" IsIndeterminate="{Binding IsIndeterminate, Mode=OneWay}"
                         Foreground="{StaticResource Accent}" Background="#E6E6E6" BorderThickness="0"
                         Visibility="{Binding IsRunning, Converter={StaticResource B2V}}"/>
            <ContentControl Grid.Column="1" Content="{Binding}" ContentTemplate="{StaticResource ActionButtons}" Focusable="False"/>
          </Grid>
        </Grid>
      </Border>
    </DataTemplate>

    <!-- Listenansicht: eine kompakte Zeile pro Programm -->
    <DataTemplate x:Key="RowTemplate">
      <Border Style="{StaticResource Row}" ToolTipService.InitialShowDelay="800">
        <Border.ToolTip>
          <ToolTip MaxWidth="440">
            <TextBlock Text="{Binding ToolTipText}" TextWrapping="Wrap"/>
          </ToolTip>
        </Border.ToolTip>
        <Grid>
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="34"/>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="190"/>
            <ColumnDefinition Width="Auto" MinWidth="250"/>
          </Grid.ColumnDefinitions>
          <CheckBox Style="{StaticResource CardCheck}" VerticalAlignment="Center" HorizontalAlignment="Left"
                    IsChecked="{Binding IsSelected}"
                    Visibility="{Binding CanSelect, Converter={StaticResource B2V}}"
                    ToolTip="Auswählen, um mehrere Programme auf einmal zu installieren"/>
          <Border Grid.Column="1" Width="34" Height="34" CornerRadius="8" Background="{Binding AvatarColor}">
            <TextBlock Text="{Binding Initial}" Foreground="White" FontSize="15" FontWeight="SemiBold"
                       HorizontalAlignment="Center" VerticalAlignment="Center"/>
          </Border>
          <StackPanel Grid.Column="2" Margin="12,0,12,0" VerticalAlignment="Center">
            <StackPanel Orientation="Horizontal">
              <TextBlock Text="{Binding Title}" FontSize="14" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" MaxWidth="280" VerticalAlignment="Center"/>
              <TextBlock Text="&#xE72E;" FontFamily="{StaticResource IconFont}" FontSize="11" Margin="7,0,0,0" Foreground="#8A5300"
                         VerticalAlignment="Center" ToolTip="Von Updates ausgenommen" Visibility="{Binding ShowExcluded, Converter={StaticResource B2V}}"/>
              <ContentControl Content="{Binding}" ContentTemplate="{StaticResource ApprovalBadge}" Focusable="False" Margin="8,0,0,0"
                              Visibility="{Binding ShowApprovalWarning, Converter={StaticResource B2V}}"/>
              <ContentControl Content="{Binding}" ContentTemplate="{StaticResource VariantSwitch}" Focusable="False" Margin="10,0,0,0"
                              Visibility="{Binding HasVariants, Converter={StaticResource B2V}}"/>
            </StackPanel>
            <Grid Margin="0,2,0,0">
              <TextBlock Text="{Binding Description}" Foreground="{StaticResource TextSecondary}" FontSize="12" TextTrimming="CharacterEllipsis"
                         Visibility="{Binding ShowDescription, Converter={StaticResource B2V}}"/>
              <TextBlock Text="{Binding StatusText}" Foreground="{Binding StatusColor}" FontSize="12" TextTrimming="CharacterEllipsis"
                         Visibility="{Binding HasStatus, Converter={StaticResource B2V}}"/>
            </Grid>
          </StackPanel>
          <StackPanel Grid.Column="3" VerticalAlignment="Center" Margin="0,0,12,0">
            <TextBlock Text="{Binding SubLine}" FontSize="12" Foreground="{StaticResource TextSecondary}" TextTrimming="CharacterEllipsis"/>
            <Grid Margin="0,3,0,0">
              <StackPanel Orientation="Horizontal" Visibility="{Binding ShowInstalledMark, Converter={StaticResource B2V}}">
                <TextBlock Text="&#xE73E;" Style="{StaticResource Icon}" FontSize="11" Foreground="#0F7B0F"/>
                <TextBlock Text="Installiert" FontSize="12" Foreground="#0F7B0F" Margin="5,0,0,0"/>
              </StackPanel>
              <ProgressBar Height="4" VerticalAlignment="Center" Minimum="0" Maximum="100"
                           Value="{Binding ProgressValue, Mode=OneWay}" IsIndeterminate="{Binding IsIndeterminate, Mode=OneWay}"
                           Foreground="{StaticResource Accent}" Background="#E6E6E6" BorderThickness="0"
                           Visibility="{Binding IsRunning, Converter={StaticResource B2V}}"/>
            </Grid>
          </StackPanel>
          <ContentControl Grid.Column="4" Content="{Binding}" ContentTemplate="{StaticResource ActionButtons}" Focusable="False"
                          HorizontalAlignment="Right" VerticalAlignment="Center"/>
        </Grid>
      </Border>
    </DataTemplate>

    <!-- Aktivität: ein Vorgang pro Zeile -->
    <DataTemplate x:Key="ActivityTemplate">
      <Border Style="{StaticResource Row}">
        <Grid>
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="150"/>
            <ColumnDefinition Width="Auto" MinWidth="250"/>
          </Grid.ColumnDefinitions>
          <Border Width="34" Height="34" CornerRadius="8" Background="{Binding AvatarColor}">
            <TextBlock Text="{Binding Initial}" Foreground="White" FontSize="15" FontWeight="SemiBold"
                       HorizontalAlignment="Center" VerticalAlignment="Center"/>
          </Border>
          <StackPanel Grid.Column="1" Margin="12,0,12,0" VerticalAlignment="Center">
            <TextBlock Text="{Binding Title}" FontSize="14" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
            <TextBlock FontSize="12" Margin="0,2,0,0" TextTrimming="CharacterEllipsis">
              <Run Text="{Binding ActionLabel, Mode=OneWay}" Foreground="{StaticResource TextSecondary}"/>
              <Run Text="  ·  " Foreground="#A0A0A0"/>
              <Run Text="{Binding StatusText, Mode=OneWay}" Foreground="{Binding StatusColor, Mode=OneWay}"/>
            </TextBlock>
          </StackPanel>
          <StackPanel Grid.Column="2" VerticalAlignment="Center" Margin="0,0,12,0">
            <StackPanel Orientation="Horizontal" Visibility="{Binding HasElapsed, Converter={StaticResource B2V}}">
              <TextBlock Text="&#xE916;" Style="{StaticResource Icon}" FontSize="12" Foreground="#8A8A8A"/>
              <TextBlock Text="{Binding ElapsedText}" FontSize="12" Foreground="{StaticResource TextSecondary}" Margin="6,0,0,0"/>
            </StackPanel>
            <ProgressBar Height="4" Margin="0,5,0,0" Minimum="0" Maximum="100"
                         Value="{Binding ProgressValue, Mode=OneWay}" IsIndeterminate="{Binding IsIndeterminate, Mode=OneWay}"
                         Foreground="{StaticResource Accent}" Background="#E6E6E6" BorderThickness="0"
                         Visibility="{Binding IsRunning, Converter={StaticResource B2V}}"/>
          </StackPanel>
          <StackPanel Grid.Column="3" Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
            <Button Tag="log" Content="Protokoll" Style="{StaticResource SubtleButton}" Margin="0,0,6,0"
                    Visibility="{Binding HasLog, Converter={StaticResource B2V}}"/>
            <Button Tag="cancel" Content="Abbrechen" Style="{StaticResource SecondaryButton}" Padding="12,6"
                    Visibility="{Binding IsBusy, Converter={StaticResource B2V}}"/>
            <Button Tag="retry" Style="{StaticResource PrimaryButton}" Padding="12,6"
                    Visibility="{Binding CanRetry, Converter={StaticResource B2V}}">
              <StackPanel Orientation="Horizontal">
                <TextBlock Text="&#xE72C;" Style="{StaticResource Icon}" FontSize="12"/>
                <TextBlock Text="Wiederholen" Margin="7,0,0,0"/>
              </StackPanel>
            </Button>
          </StackPanel>
        </Grid>
      </Border>
    </DataTemplate>
  </Window.Resources>

  <Grid>
    <Grid.RowDefinitions>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>
    <Grid.ColumnDefinitions>
      <ColumnDefinition Width="228"/>
      <ColumnDefinition Width="*"/>
    </Grid.ColumnDefinitions>

    <!-- Seitenleiste -->
    <DockPanel Grid.Column="0" Margin="10,16,10,10">
      <StackPanel DockPanel.Dock="Top" Orientation="Horizontal" Margin="6,0,0,24">
        <Border Width="36" Height="36" CornerRadius="9" Background="{StaticResource Accent}">
          <TextBlock Text="&#xE719;" Style="{StaticResource Icon}" FontSize="19" Foreground="White" HorizontalAlignment="Center"/>
        </Border>
        <StackPanel Margin="11,0,0,0" VerticalAlignment="Center">
          <TextBlock x:Name="AppTitle" Text="Software-Center" FontSize="15" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" MaxWidth="150"/>
          <TextBlock x:Name="AppSubtitle" Text="mit Chocolatey" FontSize="11" Foreground="{StaticResource TextSecondary}"/>
        </StackPanel>
      </StackPanel>

      <StackPanel DockPanel.Dock="Bottom">
        <RadioButton x:Name="NavSettings" GroupName="nav" Style="{StaticResource NavItem}">
          <StackPanel Orientation="Horizontal">
            <TextBlock Text="&#xE713;" Style="{StaticResource Icon}"/>
            <TextBlock Text="Einstellungen" Margin="12,0,0,0" VerticalAlignment="Center"/>
          </StackPanel>
        </RadioButton>
        <ToggleButton x:Name="InfoButton" Style="{StaticResource NavItem}">
          <StackPanel Orientation="Horizontal">
            <TextBlock Text="&#xE946;" Style="{StaticResource Icon}"/>
            <TextBlock Text="Info" Margin="12,0,0,0" VerticalAlignment="Center"/>
          </StackPanel>
        </ToggleButton>
        <ToggleButton x:Name="LogToggle" Style="{StaticResource NavItem}">
          <StackPanel Orientation="Horizontal">
            <TextBlock Text="&#xE8A5;" Style="{StaticResource Icon}"/>
            <TextBlock Text="Protokoll" Margin="12,0,0,0" VerticalAlignment="Center"/>
          </StackPanel>
        </ToggleButton>
      </StackPanel>

      <StackPanel>
        <RadioButton x:Name="NavRecommended" GroupName="nav" Style="{StaticResource NavItem}" IsChecked="True">
          <StackPanel Orientation="Horizontal">
            <TextBlock Text="&#xE734;" Style="{StaticResource Icon}"/>
            <TextBlock Text="Empfohlen" Margin="12,0,0,0" VerticalAlignment="Center"/>
          </StackPanel>
        </RadioButton>
        <RadioButton x:Name="NavSearch" GroupName="nav" Style="{StaticResource NavItem}">
          <StackPanel Orientation="Horizontal">
            <TextBlock Text="&#xE721;" Style="{StaticResource Icon}"/>
            <TextBlock Text="Programme suchen" Margin="12,0,0,0" VerticalAlignment="Center"/>
          </StackPanel>
        </RadioButton>
        <RadioButton x:Name="NavInstalled" GroupName="nav" Style="{StaticResource NavItem}">
          <DockPanel>
            <TextBlock Text="&#xE71D;" Style="{StaticResource Icon}" DockPanel.Dock="Left"/>
            <Border x:Name="InstalledBadge" DockPanel.Dock="Right" Background="#D9D9D9" CornerRadius="9" MinWidth="22" Height="18"
                    Padding="6,0" Visibility="Collapsed">
              <TextBlock x:Name="InstalledBadgeText" FontSize="11" FontWeight="SemiBold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <TextBlock Text="Installiert" Margin="12,0,0,0" VerticalAlignment="Center"/>
          </DockPanel>
        </RadioButton>
        <RadioButton x:Name="NavUpdates" GroupName="nav" Style="{StaticResource NavItem}">
          <DockPanel>
            <TextBlock Text="&#xE895;" Style="{StaticResource Icon}" DockPanel.Dock="Left"/>
            <Border x:Name="UpdatesBadge" DockPanel.Dock="Right" Background="{StaticResource Accent}" CornerRadius="9" MinWidth="22" Height="18"
                    Padding="6,0" Visibility="Collapsed">
              <TextBlock x:Name="UpdatesBadgeText" Foreground="White" FontSize="11" FontWeight="SemiBold"
                         HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <TextBlock Text="Updates" Margin="12,0,0,0" VerticalAlignment="Center"/>
          </DockPanel>
        </RadioButton>
        <RadioButton x:Name="NavAdopt" GroupName="nav" Style="{StaticResource NavItem}">
          <DockPanel>
            <TextBlock Text="&#xE8AB;" Style="{StaticResource Icon}" DockPanel.Dock="Left"/>
            <Border x:Name="AdoptBadge" DockPanel.Dock="Right" Background="#8A5300" CornerRadius="9" MinWidth="22" Height="18"
                    Padding="6,0" Visibility="Collapsed">
              <TextBlock x:Name="AdoptBadgeText" Foreground="White" FontSize="11" FontWeight="SemiBold"
                         HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <TextBlock Text="Umstieg" Margin="12,0,0,0" VerticalAlignment="Center"/>
          </DockPanel>
        </RadioButton>
        <RadioButton x:Name="NavActivity" GroupName="nav" Style="{StaticResource NavItem}">
          <DockPanel>
            <TextBlock Text="&#xE81C;" Style="{StaticResource Icon}" DockPanel.Dock="Left"/>
            <Border x:Name="ActivityBadge" DockPanel.Dock="Right" Background="{StaticResource Accent}" CornerRadius="9" MinWidth="22" Height="18"
                    Padding="6,0" Visibility="Collapsed">
              <TextBlock x:Name="ActivityBadgeText" Foreground="White" FontSize="11" FontWeight="SemiBold"
                         HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <TextBlock Text="Aktivität" Margin="12,0,0,0" VerticalAlignment="Center"/>
          </DockPanel>
        </RadioButton>
        <RadioButton x:Name="NavConsole" GroupName="nav" Style="{StaticResource NavItem}"
                     ToolTip="Für Profis: choco-Befehle vor dem Start ansehen und ändern, eigene PowerShell-Befehle ausführen">
          <DockPanel>
            <TextBlock Text="&#xE756;" Style="{StaticResource Icon}" DockPanel.Dock="Left"/>
            <Border x:Name="ConsoleBadge" DockPanel.Dock="Right" Background="#8A5300" CornerRadius="9" MinWidth="22" Height="18"
                    Padding="6,0" Visibility="Collapsed" ToolTip="Befehle, die auf „Ausführen“ warten">
              <TextBlock x:Name="ConsoleBadgeText" Foreground="White" FontSize="11" FontWeight="SemiBold"
                         HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <TextBlock Text="Konsole" Margin="12,0,0,0" VerticalAlignment="Center"/>
          </DockPanel>
        </RadioButton>
      </StackPanel>
    </DockPanel>

    <!-- Inhalt -->
    <Border Grid.Column="1" Background="#FAFAFA" CornerRadius="8,0,0,0" BorderBrush="{StaticResource Stroke}" BorderThickness="1,1,0,1">
      <Grid>
        <Grid.RowDefinitions>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="*"/>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <!-- Kopfbereich -->
        <Grid Grid.Row="0" Margin="32,26,32,10">
          <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
          </Grid.RowDefinitions>
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
          </Grid.ColumnDefinitions>
          <StackPanel>
            <TextBlock x:Name="ViewTitle" FontSize="26" FontWeight="SemiBold"/>
            <TextBlock x:Name="ViewSubtitle" Foreground="{StaticResource TextSecondary}" Margin="0,4,0,0" TextWrapping="Wrap"/>
          </StackPanel>
          <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Bottom" Margin="16,0,0,0">
            <Border x:Name="LayoutSwitch" Background="White" BorderBrush="#D0D0D0" BorderThickness="1" CornerRadius="5"
                    Padding="1" Margin="0,0,8,0" VerticalAlignment="Center">
              <StackPanel Orientation="Horizontal">
                <RadioButton x:Name="BtnLayoutCards" GroupName="layout" Style="{StaticResource SegButton}" ToolTip="Große Kacheln">
                  <TextBlock Text="&#xECA5;" Style="{StaticResource Icon}" FontSize="14"/>
                </RadioButton>
                <RadioButton x:Name="BtnLayoutSmall" GroupName="layout" Style="{StaticResource SegButton}" ToolTip="Kleine Kacheln">
                  <TextBlock Text="&#xE8A9;" Style="{StaticResource Icon}" FontSize="14"/>
                </RadioButton>
                <RadioButton x:Name="BtnLayoutList" GroupName="layout" Style="{StaticResource SegButton}" ToolTip="Listenansicht">
                  <TextBlock Text="&#xE8FD;" Style="{StaticResource Icon}" FontSize="14"/>
                </RadioButton>
              </StackPanel>
            </Border>
            <Button x:Name="BtnRetryFailed" Style="{StaticResource SecondaryButton}" Margin="0,0,8,0">
              <StackPanel Orientation="Horizontal">
                <TextBlock Text="&#xE72C;" Style="{StaticResource Icon}" FontSize="13"/>
                <TextBlock Text="Fehlgeschlagene wiederholen" Margin="8,0,0,0"/>
              </StackPanel>
            </Button>
            <Button x:Name="BtnClearFinished" Style="{StaticResource SecondaryButton}" Content="Liste leeren" Margin="0,0,8,0"
                    ToolTip="Erledigte, fehlgeschlagene und abgebrochene Einträge ausblenden"/>
            <Button x:Name="BtnCancelAll" Style="{StaticResource SecondaryButton}">
              <StackPanel Orientation="Horizontal">
                <TextBlock Text="&#xE711;" Style="{StaticResource Icon}" FontSize="12"/>
                <TextBlock Text="Alle abbrechen" Margin="8,0,0,0"/>
              </StackPanel>
            </Button>
            <Button x:Name="BtnSelectBasic" Style="{StaticResource SecondaryButton}" Content="Grundausstattung auswählen" Margin="0,0,8,0"/>
            <Button x:Name="BtnSelectRecommended" Style="{StaticResource SecondaryButton}" Content="Alle fehlenden auswählen"/>
            <Button x:Name="BtnAdoptAll" Style="{StaticResource PrimaryButton}" Margin="8,0,0,0">
              <StackPanel Orientation="Horizontal">
                <TextBlock Text="&#xE8AB;" Style="{StaticResource Icon}" FontSize="13"/>
                <TextBlock Text="Alle übernehmen" Margin="8,0,0,0"/>
              </StackPanel>
            </Button>
            <Button x:Name="BtnReload" Style="{StaticResource SecondaryButton}" Margin="8,0,0,0">
              <StackPanel Orientation="Horizontal">
                <TextBlock Text="&#xE72C;" Style="{StaticResource Icon}" FontSize="13"/>
                <TextBlock Text="Neu prüfen" Margin="8,0,0,0"/>
              </StackPanel>
            </Button>
            <Button x:Name="BtnUpdateAll" Style="{StaticResource PrimaryButton}" Margin="8,0,0,0">
              <StackPanel Orientation="Horizontal">
                <TextBlock Text="&#xE896;" Style="{StaticResource Icon}" FontSize="13"/>
                <TextBlock Text="Alle aktualisieren" Margin="8,0,0,0"/>
              </StackPanel>
            </Button>
          </StackPanel>
          <Grid x:Name="SearchRow" Grid.Row="1" Grid.ColumnSpan="2" Margin="0,16,0,0" HorizontalAlignment="Left" Visibility="Collapsed">
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="480"/>
              <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <TextBox x:Name="SearchBox" Style="{StaticResource SearchBox}" Tag="Programm suchen, z. B. Zoom, PDF oder Python …"/>
            <Button x:Name="BtnSearch" Grid.Column="1" Style="{StaticResource PrimaryButton}" Content="Suchen" Margin="8,0,0,0" MinHeight="36"/>
          </Grid>
          <StackPanel x:Name="FilterRow" Grid.Row="1" Grid.ColumnSpan="2" Orientation="Horizontal" Margin="0,16,0,0" Visibility="Collapsed">
            <TextBox x:Name="FilterBox" Style="{StaticResource SearchBox}" Tag="Filtern …" Width="400"/>
            <StackPanel x:Name="SysSwitchPanel" Orientation="Horizontal" Margin="22,0,0,0" VerticalAlignment="Center">
              <CheckBox x:Name="SysToggle" Style="{StaticResource Switch}" Content="Systemkomponenten anzeigen"
                        ToolTip="Windows-Updates (KB…), Laufzeitbibliotheken wie .NET, Visual C++ und WebView2, Chocolatey selbst sowie Hilfspakete"/>
              <TextBlock x:Name="SysHiddenText" Foreground="{StaticResource TextSecondary}" FontSize="12" Margin="8,0,0,0" VerticalAlignment="Center"/>
            </StackPanel>
          </StackPanel>
        </Grid>

        <!-- Programmliste -->
        <Grid Grid.Row="1">
          <ScrollViewer x:Name="Scroller" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="26,0,26,16">
            <Grid>
              <!-- Empfohlen: nach Kategorien gegliedert -->
              <ItemsControl x:Name="RecGroups">
                <ItemsControl.ItemTemplate>
                  <DataTemplate>
                    <StackPanel>
                      <TextBlock Text="{Binding Name}" FontSize="17" FontWeight="SemiBold" Margin="6,16,0,6"/>
                      <ItemsControl ItemsSource="{Binding Items}" ItemTemplate="{DynamicResource ItemTpl}"
                                    ItemsPanel="{DynamicResource ItemsPanelTpl}"/>
                    </StackPanel>
                  </DataTemplate>
                </ItemsControl.ItemTemplate>
              </ItemsControl>
              <!-- Suche / Installiert / Updates (Kacheln oder Liste) -->
              <ItemsControl x:Name="PkgList" ItemTemplate="{DynamicResource ItemTpl}" ItemsPanel="{DynamicResource ItemsPanelTpl}"
                            Visibility="Collapsed" Margin="0,6,0,0"/>
              <!-- Aktivität -->
              <ItemsControl x:Name="ActList" ItemTemplate="{StaticResource ActivityTemplate}" ItemsPanel="{StaticResource StackPanelTpl}"
                            Visibility="Collapsed" Margin="0,6,0,0"/>
            </Grid>
          </ScrollViewer>
          <!-- Einstellungen -->
          <ScrollViewer x:Name="SettingsView" VerticalScrollBarVisibility="Auto" Padding="32,6,32,16" Visibility="Collapsed">
            <StackPanel MaxWidth="860" HorizontalAlignment="Left">
              <Border Style="{StaticResource Panel}">
                <StackPanel>
                  <DockPanel>
                    <CheckBox x:Name="AutoEnabled" DockPanel.Dock="Right" Style="{StaticResource Switch}" VerticalAlignment="Top" Margin="16,2,0,0"/>
                    <StackPanel>
                      <TextBlock Text="Automatische Updates" FontSize="16" FontWeight="SemiBold"/>
                      <TextBlock TextWrapping="Wrap" Foreground="{StaticResource TextSecondary}" Margin="0,4,0,0"
                                 Text="Aktualisiert alle über Chocolatey installierten Programme im Hintergrund – auch wenn niemand angemeldet ist. Geöffnete Programme werden übersprungen und beim nächsten Mal aktualisiert, angeheftete bleiben unverändert. Systemkomponenten werden immer mit aktualisiert."/>
                    </StackPanel>
                  </DockPanel>
                  <StackPanel x:Name="AutoOptions" Margin="0,18,0,0">
                    <StackPanel Orientation="Horizontal">
                      <TextBlock Text="Zeitpunkt" Width="100" VerticalAlignment="Center"/>
                      <ComboBox x:Name="AutoFrequency" Width="130" Height="30" VerticalContentAlignment="Center">
                        <ComboBoxItem Content="Täglich"/>
                        <ComboBoxItem Content="Wöchentlich"/>
                      </ComboBox>
                      <ComboBox x:Name="AutoDay" Width="120" Height="30" Margin="8,0,0,0" VerticalContentAlignment="Center">
                        <ComboBoxItem Content="Montag"/>
                        <ComboBoxItem Content="Dienstag"/>
                        <ComboBoxItem Content="Mittwoch"/>
                        <ComboBoxItem Content="Donnerstag"/>
                        <ComboBoxItem Content="Freitag"/>
                        <ComboBoxItem Content="Samstag"/>
                        <ComboBoxItem Content="Sonntag"/>
                      </ComboBox>
                      <TextBlock Text="um" Margin="12,0,8,0" VerticalAlignment="Center"/>
                      <ComboBox x:Name="AutoTime" Width="84" Height="30" VerticalContentAlignment="Center"/>
                      <TextBlock Text="Uhr" Margin="8,0,0,0" VerticalAlignment="Center"/>
                    </StackPanel>
                    <CheckBox x:Name="AutoCatchUp" Style="{StaticResource Switch}" Margin="100,14,0,0"
                              Content="Verpasste Termine nachholen, sobald der Computer läuft"/>
                    <CheckBox x:Name="AutoBattery" Style="{StaticResource Switch}" Margin="100,10,0,0"
                              Content="Auch im Akkubetrieb ausführen"/>
                  </StackPanel>
                  <Border Height="1" Background="{StaticResource Stroke}" Margin="0,18,0,14"/>
                  <DockPanel>
                    <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center" Margin="16,0,0,0">
                      <Button x:Name="BtnAutoRunNow" Style="{StaticResource SecondaryButton}" Content="Jetzt ausführen" Margin="0,0,8,0"/>
                      <Button x:Name="BtnAutoApply" Style="{StaticResource PrimaryButton}" Content="Übernehmen"/>
                    </StackPanel>
                    <StackPanel VerticalAlignment="Center">
                      <TextBlock x:Name="AutoStateText" FontWeight="SemiBold" TextWrapping="Wrap"/>
                      <TextBlock x:Name="AutoLastText" Foreground="{StaticResource TextSecondary}" TextWrapping="Wrap" Margin="0,3,0,0"/>
                    </StackPanel>
                  </DockPanel>
                </StackPanel>
              </Border>
              <Border Style="{StaticResource Panel}">
                <StackPanel>
                  <TextBlock Text="Anzeige" FontSize="16" FontWeight="SemiBold"/>
                  <CheckBox x:Name="SetShowSystem" Style="{StaticResource Switch}" Margin="0,14,0,0" Content="Systemkomponenten anzeigen"/>
                  <TextBlock Margin="50,4,0,0" TextWrapping="Wrap" Foreground="{StaticResource TextSecondary}" FontSize="12"
                             Text="Windows-Updates (KB…), Laufzeitbibliotheken wie .NET, Visual C++ und WebView2, Chocolatey selbst sowie Hilfspakete (z. B. python315 zu Python 3). Standard: ausgeblendet – die Listen „Installiert“ und „Updates“ zeigen dann nur Programme für Benutzer."/>
                </StackPanel>
              </Border>
            </StackPanel>
          </ScrollViewer>
          <!-- Konsole (für Profis) -->
          <Grid x:Name="ConsoleView" Margin="32,6,32,16" Visibility="Collapsed">
            <Grid.RowDefinitions>
              <RowDefinition Height="Auto"/>
              <RowDefinition Height="*" MinHeight="160"/>
            </Grid.RowDefinitions>
            <Border Style="{StaticResource Panel}" Padding="18,14">
              <DockPanel>
                <DockPanel DockPanel.Dock="Top">
                  <CheckBox x:Name="ConHold" DockPanel.Dock="Right" Style="{StaticResource Switch}" VerticalAlignment="Top" Margin="16,2,0,0"
                            Content="Vor dem Start hier anhalten"
                            ToolTip="Eingeschaltet startet kein Vorgang von selbst: Installieren, Aktualisieren, Entfernen usw. landen hier und laufen erst nach „Ausführen“."/>
                  <StackPanel>
                    <TextBlock Text="Als Nächstes" FontSize="16" FontWeight="SemiBold"/>
                    <TextBlock x:Name="ConPendingHint" TextWrapping="Wrap" Foreground="{StaticResource TextSecondary}" Margin="0,4,0,0"/>
                  </StackPanel>
                </DockPanel>
                <DockPanel DockPanel.Dock="Bottom" Margin="0,10,0,0">
                  <StackPanel DockPanel.Dock="Right" Orientation="Horizontal">
                    <Button x:Name="BtnConReset" Style="{StaticResource SecondaryButton}" Content="Änderungen zurücksetzen" Margin="0,0,8,0"
                            ToolTip="Alle geänderten Befehle wieder auf den Vorschlag des Software-Centers setzen"/>
                    <Button x:Name="BtnConDiscard" Style="{StaticResource SecondaryButton}" Content="Alle verwerfen" Margin="0,0,8,0"
                            ToolTip="Wartende Vorgänge entfernen und angehakte Programme abwählen"/>
                    <Button x:Name="BtnConRun" Style="{StaticResource PrimaryButton}">
                      <StackPanel Orientation="Horizontal">
                        <TextBlock Text="&#xE768;" Style="{StaticResource Icon}" FontSize="12"/>
                        <TextBlock Text="Ausführen" Margin="8,0,0,0"/>
                      </StackPanel>
                    </Button>
                  </StackPanel>
                  <TextBlock x:Name="ConRunningText" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" FontFamily="Cascadia Mono, Consolas"
                             FontSize="12" Foreground="#005FB8"/>
                </DockPanel>
                <ScrollViewer MaxHeight="230" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Margin="0,8,0,0">
                  <ItemsControl x:Name="ConPending">
                    <ItemsControl.ItemTemplate>
                      <DataTemplate>
                        <Grid Margin="0,3">
                          <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="Auto"/>
                            <ColumnDefinition Width="200"/>
                            <ColumnDefinition Width="*"/>
                          </Grid.ColumnDefinitions>
                          <CheckBox IsChecked="{Binding Include}" VerticalAlignment="Center"
                                    ToolTip="Häkchen: wird ausgeführt. Ohne Häkchen wird der Befehl übersprungen."/>
                          <StackPanel Grid.Column="1" Margin="8,0,10,0" VerticalAlignment="Center">
                            <TextBlock Text="{Binding Title}" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                            <TextBlock Text="{Binding Info}" FontSize="11" Foreground="{StaticResource TextSecondary}" TextTrimming="CharacterEllipsis"/>
                          </StackPanel>
                          <TextBox Grid.Column="2" Text="{Binding Command, UpdateSourceTrigger=PropertyChanged}" FontFamily="Cascadia Mono, Consolas"
                                   FontSize="12" Padding="6,5" VerticalContentAlignment="Center" BorderThickness="1"
                                   ToolTip="Befehl vor dem Start ändern, z. B. eine Version (--version=1.2.3) oder Parameter ergänzen. Er muss mit „choco“ beginnen.">
                            <TextBox.Style>
                              <Style TargetType="TextBox">
                                <Setter Property="Background" Value="White"/>
                                <Setter Property="BorderBrush" Value="#D0D0D0"/>
                                <Style.Triggers>
                                  <DataTrigger Binding="{Binding IsEdited}" Value="True">
                                    <Setter Property="Background" Value="#FFF4CE"/>
                                  </DataTrigger>
                                  <DataTrigger Binding="{Binding IsValid}" Value="False">
                                    <Setter Property="BorderBrush" Value="#C42B1C"/>
                                  </DataTrigger>
                                  <DataTrigger Binding="{Binding Include}" Value="False">
                                    <Setter Property="Foreground" Value="#A0A0A0"/>
                                  </DataTrigger>
                                </Style.Triggers>
                              </Style>
                            </TextBox.Style>
                          </TextBox>
                        </Grid>
                      </DataTemplate>
                    </ItemsControl.ItemTemplate>
                  </ItemsControl>
                </ScrollViewer>
              </DockPanel>
            </Border>
            <Border Grid.Row="1" Background="#1E1E1E" CornerRadius="8">
              <Grid>
                <Grid.RowDefinitions>
                  <RowDefinition Height="Auto"/>
                  <RowDefinition Height="*"/>
                  <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>
                <DockPanel Margin="14,6,8,2">
                  <Button x:Name="BtnConClear" DockPanel.Dock="Right" Style="{StaticResource DarkButton}" Content="Leeren"/>
                  <TextBlock Text="PowerShell · Administrator" Foreground="#E0E0E0" FontWeight="SemiBold" VerticalAlignment="Center"/>
                  <TextBlock Text="  –  Ausgabe aller Vorgänge und eigener Befehle" Foreground="#8A8A8A" VerticalAlignment="Center"/>
                </DockPanel>
                <TextBox x:Name="ConOut" Grid.Row="1" IsReadOnly="True" Background="#1E1E1E" Foreground="#D4D4D4" BorderThickness="0"
                         FontFamily="Cascadia Mono, Consolas" FontSize="12" Padding="12,0,12,6" TextWrapping="NoWrap"
                         VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto"/>
                <DockPanel Grid.Row="2" Margin="12,4,8,8">
                  <Button x:Name="BtnConCancel" DockPanel.Dock="Right" Style="{StaticResource DarkButton}" Content="Abbrechen" IsEnabled="False"
                          ToolTip="Den laufenden eigenen Befehl beenden"/>
                  <Button x:Name="BtnConExec" DockPanel.Dock="Right" Style="{StaticResource DarkButton}" Content="Ausführen ⏎" Margin="0,0,4,0"/>
                  <TextBlock Text="PS&gt;" Foreground="#4EC9B0" FontFamily="Cascadia Mono, Consolas" FontSize="12" VerticalAlignment="Center" Margin="0,0,8,0"/>
                  <TextBox x:Name="ConInput" Background="#2A2A2A" Foreground="#E8E8E8" CaretBrush="White" BorderBrush="#3C3C3C" BorderThickness="1"
                           FontFamily="Cascadia Mono, Consolas" FontSize="12" Padding="6,5" VerticalContentAlignment="Center"
                           ToolTip="Eigener PowerShell-Befehl (läuft mit Administratorrechten), z. B. choco list, choco info vlc, choco pin list. Enter = ausführen, Pfeil hoch/runter = frühere Befehle."/>
                </DockPanel>
              </Grid>
            </Border>
          </Grid>
          <StackPanel x:Name="EmptyPanel" HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Collapsed" Margin="0,0,0,60">
            <TextBlock x:Name="EmptyIcon" FontFamily="{StaticResource IconFont}" FontSize="44" Foreground="#A8A8A8" HorizontalAlignment="Center"/>
            <TextBlock x:Name="EmptyText" FontSize="15" Foreground="{StaticResource TextSecondary}" Margin="0,14,0,0"
                       TextAlignment="Center" TextWrapping="Wrap" MaxWidth="460"/>
            <ProgressBar x:Name="EmptyProgress" IsIndeterminate="True" Width="220" Height="4" Margin="0,16,0,0"
                         Foreground="{StaticResource Accent}" Background="#E3E3E3" BorderThickness="0"/>
          </StackPanel>
        </Grid>

        <!-- Auswahlleiste -->
        <Border x:Name="SelectionBar" Grid.Row="2" Background="White" BorderBrush="{StaticResource Stroke}" BorderThickness="0,1,0,0"
                Padding="32,12" Visibility="Collapsed">
          <DockPanel>
            <StackPanel DockPanel.Dock="Right" Orientation="Horizontal">
              <Button x:Name="BtnClearSelection" Style="{StaticResource SecondaryButton}" Content="Auswahl aufheben" Margin="0,0,8,0"/>
              <Button x:Name="BtnRunSelection" Style="{StaticResource PrimaryButton}" Content="Ausgewählte installieren"/>
            </StackPanel>
            <TextBlock x:Name="SelectionText" VerticalAlignment="Center" FontSize="14" FontWeight="SemiBold"/>
          </DockPanel>
        </Border>

        <!-- Protokoll -->
        <Border x:Name="LogPanel" Grid.Row="3" Height="240" Background="#1E1E1E" Visibility="Collapsed">
          <Grid>
            <Grid.RowDefinitions>
              <RowDefinition Height="Auto"/>
              <RowDefinition Height="*"/>
            </Grid.RowDefinitions>
            <DockPanel Margin="14,6,8,4">
              <Button x:Name="BtnOpenLogFile" DockPanel.Dock="Right" Style="{StaticResource DarkButton}" Content="Logdatei öffnen"/>
              <Button x:Name="BtnClearLog" DockPanel.Dock="Right" Style="{StaticResource DarkButton}" Content="Leeren"/>
              <TextBlock Text="Protokoll" Foreground="#E0E0E0" FontWeight="SemiBold" VerticalAlignment="Center"/>
            </DockPanel>
            <TextBox x:Name="LogBox" Grid.Row="1" IsReadOnly="True" Background="#1E1E1E" Foreground="#D4D4D4" BorderThickness="0"
                     FontFamily="Cascadia Mono, Consolas" FontSize="12" Padding="12,0,12,8" TextWrapping="NoWrap"
                     VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto"/>
          </Grid>
        </Border>
      </Grid>
    </Border>

    <!-- Statuszeile -->
    <Grid Grid.Row="1" Grid.ColumnSpan="2" Margin="18,6,18,7">
      <Grid.ColumnDefinitions>
        <ColumnDefinition Width="Auto"/>
        <ColumnDefinition Width="*"/>
        <ColumnDefinition Width="Auto"/>
        <ColumnDefinition Width="Auto"/>
      </Grid.ColumnDefinitions>
      <ProgressBar x:Name="StatusProgress" Width="110" Height="4" IsIndeterminate="True" Margin="0,0,12,0"
                   Foreground="{StaticResource Accent}" Background="#DDDDDD" BorderThickness="0" Visibility="Collapsed"/>
      <TextBlock x:Name="StatusText" Grid.Column="1" Text="Bereit" Foreground="{StaticResource TextSecondary}"
                 TextTrimming="CharacterEllipsis" VerticalAlignment="Center"/>
      <StackPanel x:Name="StatusButtons" Grid.Column="2" Orientation="Horizontal" Margin="10,0,14,0" Visibility="Collapsed">
        <Button x:Name="BtnStatusDetails" Style="{StaticResource SubtleButton}" Content="Details" MinHeight="24" Padding="10,2"
                ToolTip="Zur Aktivitätsansicht wechseln"/>
        <Button x:Name="BtnStatusCancel" Style="{StaticResource SubtleButton}" MinHeight="24" Padding="10,2" Margin="4,0,0,0"
                ToolTip="Den laufenden Vorgang abbrechen">
          <StackPanel Orientation="Horizontal">
            <TextBlock Text="&#xE711;" Style="{StaticResource Icon}" FontSize="11"/>
            <TextBlock Text="Abbrechen" Margin="6,0,0,0"/>
          </StackPanel>
        </Button>
      </StackPanel>
      <TextBlock x:Name="ChocoInfo" Grid.Column="3" Foreground="#8A8A8A" FontSize="12" VerticalAlignment="Center"/>
    </Grid>
  </Grid>
</Window>
'@
#endregion

#region ---------- Konfiguration ----------
$ConfigPath  = Join-Path $AppDir 'programme.json'
$Config      = $null
$ConfigError = $null
if (Test-Path -LiteralPath $ConfigPath) {
    try { $Config = Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json }
    catch { $ConfigError = $_.Exception.Message }
} else {
    $ConfigError = "Die Datei programme.json wurde nicht gefunden ($ConfigPath)."
}

$script:LogFile = $null
$script:MetaCachePath = $null
$script:MetaCache = @{}
try {
    $dataDir = Join-Path $env:ProgramData 'SoftwareCenter'
    if (-not (Test-Path -LiteralPath $dataDir)) { New-Item -ItemType Directory -Path $dataDir -Force | Out-Null }
    $script:LogFile = Join-Path $dataDir 'SoftwareCenter.log'
    if ((Test-Path -LiteralPath $script:LogFile) -and (Get-Item -LiteralPath $script:LogFile).Length -gt 5MB) {
        Move-Item -LiteralPath $script:LogFile -Destination "$($script:LogFile).old" -Force
    }
    # Zwischenspeicher für Programmnamen/-beschreibungen aus dem Chocolatey-Katalog
    $script:MetaCachePath = Join-Path $dataDir 'paketinfo.json'
    if (Test-Path -LiteralPath $script:MetaCachePath) {
        $cached = Get-Content -LiteralPath $script:MetaCachePath -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($prop in $cached.PSObject.Properties) { $script:MetaCache[$prop.Name] = $prop.Value }
    }
} catch { if (-not $script:LogFile) { $script:LogFile = $null } }

# Automatische Updates: Einstellungen und Status (für alle Benutzer), Skript unter "Programme" (nur Admins dürfen es ändern)
$script:DataDir        = $(if ($dataDir) { $dataDir } else { Join-Path $env:ProgramData 'SoftwareCenter' })
$script:AutoConfigPath = Join-Path $script:DataDir 'autoupdate.json'
$script:AutoStatusPath = Join-Path $script:DataDir 'autoupdate-status.json'
$script:AutoScriptPath = Join-Path $env:ProgramFiles 'SoftwareCenter\AutoUpdate.ps1'
$script:AutoTaskName   = 'Automatische Updates'
$script:AutoTaskPath   = '\Software-Center\'

# Zusätzliche Systemkomponenten aus programme.json (Platzhalter * erlaubt)
$script:ExtraSystem = @(@($Config.systemkomponenten) | Where-Object { $_ } | ForEach-Object { [string]$_ })

# Persönliche Einstellungen (Kachel-/Listenansicht, Systemkomponenten anzeigen)
$script:SettingsPath = Join-Path $env:LOCALAPPDATA 'SoftwareCenter\einstellungen.json'
$script:Layout = 'cards'
$script:ShowSystem = $false
$script:RepairNoAsk = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)   # "paket|version": nicht mehr nachfragen
$script:RepairLearn = @{}          # gerade erfolgreich repariertes Paket (klein geschrieben) -> Zeitpunkt
$script:HealthStartedAt = [datetime]::MinValue
$script:VariantChoice = @{}        # Variantengruppe -> gewählte Paket-ID (z. B. firefoxesr -> Firefox)
$script:AdoptAsked = $false        # Umstieg wurde schon einmal angeboten
$script:ConHold = $false           # Konsole: Vorgänge erst nach „Ausführen“ starten
try {
    if (Test-Path -LiteralPath $script:SettingsPath) {
        $s = Get-Content -LiteralPath $script:SettingsPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($s.ansicht -eq 'liste') { $script:Layout = 'list' }
        elseif ($s.ansicht -eq 'kleine') { $script:Layout = 'small' }
        if ($s.systemkomponenten -eq $true) { $script:ShowSystem = $true }
        foreach ($x in @($s.reparaturNichtFragen)) { if ($x) { [void]$script:RepairNoAsk.Add([string]$x) } }
        if ($s.varianten) { foreach ($p in $s.varianten.PSObject.Properties) { $script:VariantChoice[$p.Name] = [string]$p.Value } }
        if ($s.umstiegAngeboten -eq $true) { $script:AdoptAsked = $true }
        if ($s.konsoleAnhalten -eq $true) { $script:ConHold = $true }
    }
} catch { }
#endregion

#region ---------- Zustand ----------
$script:Items          = @{}
$script:RecList        = [System.Collections.ObjectModel.ObservableCollection[ChocoGui.PkgItem]]::new()
$script:InstalledList  = [System.Collections.ObjectModel.ObservableCollection[ChocoGui.PkgItem]]::new()
$script:UpdateList     = [System.Collections.ObjectModel.ObservableCollection[ChocoGui.PkgItem]]::new()
$script:SearchList     = [System.Collections.ObjectModel.ObservableCollection[ChocoGui.PkgItem]]::new()
$script:ActivityList   = [System.Collections.ObjectModel.ObservableCollection[ChocoGui.PkgItem]]::new()
$script:LogQueue       = [System.Collections.Concurrent.ConcurrentQueue[string]]::new()
$script:Tasks          = New-Object System.Collections.ArrayList
$script:OpQueue        = New-Object System.Collections.ArrayList
$script:CurrentOp      = $null
$script:CurrentView    = 'recommended'
$script:Choco          = $null
$script:ChocoRoot      = $null
$script:ChocoMajor     = 2
$script:IdleStatus     = 'Bereit'
$script:Filters        = @{ recommended = ''; installed = ''; updates = '' }
$script:SuppressFilter = $false
$script:Deps           = @{}      # Paket -> Abhängigkeiten
$script:DepParents     = @{}      # Abhängigkeit -> Pakete, die sie brauchen
$script:HiddenInstalled = 0
$script:HiddenUpdates  = 0
$script:PinnedUpdates  = 0
$script:Preparing      = $false   # Prüfung/Schließen geöffneter Programme läuft
$script:AutoRunning    = $false   # automatische Updates laufen gerade
$script:AutoStatus     = $null
$script:AutoStatusStamp = $null
$script:AutoCheckAt    = [datetime]::MinValue
$script:AutoTask       = $null
$script:AutoDirty      = $false
$script:AutoUiLoading  = $false
$script:SuppressSys    = $false
$script:HealthRunning  = $false
$script:HealthAgain    = $false
$script:HealthAsked    = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
$script:CatalogPending = 0
$script:CatalogAgain   = $false
$script:ForeignScanned = $false
$script:ForeignRunning = $false
$script:ForeignList    = [System.Collections.ObjectModel.ObservableCollection[ChocoGui.PkgItem]]::new()
$script:VariantGroups  = @{}
$script:LastSearch     = ''
$script:SearchSeq      = 0
$script:SearchBusy     = $false
$script:ListRunning    = $false
$script:ListAgain      = $false
$script:OutdatedRunning = $false
$script:OutdatedAgain  = $false
$script:InstalledLoaded = $false
$script:OutdatedLoaded = $false
$script:CleanupPending = $false
$script:CleanupRunning = $false
$script:CleanupOk      = $false
$script:CleanupRan     = $false
$script:MetaRunning    = $false
$script:BootstrapRunning = $false
$script:BatchTotal     = 0
$script:BatchDone      = 0
$script:BatchErrors    = 0
$script:BatchCancelled = 0
$script:RebootNeeded   = $false
$script:LeftBehind     = New-Object System.Collections.Generic.List[string]   # deinstalliert, Programm aber noch da
$script:StallSeconds   = 300      # ab so vielen Sekunden ohne Ausgabe erscheint ein Hinweis
$script:ChocoVersion   = ''
$script:Closing        = $false
$script:InTick         = $false
$script:SelSignature   = ''
$script:Initialized    = $false
# Konsole (für Profis)
$script:HeldOps        = New-Object System.Collections.ArrayList   # zurückgehaltene Vorgänge (warten auf „Ausführen“)
$script:ConEntries     = [System.Collections.ObjectModel.ObservableCollection[ChocoGui.CmdEntry]]::new()
$script:OpSeq          = 0
$script:ConRunner      = $null    # eigener Befehl, der gerade läuft
$script:ConCommand     = ''
$script:ConHistory     = New-Object System.Collections.Generic.List[string]
$script:ConHistIndex   = 0
$script:ConTick        = 0

$script:Protected = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($p in (@('chocolatey', 'choco-cleaner') + @($Config.geschuetzt))) { if ($p) { [void]$script:Protected.Add([string]$p) } }

$ActionTexts = @{
    install   = @{ running = 'Wird installiert …';  done = 'Erfolgreich installiert';  title = 'Installation';   verb = 'Installiere' }
    update    = @{ running = 'Wird aktualisiert …'; done = 'Erfolgreich aktualisiert'; title = 'Update';         verb = 'Aktualisiere' }
    uninstall = @{ running = 'Wird entfernt …';     done = 'Erfolgreich entfernt';     title = 'Deinstallation'; verb = 'Entferne' }
    repair    = @{ running = 'Wird repariert …';    done = 'Erfolgreich repariert';    title = 'Reparatur';      verb = 'Repariere' }
    adopt     = @{ running = 'Wird übernommen …';   done = 'Erfolgreich übernommen';   title = 'Übernahme';      verb = 'Übernehme' }
}

# Bekannte Programme: Anzeigename in "Apps & Features" (regulärer Ausdruck) -> Chocolatey-Paket (für den Umstieg).
# Empfohlene Programme aus programme.json haben Vorrang (eigene Muster über "erkennung").
$ForeignMap = @(
    @('^Mozilla Firefox ESR', 'FirefoxESR'), @('^Mozilla Firefox', 'Firefox'), @('^Mozilla Thunderbird', 'thunderbird'),
    @('^Google Chrome$', 'googlechrome'), @('^Chromium$', 'chromium'), @('^VLC media player', 'vlc'), @('^7-Zip', '7zip'),
    @('^Notepad\+\+', 'notepadplusplus'), @('^LibreOffice \d', 'libreoffice-fresh'),
    @('^Adobe Acrobat (Reader|\(64-bit\))', 'adobereader'), @('^GIMP', 'gimp'), @('^Inkscape', 'inkscape'), @('^Audacity', 'audacity'),
    @('^IrfanView', 'irfanview'), @('^GeoGebra Classic', 'geogebra-classic'), @('^Microsoft Visual Studio Code', 'vscode'),
    @('^Python 3\.\d+\.\d+ \(64-bit\)', 'python3'), @('^Git$|^Git version', 'git'), @('^Zoom', 'zoom'), @('^KeePassXC', 'keepassxc'),
    @('^KeePass Password Safe', 'keepass'), @('^Nextcloud$', 'nextcloud-client'), @('^PuTTY', 'putty'), @('^FileZilla', 'filezilla'),
    @('^WinSCP', 'winscp'), @('^paint\.net', 'paint.net'), @('^OBS Studio', 'obs-studio'), @('^HandBrake', 'handbrake'),
    @('^Krita', 'krita'), @('^Blender', 'blender'), @('^MuseScore', 'musescore'), @('^Eclipse Temurin JDK with Hotspot 11', 'Temurin11'),
    @('^Eclipse Temurin JDK with Hotspot 17', 'Temurin17'), @('^Eclipse Temurin JDK with Hotspot 21', 'Temurin21'), @('^Thonny', 'thonny'),
    @('^Scratch 3', 'scratch'), @('^OpenBoard', 'openboard'), @('^Stellarium', 'stellarium'), @('^QGIS', 'qgis'),
    @('^Ult[iI]Maker Cura', 'cura-new'), @('^Signal', 'signal'), @('^Spotify', 'spotify'), @('^Discord', 'discord'),
    @('^TeamViewer', 'teamviewer'), @('^AnyDesk', 'anydesk'), @('^Greenshot', 'greenshot'), @('^ShareX', 'sharex'),
    @('^PDF24', 'pdf24'), @('^SumatraPDF', 'sumatrapdf'), @('^WinDirStat', 'windirstat'), @('^VeraCrypt', 'veracrypt'),
    @('^Arduino IDE', 'arduino'), @('^OpenShot', 'openshot'), @('^Filius', 'filius'), @('^BlueJ', 'bluej'),
    @('^PyCharm Community', 'pycharm-community'), @('^PyCharm \d', 'pycharm'), @('^Obsidian', 'obsidian'), @('^Xournal\+\+', 'xournalplusplus')
)

$script:Pool = [RunspaceFactory]::CreateRunspacePool(1, 6)
$script:Pool.Open()
#endregion

#region ---------- Hilfsfunktionen ----------
function Get-ActionText([string]$Action, [string]$Kind) { return $ActionTexts[$Action][$Kind] }

function Get-CountText([int]$Count, [string]$One, [string]$Many) {
    if ($Count -eq 1) { return "1 $One" }
    return "$Count $Many"
}

function Find-Choco {
    $roots = New-Object System.Collections.Generic.List[string]
    foreach ($r in @($env:ChocolateyInstall, [Environment]::GetEnvironmentVariable('ChocolateyInstall', 'Machine'), (Join-Path $env:ProgramData 'chocolatey'))) {
        if ($r -and -not $roots.Contains($r)) { $roots.Add($r) }
    }
    foreach ($r in $roots) {
        foreach ($c in @((Join-Path $r 'choco.exe'), (Join-Path $r 'bin\choco.exe'))) {
            if (Test-Path -LiteralPath $c) { return $c }
        }
    }
    $cmd = Get-Command choco.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return $null
}

function Get-ChocoRoot([string]$ChocoExe) {
    $dir = Split-Path -Parent $ChocoExe
    if ((Split-Path -Leaf $dir) -eq 'bin') { return (Split-Path -Parent $dir) }
    return $dir
}

function Get-PkgItem([string]$Id) {
    $key = $Id.ToLowerInvariant()
    $it = $script:Items[$key]
    if (-not $it) {
        $it = [ChocoGui.PkgItem]::new($Id)
        $it.IsProtected = $script:Protected.Contains($Id) -or $key.EndsWith('.extension')
        $it.StateKnown = [bool]$script:InstalledLoaded
        $it.IsSystem = Test-SystemId $Id $script:ExtraSystem
        $script:Items[$key] = $it
    }
    return $it
}

function Test-HiddenPackage($It) {
    $k = $It.Key
    if ($k -eq 'chocolatey' -or $k.EndsWith('.extension')) { return $true }
    if ($k -match '^(.+)\.(install|portable)$') {
        $base = $script:Items[$matches[1]]
        if ($base -and $base.IsInstalled) { return $true }
    }
    return $false
}

function Test-HiddenUpdate($It) {
    if ($It.Key -match '^(.+)\.(install|portable)$') {
        $base = $script:Items[$matches[1]]
        if ($base -and $base.HasUpdate) { return $true }
    }
    return $false
}

function Sync-Collection($Coll, $NewItems) {
    $set = [System.Collections.Generic.HashSet[ChocoGui.PkgItem]]::new()
    foreach ($x in $NewItems) { [void]$set.Add($x) }
    for ($i = $Coll.Count - 1; $i -ge 0; $i--) {
        if (-not $set.Contains($Coll[$i])) { $Coll.RemoveAt($i) }
    }
    for ($i = 0; $i -lt $NewItems.Count; $i++) {
        $x = $NewItems[$i]
        if ($i -lt $Coll.Count -and ($Coll[$i] -eq $x)) { continue }
        $idx = $Coll.IndexOf($x)
        if ($idx -ge 0) { $Coll.Move($idx, $i) } else { $Coll.Insert($i, $x) }
    }
}

function Format-Duration([double]$Seconds) {
    $s = [int][Math]::Floor([Math]::Max(0, $Seconds))
    if ($s -ge 3600) { return '{0}:{1:00}:{2:00}' -f [int][Math]::Floor($s / 3600), ([int][Math]::Floor($s / 60) % 60), ($s % 60) }
    return '{0}:{1:00}' -f [int][Math]::Floor($s / 60), ($s % 60)
}

function Save-Settings {
    try {
        $dir = Split-Path -Parent $script:SettingsPath
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        $ansicht = @{ list = 'liste'; small = 'kleine' }[$script:Layout]
        if (-not $ansicht) { $ansicht = 'kacheln' }
        $json = [ordered]@{
            ansicht = $ansicht; systemkomponenten = [bool]$script:ShowSystem; reparaturNichtFragen = @($script:RepairNoAsk)
            varianten = $script:VariantChoice; umstiegAngeboten = [bool]$script:AdoptAsked
            konsoleAnhalten = [bool]$script:ConHold
        } | ConvertTo-Json
        [System.IO.File]::WriteAllText($script:SettingsPath, $json, [System.Text.Encoding]::UTF8)
    } catch { }
}

function Add-LogText([string]$Text) {
    if (-not $Text) { return }
    if ($ui) {
        # Protokoll unten und Konsole zeigen dieselbe Ausgabe
        foreach ($box in @($ui.LogBox, $ui.ConOut)) {
            if (-not $box) { continue }
            $box.AppendText($Text)
            if ($box.Text.Length -gt 400000) { $box.Text = $box.Text.Substring($box.Text.Length - 300000) }
            $box.ScrollToEnd()
        }
    }
    if ($script:LogFile) { try { [System.IO.File]::AppendAllText($script:LogFile, $Text, [System.Text.Encoding]::UTF8) } catch { } }
}

function Format-LogLine([string]$Message) {
    if ($Message) { $line = '[{0:yyyy-MM-dd HH:mm:ss}] {1}' -f (Get-Date), $Message } else { $line = '' }
    return ($line + [Environment]::NewLine)
}

function Write-Log([string]$Message) {
    Add-LogText (Format-LogLine $Message)
}

function Write-OpLog($Op, [string]$Message) {
    # Schreibt ins Gesamtprotokoll und zusätzlich ins Protokoll des Programms
    $t = Format-LogLine $Message
    Add-LogText $t
    $Op.Item.AppendLog($t)
}
#endregion

#region ---------- Hintergrundaufgaben ----------
function Start-Worker {
    param([string]$Kind, [hashtable]$P, $Context = $null, [scriptblock]$OnDone)
    $ps = [System.Management.Automation.PowerShell]::Create()
    $ps.RunspacePool = $script:Pool
    [void]$ps.AddScript($WorkerScript)
    [void]$ps.AddArgument($Kind)
    [void]$ps.AddArgument($P)
    [void]$ps.AddArgument($script:LogQueue)
    $handle = $ps.BeginInvoke()
    [void]$script:Tasks.Add([pscustomobject]@{ PS = $ps; Handle = $handle; Kind = $Kind; Context = $Context; OnDone = $OnDone })
}

function Receive-Tasks {
    if ($script:Tasks.Count -eq 0) { return }
    foreach ($t in @($script:Tasks)) {
        if (-not $t.Handle.IsCompleted) { continue }
        $script:Tasks.Remove($t)
        $result = $null
        $err = $null
        try {
            $out = $t.PS.EndInvoke($t.Handle)
            if ($out -and $out.Count -gt 0) { $result = $out[$out.Count - 1] }
        } catch {
            $err = $_.Exception.Message
            if ($_.Exception.InnerException) { $err = $_.Exception.InnerException.Message }
        }
        foreach ($er in $t.PS.Streams.Error) { Write-Log "Hinweis ($($t.Kind)): $er" }
        $t.PS.Dispose()
        if ($t.OnDone) {
            try { & $t.OnDone $result $err $t.Context }
            catch { Write-Log "Interner Fehler ($($t.Kind)): $($_.Exception.Message)" }
        }
    }
}

function Receive-LogLines {
    $sb = New-Object System.Text.StringBuilder
    $line = $null
    $n = 0
    while ($n -lt 500 -and $script:LogQueue.TryDequeue([ref]$line)) {
        $n++
        if ($line -match '^\s*Progress:') { continue }
        [void]$sb.AppendLine($line)
    }
    if ($sb.Length -gt 0) { Add-LogText $sb.ToString() }
}
#endregion

#region ---------- Chocolatey-Abfragen ----------
function Update-Installed {
    if (-not $script:Choco) { return }
    if ($script:ListRunning) { $script:ListAgain = $true; return }
    $script:ListRunning = $true
    $chocoArgs = if ($script:ChocoMajor -lt 2) { 'list --local-only -r' } else { 'list -r' }
    Start-Worker -Kind 'query' -P @{ File = $script:Choco; Args = $chocoArgs } -OnDone {
        param($r, $err)
        $script:ListRunning = $false
        if ($r -and ($r.ExitCode -in 0, 2 -or @($r.Lines).Count -gt 0)) { Set-InstalledState @($r.Lines) }
        else { Write-Log "Die Liste der installierten Programme konnte nicht gelesen werden. $err" }
        if ($script:ListAgain) { $script:ListAgain = $false; Update-Installed }
    }
}

function Set-InstalledState([string[]]$Lines) {
    $map = @{}
    foreach ($l in $Lines) {
        if ($l -match '^([^|\s]+)\|([^|\s]+)\s*$') { $map[$matches[1].ToLowerInvariant()] = @($matches[1], $matches[2]) }
    }
    foreach ($k in @($map.Keys)) { [void](Get-PkgItem $map[$k][0]) }
    foreach ($it in @($script:Items.Values)) {
        $v = $null
        if ($map.ContainsKey($it.Key)) { $v = $map[$it.Key][1] }
        $it.InstalledVersion = $v
        if (-not $it.StateKnown) { $it.StateKnown = $true }
    }
    $script:InstalledLoaded = $true
    Update-SystemFlags
    Sync-InstalledList
    Sync-UpdateList   # falls "choco outdated" schneller war als "choco list"
    # Bewusst KEINE automatische Auswahl: angehakt wird nur, was der Benutzer selbst anklickt
    # (oder über den Knopf "Grundausstattung auswählen").
    Update-VariantDisplay
    Update-Catalog
    Update-Dependencies
    Update-Pins
    Update-Health
    if (-not $script:ForeignScanned) { $script:ForeignScanned = $true; Update-Foreign }
}

function Update-Health {
    # Beschädigte MSI-Installationen finden (im Hintergrund)
    if (-not $script:ChocoRoot) { return }
    if ($script:HealthRunning) { $script:HealthAgain = $true; return }
    $script:HealthRunning = $true
    $script:HealthStartedAt = Get-Date
    $ids = @($script:Items.Values | Where-Object { $_.IsInstalled } | ForEach-Object { $_.Id })
    Start-Worker -Kind 'health' -P @{ Root = $script:ChocoRoot; Ids = $ids; DataDir = $script:DataDir } -OnDone {
        param($r, $err)
        $script:HealthRunning = $false
        if ($r) { Set-HealthState @($r.Items) $script:HealthStartedAt } elseif ($err) { Write-Log "Prüfung auf beschädigte Installationen fehlgeschlagen: $err" }
        if ($script:HealthAgain) { $script:HealthAgain = $false; Update-Health }
    }
}

function Get-VisibleItemFor([string]$Id) {
    # Ein .install/.portable-Paket wird über sein Metapaket angezeigt (z. B. vlc.install -> vlc)
    if ($Id -match '^(.+)\.(install|portable)$') {
        $base = $script:Items[$matches[1].ToLowerInvariant()]
        if ($base -and $base.IsInstalled) { return $base }
    }
    return $script:Items[$Id.ToLowerInvariant()]
}

function Set-HealthState($Results, [datetime]$StartedAt = [datetime]::MinValue) {
    $broken = @{}
    foreach ($res in $Results) {
        if (-not $res) { continue }
        $vis = Get-VisibleItemFor $res.Id
        if (-not $vis) { continue }
        $vis.IsMsi = $true
        $k = $res.Id.ToLowerInvariant()
        if ($script:RepairLearn.ContainsKey($k) -and $StartedAt -gt $script:RepairLearn[$k]) {
            # Prüfung nach einer erfolgreichen Reparatur: Fehlen immer noch Dateien, entfernt das Setup sie selbst.
            $script:RepairLearn.Remove($k)
            if ($res.Broken) {
                Add-MsiKnown $script:DataDir $res.Id $res.Components
                Write-Log ('Nach der Reparatur fehlen bei {0} weiterhin: {1} – das Installationsprogramm entfernt diese Dateien offenbar selbst. Sie gelten künftig nicht mehr als Schaden.' -f $vis.Title, (@($res.Files) -join ', '))
                $res.Broken = $false
            }
        }
        if (-not $vis.RepairId -or $res.Broken) { $vis.RepairId = $res.Id }
        if ($res.Broken) { $broken[$vis.Key] = $vis; $vis.BrokenFiles = (@($res.Files) | Select-Object -First 5) -join ', ' }
    }
    foreach ($it in @($script:Items.Values)) {
        $b = $broken.ContainsKey($it.Key)
        if ($it.IsBroken -eq $b) { continue }
        $it.IsBroken = $b
        if ($it.IsBusy) { continue }
        if ($b) {
            $it.StatusText = '⚠ Installation beschädigt – startet evtl. nicht. Bitte „Reparieren“.'
            $it.StatusColor = '#C42B1C'
            Write-Log ('Beschädigte Installation erkannt: {0} ({1}) – fehlende Dateien: {2}' -f $it.Title, $it.RepairId, $it.BrokenFiles)
        } elseif ($it.StatusText -like '⚠ Installation beschädigt*') { $it.StatusText = '' }
    }
    # Einmal fragen (pro Paketversion), ob repariert werden soll
    $ask = @($broken.Values | Where-Object { -not $_.IsBusy -and -not $script:RepairNoAsk.Contains($_.Id + '|' + $_.InstalledVersion) -and -not $script:HealthAsked.Contains($_.Key) })
    if ($ask.Count -eq 0 -or $script:Closing) { return }
    foreach ($it in $ask) { [void]$script:HealthAsked.Add($it.Key) }
    $names = ($ask | ForEach-Object { $_.Title }) -join ', '
    $q = ('Diese Installation ist beschädigt und startet vermutlich nicht: {0}' -f $names) + "`n`n" +
         'Windows Installer meldet fehlende Dateien. Meist war das Programm während eines Updates geöffnet – die Dateien wurden dann beim nächsten Neustart gelöscht.' + "`n`n" +
         'Jetzt reparieren? Das Programm wird neu heruntergeladen und alle Dateien werden neu geschrieben. Einstellungen und Dokumente bleiben erhalten.' + "`n`n" +
         '(Bei „Nein“ wird für diese Version nicht mehr nachgefragt. Die Reparatur geht weiterhin über den Knopf „Reparieren“.)'
    if ((Show-Message $q -Buttons YesNo -Icon Warning -Owner $script:Window) -eq 'Yes') {
        foreach ($it in $ask) { if ($it.CanRepair) { Add-Operation 'repair' $it } }
    } else {
        foreach ($it in $ask) { [void]$script:RepairNoAsk.Add($it.Id + '|' + $it.InstalledVersion) }
        Save-Settings
    }
}

function Update-SystemFlags {
    # Systemkomponenten: feste Muster (Test-SystemId) und Hilfspakete von Metapaketen (z. B. python315 zu python3)
    foreach ($it in @($script:Items.Values)) {
        $sys = $false
        if (-not $it.IsRecommended) {
            $sys = Test-SystemId $it.Id $script:ExtraSystem
            if (-not $sys) {
                foreach ($parent in @($script:DepParents[$it.Key])) {
                    if (-not $parent -or $parent -eq $it.Key -or -not $it.Key.StartsWith($parent)) { continue }
                    $pi = $script:Items[$parent]
                    if ($pi -and $pi.IsInstalled) { $sys = $true; break }
                }
            }
        }
        if ($it.IsSystem -ne $sys) { $it.IsSystem = $sys }
    }
}

function Update-Dependencies {
    if (-not $script:ChocoRoot) { return }
    Start-Worker -Kind 'deps' -P @{ Root = $script:ChocoRoot } -OnDone {
        param($r, $err)
        if (-not $r) { return }
        $deps = @{}; $parents = @{}
        foreach ($pair in @($r.Items)) {
            $a = ([string]$pair).ToLowerInvariant().Split('|')
            if ($a.Count -ne 2) { continue }
            if (-not $deps[$a[0]]) { $deps[$a[0]] = New-Object System.Collections.Generic.List[string] }
            if (-not $parents[$a[1]]) { $parents[$a[1]] = New-Object System.Collections.Generic.List[string] }
            $deps[$a[0]].Add($a[1]); $parents[$a[1]].Add($a[0])
        }
        $script:Deps = $deps
        $script:DepParents = $parents
        Update-SystemFlags
        Sync-InstalledList
        Sync-UpdateList
    }
}

function Update-Pins {
    if (-not $script:Choco) { return }
    Start-Worker -Kind 'query' -P @{ File = $script:Choco; Args = 'pin list -r' } -OnDone {
        param($r, $err)
        if (-not $r -or $r.ExitCode -ne 0) { return }
        $set = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach ($l in @($r.Lines)) { if ($l -match '^([^|\s]+)\|') { [void]$set.Add($matches[1]) } }
        foreach ($it in @($script:Items.Values)) { if ($it.IsInstalled) { $it.IsPinned = $set.Contains($it.Id) } }
        Sync-UpdateList
    }
}

function Sync-InstalledList {
    $all = @($script:Items.Values | Where-Object { $_.IsInstalled -and -not (Test-HiddenPackage $_) })
    $script:HiddenInstalled = @($all | Where-Object { $_.IsSystem }).Count
    $visible = @($all | Where-Object { $script:ShowSystem -or -not $_.IsSystem } | Sort-Object Title)
    Sync-Collection $script:InstalledList $visible
}

function Sync-UpdateList {
    $all = @($script:Items.Values | Where-Object { $_.HasUpdate -and -not (Test-HiddenUpdate $_) })
    $script:HiddenUpdates = @($all | Where-Object { $_.IsSystem }).Count
    $script:PinnedUpdates = @($script:Items.Values | Where-Object { $_.IsInstalled -and $_.IsPinned -and $_.AvailableVersion }).Count
    $visible = @($all | Where-Object { $script:ShowSystem -or -not $_.IsSystem } | Sort-Object Title)
    Sync-Collection $script:UpdateList $visible
}

function Set-ShowSystem([bool]$Show) {
    if ($script:SuppressSys) { return }
    $script:ShowSystem = $Show
    $script:SuppressSys = $true
    try {
        if ($ui.SysToggle.IsChecked -ne $Show) { $ui.SysToggle.IsChecked = $Show }
        if ($ui.SetShowSystem.IsChecked -ne $Show) { $ui.SetShowSystem.IsChecked = $Show }
    } finally { $script:SuppressSys = $false }
    Save-Settings
    Sync-InstalledList
    Sync-UpdateList
}

function Test-FilterMatch($It, [string]$F) {
    if (-not $F) { return $true }
    return ($It.Title.IndexOf($F, [StringComparison]::OrdinalIgnoreCase) -ge 0 -or
            $It.Id.IndexOf($F, [StringComparison]::OrdinalIgnoreCase) -ge 0 -or
            $It.Description.IndexOf($F, [StringComparison]::OrdinalIgnoreCase) -ge 0)
}

function Update-RecFilter {
    # Empfohlene Programme nach Filtertext neu gruppieren (leere Kategorien entfallen)
    $f = $script:Filters['recommended']
    $script:RecGroups.Clear()
    foreach ($def in $script:RecGroupDefs) {
        $items = @($def.Items | Where-Object { Test-FilterMatch $_ $f })
        if ($items.Count -eq 0) { continue }
        $g = [ChocoGui.PkgGroup]::new($def.Name)
        foreach ($it in $items) { $g.Items.Add($it) }
        $script:RecGroups.Add($g)
    }
}

function Set-ViewFilter([string]$Text) {
    if ($script:SuppressFilter) { return }
    $view = $script:CurrentView
    if (-not $script:Filters.ContainsKey($view)) { return }
    $script:Filters[$view] = $Text.Trim()
    switch ($view) {
        'recommended' { Update-RecFilter }
        'installed'   { $script:InstalledView.Refresh() }
        'updates'     { $script:UpdateView.Refresh() }
    }
}

function Set-ItemInfo($It, [string]$Title, [string]$Summary) {
    if (-not $It.HasCustomTitle -and $Title) { $It.Title = $Title }
    if (-not $It.HasDescription -and $Summary) { $It.Description = $Summary }
}

#region ---------- Umstieg: Programme übernehmen, die ohne Chocolatey installiert wurden ----------
function Compare-LooseVersion([string]$A, [string]$B) {
    # Vergleicht nur so viele Zahlenteile, wie beide Versionen haben (26.8.3.1 = 26.8.3). -1 / 0 / 1
    $x = @([regex]::Matches($A, '\d+') | ForEach-Object { [long]$_.Value })
    $y = @([regex]::Matches($B, '\d+') | ForEach-Object { [long]$_.Value })
    if ($x.Count -eq 0 -or $y.Count -eq 0) { return -1 }
    $n = [Math]::Min($x.Count, $y.Count)
    for ($i = 0; $i -lt $n; $i++) { if ($x[$i] -ne $y[$i]) { return $(if ($x[$i] -lt $y[$i]) { -1 } else { 1 }) } }
    return 0
}

function Find-ForeignPackage([string]$Name) {
    # 1. eigenes Muster aus programme.json ("erkennung"), 2. bekannte Programme, 3. Name eines empfohlenen Programms
    foreach ($it in @($script:Items.Values)) {
        if ($it.IsRecommended -and $it.DetectPattern -and $Name -match $it.DetectPattern) { return $it.Id }
    }
    foreach ($m in $ForeignMap) {
        if ($Name -match $m[0]) {
            $id = $m[1]
            # Bevorzugt die ID, unter der das Programm in programme.json steht (z. B. 7zip -> 7zip.install)
            foreach ($cand in @($id, "$id.install", ($id -replace '\.install$', ''))) {
                $ri = $script:Items[$cand.ToLowerInvariant()]
                if ($ri -and $ri.IsRecommended) { return $ri.Id }
            }
            return $id
        }
    }
    foreach ($it in @($script:Items.Values)) {
        if (-not $it.IsRecommended -or $it.Title.Length -lt 4) { continue }
        if ($Name -match ('^(?i)' + [regex]::Escape($it.Title) + '(\s|$|\d|\()')) { return $it.Id }
    }
    return $null
}

function Get-ForeignMode($It) {
    if ($It.ForeignScope -eq 'user') { return 'user' }
    if (-not $It.LatestVersion) { return 'upgrade' }
    $c = Compare-LooseVersion $It.ForeignVersion $It.LatestVersion
    if ($c -gt 0) { return 'register' }     # vorhandene Version ist neuer als das Paket: nur übernehmen, nichts installieren
    if ($c -eq 0) { return 'same' }
    return 'upgrade'
}

function Update-ForeignModes {
    foreach ($it in @($script:ForeignList)) {
        $m = Get-ForeignMode $it
        if ($it.ForeignMode -ne $m) { $it.ForeignMode = $m; $it.RaiseForeign() }
        if (-not $it.IsBusy -and ($it.StatusText -eq '' -or $it.StatusText -like 'Version * vorhanden*' -or $it.StatusText -like 'Version * nur für*')) {
            $it.StatusText = $it.ForeignHint; $it.StatusColor = '#8A5300'
        }
    }
}

function Update-Foreign {
    if (-not $script:ChocoRoot -or $script:ForeignRunning) { return }
    $script:ForeignRunning = $true
    Start-Worker -Kind 'foreign' -P @{ Root = $script:ChocoRoot } -OnDone {
        param($r, $err)
        $script:ForeignRunning = $false
        if ($r) { Set-ForeignState @($r.Items) } elseif ($err) { Write-Log "Suche nach selbst installierten Programmen fehlgeschlagen: $err" }
    }
}

function Set-ForeignState($Entries) {
    $found = [ordered]@{}
    foreach ($e in $Entries) {
        if (-not $e) { continue }
        $id = Find-ForeignPackage $e.Name
        if (-not $id) { continue }
        $key = $id.ToLowerInvariant()
        if (-not $found.Contains($key)) { $found[$key] = @($id, $e) }
    }
    $list = New-Object System.Collections.Generic.List[object]
    foreach ($key in $found.Keys) {
        $id = $found[$key][0]; $e = $found[$key][1]
        $it = Get-PkgItem $id
        if ($it.IsInstalled) { continue }   # wird schon über Chocolatey verwaltet
        $group = Get-VariantGroup $it
        if ($group -and @($group.Members | Where-Object { $_.IsInstalled }).Count -gt 0) { continue }
        if (-not $it.HasCustomTitle -and -not $it.IsRecommended) {
            # Anzeigename ohne Architektur und Versionsnummer, z. B. "FileZilla 3.72.1" -> "FileZilla"
            $it.Title = (($e.Name -replace '\s*\((x64|x86|64-bit|32-bit|x64 [a-z-]+)[^)]*\)', '') -replace '\s+v?\d+(\.\d+)+.*$', '').Trim()
        }
        $it.ForeignName = $e.Name
        $it.ForeignVersion = $e.Version
        $it.ForeignScope = $e.Scope
        $it.ForeignMode = Get-ForeignMode $it
        $it.IsForeign = $true
        $it.RaiseForeign()
        if ($group -and $group.Current -ne $it) { Set-VariantCurrent $group $it }
        $list.Add($it)
    }
    foreach ($it in @($script:ForeignList)) {
        if (-not $list.Contains($it) -and -not $it.IsBusy) { $it.IsForeign = $false; $it.RaiseForeign(); if ($it.StatusText -like 'Version * vorhanden*') { $it.StatusText = '' } }
    }
    Sync-Collection $script:ForeignList @($list | Sort-Object Title)
    Update-ForeignModes
    Update-Catalog
    if ($list.Count -gt 0) { Write-Log ("Ohne Software-Center installiert (Umstieg möglich): " + (($list | ForEach-Object { "$($_.Title) $($_.ForeignVersion)" }) -join ', ')) }

    # Einmal anbieten, alles zu übernehmen
    $adoptable = @($list | Where-Object { $_.CanAdopt -and $_.ForeignMode -ne 'user' })
    if ($adoptable.Count -gt 0 -and -not $script:AdoptAsked -and -not $script:Closing) {
        $script:AdoptAsked = $true
        Save-Settings
        $names = (@($adoptable | Select-Object -First 6 | ForEach-Object { $_.Title }) -join ', ') + $(if ($adoptable.Count -gt 6) { ' …' } else { '' })
        $q = ('Auf diesem Computer sind {0} Programme installiert, die noch nicht über das Software-Center verwaltet werden: {1}' -f $adoptable.Count, $names) + "`n`n" +
             'Jetzt übernehmen? Sie bekommen dann Updates über das Software-Center – auch automatisch. Einstellungen und Daten bleiben erhalten; ältere Versionen werden dabei auf den neuesten Stand gebracht.' + "`n`n" +
             '(Die Übersicht steht jederzeit unter „Umstieg“.)'
        if ((Show-Message $q -Buttons YesNo -Icon Question -Owner $script:Window) -eq 'Yes') {
            $ui.NavAdopt.IsChecked = $true
            Invoke-AdoptAll
        }
    }
}

function Invoke-AdoptAll {
    foreach ($it in @($script:ForeignList)) { if ($it.CanAdopt -and $it.ForeignMode -ne 'user') { Add-Operation 'adopt' $it } }
}
#endregion

#region ---------- Varianten (z. B. Firefox ESR / aktuell) ----------
function Get-VariantGroup($It) {
    foreach ($g in $script:VariantGroups.Values) { if ($g.Members.Contains($It)) { return $g } }
    return $null
}

function Set-VariantCurrent($Group, $It, [switch]$Save) {
    $old = $Group.Current
    if ($old -ne $It) {
        $Group.Current = $It
        $i = $script:RecList.IndexOf($old); if ($i -ge 0) { $script:RecList[$i] = $It }
        foreach ($def in $script:RecGroupDefs) { $j = $def.Items.IndexOf($old); if ($j -ge 0) { $def.Items[$j] = $It } }
        if ($old.IsSelected) { $old.IsSelected = $false; $It.IsSelected = $true }
        Update-RecFilter
    }
    foreach ($o in $Group.Options) { $o.IsCurrent = ($o.Id -eq $It.Id) }
    if ($Save) { $script:VariantChoice[$Group.Key] = $It.Id; Save-Settings }
}

function Update-VariantDisplay {
    # Ist eine andere Variante installiert als angezeigt, wird diese angezeigt
    foreach ($g in $script:VariantGroups.Values) {
        if ($g.Current.IsInstalled) { continue }
        $inst = @($g.Members | Where-Object { $_.IsInstalled }) | Select-Object -First 1
        if ($inst) { Set-VariantCurrent $g $inst }
    }
}

function Switch-Variant($Opt) {
    $g = $script:VariantGroups[$Opt.GroupKey]
    if (-not $g) { return }
    $target = @($g.Members | Where-Object { $_.Id -eq $Opt.Id }) | Select-Object -First 1
    if (-not $target) { return }
    # andere Variante installiert (über Chocolatey oder von Hand)?
    $installed = @($g.Members | Where-Object { ($_.IsInstalled -or $_.IsForeign) -and $_ -ne $target })
    if ($g.Current -eq $target -and ($target.IsInstalled -or $installed.Count -eq 0)) { return }
    if (@($g.Members | Where-Object { $_.IsBusy }).Count -gt 0) {
        [void](Show-Message 'Bitte warten, bis der laufende Vorgang für dieses Programm fertig ist.' -Owner $script:Window); return
    }
    if ($target.IsInstalled -or $installed.Count -eq 0) { Set-VariantCurrent $g $target -Save; return }
    $from = $installed[0]
    $q = ('Von „{0}“ auf „{1}“ umsteigen?' -f $from.Title, $target.Title) + "`n`n" +
         ('„{0}“ wird entfernt und „{1}“ installiert. Lesezeichen, Passwörter und Einstellungen bleiben im Benutzerprofil erhalten.' -f $from.Title, $target.Title)
    $hint = $g.Hints[$target.Id.ToLowerInvariant()]
    if ($hint) { $q += "`n`n" + 'Achtung: ' + $hint }
    $icon = $(if ($hint) { 'Warning' } else { 'Question' })
    if ((Show-Message $q -Buttons YesNo -Icon $icon -Owner $script:Window) -ne 'Yes') { return }
    Set-VariantCurrent $g $target -Save
    foreach ($x in $installed) { if ($x.IsInstalled) { Add-Operation 'uninstall' $x } }
    Add-Operation 'install' $target -VariantChecked
}
#endregion

function Invoke-SelfUpdate {
    # Chocolatey und choco-cleaner werden bei jeder Update-Prüfung mitgeprüft und ohne Rückfrage aktualisiert
    foreach ($k in 'chocolatey', 'choco-cleaner') {
        $it = $script:Items[$k]
        if (-not $it -or -not $it.CanUpdate) { continue }
        if (@(@($script:OpQueue) + @($script:HeldOps) | Where-Object { $_.Item -eq $it }).Count -gt 0) { continue }
        Write-Log ('{0} wird automatisch aktualisiert ({1} → {2}).' -f $it.Title, $it.InstalledVersion, $it.AvailableVersion)
        Add-Operation 'update' $it -Front -NoConfirm
    }
}

function Update-ChocoVersion([scriptblock]$Then) {
    Start-Worker -Kind 'query' -P @{ File = $script:Choco; Args = '--version' } -Context $Then -OnDone {
        param($r, $err, $then)
        $v = ''
        if ($r) { $v = [string](@($r.Lines) | Where-Object { $_ -match '^\d+\.\d+' } | Select-Object -First 1) }
        if ($v -match '^(\d+)\.') { $script:ChocoMajor = [int]$matches[1] }
        $script:ChocoVersion = $v.Trim()
        $ui.ChocoInfo.Text = ("Version $AppVersion  ·  Chocolatey " + $v).Trim()
        if ($then) { & $then }
    }
}

function Set-CatalogInfo($It, $C) {
    # Katalogdaten (aus Zwischenspeicher oder frisch) auf ein Programm übertragen
    Set-ItemInfo $It ([string]$C.t) ([string]$C.s)
    if ($C.v) { $It.LatestVersion = [string]$C.v }
    if ($null -ne $C.a) { $It.SetApproval([string]$C.a, [string]$C.sc, [string]$C.fr) }
}

function Save-CatalogCache {
    if (-not $script:MetaCachePath) { return }
    try { [System.IO.File]::WriteAllText($script:MetaCachePath, ($script:MetaCache | ConvertTo-Json -Depth 3 -Compress), [System.Text.Encoding]::UTF8) } catch { }
}

function Update-Catalog {
    # Titel, Beschreibung, neueste Version und Freigabestatus für empfohlene, installierte und gefundene Programme
    if ($script:CatalogPending -gt 0) { $script:CatalogAgain = $true; return }
    $cand = New-Object System.Collections.Generic.List[object]
    foreach ($it in @($script:Items.Values)) {
        if ($it.IsRecommended -or $it.IsInstalled -or $it.IsForeign) { $cand.Add($it) }
    }
    $limit = (Get-Date).AddDays(-3)
    $missing = New-Object System.Collections.Generic.List[string]
    foreach ($it in $cand) {
        $c = $script:MetaCache[$it.Key]
        if ($c) { Set-CatalogInfo $it $c }
        $fresh = $false
        if ($c -and $c.d) { try { $fresh = ([datetime]$c.d) -gt $limit } catch { } }
        if (-not $fresh) { $missing.Add($it.Id) }
    }
    if ($missing.Count -eq 0) { Update-ForeignModes; return }
    # auf bis zu drei Hintergrund-Arbeiter verteilen
    $n = [Math]::Min(3, $missing.Count)
    $script:CatalogPending = $n
    for ($w = 0; $w -lt $n; $w++) {
        $chunk = @(for ($i = $w; $i -lt $missing.Count; $i += $n) { $missing[$i] })
        Start-Worker -Kind 'catalog' -P @{ Ids = $chunk } -OnDone {
            param($r, $err)
            $script:CatalogPending--
            foreach ($m in @($r.Items)) {
                if (-not $m) { continue }
                $key = ([string]$m.Id).ToLowerInvariant()
                $entry = [pscustomobject]@{ t = [string]$m.Title; s = [string]$m.Summary; v = [string]$m.Version; a = [string]$m.Status; sc = [string]$m.Scan; fr = [string]$m.Flag; d = (Get-Date).ToString('s') }
                $script:MetaCache[$key] = $entry
                $it = $script:Items[$key]
                if ($it) { Set-CatalogInfo $it $entry }
            }
            if ($script:CatalogPending -le 0) {
                $script:CatalogPending = 0
                Save-CatalogCache
                Sync-InstalledList
                Sync-UpdateList
                Update-ForeignModes
                if ($script:CatalogAgain) { $script:CatalogAgain = $false; Update-Catalog }
            }
        }
    }
}

function Update-Outdated {
    if (-not $script:Choco) { return }
    if ($script:OutdatedRunning) { $script:OutdatedAgain = $true; return }
    $script:OutdatedRunning = $true
    Start-Worker -Kind 'query' -P @{ File = $script:Choco; Args = 'outdated -r --ignore-unfound' } -OnDone {
        param($r, $err)
        $script:OutdatedRunning = $false
        if ($r) { Set-OutdatedState @($r.Lines) }
        else { Write-Log "Die Suche nach Updates ist fehlgeschlagen. $err" }
        if ($script:OutdatedAgain) { $script:OutdatedAgain = $false; Update-Outdated }
    }
}

function Set-OutdatedState([string[]]$Lines) {
    $map = @{}
    foreach ($l in $Lines) {
        if ($l -match '^([^|\s]+)\|([^|]*)\|([^|\s]+)\|(true|false)\s*$') {
            $map[$matches[1].ToLowerInvariant()] = @($matches[1], $matches[3], ($matches[4] -eq 'true'))
        }
    }
    foreach ($k in @($map.Keys)) { [void](Get-PkgItem $map[$k][0]) }
    foreach ($it in @($script:Items.Values)) {
        if ($map.ContainsKey($it.Key)) {
            $e = $map[$it.Key]
            $it.IsPinned = [bool]$e[2]
            $it.AvailableVersion = $e[1]
        } else {
            $it.AvailableVersion = $null
        }
    }
    $script:OutdatedLoaded = $true
    Sync-UpdateList
    Invoke-SelfUpdate
}

function Start-Search([string]$Term) {
    $Term = ([string]$Term).Trim()
    if (-not $Term) { return }
    $script:SearchSeq++
    $script:LastSearch = $Term
    $script:SearchBusy = $true
    $script:SearchList.Clear()
    Start-Worker -Kind 'search' -P @{ Term = $Term; File = $script:Choco } -Context $script:SearchSeq -OnDone {
        param($r, $err, $seq)
        if ($seq -ne $script:SearchSeq) { return }
        $script:SearchBusy = $false
        if ($err) { Write-Log "Suche fehlgeschlagen: $err"; return }
        if ($r.Error) { Write-Log "Hinweis: Online-Katalog nicht erreichbar ($($r.Error)) – es wurde über choco gesucht." }
        Show-SearchResults @($r.Items) $script:LastSearch
    }
}

function Show-SearchResults($Results, [string]$Term) {
    $list = [System.Collections.Generic.List[ChocoGui.PkgItem]]::new()
    foreach ($res in $Results) {
        if (-not $res -or -not $res.Id) { continue }
        $it = Get-PkgItem ([string]$res.Id)
        if (-not $it.HasCustomTitle -and $res.Title) { $it.Title = [string]$res.Title }
        if (-not $it.HasDescription -and $res.Summary) { $it.Description = [string]$res.Summary }
        if ($res.Version) { $it.LatestVersion = [string]$res.Version }
        if ($res.Downloads) { $it.Downloads = [long]$res.Downloads }
        if ($res.Status -or $res.Scan) {
            $it.SetApproval([string]$res.Status, [string]$res.Scan, [string]$res.Flag)
            $script:MetaCache[$it.Key] = [pscustomobject]@{ t = [string]$res.Title; s = [string]$res.Summary; v = [string]$res.Version; a = [string]$res.Status; sc = [string]$res.Scan; fr = [string]$res.Flag; d = (Get-Date).ToString('s') }
        }
        if (-not $list.Contains($it)) { $list.Add($it) }
    }
    $t = $Term.ToLowerInvariant()
    $sorted = $list | Sort-Object @{ Expression = { if ($_.Key -eq $t -or $_.Title.ToLowerInvariant() -eq $t) { 0 } else { 1 } } },
                                  @{ Expression = { $_.Downloads }; Descending = $true }
    foreach ($it in $sorted) { $script:SearchList.Add($it) }
}
#endregion

#region ---------- Warteschlange: Installieren / Aktualisieren / Entfernen ----------
function Add-Operation([string]$Action, $Item, [switch]$Force, [switch]$Front, [switch]$NoConfirm, [switch]$VariantChecked, [switch]$Release) {
    if ($Item.IsBusy) { return }
    # In der Konsole geänderter Befehl für dieses angehakte Programm?
    $override = $null
    $sel = Find-ConEntry ('sel|' + $Item.Key)
    if ($sel -and $sel.Action -eq $Action -and $sel.IsEdited) {
        if (-not $sel.IsValid) {
            $q = ('Der in der Konsole geänderte Befehl für „{0}“ ist ungültig – er muss mit „choco“ beginnen:' -f $Item.Title) + "`n`n" + $sel.Command
            [void](Show-Message $q -Icon Warning -Owner $script:Window)
            return
        }
        $override = $sel.Arguments
    }
    # Varianten (z. B. Firefox ESR / aktuell) installieren in denselben Ordner. Ist schon eine andere Variante da,
    # nie einfach darüber installieren (ESR über aktuellem Firefox sperrt das Profil), sondern immer über den
    # Umstieg mit Rückfrage – egal ob über Kachel, „Ausgewählte installieren“, Suche oder „Wiederholen“.
    if ($Action -eq 'install' -and -not $VariantChecked) {
        $group = Get-VariantGroup $Item
        if ($group) {
            $Item.IsSelected = $false
            if ($script:ForeignRunning -or -not $script:ForeignScanned) {
                [void](Show-Message ('„{0}“: Das Software-Center prüft noch, welche Programme schon installiert sind. Bitte in ein paar Sekunden noch einmal versuchen.' -f $Item.Title) -Owner $script:Window)
                return
            }
            if (@($group.Members | Where-Object { $_ -ne $Item -and ($_.IsInstalled -or $_.IsForeign) }).Count -gt 0) {
                $opt = @($group.Options | Where-Object { $_.Id -eq $Item.Id }) | Select-Object -First 1
                if ($opt) { Switch-Variant $opt }
                return
            }
        }
    }
    # Nicht freigegebene Pakete nur nach ausdrücklicher Bestätigung
    if (-not $NoConfirm -and $Action -in 'install', 'update', 'adopt' -and $Item.ApprovalLevel -ge 2 -and -not $Item.IsSystem) {
        $q = ('„{0}“ – {1}' -f $Item.Title, $Item.ApprovalText) + "`n`n" + $Item.ApprovalTip + "`n`n" + 'Trotzdem fortfahren?'
        if ((Show-Message $q -Buttons YesNo -Icon Warning -Owner $script:Window) -ne 'Yes') { return }
        if ($Item.IsBusy) { return }
    }
    $Item.IsSelected = $false
    $Item.LastAction = $Action
    $Item.Phase = 'queued'
    $Item.ProgressValue = -1
    $Item.ElapsedText = ''
    $Item.StatusColor = '#5F5F5F'
    $script:OpSeq++
    $op = [pscustomobject]@{
        Action = $Action; Item = $Item; Force = [bool]$Force; Runner = $null; BaseText = ''
        Output = (New-Object System.Collections.Generic.List[string]); LastSec = -1; Stalled = $false; Cancelling = $false
        Checked = $false; RestartPaths = @(); Front = [bool]$Front
        Seq = $script:OpSeq; Entry = $null; ArgsOverride = $override; Args = ''
    }
    $idx = $script:ActivityList.IndexOf($Item)
    if ($idx -ge 0) { $script:ActivityList.Move($idx, $script:ActivityList.Count - 1) } else { $script:ActivityList.Add($Item) }
    if ($script:ConHold -and -not $Release) {
        # Konsole: „Vor dem Start hier anhalten“ – erst nach „Ausführen“ in die Warteschlange
        $Item.StatusText = 'Wartet auf „Ausführen“ in der Konsole'
        [void]$script:HeldOps.Add($op)
        return
    }
    Add-QueuedOp $op
    Step-Queue
}

function Add-QueuedOp($Op) {
    $Op.Item.StatusText = 'In der Warteschlange …'
    if ($Op.Front) {
        # vor alle anderen wartenden Vorgänge (z. B. Chocolatey selbst)
        $pos = 0
        while ($pos -lt $script:OpQueue.Count -and $script:OpQueue[$pos].Front) { $pos++ }
        $script:OpQueue.Insert($pos, $Op)
    } else { [void]$script:OpQueue.Add($Op) }
    $script:BatchTotal++
}

function Stop-Operation($Item, [switch]$NoConfirm) {
    # Wartend: einfach aus der Warteschlange nehmen
    $removed = $false
    for ($i = $script:OpQueue.Count - 1; $i -ge 0; $i--) {
        if ($script:OpQueue[$i].Item -eq $Item) {
            $script:OpQueue.RemoveAt($i)
            $script:BatchTotal--
            $removed = $true
        }
    }
    for ($i = $script:HeldOps.Count - 1; $i -ge 0; $i--) {
        if ($script:HeldOps[$i].Item -eq $Item) { $script:HeldOps.RemoveAt($i); $removed = $true }
    }
    if ($removed) {
        $Item.Phase = ''
        $Item.StatusText = ''
        $Item.ElapsedText = ''
        [void]$script:ActivityList.Remove($Item)
        if ($script:BatchTotal -le 0 -and -not $script:CurrentOp -and -not $script:CleanupRunning) { Step-Queue }
        return
    }
    # Läuft gerade: choco samt Installer beenden
    $op = $script:CurrentOp
    if (-not $op -or $op.Item -ne $Item -or -not $op.Runner -or $op.Cancelling) { return }
    if (-not $NoConfirm) {
        $q = ('Soll der laufende Vorgang „{0}“ abgebrochen werden?' -f $Item.Title) + "`n`n" +
             'Chocolatey und das Installationsprogramm werden sofort beendet. Das Programm kann dadurch unvollständig installiert bleiben – ' +
             'mit „Wiederholen“ lässt sich der Vorgang später erneut starten.'
        if ((Show-Message $q -Buttons YesNo -Icon Warning -Owner $script:Window) -ne 'Yes') { return }
        if ($script:CurrentOp -ne $op) { return }   # inzwischen von selbst fertig geworden
    }
    $op.Cancelling = $true
    $op.BaseText = 'Wird abgebrochen …'
    $Item.StatusText = $op.BaseText
    $Item.StatusColor = '#9D5D00'
    Write-OpLog $op 'Abbruch angefordert – beende choco und alle gestarteten Installationsprogramme …'
    $op.Runner.Kill()
}

function Stop-AllOperations {
    $op = $script:CurrentOp
    $queued = $script:OpQueue.Count + $script:HeldOps.Count
    if (-not $op -and $queued -eq 0) { return }
    $q = 'Alle Vorgänge abbrechen?'
    if ($queued -gt 0) { $q += "`n`n" + (Get-CountText $queued 'wartender Vorgang wird' 'wartende Vorgänge werden') + ' verworfen.' }
    if ($op) { $q += "`n`n" + ('Der laufende Vorgang „{0}“ wird sofort beendet. Das Programm kann dadurch unvollständig installiert bleiben.' -f $op.Item.Title) }
    if ((Show-Message $q -Buttons YesNo -Icon Warning -Owner $script:Window) -ne 'Yes') { return }
    foreach ($o in @($script:OpQueue) + @($script:HeldOps)) { Stop-Operation $o.Item -NoConfirm }
    if ($script:CurrentOp) { Stop-Operation $script:CurrentOp.Item -NoConfirm }
}

function Invoke-Retry($Item) {
    if (-not $Item.CanRetry) { return }
    # Ist eine abgebrochene Installation halb vorhanden, wird sie erzwungen neu installiert.
    $force = ($Item.LastAction -eq 'install' -and $Item.IsInstalled)
    Add-Operation $Item.LastAction $Item -Force:$force
}

function Invoke-RetryFailed {
    foreach ($it in @($script:ActivityList)) { if ($it.CanRetry) { Invoke-Retry $it } }
}

function Clear-FinishedActivity {
    foreach ($it in @($script:ActivityList)) {
        if ($it.IsBusy) { continue }
        [void]$script:ActivityList.Remove($it)
        $it.Phase = ''
        $it.StatusText = ''
        $it.ElapsedText = ''
    }
}

function Get-FailureHint($Op, [int]$Code) {
    $text = ($Op.Output -join "`n")
    $inner = $null
    if ($text -match "(?i)exit code was '(-?\d+)'") { $inner = $matches[1] }
    switch ($inner) {
        '1618' { return 'Es läuft gerade eine andere Installation. Bitte kurz warten und dann „Wiederholen“.' }
        '1603' { return 'Das Installationsprogramm meldet einen Fehler (1603). Ist das Programm noch geöffnet? Schließen und „Wiederholen“.' }
        '1602' { return 'Die Installation wurde abgebrochen.' }
        '1223' { return 'Die Installation wurde abgebrochen.' }
        '1638' { return 'Eine andere Version dieses Programms ist bereits installiert.' }
        '1625' { return 'Die Installation ist durch eine Richtlinie gesperrt.' }
        '1605' { return 'Reparatur nicht möglich – die installierte Version passt nicht zum Paket. Bitte entfernen und neu installieren.' }
    }
    if ($Code -eq -2) { return 'Zeitüberschreitung – der Vorgang wurde beendet.' }
    if ($Code -in 350, 1604 -or $text -match '(?i)pending reboot|reboot is required|requires a reboot') {
        return 'Ein Neustart des Computers steht aus. Bitte neu starten und dann „Wiederholen“.'
    }
    if ($text -match '(?i)used by another process|von einem anderen Prozess verwendet|unable to obtain lock|lock file') {
        return 'Eine Datei ist gesperrt – bitte das Programm schließen und „Wiederholen“.'
    }
    if ($text -match '(?i)checksum|hashes do not match|hash mismatch') {
        return 'Die Prüfsumme des Downloads stimmt nicht – das Paket ist evtl. veraltet. Später erneut versuchen.'
    }
    if ($text -match '(?i)could not be resolved|unable to connect|timed out|remote server returned an error|\((403|404|500|502|503)\)|no such host') {
        return 'Download fehlgeschlagen – bitte Internetverbindung prüfen und „Wiederholen“.'
    }
    if ($text -match '(?i)was not found with the source|not found in the source') {
        return 'Das Paket wurde im Chocolatey-Katalog nicht gefunden.'
    }
    return "Fehlgeschlagen (Code $Code) – Details im Protokoll."
}

function Show-ItemLog($Item) {
    $xamlLog = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Width="960" Height="600" MinWidth="500" MinHeight="300" WindowStartupLocation="CenterOwner"
        FontFamily="Segoe UI" FontSize="13" Background="#F3F3F3">
  <DockPanel>
    <DockPanel DockPanel.Dock="Bottom" LastChildFill="False" Margin="12,10">
      <Button x:Name="BtnClose" DockPanel.Dock="Right" Content="Schließen" MinWidth="96" Padding="14,5" Margin="8,0,0,0" IsCancel="True"/>
      <Button x:Name="BtnCopy" DockPanel.Dock="Right" Content="In Zwischenablage kopieren" Padding="14,5" Margin="8,0,0,0"/>
      <Button x:Name="BtnRefresh" DockPanel.Dock="Right" Content="Aktualisieren" Padding="14,5"/>
    </DockPanel>
    <TextBox x:Name="LogText" IsReadOnly="True" Background="#1E1E1E" Foreground="#D4D4D4" BorderThickness="0"
             FontFamily="Cascadia Mono, Consolas" FontSize="12" Padding="12,8" TextWrapping="NoWrap"
             VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto"/>
  </DockPanel>
</Window>
'@
    $w = [System.Windows.Markup.XamlReader]::Parse($xamlLog)
    $w.Owner = $script:Window
    $w.Icon = $script:Window.Icon
    $w.Title = 'Protokoll – ' + $Item.Title
    $tb = $w.FindName('LogText')
    $tb.Text = $Item.LogText
    $w.Add_ContentRendered({ $tb.ScrollToEnd() }.GetNewClosure())
    $w.FindName('BtnRefresh').Add_Click({ $tb.Text = $Item.LogText; $tb.ScrollToEnd() }.GetNewClosure())
    $w.FindName('BtnCopy').Add_Click({ try { [System.Windows.Clipboard]::SetText($tb.Text) } catch { } }.GetNewClosure())
    $w.FindName('BtnClose').Add_Click({ $w.Close() }.GetNewClosure())
    $w.Show()
}

function Show-About {
    $choco = $(if ($script:ChocoVersion) { "Chocolatey $($script:ChocoVersion)" } else { 'Chocolatey: nicht gefunden' })
    $t = "$AppName – Version $AppVersion`n$AppCopyright`n" +
         "Lizenz: MIT – Nutzung, Weitergabe und Änderung frei erlaubt, ohne Gewähr (siehe Datei LICENSE).`n`n" +
         "Grafische Oberfläche zum Installieren, Aktualisieren und Entfernen von Programmen mit Chocolatey.`n`n" +
         "$choco`n" +
         "Programmauswahl: $ConfigPath`n" +
         "Logdatei: $($script:LogFile)"
    [void](Show-Message $t -Owner $script:Window)
}

function Get-ChocoArguments($Op) {
    $it = $Op.Item
    if ($Op.Action -eq 'uninstall') {
        $ids = @('"' + $it.Id + '"')
        foreach ($suffix in '.install', '.portable') {
            $sib = $script:Items[$it.Key + $suffix]
            if ($sib -and $sib.IsInstalled) { $ids += '"' + $sib.Id + '"' }
        }
        return 'uninstall ' + ($ids -join ' ') + ' -y'
    }
    $installArgs = [string]$it.InstallArgs
    if ($Op.Action -eq 'repair') {
        # Reparatur = Paket erneut installieren. Bei MSI-Paketen zusätzlich REINSTALL=ALL REINSTALLMODE=vamus,
        # sonst hält Windows Installer das Produkt für vollständig und schreibt fehlende Dateien NICHT neu.
        $target = $it.RepairId
        if (-not $target) {
            $target = $it.Id
            foreach ($suffix in '.install', '.portable') {
                $sib = $script:Items[$it.Key + $suffix]
                if ($sib -and $sib.IsInstalled) { $target = $sib.Id; break }
            }
        }
        $a = 'install "' + $target + '" -y --force'
        if ($it.IsMsi) { $installArgs = ($installArgs + ' REINSTALL=ALL REINSTALLMODE=vamus').Trim() }
    }
    elseif ($Op.Action -eq 'adopt') {
        # Umstieg: vorhandenes Programm per Chocolatey (neu) installieren – ist es schon neuer als das Paket, nur registrieren
        $a = 'install "' + $it.Id + '" -y'
        if ($it.ForeignMode -eq 'register') { return ($a + ' --skip-automation-scripts') }
    }
    elseif ($Op.Action -eq 'install') { $a = 'install "' + $it.Id + '" -y' }
    else { $a = 'upgrade "' + $it.Id + '" -y' }
    if ($Op.Force -and $Op.Action -ne 'repair') { $a += ' --force' }
    if ($it.PackageParams) { $a += ' --params="''' + $it.PackageParams.Replace('"', '') + '''"' }
    if ($installArgs)      { $a += ' --install-arguments="''' + $installArgs.Replace('"', '') + '''"' }
    return $a
}

function Get-CheckPkgs($It) {
    # Paket plus zugehörige Pakete (.install/.portable, Hilfspaket eines Metapakets) für die Programmsuche
    $list = @(@{ Id = $It.Id; Title = $It.Title })
    if ($It.ForeignName) { $list += @{ Id = $It.Id; Title = $It.ForeignName } }
    foreach ($suffix in '.install', '.portable') {
        $sib = $script:Items[$It.Key + $suffix]
        if ($sib -and $sib.IsInstalled) { $list += @{ Id = $sib.Id; Title = $It.Title } }
    }
    foreach ($d in @($script:Deps[$It.Key])) {
        if ($d -and $d.StartsWith($It.Key) -and $d -ne $It.Key -and -not ($d.EndsWith('.install') -or $d.EndsWith('.portable'))) {
            $di = $script:Items[$d]
            if ($di -and $di.IsInstalled) { $list += @{ Id = $di.Id; Title = $It.Title } }
        }
    }
    return ,$list
}

function Test-NeedsRunningCheck($Op) {
    if ($Op.Item.IsSystem) { return $false }
    if ($Op.Action -eq 'adopt') { return ($Op.Item.ForeignMode -ne 'register') }
    if (-not $Op.Item.IsInstalled) { return $false }
    return ($Op.Action -in 'update', 'uninstall', 'repair' -or $Op.Force)
}

function Start-RunningCheck($Op) {
    # Vor Update/Deinstallation: Ist das Programm geöffnet? Dann fragen, ob es geschlossen werden soll.
    $script:Preparing = $true
    $Op.Checked = $true
    $Op.Item.StatusText = 'Prüfe, ob das Programm geöffnet ist …'
    Start-Worker -Kind 'procs' -P @{ Root = $script:ChocoRoot; Pkgs = (Get-CheckPkgs $Op.Item) } -Context $Op -OnDone {
        param($r, $err, $op)
        $script:Preparing = $false
        if ($script:OpQueue.Count -eq 0 -or $script:OpQueue[0] -ne $op) { Step-Queue; return }   # inzwischen abgebrochen
        $found = @(@($r.Items) | Where-Object { $_ })
        if ($found.Count -eq 0) { $op.Item.StatusText = 'In der Warteschlange …'; Step-Queue; return }
        $names = (@($found | ForEach-Object { $_.Name }) | Select-Object -Unique) -join ', '
        $verb = @{ uninstall = 'Entfernen'; repair = 'Reparieren'; install = 'Neuinstallieren' }[$op.Action]
        if (-not $verb) { $verb = 'Aktualisieren' }
        $q = ('„{0}“ ist noch geöffnet ({1}).' -f $op.Item.Title, $names) + "`n`n" +
             ('Zum {0} muss das Programm geschlossen werden. Sonst kann der Vorgang hängen bleiben – oder Windows löscht beim nächsten Neustart Dateien, die gerade benutzt wurden, und das Programm startet danach nicht mehr (typisch bei LibreOffice).' -f $verb) + "`n`n" +
             'Ja: Programm jetzt schließen und fortfahren (nicht gespeicherte Daten können verloren gehen)' + "`n" +
             'Nein: trotzdem fortfahren (nicht empfohlen)' + "`n" +
             'Abbrechen: dieses Programm überspringen'
        $answer = [string](Show-Message $q -Buttons YesNoCancel -Icon Warning -Owner $script:Window)
        if ($script:OpQueue.Count -eq 0 -or $script:OpQueue[0] -ne $op) { Step-Queue; return }
        switch ($answer) {
            'Yes' {
                $op.RestartPaths = @($found | ForEach-Object { $_.Path } | Select-Object -Unique)
                $op.Item.StatusText = 'Schließe ' + $names + ' …'
                Write-OpLog $op "Geöffnet: $names – wird vor dem Vorgang geschlossen."
                $script:Preparing = $true
                Start-Worker -Kind 'closeprocs' -P @{ Pids = @($found | ForEach-Object { $_.Pid }) } -Context $op -OnDone {
                    param($r2, $err2, $op2)
                    $script:Preparing = $false
                    if ($r2) { Write-OpLog $op2 ('Programm geschlossen ({0} beendet, {1} hart beendet, {2} nicht möglich).' -f $r2.Closed, $r2.Killed, $r2.Failed) }
                    $op2.Item.StatusText = 'In der Warteschlange …'
                    Step-Queue
                }
            }
            'No' {
                Write-OpLog $op "Geöffnet: $names – trotzdem fortgesetzt."
                $op.Item.StatusText = 'In der Warteschlange …'
                Step-Queue
            }
            default {
                Skip-Operation $op ('Übersprungen – ' + $names + ' war geöffnet')
                Step-Queue
            }
        }
    }
}

function Skip-Operation($Op, [string]$Text) {
    $script:OpQueue.Remove($Op)
    $script:BatchDone++
    $script:BatchCancelled++
    $Op.Item.Phase = 'cancelled'
    $Op.Item.StatusText = $Text
    $Op.Item.StatusColor = '#9D5D00'
    Write-OpLog $Op $Text
}

function Start-Unelevated($Op, $Paths) {
    # Über den Explorer starten: so läuft das Programm wieder mit normalen Benutzerrechten
    foreach ($p in @($Paths | Select-Object -Unique)) {
        if (-not $p -or -not (Test-Path -LiteralPath $p)) { continue }
        try {
            Start-Process -FilePath (Join-Path $env:WINDIR 'explorer.exe') -ArgumentList ('"' + $p + '"')
            if ($Op) { Write-OpLog $Op "Wieder gestartet (ohne Administratorrechte): $p" }
        } catch { if ($Op) { Write-OpLog $Op "Konnte nicht wieder gestartet werden: $p" } }
    }
}

function Start-ElevatedCheck($Op) {
    # Hat das Installationsprogramm das Programm gestartet? Dann läuft es mit Administratorrechten – anbieten, das zu ändern.
    $it = $Op.Item
    Start-Worker -Kind 'procs' -P @{ Root = $script:ChocoRoot; Pkgs = (Get-CheckPkgs $it); StartedAfter = $Op.Runner.StartTime; ElevatedOnly = $true } -Context $Op -OnDone {
        param($r, $err, $op)
        $found = @(@($r.Items) | Where-Object { $_ })
        if ($found.Count -eq 0 -or $script:Closing) { return }
        $names = (@($found | ForEach-Object { $_.Name }) | Select-Object -Unique) -join ', '
        Write-OpLog $op "Hinweis: Vom Installationsprogramm mit Administratorrechten gestartet: $names"
        $q = ('„{0}“ wurde vom Installationsprogramm automatisch gestartet und läuft jetzt mit Administratorrechten ({1}).' -f $op.Item.Title, $names) + "`n`n" +
             'Das ist unnötig und kann Probleme machen – ein Sync-Programm wie Nextcloud legt Dateien dann z. B. mit Administratorrechten an.' + "`n`n" +
             'Jetzt beenden und ohne Administratorrechte neu starten? (empfohlen)'
        if ((Show-Message $q -Buttons YesNo -Icon Question -Owner $script:Window) -ne 'Yes') { return }
        $paths = @($found | ForEach-Object { $_.Path } | Select-Object -Unique)
        Start-Worker -Kind 'closeprocs' -P @{ Pids = @($found | ForEach-Object { $_.Pid }) } -Context @{ Op = $op; Paths = $paths } -OnDone {
            param($r2, $err2, $ctx)
            Start-Unelevated $ctx.Op $ctx.Paths
        }
    }
}

function Invoke-Pin($Item, [bool]$Pin) {
    $verb = $(if ($Pin) { 'add' } else { 'remove' })
    $Item.StatusText = $(if ($Pin) { 'Wird von Updates ausgenommen …' } else { 'Wird wieder in Updates einbezogen …' })
    $Item.StatusColor = '#5F5F5F'
    $chocoArgs = 'pin {0} -n="{1}"' -f $verb, $Item.Id
    Write-Log "> choco $chocoArgs"
    Start-Worker -Kind 'query' -P @{ File = $script:Choco; Args = $chocoArgs } -Context @{ Item = $Item; Pin = $Pin } -OnDone {
        param($r, $err, $ctx)
        $it = $ctx.Item
        foreach ($l in @($r.Lines)) { if ($l) { Write-Log $l } }
        if ($r -and $r.ExitCode -eq 0) {
            $it.IsPinned = $ctx.Pin
            $it.StatusText = $(if ($ctx.Pin) { '✓ Von Updates ausgenommen' } else { '✓ Wird wieder aktualisiert' })
            $it.StatusColor = '#0F7B0F'
            Sync-UpdateList
        } else {
            $it.StatusText = '✗ Änderung fehlgeschlagen – siehe Protokoll'
            $it.StatusColor = '#C42B1C'
            Write-Log "Anheften fehlgeschlagen. $err $($r.Error)"
        }
    }
}

function Show-ItemMenu($Item, $Button) {
    # Menü hinter dem "⋯"-Knopf
    $entries = New-Object System.Collections.Generic.List[object]
    if ($Item.IsInstalled -and -not $Item.IsProtected) {
        # Schalter: Programm von Updates ausnehmen (choco pin)
        $entries.Add(@('togglepin', 'Von Updates ausnehmen', 0, $Item.IsPinned))
    }
    $group = Get-VariantGroup $Item
    if ($group) {
        foreach ($o in $group.Options) {
            if ($o.IsCurrent) { continue }
            $m = @($group.Members | Where-Object { $_.Id -eq $o.Id }) | Select-Object -First 1
            $entries.Add(@(('variant:' + $o.Id), ('Umsteigen auf „{0}“ ({1}) …' -f $m.Title, $o.Label), 0xE8AB))
        }
    }
    if ($Item.IsInstalled) { $entries.Add(@('reinstall', 'Reparieren (neu installieren) …', 0xE90F)) }
    if ($Item.CanUninstall) { $entries.Add(@('uninstall', 'Entfernen …', 0xE74D)) }
    if ($Item.HasLog) { $entries.Add(@('log', 'Protokoll anzeigen', 0xE8A5)) }
    $entries.Add(@('copyid', ('Paket-ID kopieren (' + $Item.Id + ')'), 0xE8C8))
    $menu = New-Object System.Windows.Controls.ContextMenu
    $iconFont = New-Object System.Windows.Media.FontFamily('Segoe Fluent Icons, Segoe MDL2 Assets')
    foreach ($e in $entries) {
        $mi = New-Object System.Windows.Controls.MenuItem
        $mi.Header = $e[1]
        if ($e.Count -ge 4) {
            $mi.IsCheckable = $true
            $mi.IsChecked = [bool]$e[3]
            $mi.ToolTip = 'Angehakt: Das Programm wird nicht mehr aktualisiert – weder hier noch bei den automatischen Updates.'
        } else {
            $icon = New-Object System.Windows.Controls.TextBlock
            $icon.Text = [string][char]$e[2]
            $icon.FontFamily = $iconFont
            $icon.FontSize = 14
            $mi.Icon = $icon
        }
        $mi.Tag = @{ Item = $Item; Action = $e[0] }
        $mi.Add_Click({ param($s, $ev) Invoke-MenuAction $s.Tag.Item $s.Tag.Action })
        [void]$menu.Items.Add($mi)
    }
    $menu.PlacementTarget = $Button
    $menu.Placement = [System.Windows.Controls.Primitives.PlacementMode]::Bottom
    $menu.IsOpen = $true
}

function Invoke-MenuAction($Item, [string]$Action) {
    if ($Action -like 'variant:*') {
        $g = Get-VariantGroup $Item
        $opt = $(if ($g) { @($g.Options | Where-Object { $_.Id -eq $Action.Substring(8) }) | Select-Object -First 1 })
        if ($opt) { Switch-Variant $opt }
        return
    }
    switch ($Action) {
        'togglepin' { Invoke-Pin $Item (-not $Item.IsPinned) }
        'log'   { Show-ItemLog $Item }
        'uninstall' {
            $q = 'Soll "{0}" wirklich von diesem Computer entfernt werden?' -f $Item.Title
            if ((Show-Message $q -Buttons YesNo -Icon Question -Owner $script:Window) -eq 'Yes') { Add-Operation 'uninstall' $Item }
        }
        'copyid' { try { [System.Windows.Clipboard]::SetText($Item.Id) } catch { } }
        'reinstall' {
            $q = ('„{0}“ reparieren?' -f $Item.Title) + "`n`n" +
                 'Das Programm wird neu heruntergeladen und in der installierten Version vollständig neu geschrieben – z. B. wenn es nicht mehr startet. Einstellungen und Dokumente bleiben erhalten.'
            if ((Show-Message $q -Buttons YesNo -Icon Question -Owner $script:Window) -eq 'Yes') { Add-Operation 'repair' $Item }
        }
    }
}

function Step-Queue {
    if (-not $script:Choco -or $script:BootstrapRunning -or $script:AutoRunning) { return }
    if ($script:CurrentOp -or $script:CleanupRunning -or $script:Preparing -or $script:ConRunner) { return }

    if ($script:OpQueue.Count -gt 0) {
        $op = $script:OpQueue[0]
        # Konsole: abgewählt oder ungültig geändert?
        $e = $op.Entry
        if ($e -and -not $e.Include) { Skip-Operation $op 'Übersprungen – in der Konsole abgewählt'; Step-Queue; return }
        if ($e -and $e.IsEdited -and -not $e.IsValid) { Skip-Operation $op 'Übersprungen – der geänderte Befehl muss mit „choco“ beginnen'; Step-Queue; return }
        if (-not $op.Checked -and (Test-NeedsRunningCheck $op)) { Start-RunningCheck $op; return }
        $script:OpQueue.RemoveAt(0)
        $script:CurrentOp = $op
        $it = $op.Item
        $it.Phase = 'running'
        $it.ProgressValue = -1
        $op.BaseText = Get-ActionText $op.Action 'running'
        $it.StatusText = $op.BaseText
        $it.StatusColor = '#005FB8'
        $it.ElapsedText = '0:00'
        $chocoArgs = Get-ChocoArguments $op
        $edited = $false
        if ($op.Entry -and $op.Entry.IsEdited) { $chocoArgs = $op.Entry.Arguments; $edited = $true }
        elseif ($op.ArgsOverride) { $chocoArgs = $op.ArgsOverride; $edited = $true }
        Write-OpLog $op ''
        Write-OpLog $op ('==== {0}: {1} ====' -f (Get-ActionText $op.Action 'title'), $it.Title)
        if ($edited) { Write-OpLog $op 'Befehl wurde in der Konsole geändert.' }
        $op.Args = $chocoArgs
        Write-OpLog $op "> choco $chocoArgs"
        # choco läuft direkt (ohne Hintergrund-Runspace) und wird im Timer überwacht – so lässt es sich jederzeit abbrechen.
        $runner = New-Object ChocoGui.ProcRunner
        $op.Runner = $runner
        if (-not $runner.Start($script:Choco, $chocoArgs, $null)) {
            Write-OpLog $op "FEHLER: choco konnte nicht gestartet werden: $($runner.StartError)"
            Complete-Operation $op
        }
        return
    }

    if ($script:CleanupPending) {
        $script:CleanupPending = $false
        $script:CleanupRunning = $true
        $script:CleanupRan = $true
        Write-Log ''
        Write-Log '==== Aufräumen mit choco-cleaner ===='
        Start-Worker -Kind 'cleanup' -P @{ File = $script:Choco; Root = $script:ChocoRoot; PsExe = $PsExe } -OnDone {
            param($r, $err)
            $script:CleanupRunning = $false
            $script:CleanupOk = [bool]($r -and $r.ExitCode -eq 0)
            if ($err) { Write-Log "Fehler beim Aufräumen: $err" }
            elseif ($script:CleanupOk) { Write-Log 'Aufräumen abgeschlossen.' }
            elseif ($r) { Write-Log "choco-cleaner meldet Code $($r.ExitCode)." }
            Step-Queue
        }
        return
    }

    if ($script:BatchTotal -gt 0) { Complete-Batch }
}

function Add-OpOutput($Op, [string[]]$Lines) {
    $it = $Op.Item
    $sb = New-Object System.Text.StringBuilder
    foreach ($line in $Lines) {
        if ($line -match '^\s*Progress:.*?(\d{1,3})%') {
            if ($Op.Cancelling) { continue }
            $pct = [int]$matches[1]
            if ($pct -ge 100) { $it.ProgressValue = -1; $Op.BaseText = Get-ActionText $Op.Action 'running' }
            else { $it.ProgressValue = $pct; $Op.BaseText = "Download … $pct %" }
            if (-not $Op.Stalled) { $it.StatusText = $Op.BaseText + '  ·  ' + $it.ElapsedText }
            continue
        }
        [void]$sb.AppendLine($line)
        if ($Op.Output.Count -lt 5000) { $Op.Output.Add($line) }
    }
    if ($sb.Length -gt 0) {
        $t = $sb.ToString()
        Add-LogText $t
        $it.AppendLog($t)
    }
}

function Watch-CurrentOp {
    # Wird vom Timer aufgerufen: Ausgabe übernehmen, Laufzeit anzeigen, Stillstand erkennen, Ende erkennen.
    $op = $script:CurrentOp
    if (-not $op -or -not $op.Runner) { return }
    $r = $op.Runner
    $finished = $r.IsFinished
    $lines = $r.Drain(800)
    if ($lines.Count -gt 0) { Add-OpOutput $op $lines }
    if ($finished) { Complete-Operation $op; return }

    $sec = [int][Math]::Floor($r.SecondsRunning)
    if ($sec -eq $op.LastSec) { return }
    $op.LastSec = $sec
    $it = $op.Item
    $it.ElapsedText = Format-Duration $sec
    if ($op.Cancelling) { return }
    $quiet = $r.SecondsSinceOutput
    if ($quiet -ge $script:StallSeconds) {
        if (-not $op.Stalled) {
            $op.Stalled = $true
            Write-OpLog $op ('Hinweis: Seit {0} Minuten keine Ausgabe. Große Programme brauchen manchmal länger – evtl. wartet das Installationsprogramm aber auch, z. B. weil das Programm noch geöffnet ist. Der Vorgang kann über „Abbrechen“ beendet und später wiederholt werden.' -f [Math]::Max(1, [int][Math]::Round($quiet / 60)))
        }
        $it.StatusText = 'Keine Rückmeldung seit {0} – evtl. Programm schließen oder abbrechen' -f (Format-Duration $quiet)
        $it.StatusColor = '#9D5D00'
    } else {
        if ($op.Stalled) { $op.Stalled = $false; $it.StatusColor = '#005FB8' }
        $it.StatusText = $op.BaseText + '  ·  ' + $it.ElapsedText
    }
}

function Complete-Operation($Op) {
    $script:CurrentOp = $null
    $script:BatchDone++
    $it = $Op.Item
    $r = $Op.Runner
    $code = -1
    $duration = ''
    if ($r) {
        $rest = $r.Drain(1000000)
        if ($rest.Count -gt 0) { Add-OpOutput $Op $rest }
        if (-not $r.StartError) { $code = $r.ExitCode }
        $duration = Format-Duration $r.SecondsRunning
        $it.ElapsedText = $duration
    }
    $it.ProgressValue = -1

    if ($r -and $r.Killed) {
        $script:BatchCancelled++
        $it.Phase = 'cancelled'
        $it.StatusText = 'Abgebrochen'
        $it.StatusColor = '#9D5D00'
        Write-OpLog $Op 'ABGEBROCHEN durch den Benutzer.'
    }
    elseif ($code -in 0, 2, 1641, 3010) {
        $script:CleanupPending = $true
        if ($code -in 1641, 3010) { $script:RebootNeeded = $true }
        switch ($Op.Action) {
            'install' {
                if (-not $it.InstalledVersion) {
                    if ($it.LatestVersion) { $it.InstalledVersion = $it.LatestVersion } else { $it.InstalledVersion = 'neu' }
                }
            }
            'update' {
                if ($it.AvailableVersion) { $it.InstalledVersion = $it.AvailableVersion }
                $it.AvailableVersion = $null
            }
            'uninstall' {
                $it.InstalledVersion = $null
                $it.AvailableVersion = $null
            }
            'repair' {
                $it.IsBroken = $false
                $script:RepairLearn[$(if ($it.RepairId) { $it.RepairId } else { $it.Id }).ToLowerInvariant()] = Get-Date
            }
            'adopt' {
                if (-not $it.InstalledVersion) {
                    $it.InstalledVersion = $(if ($it.ForeignMode -eq 'register' -or -not $it.LatestVersion) { $it.ForeignVersion } else { $it.LatestVersion })
                    if (-not $it.InstalledVersion) { $it.InstalledVersion = 'neu' }
                }
                $it.IsForeign = $false
                $it.RaiseForeign()
                [void]$script:ForeignList.Remove($it)
            }
        }
        # Vorgabe aus programme.json: nach der Installation von Updates ausnehmen
        if ($Op.Action -in 'install', 'adopt' -and $it.NoUpdates -and -not $it.IsPinned) { Invoke-Pin $it $true }
        if ($it.Key -eq 'chocolatey' -and $Op.Action -eq 'update') { Update-ChocoVersion }
        $it.Phase = 'done'
        $text = '✓ ' + (Get-ActionText $Op.Action 'done')
        if ($code -in 1641, 3010) { $text += ' – Neustart nötig' }
        if ($duration) { $text += "  ($duration)" }
        $it.StatusText = $text
        $it.StatusColor = '#0F7B0F'
        Write-OpLog $Op "Erfolgreich abgeschlossen (Exit-Code $code, Dauer $duration)."
        if ($Op.Action -eq 'uninstall' -and @($Op.Output | Where-Object { $_ -match 'already been uninstalled by other means' }).Count -gt 0) {
            # Manches Paket findet sein Programm nicht (z. B. FirefoxESR 153.8): Chocolatey vergisst dann nur
            # das Paket, das Programm selbst bleibt installiert – „erfolgreich“ wäre irreführend.
            $it.StatusText = '⚠ Nur aus Chocolatey entfernt – Programm evtl. noch installiert'
            $it.StatusColor = '#9D5D00'
            Write-OpLog $Op 'ACHTUNG: Chocolatey meldet „already uninstalled by other means“. Entfernt wurde nur der Paketeintrag, das Programm selbst ist möglicherweise noch installiert. Bitte unter Windows-Einstellungen → Apps prüfen.'
            $script:LeftBehind.Add($it.Title)
        }
        if ($r -and $r.OutputLeftOpen) {
            Write-OpLog $Op 'Hinweis: Ein vom Installationsprogramm gestartetes Programm läuft weiter (z. B. Nextcloud). Der Vorgang ist trotzdem abgeschlossen.'
        }
    } else {
        $script:BatchErrors++
        if ($code -in 350, 1604) { $script:RebootNeeded = $true }
        $it.Phase = 'error'
        $it.StatusText = '✗ ' + (Get-FailureHint $Op $code)
        $it.StatusColor = '#C42B1C'
        Write-OpLog $Op "FEHLGESCHLAGEN (Exit-Code $code, Dauer $duration)."
    }
    # Vorher geschlossene Programme wieder starten – bzw. prüfen, ob der Installer sie mit Adminrechten gestartet hat
    if (@($Op.RestartPaths).Count -gt 0 -and $Op.Action -ne 'uninstall') {
        Start-Unelevated $Op $Op.RestartPaths
    } elseif ($it.Phase -eq 'done' -and $Op.Action -in 'install', 'update', 'repair' -and -not $it.IsSystem -and $r -and -not $script:Closing) {
        Start-ElevatedCheck $Op
    }
    Update-Installed
    Step-Queue
}

function Complete-Batch {
    $errors    = $script:BatchErrors
    $cancelled = $script:BatchCancelled
    $ok        = [Math]::Max(0, $script:BatchTotal - $errors - $cancelled)
    $reboot    = $script:RebootNeeded
    $left      = @($script:LeftBehind)
    $script:LeftBehind.Clear()
    $parts = @((Get-CountText $ok 'Vorgang' 'Vorgänge') + ' erfolgreich')
    if ($errors -gt 0)    { $parts += "$errors fehlgeschlagen" }
    if ($cancelled -gt 0) { $parts += "$cancelled abgebrochen" }
    $script:IdleStatus = 'Fertig: ' + ($parts -join ', ') + '.'
    if ($script:CleanupRan) {
        if ($script:CleanupOk) { $script:IdleStatus += ' choco-cleaner hat aufgeräumt.' }
        else { $script:IdleStatus += ' Aufräumen mit choco-cleaner fehlgeschlagen (siehe Protokoll).' }
    }
    Write-Log $script:IdleStatus
    $script:BatchTotal = 0
    $script:BatchDone = 0
    $script:BatchErrors = 0
    $script:BatchCancelled = 0
    $script:CleanupRan = $false
    $script:CleanupOk = $false
    $script:RebootNeeded = $false
    Update-Installed
    Update-Outdated
    if ($errors -gt 0 -and -not $script:Closing) {
        $ui.NavActivity.IsChecked = $true
        $msg = (Get-CountText $errors 'Vorgang ist' 'Vorgänge sind') + ' fehlgeschlagen.' + "`n`n" +
               'Die Ansicht „Aktivität“ zeigt den Grund. Dort lässt sich jeder Vorgang mit „Wiederholen“ erneut starten ' +
               'oder über „Protokoll“ genauer ansehen.'
        [void](Show-Message $msg -Icon Warning -Owner $script:Window)
    }
    if ($left.Count -gt 0 -and -not $script:Closing) {
        $msg = ('Nicht vollständig entfernt: {0}' -f ($left -join ', ')) + "`n`n" +
               'Chocolatey hat nur den Paketeintrag gelöscht, weil das Paket sein Programm nicht gefunden hat. ' +
               'Das Programm ist wahrscheinlich noch installiert. Bitte unter Windows-Einstellungen → Apps → Installierte Apps prüfen und dort deinstallieren.'
        [void](Show-Message $msg -Icon Warning -Owner $script:Window)
    }
    if ($reboot) {
        [void](Show-Message 'Mindestens ein Programm benötigt einen Neustart des Computers, damit die Installation abgeschlossen wird.' -Owner $script:Window)
    }
}

function Invoke-Selection {
    $sel = [System.Collections.Generic.List[ChocoGui.PkgItem]]::new()
    foreach ($it in $script:RecList) { if ($it.IsSelected) { $sel.Add($it) } }
    foreach ($it in @($script:Items.Values | Sort-Object Title)) { if ($it.IsSelected -and -not $sel.Contains($it)) { $sel.Add($it) } }
    foreach ($it in $sel) {
        if ($it.CanAdopt) { Add-Operation 'adopt' $it }
        elseif ($it.CanInstall) { Add-Operation 'install' $it }
        elseif ($it.CanUpdate) { Add-Operation 'update' $it }
        else { $it.IsSelected = $false }
    }
}

function Invoke-UpdateAll {
    # Aktualisiert, was in der Liste zu sehen ist (Filter und Systemkomponenten-Schalter gelten)
    foreach ($it in @($script:UpdateView)) { if ($it.CanUpdate) { Add-Operation 'update' $it } }
}

function Invoke-CardButton($E) {
    $btn = $E.OriginalSource
    if ($btn -isnot [System.Windows.Controls.Button]) { return }
    $item = $btn.DataContext
    if ($item -is [ChocoGui.VariantOption]) { Switch-Variant $item; return }
    if ($item -isnot [ChocoGui.PkgItem]) { return }
    switch ([string]$btn.Tag) {
        'install' { Add-Operation 'install' $item }
        'adopt'   { Add-Operation 'adopt' $item }
        'update'  { Add-Operation 'update' $item }
        'cancel'  { Stop-Operation $item }
        'retry'   { Invoke-Retry $item }
        'log'     { Show-ItemLog $item }
        'more'    { Show-ItemMenu $item $btn }
        'repair'  { Add-Operation 'repair' $item }
        'uninstall' {
            $q = 'Soll "{0}" wirklich von diesem Computer entfernt werden?' -f $item.Title
            if ((Show-Message $q -Buttons YesNo -Icon Question -Owner $script:Window) -eq 'Yes') { Add-Operation 'uninstall' $item }
        }
    }
}
#endregion

#region ---------- Konsole (für Profis) ----------
# „Als Nächstes“: die choco-Befehle der wartenden Vorgänge und der angehakten Programme – vor dem Start änderbar.
# Darunter eine PowerShell-Konsole (mit Administratorrechten) für eigene Befehle.
function Find-ConEntry([string]$Key) {
    foreach ($e in $script:ConEntries) { if ($e.Key -eq $Key) { return $e } }
    return $null
}

function Get-SelectionAction($It) {
    # wie „Ausgewählte installieren“ (Invoke-Selection)
    if ($It.CanAdopt) { return 'adopt' }
    if ($It.CanInstall) { return 'install' }
    if ($It.CanUpdate) { return 'update' }
    return $null
}

function Get-ConOpEntry($Op, [bool]$Held, $Old) {
    $key = 'op|' + $Op.Seq
    $cmd = 'choco ' + (Get-ChocoArguments $Op)
    $e = $Old[$key]
    if (-not $e) {
        $e = [ChocoGui.CmdEntry]::new($key, $Op.Item.Title, $cmd)
        $e.Op = $Op
        $e.Action = $Op.Action
        if ($Op.ArgsOverride) { $e.Command = 'choco ' + $Op.ArgsOverride; $Op.ArgsOverride = $null }   # Änderung aus der Auswahl
        $Op.Entry = $e
    } else { $e.Original = $cmd }
    $state = $(if ($Held) { 'wartet auf „Ausführen“' } else { 'in der Warteschlange' })
    $e.Info = (Get-ActionText $Op.Action 'title') + ' · ' + $state
    return $e
}

function Sync-ConsoleEntries([switch]$Reset) {
    $old = @{}
    foreach ($e in $script:ConEntries) { $old[$e.Key] = $e }
    $list = New-Object System.Collections.Generic.List[ChocoGui.CmdEntry]
    foreach ($op in @($script:HeldOps)) { $list.Add((Get-ConOpEntry $op $true $old)) }
    foreach ($op in @($script:OpQueue)) { $list.Add((Get-ConOpEntry $op $false $old)) }
    # Angehakte Programme (Reihenfolge wie „Ausgewählte installieren“). Hier abgewählte bleiben bis zum
    # nächsten Öffnen der Konsole sichtbar, damit sich das Häkchen wieder setzen lässt.
    $seen = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($it in @(@($script:RecList) + @($script:Items.Values | Sort-Object Title))) {
        if (-not $it -or -not $seen.Add($it.Key)) { continue }
        $key = 'sel|' + $it.Key
        $e = $old[$key]
        if ($it.IsBusy -or -not ($it.IsSelected -or ($e -and -not $Reset))) { continue }
        $act = Get-SelectionAction $it
        if (-not $act) { continue }
        $cmd = 'choco ' + (Get-ChocoArguments ([pscustomobject]@{ Action = $act; Item = $it; Force = $false }))
        if (-not $e -or $e.Action -ne $act) {
            $e = [ChocoGui.CmdEntry]::new($key, $it.Title, $cmd)
            $e.Item = $it
            $e.Action = $act
        } else { $e.Original = $cmd; $e.RefreshInclude() }
        $e.Info = 'angehakt · ' + (Get-ActionText $act 'title')
        $list.Add($e)
    }
    # Sammlung angleichen – vorhandene Einträge bleiben erhalten (samt Eingaben)
    for ($i = $script:ConEntries.Count - 1; $i -ge 0; $i--) {
        if (-not $list.Contains($script:ConEntries[$i])) { $script:ConEntries.RemoveAt($i) }
    }
    for ($i = 0; $i -lt $list.Count; $i++) {
        $x = $list[$i]
        if ($i -lt $script:ConEntries.Count -and [object]::ReferenceEquals($script:ConEntries[$i], $x)) { continue }
        $idx = $script:ConEntries.IndexOf($x)
        if ($idx -ge 0) { $script:ConEntries.Move($idx, $i) } else { $script:ConEntries.Insert($i, $x) }
    }
}

function Update-ConsoleState {
    $nHeld = $script:HeldOps.Count
    $nSel = 0; $nEdited = 0
    foreach ($e in $script:ConEntries) {
        if (-not $e.Op -and $e.Include) { $nSel++ }
        if ($e.IsEdited) { $nEdited++ }
    }
    if ($script:ConEntries.Count -eq 0) {
        $t = 'Keine wartenden Befehle. Hier erscheinen die choco-Befehle für angehakte Programme und für Vorgänge in der Warteschlange.'
        if (-not $script:ConHold) { $t += ' Mit „Vor dem Start hier anhalten“ startet nichts, bevor Sie auf „Ausführen“ klicken.' }
    } else {
        $t = 'Häkchen = wird ausgeführt. Befehle lassen sich vor dem Start ändern (gelb = geändert, rot = ungültig).'
        if ($nHeld -gt 0) { $t += ' ' + (Get-CountText $nHeld 'Vorgang wartet' 'Vorgänge warten') + ' auf „Ausführen“.' }
    }
    if ($ui.ConPendingHint.Text -ne $t) { $ui.ConPendingHint.Text = $t }
    $run = ''
    if ($script:CurrentOp) { $run = 'Läuft gerade:  choco ' + $script:CurrentOp.Args }
    elseif ($script:ConRunner) { $run = 'Läuft gerade:  ' + $script:ConCommand }
    if ($ui.ConRunningText.Text -ne $run) { $ui.ConRunningText.Text = $run }
    $ui.BtnConRun.IsEnabled = (($nHeld + $nSel) -gt 0)
    $ui.BtnConDiscard.IsEnabled = ($script:ConEntries.Count -gt 0)
    $ui.BtnConReset.IsEnabled = ($nEdited -gt 0)
    $ui.BtnConCancel.IsEnabled = [bool]$script:ConRunner
    $ui.BtnConExec.IsEnabled = (-not $script:ConRunner)
}

function Invoke-ConsoleRelease {
    # „Ausführen“: zurückgehaltene Vorgänge freigeben, angehakte Programme starten – jeweils mit den geänderten Befehlen
    Sync-ConsoleEntries
    $bad = @($script:ConEntries | Where-Object { $_.Include -and $_.IsEdited -and -not $_.IsValid })
    if ($bad.Count -gt 0) {
        $q = 'Diese Befehle sind ungültig – sie müssen mit „choco“ beginnen:' + "`n`n" + (($bad | ForEach-Object { $_.Title + ':  ' + $_.Command }) -join "`n") + "`n`n" +
             'Eigene PowerShell-Befehle bitte unten in der Konsole eingeben. Häkchen entfernen oder „Änderungen zurücksetzen“, um ohne sie fortzufahren.'
        [void](Show-Message $q -Icon Warning -Owner $script:Window)
        return
    }
    foreach ($e in @($script:ConEntries)) {
        if ($e.Op) {
            if (-not $script:HeldOps.Contains($e.Op)) { continue }   # wartet schon in der Warteschlange
            if ($e.Include) { [void]$script:HeldOps.Remove($e.Op); Add-QueuedOp $e.Op }
            else { Stop-Operation $e.Op.Item -NoConfirm }
        } elseif ($e.Item -and $e.Include) {
            $act = Get-SelectionAction $e.Item
            if ($act -and $act -eq $e.Action) { Add-Operation $act $e.Item -Release }
        }
    }
    Sync-ConsoleEntries -Reset
    Update-ConsoleState
    Step-Queue
}

function Clear-ConsolePending {
    $ops = @(@($script:HeldOps) + @($script:OpQueue))
    $sel = @($script:ConEntries | Where-Object { -not $_.Op -and $_.Item -and $_.Item.IsSelected })
    if ($ops.Count + $sel.Count -gt 0) {
        $parts = @()
        if ($ops.Count -gt 0) { $parts += (Get-CountText $ops.Count 'wartender Vorgang wird entfernt' 'wartende Vorgänge werden entfernt') }
        if ($sel.Count -gt 0) { $parts += (Get-CountText $sel.Count 'angehaktes Programm wird abgewählt' 'angehakte Programme werden abgewählt') }
        $q = 'Alle Befehle unter „Als Nächstes“ verwerfen?' + "`n`n" + ($parts -join "`n") + "`n`n" + 'Ein gerade laufender Vorgang läuft weiter.'
        if ((Show-Message $q -Buttons YesNo -Icon Question -Owner $script:Window) -ne 'Yes') { return }
        foreach ($o in $ops) { Stop-Operation $o.Item -NoConfirm }
        foreach ($e in $sel) { $e.Item.IsSelected = $false }
    }
    Sync-ConsoleEntries -Reset
    Update-ConsoleState
}

function Reset-ConsoleEdits {
    foreach ($e in $script:ConEntries) {
        $e.Command = $e.Original
        if ($e.Op) { $e.Op.ArgsOverride = $null }
    }
    Update-ConsoleState
}

function Set-ConsoleHold([bool]$On) {
    if ($script:ConHold -eq $On) { return }
    $script:ConHold = $On
    Save-Settings
    if ($On) { Write-Log 'Konsole: Vorgänge starten ab jetzt erst nach „Ausführen“.' }
    elseif ($script:HeldOps.Count -gt 0) {
        $q = (Get-CountText $script:HeldOps.Count 'Vorgang wartet' 'Vorgänge warten') + ' noch auf „Ausführen“. Jetzt ausführen?'
        if ((Show-Message $q -Buttons YesNo -Icon Question -Owner $script:Window) -eq 'Yes') { Invoke-ConsoleRelease }
    }
    if ($script:CurrentView -eq 'console') { Update-ConsoleState }
}

function Invoke-ConsoleCommand([string]$Text) {
    # Eigener PowerShell-Befehl – läuft mit den Rechten des Software-Centers (Administrator)
    $cmd = ([string]$Text).Trim()
    if (-not $cmd) { return }
    if ($script:ConHistory.Count -eq 0 -or $script:ConHistory[$script:ConHistory.Count - 1] -ne $cmd) { $script:ConHistory.Add($cmd) }
    $script:ConHistIndex = $script:ConHistory.Count
    $nl = [Environment]::NewLine
    if ($cmd -match '^(?i)(cls|clear|clear-host)$') { $ui.ConInput.Text = ''; $ui.ConOut.Clear(); return }
    if ($script:ConRunner) { Add-LogText ('Es läuft noch ein Befehl – bitte warten oder „Abbrechen“.' + $nl); return }
    if ($script:CurrentOp -or $script:Preparing -or $script:CleanupRunning -or $script:AutoRunning -or $script:BootstrapRunning) {
        Add-LogText ('PS> ' + $cmd + $nl + 'Das Software-Center arbeitet gerade (siehe Statuszeile). Eigene Befehle bitte danach ausführen – sonst kommen sich zwei choco-Aufrufe in die Quere.' + $nl)
        return
    }
    $ui.ConInput.Text = ''
    $run = $cmd
    $note = ''
    if ($run -match '^(?i)\s*choco(\.exe)?\s+(install|upgrade|uninstall)\b' -and $run -notmatch '(?i)\s(-y|--yes|--confirm)\b') {
        $run += ' -y'
        $note = '(-y ergänzt: Rückfragen von choco lassen sich in der Konsole nicht beantworten)'
    }
    Write-Log ''
    Write-Log ('Konsole> ' + $run)
    if ($note) { Add-LogText ($note + $nl) }
    # Alle Ausgabekanäle als Text zusammenführen (sonst schreibt PowerShell Fehler als CLIXML), Syntaxfehler abfangen
    $wrapper = @(
        '$ProgressPreference = ''SilentlyContinue'''
        $(if ($script:Choco) { 'Set-Alias -Name choco -Value ''' + $script:Choco.Replace("'", "''") + '''' })
        'try {'
        '    $sb = [scriptblock]::Create(''' + $run.Replace("'", "''") + ''')'
        '    & $sb *>&1 | ForEach-Object {'
        '        if ($_ -is [System.Management.Automation.ErrorRecord]) { ''FEHLER: '' + $_.ToString() }'
        '        elseif ($_ -is [System.Management.Automation.WarningRecord]) { ''WARNUNG: '' + $_.Message }'
        '        elseif ($_ -is [System.Management.Automation.VerboseRecord] -or $_ -is [System.Management.Automation.DebugRecord]) { $_.Message }'
        '        elseif ($_ -is [System.Management.Automation.InformationRecord]) { [string]$_.MessageData }'
        '        else { $_ }'
        '    } | Out-String -Stream -Width 220'
        '    if ($LASTEXITCODE) { exit $LASTEXITCODE }'
        '} catch {'
        '    $x = $_.Exception; if ($x.InnerException) { $x = $x.InnerException }'
        '    ''FEHLER: '' + $x.Message'
        '    exit 1'
        '}'
    ) -join "`n"
    $b64 = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($wrapper))
    $r = New-Object ChocoGui.ProcRunner
    if (-not $r.Start($PsExe, ('-NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand ' + $b64), $null)) {
        Add-LogText ('FEHLER: PowerShell konnte nicht gestartet werden: ' + $r.StartError + $nl)
        return
    }
    $script:ConRunner = $r
    $script:ConCommand = $run
    Update-ConsoleState
}

function Watch-ConsoleRun {
    $r = $script:ConRunner
    if (-not $r) { return }
    $finished = $r.IsFinished
    $lines = @($r.Drain(800) | Where-Object { $_ -notmatch '^(FEHLER: )?(#< CLIXML|<Objs Version=)' })
    if ($lines.Count -gt 0) { Add-LogText (($lines -join [Environment]::NewLine) + [Environment]::NewLine) }
    if (-not $finished) { return }
    $script:ConRunner = $null
    $res = $(if ($r.Killed) { 'abgebrochen' } else { 'Exit-Code ' + $r.ExitCode })
    Write-Log ('Konsole: fertig ({0}, Dauer {1}).' -f $res, (Format-Duration $r.SecondsRunning))
    if ($script:ConCommand -match '(?i)\bchoco') { Update-Installed; Update-Outdated }   # Stand kann sich geändert haben
    if ($script:CurrentView -eq 'console') { Update-ConsoleState }
    Step-Queue
}

function Stop-ConsoleCommand {
    if (-not $script:ConRunner) { return }
    Add-LogText ('Abbruch angefordert – beende den Befehl samt gestarteter Programme …' + [Environment]::NewLine)
    $script:ConRunner.Kill()
}
#endregion

#region ---------- Anzeige aktualisieren ----------
function Show-View([string]$Name) {
    $script:CurrentView = $Name
    foreach ($b in 'BtnSelectBasic', 'BtnSelectRecommended', 'BtnReload', 'BtnUpdateAll', 'BtnRetryFailed', 'BtnClearFinished', 'BtnCancelAll', 'BtnAdoptAll', 'SearchRow', 'FilterRow') {
        $ui[$b].Visibility = 'Collapsed'
    }
    $ui.LayoutSwitch.Visibility = $(if ($Name -in 'activity', 'settings', 'console') { 'Collapsed' } else { 'Visible' })
    $ui.RecGroups.Visibility = $(if ($Name -eq 'recommended') { 'Visible' } else { 'Collapsed' })
    $ui.ActList.Visibility   = $(if ($Name -eq 'activity') { 'Visible' } else { 'Collapsed' })
    $ui.PkgList.Visibility   = $(if ($Name -in 'search', 'installed', 'updates', 'adopt') { 'Visible' } else { 'Collapsed' })
    $ui.SettingsView.Visibility = $(if ($Name -eq 'settings') { 'Visible' } else { 'Collapsed' })
    $ui.ConsoleView.Visibility = $(if ($Name -eq 'console') { 'Visible' } else { 'Collapsed' })

    # Filterzeile: Text je Ansicht merken; Systemkomponenten-Schalter nur bei Installiert und Updates
    if ($script:Filters.ContainsKey($Name)) {
        $ui.FilterRow.Visibility = 'Visible'
        $ui.SysSwitchPanel.Visibility = $(if ($Name -in 'installed', 'updates') { 'Visible' } else { 'Collapsed' })
        $ui.FilterBox.Tag = @{ recommended = 'Empfohlene Programme filtern …'; installed = 'Installierte Programme filtern …'; updates = 'Updates filtern …' }[$Name]
        $script:SuppressFilter = $true
        try { $ui.FilterBox.Text = $script:Filters[$Name] } finally { $script:SuppressFilter = $false }
    }
    switch ($Name) {
        'recommended' {
            $ui.ViewTitle.Text = 'Empfohlene Programme'
            $ui.ViewSubtitle.Text = $script:RecSubtitle
            $ui.BtnSelectRecommended.Visibility = 'Visible'
            $basic = @($script:RecList | Where-Object { $_.Preselect })
            if ($basic.Count -gt 0) {
                $ui.BtnSelectBasic.Visibility = 'Visible'
                $ui.BtnSelectBasic.ToolTip = 'Hakt die Grundausstattung an (nur was noch fehlt): ' + (($basic | ForEach-Object { $_.Title }) -join ', ') + "`n" + 'Installiert wird erst mit „Ausgewählte installieren“.'
            }
        }
        'adopt' {
            $ui.ViewTitle.Text = 'Umstieg'
            $ui.ViewSubtitle.Text = 'Programme, die ohne Software-Center installiert wurden. „Übernehmen“ stellt sie auf Chocolatey um: Sie bekommen dann Updates über das Software-Center. Einstellungen und Daten bleiben erhalten.'
            $ui.PkgList.ItemsSource = $script:ForeignList
            $ui.BtnAdoptAll.Visibility = 'Visible'
            $ui.BtnReload.Visibility = 'Visible'
        }
        'settings' {
            $ui.ViewTitle.Text = 'Einstellungen'
            $ui.ViewSubtitle.Text = 'Automatische Updates gelten für diesen Computer, die Anzeige für Ihr Benutzerkonto.'
            Update-AutoUI
            Update-AutoTaskInfo
        }
        'search' {
            $ui.ViewTitle.Text = 'Programme suchen'
            $ui.ViewSubtitle.Text = 'Durchsucht den Chocolatey-Katalog mit über 10.000 Programmen.'
            $ui.PkgList.ItemsSource = $script:SearchList
            $ui.SearchRow.Visibility = 'Visible'
            [void]$ui.SearchBox.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Input, [Action]{ [void]$ui.SearchBox.Focus() })
        }
        'installed' {
            $ui.ViewTitle.Text = 'Installierte Programme'
            $ui.ViewSubtitle.Text = 'Alle Programme auf diesem Computer, die über Chocolatey verwaltet werden.'
            $ui.PkgList.ItemsSource = $script:InstalledView
            $ui.BtnReload.Visibility = 'Visible'
        }
        'updates' {
            $ui.ViewTitle.Text = 'Updates'
            $ui.PkgList.ItemsSource = $script:UpdateView
            $ui.BtnReload.Visibility = 'Visible'
            $ui.BtnUpdateAll.Visibility = 'Visible'
        }
        'activity' {
            $ui.ViewTitle.Text = 'Aktivität'
            $ui.BtnRetryFailed.Visibility = 'Visible'
            $ui.BtnClearFinished.Visibility = 'Visible'
            $ui.BtnCancelAll.Visibility = 'Visible'
        }
        'console' {
            $ui.ViewTitle.Text = 'Konsole'
            $ui.ViewSubtitle.Text = 'Für Profis: die choco-Befehle, die als Nächstes laufen – vor dem Start ändern oder abwählen. Unten lassen sich eigene PowerShell-Befehle ausführen (mit Administratorrechten, werden protokolliert).'
            Sync-ConsoleEntries -Reset
            Update-ConsoleState
            [void]$ui.ConInput.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Input, [Action]{ [void]$ui.ConInput.Focus(); $ui.ConOut.ScrollToEnd() })
        }
    }
    $ui.Scroller.ScrollToTop()
    Update-Counts
    Update-EmptyState
}

function Set-Layout([string]$Mode, [switch]$NoSave) {
    # Große Kacheln, kleine Kacheln oder Liste für Empfohlen / Suche / Installiert / Updates / Umstieg
    if ($Mode -notin 'list', 'small') { $Mode = 'cards' }
    $script:Layout = $Mode
    $res = $script:Window.Resources
    switch ($Mode) {
        'list'  { $res['ItemTpl'] = $res['RowTemplate'];       $res['ItemsPanelTpl'] = $res['StackPanelTpl'] }
        'small' { $res['ItemTpl'] = $res['SmallCardTemplate']; $res['ItemsPanelTpl'] = $res['WrapPanelTpl'] }
        default { $res['ItemTpl'] = $res['CardTemplate'];      $res['ItemsPanelTpl'] = $res['WrapPanelTpl'] }
    }
    if (-not $NoSave) { Save-Settings }
}

function Update-Counts {
    $ui.InstalledBadgeText.Text = [string]$script:InstalledList.Count
    $ui.InstalledBadge.Visibility = $(if ($script:InstalledLoaded -and $script:InstalledList.Count -gt 0) { 'Visible' } else { 'Collapsed' })
    $u = 0
    $canAll = $false
    foreach ($it in $script:UpdateList) {
        if ($it.HasUpdate) { $u++ }
        if ($it.CanUpdate) { $canAll = $true }
    }
    $ui.UpdatesBadgeText.Text = [string]$u
    $ui.UpdatesBadge.Visibility = $(if ($u -gt 0) { 'Visible' } else { 'Collapsed' })
    $ui.BtnUpdateAll.IsEnabled = $canAll
    if ($script:CurrentView -eq 'updates') {
        if (-not $script:OutdatedLoaded) { $t = 'Es wird geprüft, ob neuere Versionen verfügbar sind …' }
        elseif ($script:OutdatedRunning) { $t = 'Wird erneut geprüft …' }
        elseif ($u -eq 0) { $t = 'Alle Programme sind auf dem neuesten Stand.' }
        elseif ($u -eq 1) { $t = 'Für 1 Programm ist ein Update verfügbar.' }
        else { $t = "Für $u Programme sind Updates verfügbar." }
        if ($script:OutdatedLoaded -and $script:PinnedUpdates -gt 0) {
            $t += ' ' + (Get-CountText $script:PinnedUpdates 'Programm ist' 'Programme sind') + ' von Updates ausgenommen.'
        }
        if ($ui.ViewSubtitle.Text -ne $t) { $ui.ViewSubtitle.Text = $t }
    }

    # Umstieg
    $nAdopt = @($script:ForeignList | Where-Object { $_.IsForeign }).Count
    $ui.AdoptBadgeText.Text = [string]$nAdopt
    $ui.AdoptBadge.Visibility = $(if ($nAdopt -gt 0) { 'Visible' } else { 'Collapsed' })
    $ui.BtnAdoptAll.IsEnabled = (@($script:ForeignList | Where-Object { $_.CanAdopt -and $_.ForeignMode -ne 'user' }).Count -gt 0)

    # Hinweis neben dem Systemkomponenten-Schalter
    $h = ''
    if (-not $script:ShowSystem) {
        if ($script:CurrentView -eq 'installed' -and $script:HiddenInstalled -gt 0) { $h = "($($script:HiddenInstalled) ausgeblendet)" }
        if ($script:CurrentView -eq 'updates' -and $script:HiddenUpdates -gt 0) { $h = '(' + (Get-CountText $script:HiddenUpdates 'Update' 'Updates') + ' ausgeblendet)' }
    }
    if ($ui.SysHiddenText.Text -ne $h) { $ui.SysHiddenText.Text = $h }

    # Aktivität
    $nBusy = 0; $nOk = 0; $nErr = 0; $nCancel = 0; $canRetry = $false; $canClear = $false
    foreach ($it in $script:ActivityList) {
        switch ($it.Phase) {
            'queued'    { $nBusy++ }
            'running'   { $nBusy++ }
            'done'      { $nOk++ }
            'error'     { $nErr++ }
            'cancelled' { $nCancel++ }
        }
        if ($it.CanRetry) { $canRetry = $true }
        if (-not $it.IsBusy) { $canClear = $true }
    }
    if ($nBusy -gt 0) {
        $ui.ActivityBadgeText.Text = [string]$nBusy
        $ui.ActivityBadge.Background = $ui.UpdatesBadge.Background
        $ui.ActivityBadge.Visibility = 'Visible'
    } elseif ($nErr -gt 0) {
        $ui.ActivityBadgeText.Text = [string]$nErr
        $ui.ActivityBadge.Background = $script:ErrorBrush
        $ui.ActivityBadge.Visibility = 'Visible'
    } else {
        $ui.ActivityBadge.Visibility = 'Collapsed'
    }
    # Konsole: zurückgehaltene Vorgänge
    $nHeld = $script:HeldOps.Count
    if ($nHeld -gt 0) {
        $ui.ConsoleBadgeText.Text = [string]$nHeld
        if ([string]$ui.ConsoleBadge.Visibility -ne 'Visible') { $ui.ConsoleBadge.Visibility = 'Visible' }
    } elseif ([string]$ui.ConsoleBadge.Visibility -ne 'Collapsed') { $ui.ConsoleBadge.Visibility = 'Collapsed' }
    $ui.BtnRetryFailed.IsEnabled = $canRetry
    $ui.BtnClearFinished.IsEnabled = $canClear
    $ui.BtnCancelAll.IsEnabled = ($nBusy -gt 0)
    if ($script:CurrentView -eq 'activity') {
        if ($script:ActivityList.Count -eq 0) { $t = 'Installationen, Updates und Deinstallationen dieser Sitzung.' }
        else {
            $parts = @()
            if ($nBusy -gt 0)   { $parts += "$nBusy laufend oder wartend" }
            if ($nOk -gt 0)     { $parts += "$nOk erfolgreich" }
            if ($nErr -gt 0)    { $parts += "$nErr fehlgeschlagen" }
            if ($nCancel -gt 0) { $parts += "$nCancel abgebrochen" }
            $t = ($parts -join '  ·  ')
        }
        if ($ui.ViewSubtitle.Text -ne $t) { $ui.ViewSubtitle.Text = $t }
    }
}

function Update-EmptyState {
    if ($script:CurrentView -in 'settings', 'console') {
        if ([string]$ui.EmptyPanel.Visibility -ne 'Collapsed') { $ui.EmptyPanel.Visibility = 'Collapsed' }
        if ([string]$ui.Scroller.Visibility -ne 'Collapsed') { $ui.Scroller.Visibility = 'Collapsed' }
        return
    }
    $show = $false; $icon = 0xE946; $text = ''; $prog = $false
    switch ($script:CurrentView) {
        'recommended' {
            if (-not $script:Choco -and -not $script:BootstrapRunning -and $script:Initialized) {
                $show = $true; $icon = 0xE7BA; $text = 'Chocolatey ist nicht installiert. Bitte das Software-Center neu starten und die Installation bestätigen.'
            } elseif ($script:RecList.Count -eq 0) {
                $show = $true; $icon = 0xE734; $text = "Es sind noch keine empfohlenen Programme eingetragen.`nDie Auswahl wird in der Datei programme.json festgelegt."
            } elseif ($script:RecGroups.Count -eq 0) {
                $show = $true; $icon = 0xE721; $text = 'Kein empfohlenes Programm passt zum Filter.'
            }
        }
        'search' {
            if ($script:SearchBusy) { $show = $true; $icon = 0xE721; $prog = $true; $text = 'Suche nach "' + $script:LastSearch + '" …' }
            elseif ($script:SearchList.Count -eq 0) {
                $show = $true; $icon = 0xE721
                if ($script:LastSearch) { $text = 'Keine Programme zu "' + $script:LastSearch + '" gefunden.' }
                else { $text = 'Geben Sie oben einen Suchbegriff ein, z. B. "Zoom", "PDF" oder "Python".' }
            }
        }
        'installed' {
            if (-not $script:InstalledLoaded) { $show = $true; $icon = 0xE71D; $prog = $true; $text = 'Installierte Programme werden ermittelt …' }
            elseif ($script:InstalledView.Count -eq 0) {
                $show = $true; $icon = 0xE71D
                if ($script:Filters['installed']) { $text = 'Kein installiertes Programm passt zum Filter.' }
                elseif ($script:HiddenInstalled -gt 0) { $text = 'Es sind nur Systemkomponenten installiert.' + "`n" + 'Sie werden mit dem Schalter „Systemkomponenten anzeigen“ eingeblendet.' }
                else { $text = 'Es sind noch keine Programme über Chocolatey installiert.' }
            }
        }
        'updates' {
            if (-not $script:OutdatedLoaded) { $show = $true; $icon = 0xE895; $prog = $true; $text = "Suche nach Updates …`nDas kann ein bis zwei Minuten dauern." }
            elseif ($script:UpdateList.Count -eq 0) {
                $show = $true; $icon = 0xE73E; $text = 'Alle Programme sind auf dem neuesten Stand.'
                if ($script:HiddenUpdates -gt 0 -and -not $script:ShowSystem) {
                    $text += "`n" + (Get-CountText $script:HiddenUpdates 'Update für Systemkomponenten ist' 'Updates für Systemkomponenten sind') + ' ausgeblendet.'
                }
            }
            elseif ($script:UpdateView.Count -eq 0) { $show = $true; $icon = 0xE721; $text = 'Kein Update passt zum Filter.' }
        }
        'adopt' {
            if ($script:ForeignRunning -and $script:ForeignList.Count -eq 0) { $show = $true; $icon = 0xE8AB; $prog = $true; $text = 'Suche nach Programmen, die ohne Software-Center installiert wurden …' }
            elseif ($script:ForeignList.Count -eq 0) {
                $show = $true; $icon = 0xE73E
                $text = "Alles erledigt: Es wurden keine bekannten Programme gefunden, die ohne Software-Center installiert sind.`nProgramme aus dem Microsoft Store und unbekannte Programme bleiben unverändert."
            }
        }
        'activity' {
            if ($script:ActivityList.Count -eq 0) {
                $show = $true; $icon = 0xE81C
                $text = "Noch keine Vorgänge.`nInstallationen, Updates und Deinstallationen erscheinen hier – mit Laufzeit, Protokoll und der Möglichkeit, sie abzubrechen oder zu wiederholen."
            }
        }
    }
    $vis = $(if ($show) { 'Visible' } else { 'Collapsed' })
    if ([string]$ui.EmptyPanel.Visibility -ne $vis) { $ui.EmptyPanel.Visibility = $vis }
    $listVis = $(if ($show) { 'Collapsed' } else { 'Visible' })
    if ([string]$ui.Scroller.Visibility -ne $listVis) { $ui.Scroller.Visibility = $listVis }
    if ($show) {
        $iconText = [string][char]$icon
        if ($ui.EmptyIcon.Text -ne $iconText) { $ui.EmptyIcon.Text = $iconText }
        if ($ui.EmptyText.Text -ne $text) { $ui.EmptyText.Text = $text }
        $pv = $(if ($prog) { 'Visible' } else { 'Collapsed' })
        if ([string]$ui.EmptyProgress.Visibility -ne $pv) { $ui.EmptyProgress.Visibility = $pv }
    }
}

function Update-SelectionBar {
    $nNew = 0; $nUpd = 0
    foreach ($it in $script:Items.Values) {
        if ($it.IsSelected) { if ($it.IsInstalled) { $nUpd++ } else { $nNew++ } }
    }
    $sig = "$nNew/$nUpd"
    if ($sig -eq $script:SelSignature) { return }
    $script:SelSignature = $sig
    $n = $nNew + $nUpd
    if ($n -eq 0) { $ui.SelectionBar.Visibility = 'Collapsed'; return }
    $ui.SelectionBar.Visibility = 'Visible'
    $ui.SelectionText.Text = (Get-CountText $n 'Programm' 'Programme') + ' ausgewählt'
    if ($nUpd -eq 0) { $ui.BtnRunSelection.Content = 'Ausgewählte installieren' }
    elseif ($nNew -eq 0) { $ui.BtnRunSelection.Content = 'Ausgewählte aktualisieren' }
    else { $ui.BtnRunSelection.Content = 'Installieren und aktualisieren' }
}

function Update-StatusBar {
    $busy = $true
    if ($script:CurrentOp) {
        $op = $script:CurrentOp
        $verb = $(if ($op.Cancelling) { 'Breche ab:' } else { Get-ActionText $op.Action 'verb' })
        $text = '{0} {1} … ({2} von {3})  ·  {4}' -f $verb, $op.Item.Title, ($script:BatchDone + 1), $script:BatchTotal, $op.Item.ElapsedText
        if ($op.Stalled) { $text += '  ·  keine Rückmeldung' }
    }
    elseif ($script:ConRunner)       { $text = 'Konsole: ' + $script:ConCommand + '  ·  ' + (Format-Duration $script:ConRunner.SecondsRunning) }
    elseif ($script:Preparing)       { $text = 'Prüfe, ob Programme geöffnet sind …' }
    elseif ($script:AutoRunning) {
        $text = 'Automatische Updates laufen gerade im Hintergrund …'
        if ($script:OpQueue.Count -gt 0) { $text += ' Ihre Aufträge starten danach.' }
    }
    elseif ($script:CleanupRunning)  { $text = 'Räume auf (choco-cleaner) …' }
    elseif ($script:BootstrapRunning) { $text = 'Chocolatey wird installiert …' }
    elseif ($script:ListRunning -and -not $script:InstalledLoaded) { $text = 'Ermittle installierte Programme …' }
    elseif ($script:OutdatedRunning) { $text = 'Suche nach Updates …' }
    elseif ($script:SearchBusy)      { $text = 'Suche …' }
    else {
        $busy = $false; $text = $script:IdleStatus
        if ($script:HeldOps.Count -gt 0) { $text = (Get-CountText $script:HeldOps.Count 'Vorgang wartet' 'Vorgänge warten') + ' in der Konsole auf „Ausführen“.' }
    }
    if ($ui.StatusText.Text -ne $text) { $ui.StatusText.Text = $text }
    $vis = $(if ($busy) { 'Visible' } else { 'Collapsed' })
    if ([string]$ui.StatusProgress.Visibility -ne $vis) { $ui.StatusProgress.Visibility = $vis }
    $bVis = $(if ($script:CurrentOp -or $script:OpQueue.Count -gt 0) { 'Visible' } else { 'Collapsed' })
    if ([string]$ui.StatusButtons.Visibility -ne $bVis) { $ui.StatusButtons.Visibility = $bVis }
    $ui.BtnStatusCancel.IsEnabled = [bool]($script:CurrentOp -and -not $script:CurrentOp.Cancelling)
    $ui.BtnStatusDetails.Visibility = $(if ($script:CurrentView -eq 'activity') { 'Collapsed' } else { 'Visible' })

    # Fortschritt in der Taskleiste
    $tb = $script:Window.TaskbarItemInfo
    if ($tb) {
        if ($script:BatchTotal -gt 0 -and ($script:CurrentOp -or $script:OpQueue.Count -gt 0 -or $script:CleanupRunning)) {
            $state = $(if ($script:BatchErrors -gt 0) { 'Error' } else { 'Normal' })
            $value = [Math]::Max(0.03, [Math]::Min(1.0, $script:BatchDone / [double]$script:BatchTotal))
            if ([string]$tb.ProgressState -ne $state) { $tb.ProgressState = $state }
            if ($tb.ProgressValue -ne $value) { $tb.ProgressValue = $value }
        } elseif ([string]$tb.ProgressState -ne 'None') {
            $tb.ProgressState = 'None'
        }
    }
}
#endregion

#region ---------- Automatische Updates (Einstellungen) ----------
$script:AutoApplying = $false
$AutoDays = @('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday')

function Get-AutoConfig {
    $c = [ordered]@{ haeufigkeit = 'taeglich'; wochentag = 0; uhrzeit = '03:00'; nachholen = $true; akku = $false }
    try {
        if (Test-Path -LiteralPath $script:AutoConfigPath) {
            $j = Get-Content -LiteralPath $script:AutoConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($k in @($c.Keys)) { if ($null -ne $j.$k) { $c[$k] = $j.$k } }
        }
    } catch { }
    return $c
}

function Update-AutoUI {
    $script:AutoUiLoading = $true
    try {
        $exists = [bool]($script:AutoTask -and $script:AutoTask.Exists)
        if (-not $script:AutoDirty) {
            $c = Get-AutoConfig
            $ui.AutoEnabled.IsChecked = $exists
            $ui.AutoFrequency.SelectedIndex = $(if ($c.haeufigkeit -eq 'woechentlich') { 1 } else { 0 })
            $ui.AutoDay.SelectedIndex = [Math]::Max(0, [Math]::Min(6, [int]$c.wochentag))
            $time = [string]$c.uhrzeit
            if (-not $ui.AutoTime.Items.Contains($time)) { $time = '03:00' }
            $ui.AutoTime.SelectedItem = $time
            $ui.AutoCatchUp.IsChecked = [bool]$c.nachholen
            $ui.AutoBattery.IsChecked = [bool]$c.akku
        }
        $ui.AutoOptions.IsEnabled = [bool]$ui.AutoEnabled.IsChecked
        $ui.AutoDay.Visibility = $(if ($ui.AutoFrequency.SelectedIndex -eq 1) { 'Visible' } else { 'Collapsed' })
        $ui.BtnAutoApply.IsEnabled = $script:AutoDirty -and -not $script:AutoApplying
        $ui.BtnAutoRunNow.IsEnabled = $exists -and -not $script:AutoRunning -and -not $script:AutoDirty -and -not $script:AutoApplying

        $de = [System.Globalization.CultureInfo]'de-DE'
        if ($script:AutoApplying) { $state = 'Wird eingerichtet …' }
        elseif ($null -eq $script:AutoTask) { $state = 'Wird geprüft …' }
        elseif ($script:AutoRunning) { $state = 'Läuft gerade …' }
        elseif ($exists) {
            $state = 'Eingeschaltet'
            $next = $script:AutoTask.NextRun
            if ($next -and ([datetime]$next).Year -gt 2000) { $state += ' – nächste Ausführung: ' + ([datetime]$next).ToString('ddd, dd.MM.yyyy HH:mm', $de) + ' Uhr' }
        }
        else { $state = 'Ausgeschaltet' }
        if ($script:AutoDirty) { $state += '  (Änderungen noch nicht übernommen)' }
        $ui.AutoStateText.Text = $state

        $s = $script:AutoStatus
        if ($s -and $s.start) {
            $when = ([datetime]$s.start).ToString('ddd, dd.MM.yyyy HH:mm', $de) + ' Uhr'
            if ($s.laeuft -and $script:AutoRunning) { $last = 'Gestartet: ' + $when }
            else {
                $last = 'Letzte Ausführung: ' + $when + ' – ' + $s.ergebnis
                if (@($s.repariert | Where-Object { $_ }).Count -gt 0) { $last += "`nRepariert: " + (@($s.repariert) -join ', ') }
                if (@($s.uebersprungen).Count -gt 0)  { $last += "`nÜbersprungen: " + (@($s.uebersprungen) -join ', ') }
                if (@($s.fehlgeschlagen).Count -gt 0) { $last += "`nFehlgeschlagen: " + (@($s.fehlgeschlagen) -join ', ') }
            }
        } else { $last = 'Noch nicht ausgeführt.' }
        $ui.AutoLastText.Text = $last
    } finally { $script:AutoUiLoading = $false }
}

function Set-AutoDirty {
    if ($script:AutoUiLoading) { return }
    $script:AutoDirty = $true
    Update-AutoUI
}

function Update-AutoTaskInfo {
    # Zustand der Aufgabe lesen – und das Auto-Update-Skript dabei auf den aktuellen Stand bringen
    Start-Worker -Kind 'taskinfo' -P @{
        TaskName = $script:AutoTaskName; TaskPath = $script:AutoTaskPath
        ScriptPath = $script:AutoScriptPath; ScriptText = (Get-AutoUpdateScriptText)
    } -OnDone {
        param($r, $err)
        if ($r) {
            $script:AutoTask = $r
            if ($r.ScriptUpdated) { Write-Log "Das Skript für automatische Updates wurde aktualisiert ($($script:AutoScriptPath))." }
        } else { $script:AutoTask = [pscustomobject]@{ Exists = $false } }
        if ($script:CurrentView -eq 'settings') { Update-AutoUI }
    }
}

function Save-AutoUpdate {
    $on = [bool]$ui.AutoEnabled.IsChecked
    $cfg = [ordered]@{
        haeufigkeit = $(if ($ui.AutoFrequency.SelectedIndex -eq 1) { 'woechentlich' } else { 'taeglich' })
        wochentag   = [Math]::Max(0, $ui.AutoDay.SelectedIndex)
        uhrzeit     = $(if ($ui.AutoTime.SelectedItem) { [string]$ui.AutoTime.SelectedItem } else { '03:00' })
        nachholen   = [bool]$ui.AutoCatchUp.IsChecked
        akku        = [bool]$ui.AutoBattery.IsChecked
    }
    try { [System.IO.File]::WriteAllText($script:AutoConfigPath, ($cfg | ConvertTo-Json), [System.Text.Encoding]::UTF8) } catch { }
    $script:AutoApplying = $true
    Update-AutoUI
    $desc = 'Software-Center ' + $AppVersion + ': aktualisiert alle über Chocolatey installierten Programme. Geöffnete Programme werden übersprungen.'
    Start-Worker -Kind 'task' -P @{
        Enable = $on; Weekly = ($cfg.haeufigkeit -eq 'woechentlich'); Day = $AutoDays[$cfg.wochentag]; Time = $cfg.uhrzeit
        CatchUp = $cfg.nachholen; Battery = $cfg.akku; PsExe = $PsExe
        ScriptPath = $script:AutoScriptPath; ScriptText = (Get-AutoUpdateScriptText)
        TaskName = $script:AutoTaskName; TaskPath = $script:AutoTaskPath; Description = $desc
    } -Context $cfg -OnDone {
        param($r, $err, $cfg)
        $script:AutoApplying = $false
        if ($r -and $r.Ok) {
            $script:AutoDirty = $false
            if ([bool]$ui.AutoEnabled.IsChecked) {
                $when = $(if ($cfg.haeufigkeit -eq 'woechentlich') { 'wöchentlich (' + $ui.AutoDay.Text + ')' } else { 'täglich' })
                Write-Log ('Automatische Updates eingeschaltet: ' + $when + ' um ' + $cfg.uhrzeit + ' Uhr.')
            } else { Write-Log 'Automatische Updates ausgeschaltet.' }
        } else {
            $msg = $(if ($r) { $r.Error } else { $err })
            Write-Log "Automatische Updates konnten nicht eingerichtet werden: $msg"
            [void](Show-Message ('Die automatischen Updates konnten nicht eingerichtet werden:' + "`n`n" + $msg) -Icon Error -Owner $script:Window)
        }
        Update-AutoTaskInfo
    }
}

function Start-AutoUpdateNow {
    $ui.BtnAutoRunNow.IsEnabled = $false
    Start-Worker -Kind 'taskrun' -P @{ TaskName = $script:AutoTaskName; TaskPath = $script:AutoTaskPath } -OnDone {
        param($r, $err)
        if ($r -and $r.Ok) {
            Write-Log 'Automatische Updates wurden von Hand gestartet.'
            $script:AutoCheckAt = [datetime]::MinValue
        } else {
            $msg = $(if ($r) { $r.Error } else { $err })
            [void](Show-Message ('Die automatischen Updates konnten nicht gestartet werden:' + "`n`n" + $msg) -Icon Error -Owner $script:Window)
        }
        Update-AutoTaskInfo
    }
}

function Watch-AutoUpdate {
    # Alle 3 Sekunden: Laufen gerade automatische Updates? Dann wartet die Warteschlange.
    if (((Get-Date) - $script:AutoCheckAt).TotalSeconds -lt 3) { return }
    $script:AutoCheckAt = Get-Date
    $was = $script:AutoRunning
    $running = $false
    try {
        if (Test-Path -LiteralPath $script:AutoStatusPath) {
            $stamp = (Get-Item -LiteralPath $script:AutoStatusPath).LastWriteTimeUtc
            if ($stamp -ne $script:AutoStatusStamp) {
                $script:AutoStatus = Get-Content -LiteralPath $script:AutoStatusPath -Raw -Encoding UTF8 | ConvertFrom-Json
                $script:AutoStatusStamp = $stamp
                if ($script:CurrentView -eq 'settings') { Update-AutoUI }
            }
            $s = $script:AutoStatus
            if ($s -and $s.laeuft -and $s.pid) { $running = [bool](Get-Process -Id ([int]$s.pid) -ErrorAction SilentlyContinue) }
        }
    } catch { }
    $script:AutoRunning = $running
    if ($was -ne $running) {
        if ($script:CurrentView -eq 'settings') { Update-AutoUI }
        if (-not $running) {
            Write-Log 'Automatische Updates sind fertig – die Listen werden aktualisiert.'
            Update-Installed
            Update-Outdated
            Step-Queue
        }
    }
}
#endregion

#region ---------- Start ----------
function Start-Init {
    $script:Choco = Find-Choco
    if (-not $script:Choco) {
        $script:IdleStatus = 'Chocolatey ist nicht installiert.'
        $q = "Chocolatey ist auf diesem Computer noch nicht installiert.`n`nDas Software-Center benötigt Chocolatey, um Programme zu installieren. Soll Chocolatey jetzt installiert werden? (Internetverbindung erforderlich)"
        $answer = Show-Message $q -Buttons YesNo -Icon Question -Owner $script:Window
        $script:Initialized = $true
        if ($answer -ne 'Yes') { return }
        $script:BootstrapRunning = $true
        $ui.LogToggle.IsChecked = $true
        Write-Log '==== Installiere Chocolatey ===='
        Start-Worker -Kind 'bootstrap' -P @{ PsExe = $PsExe } -OnDone {
            param($r, $err)
            $script:BootstrapRunning = $false
            if (Find-Choco) {
                Write-Log 'Chocolatey wurde installiert.'
                $script:IdleStatus = 'Bereit'
                Start-Init
            } else {
                Write-Log "Die Installation von Chocolatey ist fehlgeschlagen. $err"
                [void](Show-Message 'Chocolatey konnte nicht installiert werden. Die Details stehen im Protokoll.' -Icon Error -Owner $script:Window)
            }
        }
        return
    }
    $script:Initialized = $true
    $script:ChocoRoot = Get-ChocoRoot $script:Choco
    Update-ChocoVersion {
        Write-Log "$AppName $AppVersion gestartet. Chocolatey $($script:ChocoVersion) ($($script:Choco))"
        Update-Installed
        Update-Outdated
        Step-Queue
    }
}

# Empfohlene Programme aus programme.json
function Set-RecItem($It, $P, $V, [int]$Index) {
    # Angaben aus programme.json übernehmen ($V = Variante, Angaben dort haben Vorrang)
    $pick = { param($name) if ($V -and $null -ne $V.$name -and "$($V.$name)" -ne '') { $V.$name } else { $P.$name } }
    $It.IsRecommended = $true
    $It.IsSystem = $false
    $n = & $pick 'name'; if ($n) { $It.Title = [string]$n }
    $d = & $pick 'beschreibung'; if ($d) { $It.Description = [string]$d }
    $It.Category = $(if ($P.kategorie) { [string]$P.kategorie } else { 'Weitere Programme' })
    # Grundausstattung: wird nur über den Knopf "Grundausstattung auswählen" angehakt, nie automatisch
    # ("vorausgewaehlt" ist der alte Name und wird weiter verstanden)
    $It.Preselect = [bool]($P.grundausstattung -or $P.vorausgewaehlt)
    $It.PackageParams = [string](& $pick 'parameter')
    $It.InstallArgs = [string](& $pick 'installArgumente')
    $It.NoUpdates = [bool](& $pick 'keineUpdates')
    $e = & $pick 'erkennung'; if ($e) { $It.DetectPattern = [string]$e }
    $It.SortIndex = $Index
}

$idx = 0
foreach ($p in @($Config.programme)) {
    if (-not $p -or -not $p.id) { continue }
    $variants = @(@($p.varianten) | Where-Object { $_ -and $_.id })
    if ($variants.Count -gt 1) {
        # Programm mit Varianten (z. B. Firefox ESR / aktuell): eine Kachel mit Umschalter
        $gkey = ([string]$p.id).ToLowerInvariant()
        $opts = New-Object 'System.Collections.ObjectModel.ObservableCollection[ChocoGui.VariantOption]'
        $members = New-Object System.Collections.Generic.List[object]
        $hints = @{}
        foreach ($v in $variants) {
            $vi = Get-PkgItem ([string]$v.id)
            Set-RecItem $vi $p $v $idx
            $vi.Variants = $opts
            $label = $(if ($v.bezeichnung) { [string]$v.bezeichnung } else { [string]$v.id })
            $opts.Add([ChocoGui.VariantOption]::new($gkey, $vi.Id, $label, [string]$v.beschreibung))
            if ($v.hinweis) { $hints[$vi.Key] = [string]$v.hinweis }
            $members.Add($vi)
        }
        $cur = $members[0]
        $choice = $script:VariantChoice[$gkey]
        if ($choice) { $m = @($members | Where-Object { $_.Id -eq $choice }) | Select-Object -First 1; if ($m) { $cur = $m } }
        foreach ($o in $opts) { $o.IsCurrent = ($o.Id -eq $cur.Id) }
        $script:VariantGroups[$gkey] = [pscustomobject]@{ Key = $gkey; Members = $members; Options = $opts; Current = $cur; Hints = $hints }
        if (-not $script:RecList.Contains($cur)) { $script:RecList.Add($cur) }
    } else {
        $it = Get-PkgItem ([string]$p.id)
        if ($script:RecList.Contains($it)) { continue }
        Set-RecItem $it $p $null $idx
        $script:RecList.Add($it)
    }
    $idx++
}
$script:RecSubtitle = 'Die empfohlene Software-Auswahl. Einzeln installieren oder mehrere anhaken und gemeinsam installieren.'
if ($Config.untertitel) { $script:RecSubtitle = [string]$Config.untertitel }

# Kategorien in der Reihenfolge der Datei; angezeigt wird eine gefilterte Kopie (Update-RecFilter)
$script:RecGroupDefs = New-Object System.Collections.Generic.List[object]
foreach ($it in $script:RecList) {
    $def = $null
    foreach ($d in $script:RecGroupDefs) { if ($d.Name -eq $it.Category) { $def = $d; break } }
    if (-not $def) { $def = [pscustomobject]@{ Name = $it.Category; Items = (New-Object System.Collections.Generic.List[object]) }; $script:RecGroupDefs.Add($def) }
    $def.Items.Add($it)
}
$script:RecGroups = [System.Collections.ObjectModel.ObservableCollection[ChocoGui.PkgGroup]]::new()
Update-RecFilter
$script:InstalledView = [System.Windows.Data.ListCollectionView]::new($script:InstalledList)
$script:InstalledView.Filter = [Predicate[object]]{ param($o) Test-FilterMatch $o $script:Filters['installed'] }
$script:UpdateView = [System.Windows.Data.ListCollectionView]::new($script:UpdateList)
$script:UpdateView.Filter = [Predicate[object]]{ param($o) Test-FilterMatch $o $script:Filters['updates'] }

# Fenster aufbauen
$script:Window = [System.Windows.Markup.XamlReader]::Parse($Xaml)
$ui = @{}
foreach ($m in [regex]::Matches($Xaml, 'x:Name="([^"]+)"')) {
    $name = $m.Groups[1].Value
    $el = $script:Window.FindName($name)
    if ($el) { $ui[$name] = $el }
}

$ui.RecGroups.ItemsSource = $script:RecGroups

if ($Config.titel) {
    $script:Window.Title = [string]$Config.titel
    $ui.AppTitle.Text = [string]$Config.titel
    $AppName = [string]$Config.titel
}
try { $script:Window.Icon = [System.Windows.Media.Imaging.BitmapFrame]::Create((New-AppIconBitmap 64)) } catch { }
try { $script:Window.TaskbarItemInfo = New-Object System.Windows.Shell.TaskbarItemInfo } catch { }
$ui.AppSubtitle.Text = "Version $AppVersion  ·  mit Chocolatey"
$ui.ChocoInfo.Text = "Version $AppVersion"
$script:ErrorBrush = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.Color]::FromRgb(0xC4, 0x2B, 0x1C))
Set-Layout $script:Layout -NoSave
switch ($script:Layout) { 'list' { $ui.BtnLayoutList.IsChecked = $true } 'small' { $ui.BtnLayoutSmall.IsChecked = $true } default { $ui.BtnLayoutCards.IsChecked = $true } }
$ui.ActList.ItemsSource = $script:ActivityList
$ui.SysToggle.IsChecked = $script:ShowSystem
$ui.SetShowSystem.IsChecked = $script:ShowSystem
foreach ($h in 0..23) { foreach ($m in '00', '30') { [void]$ui.AutoTime.Items.Add(('{0:00}:{1}' -f $h, $m)) } }
$workArea = [System.Windows.SystemParameters]::WorkArea
if ($script:Window.Height -gt $workArea.Height - 20) { $script:Window.Height = $workArea.Height - 20 }
if ($script:Window.Width -gt $workArea.Width - 20) { $script:Window.Width = $workArea.Width - 20 }

# Ereignisse
$ui.NavRecommended.Add_Checked({ Show-View 'recommended' })
$ui.NavSearch.Add_Checked({ Show-View 'search' })
$ui.NavInstalled.Add_Checked({ Show-View 'installed' })
$ui.NavUpdates.Add_Checked({ Show-View 'updates' })
$ui.NavActivity.Add_Checked({ Show-View 'activity' })
$ui.NavSettings.Add_Checked({ Show-View 'settings' })
$ui.NavConsole.Add_Checked({ Show-View 'console' })
$ui.ConPending.ItemsSource = $script:ConEntries
$ui.ConHold.IsChecked = $script:ConHold
$ui.ConHold.Add_Checked({ Set-ConsoleHold $true })
$ui.ConHold.Add_Unchecked({ Set-ConsoleHold $false })
$ui.BtnConRun.Add_Click({ Invoke-ConsoleRelease })
$ui.BtnConDiscard.Add_Click({ Clear-ConsolePending })
$ui.BtnConReset.Add_Click({ Reset-ConsoleEdits })
$ui.BtnConClear.Add_Click({ $ui.ConOut.Clear() })
$ui.BtnConExec.Add_Click({ Invoke-ConsoleCommand $ui.ConInput.Text })
$ui.BtnConCancel.Add_Click({ Stop-ConsoleCommand })
$ui.ConInput.Add_PreviewKeyDown({
    param($s, $e)
    $h = $script:ConHistory
    switch ([string]$e.Key) {
        'Return' { Invoke-ConsoleCommand $ui.ConInput.Text; $e.Handled = $true }
        'Up' {
            if ($h.Count -gt 0) {
                $script:ConHistIndex = [Math]::Max(0, $script:ConHistIndex - 1)
                $ui.ConInput.Text = $h[$script:ConHistIndex]
                $ui.ConInput.CaretIndex = $ui.ConInput.Text.Length
            }
            $e.Handled = $true
        }
        'Down' {
            if ($h.Count -gt 0) {
                $script:ConHistIndex = [Math]::Min($h.Count, $script:ConHistIndex + 1)
                $ui.ConInput.Text = $(if ($script:ConHistIndex -lt $h.Count) { $h[$script:ConHistIndex] } else { '' })
                $ui.ConInput.CaretIndex = $ui.ConInput.Text.Length
            }
            $e.Handled = $true
        }
        'Escape' { $ui.ConInput.Text = ''; $script:ConHistIndex = $h.Count; $e.Handled = $true }
    }
})
$ui.SysToggle.Add_Checked({ Set-ShowSystem $true })
$ui.SysToggle.Add_Unchecked({ Set-ShowSystem $false })
$ui.SetShowSystem.Add_Checked({ Set-ShowSystem $true })
$ui.SetShowSystem.Add_Unchecked({ Set-ShowSystem $false })
foreach ($c in 'AutoEnabled', 'AutoCatchUp', 'AutoBattery') {
    $ui[$c].Add_Checked({ Set-AutoDirty })
    $ui[$c].Add_Unchecked({ Set-AutoDirty })
}
foreach ($c in 'AutoFrequency', 'AutoDay', 'AutoTime') { $ui[$c].Add_SelectionChanged({ Set-AutoDirty }) }
$ui.BtnAutoApply.Add_Click({ Save-AutoUpdate })
$ui.BtnAutoRunNow.Add_Click({ Start-AutoUpdateNow })
$ui.BtnLayoutCards.Add_Checked({ Set-Layout 'cards' })
$ui.BtnLayoutSmall.Add_Checked({ Set-Layout 'small' })
$ui.BtnLayoutList.Add_Checked({ Set-Layout 'list' })
$ui.NavAdopt.Add_Checked({ Show-View 'adopt' })
$ui.BtnAdoptAll.Add_Click({ Invoke-AdoptAll })
$ui.InfoButton.Add_Click({ $ui.InfoButton.IsChecked = $false; Show-About })
$ui.BtnRetryFailed.Add_Click({ Invoke-RetryFailed })
$ui.BtnClearFinished.Add_Click({ Clear-FinishedActivity })
$ui.BtnCancelAll.Add_Click({ Stop-AllOperations })
$ui.BtnStatusCancel.Add_Click({ if ($script:CurrentOp) { Stop-Operation $script:CurrentOp.Item } })
$ui.BtnStatusDetails.Add_Click({ $ui.NavActivity.IsChecked = $true })
$ui.LogToggle.Add_Checked({ $ui.LogPanel.Visibility = 'Visible'; $ui.LogBox.ScrollToEnd() })
$ui.LogToggle.Add_Unchecked({ $ui.LogPanel.Visibility = 'Collapsed' })
$ui.BtnSearch.Add_Click({ Start-Search $ui.SearchBox.Text })
$ui.SearchBox.Add_KeyDown({
    param($s, $e)
    if ($e.Key -eq [System.Windows.Input.Key]::Return) { Start-Search $ui.SearchBox.Text; $e.Handled = $true }
})
$ui.FilterBox.Add_TextChanged({ Set-ViewFilter $ui.FilterBox.Text })
$ui.BtnSelectRecommended.Add_Click({ foreach ($it in $script:RecList) { if ($it.CanInstall) { $it.IsSelected = $true } } })
$ui.BtnSelectBasic.Add_Click({ foreach ($it in $script:RecList) { if ($it.Preselect -and $it.CanInstall) { $it.IsSelected = $true } } })
$ui.BtnReload.Add_Click({
    if ($script:CurrentView -eq 'installed') { Update-Installed }
    elseif ($script:CurrentView -eq 'updates') { Update-Outdated }
    elseif ($script:CurrentView -eq 'adopt') { Update-Foreign }
})
$ui.BtnUpdateAll.Add_Click({ Invoke-UpdateAll })
$ui.BtnClearSelection.Add_Click({ foreach ($it in @($script:Items.Values)) { $it.IsSelected = $false } })
$ui.BtnRunSelection.Add_Click({ Invoke-Selection })
$ui.BtnClearLog.Add_Click({ $ui.LogBox.Clear() })
$ui.BtnOpenLogFile.Add_Click({
    if ($script:LogFile -and (Test-Path -LiteralPath $script:LogFile)) { Start-Process -FilePath 'notepad.exe' -ArgumentList ('"' + $script:LogFile + '"') }
})
$script:Window.AddHandler([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent, [System.Windows.RoutedEventHandler]{
    param($s, $e)
    Invoke-CardButton $e
})

$script:Window.Add_ContentRendered({
    if ($script:Started) { return }
    $script:Started = $true
    if ($ConfigError) {
        Write-Log "Konfiguration: $ConfigError"
        [void](Show-Message ("Die Programmauswahl (programme.json) konnte nicht gelesen werden:`n`n$ConfigError") -Icon Warning -Owner $script:Window)
    }
    Watch-AutoUpdate
    Start-Init
    Update-AutoTaskInfo
})

$script:Window.Add_Closing({
    param($s, $e)
    $busy = $script:CurrentOp -or $script:OpQueue.Count -gt 0 -or $script:CleanupRunning -or $script:BootstrapRunning -or $script:ConRunner
    if ($busy) {
        $q = "Es werden gerade noch Programme installiert, aktualisiert oder entfernt.`n`nBitte warten Sie, bis alles fertig ist. Trotzdem beenden? (Der laufende Vorgang wird dann abgebrochen.)"
        if ((Show-Message $q -Buttons YesNo -Icon Warning -Owner $script:Window) -ne 'Yes') { $e.Cancel = $true; return }
    } elseif ($script:HeldOps.Count -gt 0) {
        $q = (Get-CountText $script:HeldOps.Count 'Vorgang wartet' 'Vorgänge warten') + ' in der Konsole noch auf „Ausführen“ und ' +
             $(if ($script:HeldOps.Count -eq 1) { 'wird' } else { 'werden' }) + ' beim Beenden verworfen. Trotzdem beenden?'
        if ((Show-Message $q -Buttons YesNo -Icon Question -Owner $script:Window) -ne 'Yes') { $e.Cancel = $true; return }
    }
    $script:Closing = $true
    $script:Timer.Stop()
    $script:OpQueue.Clear()
    $script:HeldOps.Clear()
    if ($script:ConRunner) { $script:ConRunner.Kill() }
    if ($script:CurrentOp -and $script:CurrentOp.Runner) {
        try { Write-OpLog $script:CurrentOp 'Software-Center wird beendet – laufender Vorgang wird abgebrochen.' } catch { }
        $script:CurrentOp.Runner.Kill()
    }
})

$script:Window.Add_PreviewKeyDown({
    param($s, $e)
    $ctrl = ([System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Control) -ne 0
    if ($e.Key -eq [System.Windows.Input.Key]::F5) {
        # F5: Liste der installierten Programme und Updates neu prüfen
        Update-Installed
        Update-Outdated
        $e.Handled = $true
    }
    elseif ($ctrl -and $e.Key -eq [System.Windows.Input.Key]::F) {
        # Strg+F: Filter (Empfohlen, Installiert, Updates) bzw. Suche
        if ($script:Filters.ContainsKey($script:CurrentView)) { [void]$ui.FilterBox.Focus() }
        elseif ($script:CurrentView -eq 'search') { [void]$ui.SearchBox.Focus() }
        else { $ui.NavSearch.IsChecked = $true }
        $e.Handled = $true
    }
})

$script:Window.Dispatcher.Add_UnhandledException({
    param($s, $e)
    try { Write-Log "Unerwarteter Fehler: $($e.Exception.Message)" } catch { }
    $e.Handled = $true
})

$script:Timer = New-Object System.Windows.Threading.DispatcherTimer
$script:Timer.Interval = [TimeSpan]::FromMilliseconds(150)
$script:Timer.Add_Tick({
    if ($script:InTick) { return }
    $script:InTick = $true
    try {
        Receive-LogLines
        Watch-CurrentOp
        Watch-ConsoleRun
        if ($script:CurrentView -eq 'console') {
            $script:ConTick++
            if ($script:ConTick % 3 -eq 0) { Sync-ConsoleEntries; Update-ConsoleState }
        }
        Receive-Tasks
        Watch-AutoUpdate
        Update-StatusBar
        Update-SelectionBar
        Update-Counts
        Update-EmptyState
    } catch {
        try { Write-Log "Interner Fehler: $($_.Exception.Message)" } catch { }
    } finally {
        $script:InTick = $false
    }
})

Show-View 'recommended'
$script:Timer.Start()
[void]$script:Window.ShowDialog()
#endregion

} catch {
    [void](Show-Message ("Das Software-Center konnte nicht gestartet werden:`n`n" + $_.Exception.Message + "`n`n" + $_.InvocationInfo.PositionMessage) -Icon Error)
}

# Prozess sicher beenden – auch wenn noch ein Hintergrund-Arbeiter läuft (z. B. das Aufräumen).
if (-not $ShowConsole) { [Environment]::Exit(0) }
