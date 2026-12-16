#Requires -RunAsAdministrator
<#
  Configuration de PC-WIN pour le TP SMARTTECH (a lancer dans PowerShell en administrateur) :
    - SMBv1 desactive
    - groupe local Direction-SMARTTECH et utilisateur dgwin (mot de passe demande, jamais stocke)
    - dossier C:\Partages\Direction : droits NTFS et partage "Direction" chiffre
    - pare-feu : SMB autorise uniquement depuis le reseau hote uniquement 192.168.56.0/24
    - resolution des noms glsi.lan par le DNS de srv (regle NRPT ciblee)
  Relancable : chaque element est cree seulement s'il n'existe pas.
  Annulation : .\restore-pcwin.ps1
#>
$ErrorActionPreference = 'Stop'
$Groupe   = 'Direction-SMARTTECH'
$Util     = 'dgwin'
$Dossier  = 'C:\Partages\Direction'
$Partage  = 'Direction'
$Reseau   = '192.168.56.0/24'
$DnsSrv   = '192.168.56.10'
$Marque   = 'SMARTTECH'
# Noms des comptes integres, quelle que soit la langue de Windows
$Admins = (New-Object Security.Principal.SecurityIdentifier 'S-1-5-32-544').Translate([Security.Principal.NTAccount]).Value
$System = (New-Object Security.Principal.SecurityIdentifier 'S-1-5-18').Translate([Security.Principal.NTAccount]).Value

Write-Host "== 1. SMBv1 desactive ==" -ForegroundColor Cyan
Set-SmbServerConfiguration -EnableSMB1Protocol $false -Force
if ((Get-WindowsOptionalFeature -Online -FeatureName SMB1Protocol).State -ne 'Disabled') {
    Disable-WindowsOptionalFeature -Online -FeatureName SMB1Protocol -NoRestart | Out-Null
}
Get-SmbServerConfiguration | Select-Object EnableSMB1Protocol, EnableSMB2Protocol, EncryptData

Write-Host "== 2. Groupe et utilisateur ==" -ForegroundColor Cyan
if (-not (Get-LocalGroup -Name $Groupe -ErrorAction SilentlyContinue)) {
    New-LocalGroup -Name $Groupe -Description 'Direction de SMARTTECH (partage Direction)' | Out-Null
    "  groupe $Groupe cree"
} else { "  groupe $Groupe deja present" }
if (-not (Get-LocalUser -Name $Util -ErrorAction SilentlyContinue)) {
    $mdp = Read-Host "Mot de passe pour $Util" -AsSecureString
    New-LocalUser -Name $Util -Password $mdp -Description 'Compte SMARTTECH pour le partage Direction' -PasswordNeverExpires | Out-Null
    "  utilisateur $Util cree"
} else { "  utilisateur $Util deja present" }
if (-not (Get-LocalGroupMember -Group $Groupe | Where-Object { $_.Name -like "*\$Util" })) {
    Add-LocalGroupMember -Group $Groupe -Member $Util
}
Get-LocalGroupMember -Group $Groupe | Format-Table Name, PrincipalSource -AutoSize

Write-Host "== 3. Dossier et droits NTFS ==" -ForegroundColor Cyan
New-Item -ItemType Directory -Path $Dossier -Force | Out-Null
# Heritage coupe, puis seuls Administrateurs, SYSTEM (controle total) et le groupe (modification)
icacls $Dossier /inheritance:r /grant:r "${Admins}:(OI)(CI)F" "${System}:(OI)(CI)F" "${Groupe}:(OI)(CI)M" | Out-Null
icacls $Dossier

Write-Host "== 4. Partage SMB chiffre ==" -ForegroundColor Cyan
if (-not (Get-SmbShare -Name $Partage -ErrorAction SilentlyContinue)) {
    New-SmbShare -Name $Partage -Path $Dossier -ChangeAccess $Groupe -FullAccess $Admins `
        -EncryptData $true -FolderEnumerationMode AccessBased -Description 'Direction SMARTTECH' | Out-Null
    "  partage $Partage cree"
} else {
    Set-SmbShare -Name $Partage -EncryptData $true -Force
    "  partage $Partage deja present (chiffrement verifie)"
}
Get-SmbShare -Name $Partage | Format-List Name, Path, EncryptData, FolderEnumerationMode
Get-SmbShareAccess -Name $Partage | Format-Table AccountName, AccessControlType, AccessRight -AutoSize

Write-Host "== 5. Pare-feu : SMB depuis $Reseau uniquement ==" -ForegroundColor Cyan
if (-not (Get-NetFirewallRule -DisplayName "$Marque SMB hote-uniquement" -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -DisplayName "$Marque SMB hote-uniquement" -Direction Inbound -Protocol TCP `
        -LocalPort 445 -RemoteAddress $Reseau -Action Allow -Profile Any | Out-Null
}
Get-NetFirewallRule -DisplayName "$Marque SMB hote-uniquement" | Format-Table DisplayName, Enabled, Direction, Action -AutoSize

Write-Host "== 6. Resolution des noms glsi.lan (NRPT) ==" -ForegroundColor Cyan
foreach ($ns in '.glsi.lan', '56.168.192.in-addr.arpa') {
    if (-not (Get-DnsClientNrptRule | Where-Object { $_.Namespace -contains $ns })) {
        Add-DnsClientNrptRule -Namespace $ns -NameServers $DnsSrv -Comment $Marque | Out-Null
    }
}
Clear-DnsClientCache
Get-DnsClientNrptRule | Where-Object Comment -eq $Marque | Format-Table Namespace, NameServers -AutoSize
Resolve-DnsName srv.glsi.lan -Type A | Format-Table Name, IPAddress -AutoSize

Write-Host "Configuration de PC-WIN terminee." -ForegroundColor Green
