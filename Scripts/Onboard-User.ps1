#Requires -Module ActiveDirectory
param(
    [Parameter(Mandatory)][string]$FirstName,
    [Parameter(Mandatory)][string]$LastName,
    [Parameter(Mandatory)][string]$Department,
    [Parameter(Mandatory)][string]$JobTitle,
    [Parameter(Mandatory)][string]$Manager,
    [Parameter(Mandatory)][string]$Domain,
    [Parameter(Mandatory)][string]$OU,
    [Parameter(Mandatory)][string]$Groups,
    [Parameter(Mandatory)][string]$HomeFolderBase
)

function New-RandomPassword {
    $upper   = "ABCDEFGHJKLMNPQRSTUVWXYZ".ToCharArray()
    $lower   = "abcdefghijkmnpqrstuvwxyz".ToCharArray()
    $numbers = "23456789".ToCharArray()
    $special = "!@#$%^&*".ToCharArray()
    $p = ($upper | Get-Random -Count 2) + ($lower | Get-Random -Count 6) + ($numbers | Get-Random -Count 2) + ($special | Get-Random -Count 2)
    return ($p | Sort-Object { Get-Random }) -join ''
}

function Write-Log {
    param([string]$M, [string]$L = "INFO")
    $c = switch ($L) { "SUCCESS" { "Green" } "WARN" { "Yellow" } "ERROR" { "Red" } default { "Cyan" } }
    Write-Host "[$L] $M" -ForegroundColor $c
}

Write-Host ""
Write-Host "================================================" -ForegroundColor Cyan
Write-Host "  KD TECH SERVICES - USER ONBOARDING" -ForegroundColor Cyan
Write-Host "  New Hire: $FirstName $LastName" -ForegroundColor White
Write-Host "  Department: $Department" -ForegroundColor White
Write-Host "================================================" -ForegroundColor Cyan
Write-Host ""

# Generate username
$sam = ($FirstName.Substring(0,1) + $LastName).ToLower() -replace '[^a-z0-9]',''
if ($sam.Length -gt 20) { $sam = $sam.Substring(0,20) }
$i = 1; $orig = $sam
while (Get-ADUser -Filter "SamAccountName -eq '$sam'" -ErrorAction SilentlyContinue) { $sam = "$orig$i"; $i++ }
$upn = "$sam@$Domain"
$pwd = New-RandomPassword
$securePwd = ConvertTo-SecureString $pwd -AsPlainText -Force

Write-Log "Username: $sam"
Write-Log "UPN: $upn"

# Step 1 - Create AD account
Write-Host ""
Write-Host "  [Step 1/4] Creating AD account..." -ForegroundColor Yellow
try {
    $mgr = (Get-ADUser -Identity $Manager).DistinguishedName
    New-ADUser `
        -GivenName $FirstName `
        -Surname $LastName `
        -Name "$FirstName $LastName" `
        -DisplayName "$FirstName $LastName" `
        -SamAccountName $sam `
        -UserPrincipalName $upn `
        -Department $Department `
        -Title $JobTitle `
        -Manager $mgr `
        -AccountPassword $securePwd `
        -Enabled $true `
        -ChangePasswordAtLogon $true `
        -Path $OU `
        -ErrorAction Stop
    Write-Log "AD account created: $sam" "SUCCESS"
} catch {
    Write-Log "Failed to create account: $_" "ERROR"
    exit 1
}

# Step 2 - Add to groups
Write-Host ""
Write-Host "  [Step 2/4] Assigning groups..." -ForegroundColor Yellow
$groupList = $Groups -split "," | ForEach-Object { $_.Trim() }
$added = @()
foreach ($g in $groupList) {
    try {
        Add-ADGroupMember -Identity $g -Members $sam -ErrorAction Stop
        Write-Log "Added to: $g" "SUCCESS"
        $added += $g
    } catch {
        Write-Log "Could not add to $g : $_" "WARN"
    }
}

# Step 3 - Create home folder
Write-Host ""
Write-Host "  [Step 3/4] Creating home folder..." -ForegroundColor Yellow
$homePath = Join-Path $HomeFolderBase $sam
try {
    New-Item -ItemType Directory -Path $homePath -Force | Out-Null
    $acl = Get-Acl $homePath
    $domainNB = (Get-ADDomain).NetBIOSName
    $rule = New-Object System.Security.AccessControl.FileSystemAccessRule(
        "$domainNB\$sam", "FullControl", "ContainerInherit,ObjectInherit", "None", "Allow"
    )
    $acl.SetAccessRule($rule)
    Set-Acl -Path $homePath -AclObject $acl
    Set-ADUser -Identity $sam -HomeDirectory $homePath -HomeDrive "H:" -ErrorAction SilentlyContinue
    Write-Log "Home folder created: $homePath" "SUCCESS"
} catch {
    Write-Log "Home folder issue: $_" "WARN"
}

# Step 4 - Credential report
Write-Host ""
Write-Host "  [Step 4/4] Generating credential report..." -ForegroundColor Yellow
$rPath = "C:\PSLab\Reports\OnboardReport_${sam}_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv"
[PSCustomObject]@{
    FullName       = "$FirstName $LastName"
    SamAccountName = $sam
    UPN            = $upn
    Department     = $Department
    Title          = $JobTitle
    TempPassword   = $pwd
    Groups         = ($added -join ", ")
    HomeFolder     = $homePath
    CreatedOn      = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
    CreatedBy      = $env:USERNAME
} | Export-Csv $rPath -NoTypeInformation
Write-Log "Report saved: $rPath" "SUCCESS"

Write-Host ""
Write-Host "================================================" -ForegroundColor Green
Write-Host "  ONBOARDING COMPLETE" -ForegroundColor Green
Write-Host "  User   : $sam ($upn)" -ForegroundColor White
Write-Host "  Groups : $($added -join ', ')" -ForegroundColor White
Write-Host "  Home   : $homePath" -ForegroundColor White
Write-Host "  Report : $rPath" -ForegroundColor White
Write-Host "================================================" -ForegroundColor Green
Write-Host ""
Write-Host "  Deliver temp password via secure channel only" -ForegroundColor Yellow
Write-Host ""
