# Verifica-Win11.ps1
# Controlla se il PC è pronto per l'aggiornamento a Windows 11 (build, CPU, TPM 2.0, spazio, ecc.)
# Si auto-eleva ad amministratore (necessario per leggere il TPM).

param(
    [int]$SpazioLiberoOkGB  = 30,   # da qui in su: nessun problema
    [int]$SpazioLiberoMinGB = 20    # sotto questa soglia: NO; tra le due soglie: avviso
)

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -SpazioLiberoOkGB $SpazioLiberoOkGB -SpazioLiberoMinGB $SpazioLiberoMinGB"
    exit
}

$script:ko = 0; $script:warn = 0

function Show([string]$Voce, [string]$Stato, [string]$Dettaglio) {
    switch ($Stato) {
        'OK'   { $c = 'Green';  $tag = '[ OK ]' }
        'KO'   { $c = 'Red';    $tag = '[ NO ]'; $script:ko++ }
        'WARN' { $c = 'Yellow'; $tag = '[ ?? ]'; $script:warn++ }
        default { $c = 'Cyan';  $tag = '[ i  ]' }
    }
    Write-Host ("{0} " -f $tag) -ForegroundColor $c -NoNewline
    Write-Host ("{0,-22}" -f $Voce) -NoNewline
    Write-Host $Dettaglio -ForegroundColor $c
}

# ---------- Valutazione euristica CPU (l'elenco ufficiale Microsoft è molto lungo) ----------
function Test-Cpu([string]$Nome) {
    $n = ($Nome -replace '\(R\)|\(TM\)|\bCPU\b|\bProcessor\b', '') -replace '\s+', ' '
    if ($n -match 'Intel') {
        if ($n -match 'Core Ultra|Core [357] \d{3}') { return 'OK', 'Intel Core Ultra/Core nuova generazione' }
        if ($n -match 'Core i[3579]-(\d{3,5})(\w*)') {
            $m = $Matches[1]; $suf = $Matches[2]
            if ($m.Length -eq 5)                  { $gen = [int]$m.Substring(0,2) }
            elseif ($m -match '^1[0-4]\d\d$')     { $gen = [int]$m.Substring(0,2) }
            elseif ($m.Length -eq 4)              { $gen = [int]$m.Substring(0,1) }
            else                                  { $gen = 1 }
            if ($gen -eq 7 -and (("$m$suf") -match '^(7800X|7820X|7900X|7920X|7940X|7960X|7980XE)')) { return 'OK', 'Intel Core X-series 7a gen (in elenco)' }
            if ($gen -eq 7 -and $suf -eq 'HQ') { return 'WARN', 'i7-7820HQ: supportato solo su Surface Studio 2' }
            if ($gen -ge 8) { return 'OK', "Intel Core generazione $gen (>= 8a)" }
            return 'KO', "Intel Core generazione $gen (serve >= 8a)"
        }
        return 'WARN', 'Intel (Pentium/Celeron/Atom/Xeon): verifica sull''elenco ufficiale'
    }
    if ($n -match 'AMD') {
        if ($n -match 'Ryzen AI|Ryzen Z') { return 'OK', 'AMD Ryzen recente' }
        if ($n -match 'Ryzen\s+(?:Threadripper\s+)?(?:PRO\s+)?(?:[3579]\s+)?(?:PRO\s+)?(\d{4})(\w*)') {
            $m = [int]$Matches[1]; $suf = $Matches[2]; $serie = [int][math]::Floor($m / 1000)
            if ($serie -eq 1) { return 'KO', 'Ryzen serie 1000 (Zen 1) non supportato' }
            if ($serie -eq 2 -and $suf -match '^(U|H|G)') { return 'KO', 'Ryzen 2000 mobile/APU (Zen 1) non supportato' }
            return 'OK', "AMD Ryzen serie $($serie)000 (Zen+ o successivo)"
        }
        if ($n -match 'Athlon (3000G|300U|Silver 3050|Gold 3150)') { return 'OK', 'AMD Athlon in elenco' }
        return 'WARN', 'AMD (EPYC/Athlon/altro): verifica sull''elenco ufficiale'
    }
    return 'WARN', 'Produttore non riconosciuto: verifica sull''elenco ufficiale'
}

Clear-Host

Write-Host "*****************************************"
Write-Host "***           WinCheker 1.0           ***"
Write-Host "*** Verifica compatibilità Windows 11 ***"
Write-Host "***          Stefano Pomponi          ***"
Write-Host "*****************************************"
Write-Host ""
Write-Host ("PC: {0}   Data: {1}" -f $env:COMPUTERNAME, (Get-Date -Format 'dd/MM/yyyy HH:mm')) 
Write-Host ""

