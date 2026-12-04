####list func####

$DesktopPath = [Environment]::GetFolderPath("Desktop")
function menu{
   do
    {
    $choicemenu = Read-Host "
    Quelle action à effectuer ? (Exit ou ctrl+c pour quitter)

    1) - Scan système
    2) - Redémarrer le spouleur d'impression
    3) - Information/Rapport sur le poste
    4) - Resynchroniser heure
    5) - Réinstall Microsoft to PDF
    6) - Activer suivi des perf disques
    
    q) - Quitter
    "
    }until ($choicemenu -in "1", "2", "3", "4","5","q")
    return $choicemenu
}
#### Pas en place, a voir
function finish{
do 
    {
    $end = Read-Host "
    Tu as fini ? (O/N)
    "
    }until ($end -in "o", "n")

if ($end -eq "n")
    {menu}
elseif ($end -eq "o")
    {Write-Host "Finito pipo"
    Start-sleep -Seconds 2
    Exit}
}
function info{
    do
    {
        $choiceinfo = Read-Host "
        Quelle info ?

        a) Rapport de batterie
        b) Obtenir numéro de série

        q) Quitter
        "
        if ($choiceinfo -eq "a")
        {
        Start-Process cmd -Verb runAs -WorkingDirectory "$env:USERPROFILE" -ArgumentList '/c powercfg /batteryreport && "%userprofile%\battery-report.html"'
        }
        elseif ($choiceinfo -eq "b")
        {
        Get-WmiObject -Class Win32_BIOS | Select-Object -Property SerialNumber
        }
        elseif ($choiceinfo -eq "q")
        {
        menu
        }
    }
    until ($choiceinfo -in "q")
    return $choiceinfo

}

#################################################################
#######################DEBUT DU SCRIPT###########################
#################################################################

    Do{
        $menu = menu
        Switch ($menu)
        {
        1 {Write-Log -Message "Traitement en cours..." -Level INFO
           $Choice2 = Read-host "
           a) sfc /scannow
           b) DISM /Online /Cleanup-image /Checkhealth
           c) DISM /Online /Cleanup-image /Scanhealth
           d) DISM /Online /Cleanup-image /Restorehealth
        "
            if ($Choice2 -eq "a")
                {Start-Process cmd.exe -Verb RunAs -Argumentlist "/c sfc /scannow"
                }
            elseif ($Choice2 -eq "b")
                {Start-Process cmd.exe -Verb RunAs -Argumentlist "/c DISM /Online /Cleanup-image /Checkhealth"
                }
            elseif ($Choice2 -eq "c")
                {Start-Process cmd.exe -Verb RunAs -Argumentlist "/c DISM /Online /Cleanup-image /Scanhealth"
                }
            elseif ($Choice2 -eq "d")
                {Start-Process cmd.exe -Verb RunAs -Argumentlist "/c DISM /Online /Cleanup-image /Restorehealth"
                }}
        2 {Write-Log -Message "Traitement en cours..." -Level INFO
          Start-Process cmd.exe -Verb RunAs -Argumentlist "/c net stop spooler && net start spooler"}
        3 {Write-Log -Message "Traitement en cours..." -Level INFO
            info
          }
        4 {
        #### resync hour
        w32tm /config /manualpeerlist:"0.fr.pool.ntp.org 1.fr.pool.ntp.org 
        2.fr.pool.ntp.org" /syncfromflags:manual
        Restart-Service w32time
        w32tm /resync
        }
        5 {
        #### optionalfeatures
        Disable-WindowsOptionalFeature -online -FeatureName Printing-PrintToPDFServices-Features
        Enable-WindowsOptionalFeature -online -FeatureName Printing-PrintToPDFServices-Features

        }

        6 {
        ####

        diskperf -Y
        lodctr /r

        }
        }
    }
    until($menu -eq "q")

 #   Write-Log -Message "Sortie du script en cours..." -Level INFO



#### à rajouter

<#
    $typeevent = Read-host "Quel type d'évènement ?"
    $date = Read-host "Quelle date limite ?"
    Get-WinEvent -LogName $typeevent | Where-Object { $_.LevelDisplayName -eq 'Erreur' -and 'Critique' -and $_.TimeCreated -gt '$date'}
#>