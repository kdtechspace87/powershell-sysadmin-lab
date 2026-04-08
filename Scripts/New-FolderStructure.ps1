#Requires -RunAsAdministrator
<#
.SYNOPSIS
    New-FolderStructure.ps1 - Create department folder structures with NTFS permissions
.PARAMETER BasePath
    Root path where folders will be created
.PARAMETER StructureType
    Department (creates standard department subfolders)
.PARAMETER Name
    Department or folder name
.PARAMETER ADGroup
    AD security group to assign Modify permissions to
.EXAMPLE
    .\New-FolderStructure.ps1 -BasePath "C:\PSLab\Shares" -StructureType Department -Name "IT" -ADGroup "IT-Staff"
.NOTES
    Author: Kyle Dias | KD Tech Services
    Version: 1.0
#>

param(
    [Parameter(Mandatory)]
    [string]$BasePath,

    [Parameter(Mandatory)]
    [ValidateSet("Department")]
    [string]$StructureType,

    [Parameter(Mandatory)]
    [string]$Name,

    [Parameter(Mandatory)]
    [string]$ADGroup
)

function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $color = switch ($Level) { "SUCCESS" { "Green" } "WARN" { "Yellow" } "ERROR" { "Red" } default { "Cyan" } }
    Write-Host "[$(Get-Date -Format 'HH:mm:ss')][$Level] $Message" -ForegroundColor $color
}

function Set-FolderPermission {
    param([string]$Path, [string]$Group, [string]$Rights = "Modify")
    try {
        $acl        = Get-Acl $Path
        $domain     = (Get-ADDomain).NetBIOSName
        $identity   = "$domain\$Group"
        $permission = New-Object System.Security.AccessControl.FileSystemAccessRule(
            $identity, $Rights, "ContainerInherit,ObjectInherit", "None", "Allow"
        )
        $acl.SetAccessRule($permission)
        Set-Acl -Path $Path -AclObject $acl
        Write-Log "NTFS permissions set for $identity on $Path" -Level "SUCCESS"
    } catch {
        Write-Log "Failed to set permissions on $Path`: $_" -Level "ERROR"
    }
}

# Department subfolders
$subFolders = @("Projects", "Documentation", "Reports", "Templates", "Admin")

$rootPath = Join-Path $BasePath $Name

# Create root folder
if (-not (Test-Path $rootPath)) {
    New-Item -ItemType Directory -Path $rootPath -Force | Out-Null
    Write-Log "Created: $rootPath" -Level "SUCCESS"
} else {
    Write-Log "Folder already exists: $rootPath" -Level "WARN"
}

# Create subfolders
foreach ($sub in $subFolders) {
    $subPath = Join-Path $rootPath $sub
    if (-not (Test-Path $subPath)) {
        New-Item -ItemType Directory -Path $subPath -Force | Out-Null
        Write-Log "Created subfolder: $sub" -Level "SUCCESS"
    }
}

# Apply NTFS permissions
Set-FolderPermission -Path $rootPath -Group $ADGroup

# Print folder tree
Write-Host "`n[ Folder Structure: $Name ]" -ForegroundColor Cyan
Write-Host "$rootPath" -ForegroundColor White
foreach ($sub in $subFolders) {
    Write-Host "  └── $sub" -ForegroundColor Gray
}
Write-Host ""
