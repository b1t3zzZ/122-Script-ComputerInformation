<#
.NOTES
    *****************************************************************************
    ETML
    Nom du script : PScript_Tsybulevskyi-Maltsev.ps1 
    Auteur        : Tsybulevskyi Maksym, Maltsev Petro
    Date          : 09.03.2026
    *****************************************************************************
.SYNOPSIS
    Le script affiche les caractéristiques de la machine locale ou distante.
.DESCRIPTION
    Le script permet de collecter des informations système et de les enregistrer
    dans un fichier log au format "ligne" sans écraser les données précédentes.
#>

param(
    [Parameter(Mandatory = $false, ValueFromPipeline = $true)]
    [string]$adresseIP
)

###################################################################################################################
# Définition des constantes

Set-Variable -Name ONE -Value 1 -Option Constant
Set-Variable -Name TWO -Value 2 -Option Constant

###################################################################################################################
# Configuration UTF-8

chcp 65001 > $null
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$PSDefaultParameterValues['Out-File:Encoding'] = 'utf8'

###################################################################################################################
# Définition du fichier log

$logPath = "$PSScriptRoot\sysloginfo.log"

###################################################################################################################
# Fonction de collecte des informations système

function Get-SystemInfo {

    $datePC = Get-Date -Format "yyyy-MM-dd HH:mm"
    $namePC = (Get-ComputerInfo).CsName
    $ipLocal = ((Get-NetIPConfiguration).IPv4Address).IPAddress
    $versionOS = (Get-ComputerInfo -Property "*version").OsVersion
    $buildOS = (Get-ComputerInfo).OsBuildNumber

    $disk = Get-Volume -DriveLetter C
    $diskUsed = [Math]::Round(($disk.Size - $disk.SizeRemaining) / 1GB, 1)
    $diskTotal = [Math]::Round($disk.Size / 1GB, 1)

    $os = Get-CimInstance Win32_OperatingSystem
    $ramUsed = [Math]::Round(($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / 1MB, 2)
    $ramTotal = [Math]::Round($os.TotalVisibleMemorySize / 1MB, 2)

    $keys = @(
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )

    $programs = Get-ItemProperty -Path $keys -ErrorAction SilentlyContinue |
                Where-Object { $_.DisplayName } |
                Select-Object -ExpandProperty DisplayName |
                Sort-Object -Unique

    $processor = (Get-CimInstance Win32_Processor).Name

    [PSCustomObject]@{
        DatePC   = $datePC
        NamePC   = $namePC
        IpLocal  = $ipLocal
        Version  = $versionOS
        Build    = $buildOS
        DiskUsed = $diskUsed
        DiskTot  = $diskTotal
        RamUsed  = $ramUsed
        RamTot   = $ramTotal
        Programs = ($programs -join ', ')
        CPU      = $processor
    }
}

###################################################################################################################
# Menu principal

do {
    Write-Host "Qu'est ce que vous voulez afficher (Machine Locale ou Machine Distante)`n"
    Write-Host "Entrez 1 - Pour une machine locale"
    Write-Host "Entrez 2 - Pour une machine distante"

    [int]$reponse = Read-Host "Votre réponse est"

    if (($reponse -ne $ONE) -and ($reponse -ne $TWO)) {
        Write-Error "Choix invalide. Veuillez réessayer.`n"
    }
    else {
        Write-Host "`nSuccès!`n"
    }

} while (($reponse -ne $ONE) -and ($reponse -ne $TWO))

###################################################################################################################
# MACHINE LOCALE

if ($reponse -eq $ONE) {

    $resultat = Get-SystemInfo
    $ipCible = $resultat.IpLocal
    $dateNow = Get-Date -Format "yyyy-MM-dd HH:mm"

    $line1 = "$dateNow - $($resultat.NamePC)/$ipCible - Infos système: $($resultat.Version) Build $($resultat.Build) - Utilisation de l'éspace disque C: $($resultat.DiskUsed) GB / $($resultat.DiskTot) GB - RAM: $($resultat.RamUsed) / $($resultat.RamTot) GB"
    $line2 = "$dateNow - $($resultat.NamePC)/$ipCible - Programmes installés: $($resultat.Programs)"
    $line3 = "$dateNow - $($resultat.NamePC)/$ipCible - Info spécifique: $($resultat.CPU)"

    Add-Content -Path $logPath -Value $line1
    Add-Content -Path $logPath -Value $line2
    Add-Content -Path $logPath -Value $line3

    Write-Host "Consultez le fichier sysloginfo.log pour voir les résultats."
}

###################################################################################################################
# MACHINE DISTANTE

else {

    Write-Host "Vous avez choisi une Machine Distante"

    do {
        $ipDistante = Read-Host "Veuillez entrer l'adresse IP de la machine"
        $verifIp = Test-Connection -ComputerName $ipDistante -Count 1 -Quiet

        if ($verifIp) {

            $cred = Get-Credential
            $sess = New-PSSession -ComputerName $ipDistante -Credential $cred -ErrorAction Stop

            $resultat = Invoke-Command -Session $sess -ScriptBlock ${function:Get-SystemInfo}

            Remove-PSSession $sess

            $ipCible = $ipDistante
            $dateNow = Get-Date -Format "yyyy-MM-dd HH:mm"

            $line1 = "$dateNow - $($resultat.NamePC)/$ipCible - Infos système: $($resultat.Version) Build $($resultat.Build) - Utilisation de l'éspace disque C: $($resultat.DiskUsed) GB / $($resultat.DiskTot) GB - RAM: $($resultat.RamUsed) / $($resultat.RamTot) GB"
            $line2 = "$dateNow - $($resultat.NamePC)/$ipCible - Programmes installés: $($resultat.Programs)"
            $line3 = "$dateNow - $($resultat.NamePC)/$ipCible - Info spécifique: $($resultat.CPU)"

            Add-Content -Path $logPath -Value $line1
            Add-Content -Path $logPath -Value $line2
            Add-Content -Path $logPath -Value $line3

            Write-Host "Consultez le fichier sysloginfo.log pour voir les résultats."
        }
        else {
            Write-Error "Adresse IP invalide ou machine inaccessible.`n"
        }

    } while (-not $verifIp)
}