# ---------- Sistema operativo ----------
$cv  = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$os  = Get-CimInstance Win32_OperatingSystem
$ver = if ($cv.DisplayVersion) { $cv.DisplayVersion } else { $cv.ReleaseId }
$build = [int]$cv.CurrentBuild
Show 'Sistema operativo' 'INFO' ("{0} ({1})" -f $os.Caption, $os.OSArchitecture)
Show 'Versione' 'INFO' $ver
Show 'Build' 'INFO' ("{0}.{1}" -f $cv.CurrentBuild, $cv.UBR)
Show 'Lingua' 'INFO' ($os.MUILanguages -join ', ')
if ($build -ge 22000)     { Show 'OS di partenza' 'INFO' 'Già Windows 11' }
elseif ($build -ge 19041) { Show 'OS di partenza' 'OK'   'Windows 10 2004 o successivo: aggiornamento diretto possibile' }
else                      { Show 'OS di partenza' 'KO'   'Windows 10 troppo vecchio (< 2004): Aggiornare prima a Windows 10 22H2' }

# ---------- CPU ----------
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$ghz = [math]::Round($cpu.MaxClockSpeed / 1000, 2)
Show 'Processore' 'INFO' $cpu.Name.Trim()
$stato, $nota = Test-Cpu $cpu.Name
Show 'CPU supportata' $stato $nota
$arch = if ($os.OSArchitecture -match '64') { 'OK' } else { 'KO' }
Show 'Core / Frequenza' $(if ($cpu.NumberOfCores -ge 2 -and $ghz -ge 1) {'OK'} else {'KO'}) ("{0} core, {1} logici, {2} GHz (minimo 2 core, 1 GHz)" -f $cpu.NumberOfCores, $cpu.NumberOfLogicalProcessors, $ghz)

# ---------- RAM ----------
$ram = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1)
Show 'RAM' $(if ($ram -ge 7.6) {'OK'} else {'KO'}) "$ram GB (minimo 8 GB)"


# ---------- Disco ----------
$d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
$tot = [math]::Round($d.Size / 1GB, 1); $lib = [math]::Round($d.FreeSpace / 1GB, 1)
Show 'Capacità disco' $(if ($tot -ge 64) {'OK'} else {'KO'}) "$tot GB su $($d.DeviceID) (minimo 64 GB)"
if ($lib -ge $SpazioLiberoOkGB) {
    Show 'Spazio libero' 'OK' "$lib GB liberi su $($d.DeviceID), nessun problema per l'upgrade!"
} elseif ($lib -ge $SpazioLiberoMinGB) {
    Show 'Spazio libero' 'WARN' "$lib GB liberi su $($d.DeviceID), l'upgrade potrebbe bloccarsi! (NON consigliato avviarlo, liberare spazio, meglio oltre $SpazioLiberoOkGB GB)"
} else {
    Show 'Spazio libero' 'KO' "$lib GB liberi su $($d.DeviceID), insufficiente! (liberare spazio prima di aggiornare, minimo $SpazioLiberoMinGB GB, meglio oltre $SpazioLiberoOkGB GB)"
}

# ---------- TPM ----------
try { $tpm = Get-CimInstance -Namespace 'root\cimv2\Security\MicrosoftTpm' -ClassName Win32_Tpm -ErrorAction Stop } catch { $tpm = $null }
if (-not $tpm) {
    Show 'TPM' 'KO' 'Non rilevato (verifica nel BIOS/UEFI: Intel PTT / AMD fTPM / TPM discreto)'
} else {
    $spec = ($tpm.SpecVersion -split ',')[0].Trim()
    $attivo = $tpm.IsEnabled_InitialValue
    if ($spec -like '2.0*' -and $attivo) { Show 'TPM 2.0' 'OK' "Presente e attivo (spec $spec, produttore $($tpm.ManufacturerIdTxt))" }
    elseif ($spec -like '2.0*')          { Show 'TPM 2.0' 'WARN' 'Presente ma non attivo: abilitarlo dal BIOS/UEFI' }
    else                                 { Show 'TPM 2.0' 'KO' "Versione TPM $spec (serve 2.0)" }
}

# ---------- UEFI / Secure Boot ----------
try {
    $sb = Confirm-SecureBootUEFI -ErrorAction Stop
    Show 'Firmware' 'OK' 'UEFI'
    if ($sb) { Show 'Secure Boot' 'OK' 'Attivo' }
    else     { Show 'Secure Boot' 'WARN' 'Supportato ma disattivato (abilitarlo da UEFI)' }
} catch [System.PlatformNotSupportedException] {
    Show 'Firmware' 'KO' 'BIOS Legacy: serve UEFI (con disco MBR si può convertire con MBR2GPT)'
} catch {
    Show 'Firmware' 'WARN' 'Non determinabile (verifica con msinfo32, voce Modalità BIOS)'
}

# ---------- Riepilogo ----------
Write-Host ""
if ($ko -gt 0)        { Write-Host "RISULTATO: $ko requisito/i non soddisfatto/i." -ForegroundColor Red }
elseif ($warn -gt 0)  { Write-Host "RISULTATO: nessun blocco, ma $warn punto/i da verificare manualmente." -ForegroundColor Yellow }
else                  { Write-Host "RISULTATO: il PC sembra pronto per l'aggiornamento." -ForegroundColor Green }
Write-Host "Nota: il controllo CPU è euristico. Elenco ufficiale: https://learn.microsoft.com/windows-hardware/design/minimum/windows-processor-requirements" -ForegroundColor DarkGray
Write-Host ""
Read-Host "Premi Invio per chiudere"
