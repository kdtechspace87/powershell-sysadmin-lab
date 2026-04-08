#Requires -Module ActiveDirectory
param(
    [Parameter(Mandatory)][string]$SamAccountName,
    [Parameter(Mandatory)][string]$DisabledOU,
    [Parameter(Mandatory)][string]$Reason
)

function Write-Log {
    param([string]$M, [string]$L = "INFO")
    $c = switch ($L) { "SUCCESS" { "Green" } "WARN" { "Yellow" } "ERROR" { "Red" } default { "Cyan" } }
    Write-Host "[$L] $M" -ForegroundColor $c
}

try {
    $user = Get-ADUser -Identity $SamAccountName -Properties MemberOf, DisplayName, Department, Title, DistinguishedName -ErrorAction Stop
} catch {
    Write-Log "User not found: $SamAccountName" "ERROR"
    exit 1
}

Write-Host ""
Write-Host "================================================" -ForegroundColor Red
Write-Host "  KD TECH SERVICES - USER OFFBOARDING" -ForegroundColor Red
Write-Host "  Terminating: $($user.DisplayName) ($SamAccountName)" -ForegroundColor White
Write-Host "  Reason: $Reason" -ForegroundColor White
Write-Host "================================================" -ForegroundColor Red
Write-Host ""

$audit = [System.Collections.Generic.List[object]]::new()
$ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"

# Step 1 - Disable
Write-Host "  [Step 1/5] Disabling account..." -ForegroundColor Yellow
try {
    Disable-ADAccount -Identity $SamAccountName -ErrorAction Stop
    Write-Log "Account disabled: $SamAccountName" "SUCCESS"
    $audit.Add([PSCustomObject]@{ Step="1-Disable"; Action="Account disabled"; Status="SUCCESS"; Timestamp=$ts })
} catch {
    Write-Log "Failed to disable: $_" "ERROR"
    $audit.Add([PSCustomObject]@{ Step="1-Disable"; Action="Disable failed"; Status="FAILED"; Timestamp=$ts })
}

# Step 2 - Reset password
Write-Host ""
Write-Host "  [Step 2/5] Resetting password..." -ForegroundColor Yellow
try {
    $chars = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789!@#$%^&*".ToCharArray()
    $newPwd = (($chars | Get-Random -Count 14) -join '') + "1!"
    Set-ADAccountPassword -Identity $SamAccountName -Reset -NewPassword (ConvertTo-SecureString $newPwd -AsPlainText -Force) -ErrorAction Stop
    Write-Log "Password reset to random value" "SUCCESS"
    $audit.Add([PSCustomObject]@{ Step="2-Password"; Action="Password reset"; Status="SUCCESS"; Timestamp=$ts })
} catch {
    Write-Log "Failed to reset password: $_" "ERROR"
    $audit.Add([PSCustomObject]@{ Step="2-Password"; Action="Password reset failed"; Status="FAILED"; Timestamp=$ts })
}

# Step 3 - Remove groups
Write-Host ""
Write-Host "  [Step 3/5] Removing from all groups..." -ForegroundColor Yellow
$removed = @()
$groups = Get-ADPrincipalGroupMembership -Identity $SamAccountName | Where-Object { $_.Name -ne "Domain Users" }
foreach ($g in $groups) {
    try {
        Remove-ADGroupMember -Identity $g.Name -Members $SamAccountName -Confirm:$false -ErrorAction Stop
        Write-Log "Removed from: $($g.Name)" "SUCCESS"
        $removed += $g.Name
    } catch {
        Write-Log "Could not remove from $($g.Name): $_" "WARN"
    }
}
$audit.Add([PSCustomObject]@{ Step="3-Groups"; Action="Removed from: $($removed -join ', ')"; Status="SUCCESS"; Timestamp=$ts })

# Step 4 - Update description
Write-Host ""
Write-Host "  [Step 4/5] Updating description..." -ForegroundColor Yellow
try {
    $desc = "DISABLED: $Reason - $(Get-Date -Format 'yyyy-MM-dd') - by $env:USERNAME"
    Set-ADUser -Identity $SamAccountName -Description $desc -ErrorAction Stop
    Write-Log "Description updated" "SUCCESS"
    $audit.Add([PSCustomObject]@{ Step="4-Description"; Action=$desc; Status="SUCCESS"; Timestamp=$ts })
} catch {
    Write-Log "Failed to update description: $_" "WARN"
}

# Step 5 - Move to Disabled OU
Write-Host ""
Write-Host "  [Step 5/5] Moving to Disabled OU..." -ForegroundColor Yellow
try {
    Move-ADObject -Identity $user.DistinguishedName -TargetPath $DisabledOU -ErrorAction Stop
    Write-Log "Moved to: $DisabledOU" "SUCCESS"
    $audit.Add([PSCustomObject]@{ Step="5-Move"; Action="Moved to Disabled OU"; Status="SUCCESS"; Timestamp=$ts })
} catch {
    Write-Log "Failed to move account: $_" "ERROR"
    $audit.Add([PSCustomObject]@{ Step="5-Move"; Action="Move failed"; Status="FAILED"; Timestamp=$ts })
}

# Save audit log
$auditPath = "C:\PSLab\Reports\OffboardAudit_${SamAccountName}_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv"
$audit | Export-Csv $auditPath -NoTypeInformation
Write-Log "Audit log saved: $auditPath" "SUCCESS"

Write-Host ""
Write-Host "================================================" -ForegroundColor Red
Write-Host "  OFFBOARDING COMPLETE" -ForegroundColor Red
Write-Host "  User   : $($user.DisplayName) ($SamAccountName)" -ForegroundColor White
Write-Host "  Reason : $Reason" -ForegroundColor White
Write-Host "  Groups : $($removed -join ', ')" -ForegroundColor White
Write-Host "  Audit  : $auditPath" -ForegroundColor White
Write-Host "================================================" -ForegroundColor Red
Write-Host ""
Write-Host "  MANUAL NEXT STEPS:" -ForegroundColor Yellow
Write-Host "  [ ] Disable M365 account" -ForegroundColor Gray
Write-Host "  [ ] Set mailbox forwarding" -ForegroundColor Gray
Write-Host "  [ ] Revoke MFA" -ForegroundColor Gray
Write-Host "  [ ] Recover equipment" -ForegroundColor Gray
Write-Host "  [ ] Document in IT Glue" -ForegroundColor Gray
Write-Host ""
