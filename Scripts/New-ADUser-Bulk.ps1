#Requires -Module ActiveDirectory
param(
    [Parameter(Mandatory)][string]$CSVPath,
    [Parameter(Mandatory)][string]$Domain
)

function New-RandomPassword {
    $chars = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789!@#$%".ToCharArray()
    return (($chars | Get-Random -Count 12) -join '') + "1!"
}

function Get-Sam {
    param([string]$First, [string]$Last)
    $sam = ($First.Substring(0,1) + $Last).ToLower() -replace '[^a-z0-9]',''
    if ($sam.Length -gt 20) { $sam = $sam.Substring(0,20) }
    $i = 1
    $orig = $sam
    while (Get-ADUser -Filter "SamAccountName -eq '$sam'" -ErrorAction SilentlyContinue) {
        $sam = "$orig$i"
        $i++
    }
    return $sam
}

function Write-Log {
    param([string]$M, [string]$L = "INFO")
    $c = switch ($L) { "SUCCESS" { "Green" } "WARN" { "Yellow" } "ERROR" { "Red" } default { "Cyan" } }
    Write-Host "[$L] $M" -ForegroundColor $c
}

if (-not (Test-Path $CSVPath)) {
    Write-Log "CSV not found: $CSVPath" "ERROR"
    exit 1
}

$users   = Import-Csv $CSVPath
$report  = [System.Collections.Generic.List[object]]::new()
$created = 0
$skipped = 0
$failed  = 0

Write-Host "`n======================================" -ForegroundColor Cyan
Write-Host "  KD Tech - Bulk AD User Creation" -ForegroundColor Cyan
Write-Host "  Domain: $Domain" -ForegroundColor Cyan
Write-Host "======================================`n" -ForegroundColor Cyan

foreach ($u in $users) {
    $sam = Get-Sam -First $u.FirstName -Last $u.LastName

    if (Get-ADUser -Filter "SamAccountName -eq '$sam'" -ErrorAction SilentlyContinue) {
        Write-Log "Skipping existing user: $sam" "WARN"
        $skipped++
        continue
    }

    $pwd = New-RandomPassword
    $upn = "$sam@$Domain"

    try {
        New-ADUser `
            -GivenName            $u.FirstName `
            -Surname              $u.LastName `
            -Name                 "$($u.FirstName) $($u.LastName)" `
            -DisplayName          "$($u.FirstName) $($u.LastName)" `
            -SamAccountName       $sam `
            -UserPrincipalName    $upn `
            -Department           $u.Department `
            -Title                $u.JobTitle `
            -AccountPassword      (ConvertTo-SecureString $pwd -AsPlainText -Force) `
            -Enabled              $true `
            -ChangePasswordAtLogon $true `
            -Path                 $u.OU `
            -ErrorAction Stop

        Write-Log "Created: $sam ($upn)" "SUCCESS"
        $created++

        $report.Add([PSCustomObject]@{
            FullName  = "$($u.FirstName) $($u.LastName)"
            SAM       = $sam
            UPN       = $upn
            Dept      = $u.Department
            Title     = $u.JobTitle
            TempPwd   = $pwd
            Created   = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
        })

    } catch {
        Write-Log "Failed $($u.FirstName) $($u.LastName): $_" "ERROR"
        $failed++
    }
}

$rPath = "C:\PSLab\Reports\BulkUserReport_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv"
$report | Export-Csv $rPath -NoTypeInformation

Write-Host "`n======================================" -ForegroundColor Cyan
Write-Host "  Created : $created" -ForegroundColor Green
Write-Host "  Skipped : $skipped" -ForegroundColor Yellow
Write-Host "  Failed  : $failed" -ForegroundColor Red
Write-Host "  Report  : $rPath" -ForegroundColor Cyan
Write-Host "======================================`n" -ForegroundColor Cyan
