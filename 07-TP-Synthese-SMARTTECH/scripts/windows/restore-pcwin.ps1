#Requires -RunAsAdministrator
<#
  Remise en etat de PC-WIN apres le TP SMARTTECH : supprime le partage, la regle de
  pare-feu, les regles NRPT, l'utilisateur, le groupe et le dossier crees par setup-pcwin.ps1.
  SMBv1 reste desactive (etat recommande).
#>
$Groupe  = 'Direction-SMARTTECH'
$Util    = 'dgwin'
$Dossier = 'C:\Partages\Direction'
$Partage = 'Direction'
$Marque  = 'SMARTTECH'

if (Get-SmbShare -Name $Partage -ErrorAction SilentlyContinue) { Remove-SmbShare -Name $Partage -Force; "partage $Partage supprime" }
Get-NetFirewallRule -DisplayName "$Marque*" -ErrorAction SilentlyContinue | Remove-NetFirewallRule
"regles de pare-feu $Marque supprimees"
Get-DnsClientNrptRule | Where-Object Comment -eq $Marque | ForEach-Object { Remove-DnsClientNrptRule -Name $_.Name -Force }
Clear-DnsClientCache
"regles NRPT supprimees"
if (Get-LocalUser -Name $Util -ErrorAction SilentlyContinue) { Remove-LocalUser -Name $Util; "utilisateur $Util supprime" }
if (Get-LocalGroup -Name $Groupe -ErrorAction SilentlyContinue) { Remove-LocalGroup -Name $Groupe; "groupe $Groupe supprime" }
if (Test-Path $Dossier) { Remove-Item $Dossier -Recurse -Force; "dossier $Dossier supprime" }
if ((Test-Path 'C:\Partages') -and -not (Get-ChildItem 'C:\Partages')) { Remove-Item 'C:\Partages' }

"--- Verification ---"
Get-SmbShare | Where-Object Name -eq $Partage
Get-DnsClientNrptRule | Where-Object Comment -eq $Marque
Get-LocalUser | Where-Object Name -eq $Util
Get-SmbServerConfiguration | Select-Object EnableSMB1Protocol
Write-Host "PC-WIN remis en etat." -ForegroundColor Green
