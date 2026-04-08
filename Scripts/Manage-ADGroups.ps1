#Requires -Module ActiveDirectory
param(
    [Parameter(Mandatory)][string]$Mode,
    [Parameter(Mandatory)][string]$GroupName,
    [string]$OU = "",
    [string]$Description = "",
    [string]$Members = ""
)

function Write-Log {
    param([string]$M, [string]$L = "INFO")
    $c = switch ($L) { "SUCCESS" { "Green" } "WARN" { "Yellow" } "ERROR" { "Red" } default { "Cyan" } }
    Write-Host "[$(Get-Date -Format 'HH:mm:ss')][$L] $M" -ForegroundColor $c
}

switch ($Mode) {

    "Create" {
        if (-not $OU) { Write-Log "OU required for Create mode" "ERROR"; exit 1 }
        if (Get-ADGroup -Filter "Name -eq '$GroupName'" -ErrorAction SilentlyContinue) {
            Write-Log "Group already exists: $GroupName" "WARN"
        } else {
            try {
                New-ADGroup -Name $GroupName -GroupScope Global -GroupCategory Security -Path $OU -Description $Description -ErrorAction Stop
                Write-Log "Group created: $GroupName in $OU" "SUCCESS"
            } catch {
                Write-Log "Failed to create group: $_" "ERROR"
            }
        }
    }

    "Add" {
        if (-not $Members) { Write-Log "Members required for Add mode" "ERROR"; exit 1 }
        $list = $Members -split "," | ForEach-Object { $_.Trim() }
        foreach ($m in $list) {
            try {
                $existing = Get-ADGroupMember -Identity $GroupName -ErrorAction Stop | Where-Object { $_.SamAccountName -eq $m }
                if ($existing) {
                    Write-Log "$m already in $GroupName" "WARN"
                } else {
                    Add-ADGroupMember -Identity $GroupName -Members $m -ErrorAction Stop
                    Write-Log "Added to ${GroupName}: $m" "SUCCESS"
                }
            } catch {
                Write-Log "Failed to add ${m}: $_" "ERROR"
            }
        }
    }

    "Remove" {
        if (-not $Members) { Write-Log "Members required for Remove mode" "ERROR"; exit 1 }
        $list = $Members -split "," | ForEach-Object { $_.Trim() }
        foreach ($m in $list) {
            try {
                Remove-ADGroupMember -Identity $GroupName -Members $m -Confirm:$false -ErrorAction Stop
                Write-Log "Removed from ${GroupName}: $m" "SUCCESS"
            } catch {
                Write-Log "Failed to remove ${m}: $_" "ERROR"
            }
        }
    }

    "Report" {
        try {
            $members = Get-ADGroupMember -Identity $GroupName -ErrorAction Stop
            $report = foreach ($m in $members) {
                $u = Get-ADUser -Identity $m.SamAccountName -Properties Department, Title, Enabled -ErrorAction SilentlyContinue
                if ($u) {
                    [PSCustomObject]@{
                        Name           = $u.Name
                        SamAccountName = $u.SamAccountName
                        Department     = $u.Department
                        Title          = $u.Title
                        Enabled        = $u.Enabled
                    }
                }
            }
            Write-Host "`n[ Group Membership Report: $GroupName ]" -ForegroundColor Cyan
            $report | Format-Table -AutoSize
            $rPath = "C:\PSLab\Reports\GroupReport_${GroupName}_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv"
            $report | Export-Csv $rPath -NoTypeInformation
            Write-Log "Report saved: $rPath" "SUCCESS"
        } catch {
            Write-Log "Failed to generate report: $_" "ERROR"
        }
    }
}
