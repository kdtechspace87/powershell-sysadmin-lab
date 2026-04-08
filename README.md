# PowerShell Sysadmin Automation Lab

**KD Tech Services | Kyle Dias | April 2026**

Production-ready PowerShell scripts for Active Directory management — built and tested against a live Windows Server 2022 domain in a self-managed Proxmox home lab.

[![Domain](https://img.shields.io/badge/Domain-kdlab.local-blue)]()
[![Server](https://img.shields.io/badge/Windows%20Server-2022-blue)]()
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1-blue)]()
[![Status](https://img.shields.io/badge/Status-Live-brightgreen)]()

---

## What This Lab Covers

| Module | Script | What It Does |
|---|---|---|
| 1 — Bulk User Creation | `New-ADUser-Bulk.ps1` | Creates AD users from CSV with auto-generated usernames and secure passwords |
| 2 — Group Management | `Manage-ADGroups.ps1` | Creates, populates, and reports on AD security groups |
| 3 — Folder Structure | `New-FolderStructure.ps1` | Builds department folder trees with NTFS permissions assigned per AD group |
| 4 — Onboarding | `Onboard-User.ps1` | Full employee onboarding — AD account, groups, home folder, credential report |
| 5 — Offboarding | `Offboard-User.ps1` | Full employee termination — disable, password reset, group removal, Disabled OU, audit log |

---

## Lab Environment

- **Domain:** kdlab.local
- **DC:** Windows Server 2022 (Proxmox VM)
- **OUs:** IT, Finance, HR, Disabled, Groups
- **Lab Folder:** C:\PSLab\

---

## Prerequisites

- Windows Server 2022 with Active Directory Domain Services installed
- PowerShell 5.1 or later
- RSAT Active Directory module (`Import-Module ActiveDirectory`)
- Run all scripts as **Domain Administrator**

---

## Quick Start

```powershell
# 1. Clone the repo or copy scripts to C:\PSLab\Scripts\
# 2. Copy users.csv to C:\PSLab\Data\
# 3. Create lab folders
New-Item -ItemType Directory -Path "C:\PSLab\Scripts","C:\PSLab\Data","C:\PSLab\Reports","C:\PSLab\HomeDirectories","C:\PSLab\Shares" -Force

# 4. Set execution policy
Set-ExecutionPolicy RemoteSigned -Scope LocalMachine -Force

# 5. Run bulk user creation
.\Scripts\New-ADUser-Bulk.ps1 -CSVPath "C:\PSLab\Data\users.csv" -Domain "kdlab.local"
```

---

## Script Usage

### New-ADUser-Bulk.ps1
```powershell
.\Scripts\New-ADUser-Bulk.ps1 -CSVPath "C:\PSLab\Data\users.csv" -Domain "kdlab.local"
```
- Reads users from CSV
- Auto-generates SamAccountName (first initial + last name)
- Generates secure random password meeting complexity requirements
- Places users in correct OU
- Exports credential report to C:\PSLab\Reports\

### Manage-ADGroups.ps1
```powershell
# Create a group
.\Scripts\Manage-ADGroups.ps1 -Mode Create -GroupName "IT-Staff" -OU "OU=Groups,DC=kdlab,DC=local"

# Add members
.\Scripts\Manage-ADGroups.ps1 -Mode Add -GroupName "IT-Staff" -Members "jsmith,swilliams"

# Generate membership report
.\Scripts\Manage-ADGroups.ps1 -Mode Report -GroupName "All-Staff"
```

### New-FolderStructure.ps1
```powershell
.\Scripts\New-FolderStructure.ps1 -BasePath "C:\PSLab\Shares" -StructureType Department -Name "IT" -ADGroup "IT-Staff"
```
- Creates department root folder with subfolders: Projects, Documentation, Reports, Templates, Admin
- Assigns Modify NTFS permissions to specified AD group

### Onboard-User.ps1
```powershell
.\Scripts\Onboard-User.ps1 `
    -FirstName "Alex" -LastName "Turner" `
    -Department "IT" -JobTitle "Helpdesk Technician" `
    -Manager "administrator" -Domain "kdlab.local" `
    -OU "OU=IT,DC=kdlab,DC=local" `
    -Groups "IT-Staff,VPN-Users,All-Staff" `
    -HomeFolderBase "C:\PSLab\HomeDirectories"
```
- Creates AD account with secure random password
- Adds to specified groups
- Creates home folder with NTFS permissions
- Maps H: drive
- Exports credential report

### Offboard-User.ps1
```powershell
.\Scripts\Offboard-User.ps1 `
    -SamAccountName "jsmith" `
    -DisabledOU "OU=Disabled,DC=kdlab,DC=local" `
    -Reason "Voluntary resignation"
```
- Disables AD account
- Resets password to random value
- Removes from all security groups
- Updates account description with termination details
- Moves account to Disabled OU
- Exports full audit log

---

## Sample Data

The `Data/users.csv` file contains 5 sample users across IT, Finance, and HR departments:

| Name | Department | Title |
|---|---|---|
| John Smith | IT | Helpdesk Technician |
| Jane Doe | Finance | Accountant |
| Michael Johnson | HR | HR Coordinator |
| Sarah Williams | IT | Systems Administrator |
| David Brown | Finance | Finance Manager |

---

## Report Outputs

All scripts generate CSV reports to `C:\PSLab\Reports\`:

| Report | Contents |
|---|---|
| BulkUserReport_[timestamp].csv | Usernames, UPNs, departments, temp passwords |
| OnboardReport_[user]_[timestamp].csv | Full onboarding details including groups and home folder |
| OffboardAudit_[user]_[timestamp].csv | Step-by-step termination audit log with timestamps |

---

## Skills Demonstrated

- PowerShell scripting with parameters, error handling, and logging
- Active Directory user and group lifecycle management
- NTFS permission automation
- CSV-driven bulk operations
- Onboarding and offboarding automation
- Audit trail generation

---

## Part of KD Tech Services Lab Series

- **This repo:** PowerShell Sysadmin Automation Lab
- **Part 2:** [GPO PowerShell Lab](https://github.com/kdtechspace87/gpo-powershell-lab)

---

*Kyle Dias | [kdtech.space](https://kdtech.space) | kyledias@kdtech.space*
