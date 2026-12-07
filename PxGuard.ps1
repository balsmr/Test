# PxGuard.ps1 - à lancer en SYSTEM.
# Met les mises à jour en pause si le pilote PxHlpa64.sys est plus ancien que 3.1.17.
param([switch]$Liberer)

# 1. Si PowerShell tourne en 32 bits sur un Windows 64 bits, on relance la version 64 bits
if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
    $extra = @()
    if ($Liberer) { $extra += '-Liberer' }
    & "$env:SystemRoot\Sysnative\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath @extra
    exit $LASTEXITCODE
}

$ErrorActionPreference = 'Stop'

# 2. Paramètres
$Seuil      = [version]'3.1.17.0'   # version minimale sans le problème
$JoursPause = 14                    # durée de la pause en jours
$Dir        = "$env:ProgramData\PxGuard"
$Log        = "$Dir\pxguard.log"
$Marq       = 'HKLM:\SOFTWARE\PxGuard'                                 # marqueur "pause posée par PxGuard"
$UX         = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'     # clés de pause Windows Update
$fmt        = 'yyyy-MM-ddTHH:mm:ssZ'

# Crée le dossier de log s'il n'existe pas
New-Item -ItemType Directory -Path $Dir -Force | Out-Null

# Écrit une ligne horodatée dans le log
function Ecrire($msg) {
    Add-Content -Path $Log -Encoding UTF8 -Value ("{0} | {1} | {2}" -f (Get-Date -Format 'dd-MM-yyyy HH:mm:ss'), $env:COMPUTERNAME, $msg)
}

# 3. Tout le traitement est dans un try : en cas d'erreur, on la journalise au lieu de la perdre
try {

    # Windows 11 uniquement (build 22000 et plus)
    if ([int](Get-CimInstance Win32_OperatingSystem).BuildNumber -lt 22000) {
        Ecrire 'Pas Windows 11, rien à faire'
        exit 0
    }

    # Lecture de la version du pilote
    $drv        = "$env:SystemRoot\System32\drivers\PxHlpa64.sys"
    $vulnerable = $false
    $version    = 'absent'
    if (Test-Path $drv) {
        $vi = (Get-Item $drv).VersionInfo
        $v  = [version]('{0}.{1}.{2}.{3}' -f $vi.FileMajorPart, $vi.FileMinorPart, $vi.FileBuildPart, $vi.FilePrivatePart)
        $version    = $v.ToString()
        $vulnerable = ($v -lt $Seuil)
    }

    # État de VBS (sécurité basée sur la virtualisation), '?' si la requête échoue
    $vbs = try {
        (Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction Stop).VirtualizationBasedSecurityStatus
    } catch { '?' }
    if ($null -eq $vbs) { $vbs = 'inconnu' }

    # Liste des correctifs connus déjà installés
    $kb = @(Get-HotFix -Id KB5127936,KB5127653,KB5132061 -ErrorAction SilentlyContinue | ForEach-Object HotFixID) -join ','
    if (-not $kb) { $kb = 'aucune' }

    # 4. Décision
    if ($vulnerable -and -not $Liberer) {
        # Pilote vulnérable : on pose (ou on renouvelle) la pause
        $debut = (Get-Date).ToUniversalTime()
        $fin   = $debut.AddDays($JoursPause)

        if (-not (Test-Path $UX)) { New-Item -Path $UX -Force | Out-Null }

        # Début de pause (mises à jour générales et qualité)
        foreach ($n in 'PauseUpdatesStartTime','PauseQualityUpdatesStartTime') {
            Set-ItemProperty -Path $UX -Name $n -Value $debut.ToString($fmt) -Type String
        }
        # Fin de pause
        foreach ($n in 'PauseUpdatesExpiryTime','PauseQualityUpdatesEndTime') {
            Set-ItemProperty -Path $UX -Name $n -Value $fin.ToString($fmt) -Type String
        }

        # Marqueur pour savoir plus tard que c'est PxGuard qui a posé la pause
        if (-not (Test-Path $Marq)) { New-Item -Path $Marq -Force | Out-Null }
        Set-ItemProperty -Path $Marq -Name Active -Value 1 -Type DWord

        $alerte = if ($kb -ne 'aucune') { ' | ALERTE: MAJ déjà installée' } else { '' }
        Ecrire "PAUSE posée jusqu'au $($fin.ToString('dd-MM-yyyy')) | pilote=$version | VBS=$vbs | KB=$kb$alerte"
    }
    elseif ((Test-Path $Marq) -or $Liberer) {
        # Pilote corrigé (ou -Liberer demandé) : on lève la pause posée par PxGuard
        foreach ($n in 'PauseUpdatesStartTime','PauseUpdatesExpiryTime','PauseQualityUpdatesStartTime','PauseQualityUpdatesEndTime') {
            Remove-ItemProperty -Path $UX -Name $n -ErrorAction SilentlyContinue
        }
        Remove-Item -Path $Marq -Recurse -Force -ErrorAction SilentlyContinue
        Ecrire "PAUSE levée | pilote=$version | VBS=$vbs"
    }
    else {
        Ecrire "OK, rien à faire | pilote=$version | VBS=$vbs"
    }
}
catch {
    # Erreur inattendue : on la journalise puis on sort en code d'erreur
    Ecrire "ERREUR: $($_.Exception.Message)"
    exit 1
}
