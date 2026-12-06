# PSG Purview Sensitivity Label Cleanup Tool

A PowerShell 7 tool with a WPF graphical interface designed to simplify
the management and cleanup of Microsoft Purview sensitivity labels,
label groups, and publishing policies.

Particularly useful for cleaning up unwanted Microsoft-generated
configurations and preparing a tenant for a controlled Purview deployment.

## Features

- **Bulk Label Management:** Select and remove multiple sensitivity labels.
- **Label Group Cleanup:** Unpublish and remove label groups, including child labels.
- **Publishing Policy Management:** Manage and clean up label publishing policies.
- **Label Renaming:** Rename existing sensitivity labels.
- **Label Priority:** Adjust the priority of sensitivity labels.
- **Bulk Operations:** Process multiple selected objects in a single operation.
- **Configuration Export:** Export a snapshot of the current configuration.
- **Integrated GUI:** PowerShell 7 WPF interface with status indicators and logging.
- **Built-in Help:** Integrated help explaining the available operations.

## Prerequisites

The following components are required:

- Windows 10/11 or Windows Server with desktop experience
- PowerShell 7 (64-bit)
- Microsoft Purview administrative permissions
- Exchange Online PowerShell module
- Internet connectivity to Microsoft 365 services

### 1. Install PowerShell 7

Open a terminal and execute:

```powershell
winget install --id Microsoft.PowerShell --source winget
```

### 2. Install Required PowerShell Modules

Open PowerShell 7 and execute:

```powershell
Install-Module ExchangeOnlineManagement -Scope CurrentUser -Force
```

### 3. Import the Module

```powershell
Import-Module ExchangeOnlineManagement
```

### 4. Verify Installation

```powershell
Get-Module ExchangeOnlineManagement -ListAvailable
```

### 5. Verify Microsoft Purview Connectivity (Optional)

```powershell
Connect-IPPSSession
```

Authenticate using an account with the appropriate Microsoft Purview permissions.

The cleanup tool provides its own **Connect** button, so manually connecting
is not required during normal operation.

## Installation

1. Download the repository as a ZIP file.
2. Extract the downloaded archive.
3. Copy the complete tool folder to:

   ```text
   C:\PSGPurviewLabelCleanup
   ```

4. Ensure that all included files remain in their original folder structure.
5. Open the folder and locate the included shortcut.
6. Double-click the shortcut to launch the tool.

**Important:** Keep the installation folder at the specified location
to ensure the included shortcut can correctly locate and launch the script.

## Usage

1. Launch the tool using the included shortcut.
2. Click **Connect** to establish the Microsoft Purview connection.
3. Follow the numbered cleanup operations.
4. Use **Rename Sensitivity Labels** for naming and priority adjustments.
5. Use Ctrl/Shift-click to select multiple objects for bulk operations.
6. Export a configuration snapshot when needed.
7. Review the status indicators and operation logs.

## Important

This tool performs administrative operations that can affect sensitivity
labeling and publishing configurations across Microsoft 365.

- Always review selected objects before executing destructive operations.
- Export a configuration snapshot before making changes.
- Ensure the administrative account has the required Purview permissions.
- Removing labels or publishing policies may affect existing configurations.
- Use the tool only in tenants where you are authorized to manage Purview.

## ProtectionSets

Part of the **ProtectionSets** Microsoft 365 security and deployment toolkit.

ProtectionSets provides structured deployment methodologies, administrative
tools, and technical guidance for Microsoft 365 environments.
