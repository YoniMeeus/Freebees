# Microsoft Purview Sensitivity Label Cleanup Tool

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

## Requirements

- PowerShell 7
- Windows (WPF interface)
- Microsoft Purview administrative permissions
- Required Exchange Online PowerShell modules

## Usage

1. Launch the script using PowerShell 7.
2. Click **Connect** to establish the required connection.
3. Follow the numbered cleanup operations.
4. Use **Rename Sensitivity Labels** for naming and priority adjustments.
5. Export a configuration snapshot when needed.

## Important

This tool performs administrative operations that can affect
sensitivity labeling across Microsoft 365.

Always review the selected objects and export a configuration
snapshot before performing destructive operations.

## ProtectionSets

Part of the **ProtectionSets** Microsoft 365 security and deployment toolkit.
