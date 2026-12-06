#requires -Version 7.0
<#+
.SYNOPSIS
    ProtectionSets | Purview Sensitivity Label Cleanup

.DESCRIPTION
    WPF administration tool for reviewing, unpublishing, deleting, and renaming
    Microsoft Purview sensitivity labels, modern label groups, and publishing
    policies.

    The top-row buttons are the only navigation controls. The four work areas
    are ordinary WPF panels; there is deliberately no TabControl and therefore
    no duplicate row of tabs below the toolbar.

.REQUIREMENTS
    - Windows 10/11 or Windows Server with Desktop Experience
    - PowerShell 7, started in STA mode
    - ExchangeOnlineManagement module
    - Permissions to manage Purview sensitivity labels and label policies

.NOTES
    Destructive operations intentionally have no confirmation prompt, as
    requested. Export a snapshot before cleanup. Purview can take time to
    reflect accepted changes; the activity log distinguishes SUBMITTED,
    VERIFIED, PENDING, BLOCKED, SKIPPED, and FAILED results.
#>

Set-StrictMode -Version 3.0
$ErrorActionPreference = 'Stop'

if (-not $IsWindows) {
    throw 'This tool requires Windows because it uses WPF.'
}

if ([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') {
    $hostExe = (Get-Process -Id $PID).Path
    $arguments = @('-NoProfile', '-STA', '-ExecutionPolicy', 'Bypass', '-File', ('"{0}"' -f $PSCommandPath))
    Start-Process -FilePath $hostExe -ArgumentList $arguments
    exit
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

[xml]$MainXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        x:Name="MainWindow"
        Title="ProtectionSets | Purview Sensitivity Label Cleanup"
        Width="1500" Height="900" MinWidth="1180" MinHeight="720"
        WindowStartupLocation="CenterScreen"
        Background="#0B1017" Foreground="#E8EEF7"
        FontFamily="Segoe UI" FontSize="13">
    <Window.Resources>
        <SolidColorBrush x:Key="PanelBrush" Color="#121A25"/>
        <SolidColorBrush x:Key="PanelBorderBrush" Color="#2A3748"/>
        <SolidColorBrush x:Key="AccentBrush" Color="#1976D2"/>
        <SolidColorBrush x:Key="MutedBrush" Color="#91A4BB"/>

        <Style x:Key="ToolbarButton" TargetType="Button">
            <Setter Property="Foreground" Value="#F3F7FC"/>
            <Setter Property="Background" Value="#1D2A3A"/>
            <Setter Property="BorderBrush" Value="#304258"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Padding" Value="15,9"/>
            <Setter Property="Margin" Value="0,0,7,0"/>
            <Setter Property="MinHeight" Value="39"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="ButtonBorder" CornerRadius="4"
                                Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"
                                              Margin="{TemplateBinding Padding}"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="ButtonBorder" Property="Background" Value="#28415F"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="ButtonBorder" Property="Background" Value="#0E5AA7"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter Property="Opacity" Value="0.48"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="ActionButton" TargetType="Button" BasedOn="{StaticResource ToolbarButton}">
            <Setter Property="Background" Value="#174C7A"/>
            <Setter Property="BorderBrush" Value="#2877B8"/>
            <Setter Property="Margin" Value="0,0,9,0"/>
        </Style>

        <Style TargetType="DataGrid">
            <Setter Property="Background" Value="#0E151F"/>
            <Setter Property="Foreground" Value="#EDF4FC"/>
            <Setter Property="BorderBrush" Value="#324156"/>
            <Setter Property="GridLinesVisibility" Value="Horizontal"/>
            <Setter Property="HorizontalGridLinesBrush" Value="#263448"/>
            <Setter Property="RowBackground" Value="#111A26"/>
            <Setter Property="AlternatingRowBackground" Value="#162231"/>
            <Setter Property="AlternationCount" Value="2"/>
            <Setter Property="SelectionMode" Value="Extended"/>
            <Setter Property="SelectionUnit" Value="FullRow"/>
            <Setter Property="AutoGenerateColumns" Value="False"/>
            <Setter Property="CanUserAddRows" Value="False"/>
            <Setter Property="CanUserDeleteRows" Value="False"/>
            <Setter Property="CanUserReorderColumns" Value="True"/>
            <Setter Property="HeadersVisibility" Value="Column"/>
            <Setter Property="IsReadOnly" Value="True"/>
            <Setter Property="RowHeaderWidth" Value="0"/>
            <Setter Property="Margin" Value="0,8,0,10"/>
        </Style>

        <Style TargetType="DataGridColumnHeader">
            <Setter Property="Background" Value="#F0F3F7"/>
            <Setter Property="Foreground" Value="#000000"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Padding" Value="9,7"/>
            <Setter Property="BorderBrush" Value="#AAB3BF"/>
            <Setter Property="BorderThickness" Value="0,0,1,1"/>
        </Style>

        <Style TargetType="DataGridCell">
            <Setter Property="Padding" Value="7,4"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Foreground" Value="#EDF4FC"/>
        </Style>

        <Style TargetType="TextBox">
            <Setter Property="Background" Value="#0D141D"/>
            <Setter Property="Foreground" Value="#E7EEF8"/>
            <Setter Property="BorderBrush" Value="#34455B"/>
            <Setter Property="CaretBrush" Value="White"/>
            <Setter Property="Padding" Value="8,5"/>
        </Style>
    </Window.Resources>

    <Grid Margin="12">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="210"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <Grid Grid.Row="0" Margin="0,0,0,8">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <StackPanel Grid.Column="0">
                <TextBlock Text="ProtectionSets" FontSize="25" FontWeight="Bold" Foreground="White"/>
                <TextBlock Text="Purview Sensitivity Label Cleanup" FontSize="14" Foreground="#71B8FF" Margin="0,2,0,0"/>
            </StackPanel>
            <TextBlock Grid.Column="1" Text="Review → Unpublish → Remove policy → Delete"
                       Foreground="#A8B7CA" VerticalAlignment="Center"/>
        </Grid>

        <!-- Top row: the only navigation and action controls. -->
        <Grid Grid.Row="1" Margin="0,0,0,10">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <WrapPanel Grid.Column="0" VerticalAlignment="Center">
                <Button x:Name="BtnConnect" Content="CONNECT" Style="{StaticResource ToolbarButton}"/>
                <Button x:Name="BtnNav1" Content="1. UNPUBLISH LABELS &amp; GROUPS" Style="{StaticResource ToolbarButton}"/>
                <Button x:Name="BtnNav2" Content="2. PUBLISHING POLICIES" Style="{StaticResource ToolbarButton}"/>
                <Button x:Name="BtnNav3" Content="3. DELETE GROUPS &amp; LABELS" Style="{StaticResource ToolbarButton}"/>
                <Button x:Name="BtnNavRename" Content="RENAME SENSITIVITY LABELS" Style="{StaticResource ToolbarButton}"/>
                <Button x:Name="BtnExport" Content="EXPORT SNAPSHOT" Style="{StaticResource ToolbarButton}"/>
            </WrapPanel>
            <StackPanel Grid.Column="1" Orientation="Horizontal">
                <Button x:Name="BtnHelp" Content="HELP" Style="{StaticResource ToolbarButton}"/>
                <Button x:Name="BtnStatus" Content="READY" IsHitTestVisible="False"
                        Background="#148A42" BorderBrush="#1DBA5B" Foreground="White"
                        FontWeight="Bold" Padding="17,9" MinWidth="112" Margin="0,0,7,0"/>
                <Button x:Name="BtnExit" Content="EXIT" Style="{StaticResource ToolbarButton}"
                        Background="#A82C3B" BorderBrush="#D9485A" Margin="0"/>
            </StackPanel>
        </Grid>

        <!-- Four overlapping content panels. Only one is visible. No TabControl is used. -->
        <Grid Grid.Row="2">
            <Border x:Name="PanelUnpublish" Background="{StaticResource PanelBrush}"
                    BorderBrush="{StaticResource PanelBorderBrush}" BorderThickness="1" CornerRadius="5" Padding="14">
                <Grid>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>
                    <StackPanel>
                        <TextBlock Text="1. Unpublish Labels &amp; Groups" FontSize="18" FontWeight="Bold" Foreground="White"/>
                        <TextBlock Text="Select one or more rows with Ctrl/Shift-click. Unpublish selected labels, or expand selected groups to all members."
                                   Foreground="{StaticResource MutedBrush}" Margin="0,4,0,0"/>
                    </StackPanel>
                    <DataGrid x:Name="GridUnpublish" Grid.Row="1">
                        <DataGrid.Columns>
                            <DataGridTextColumn Header="Display name" Binding="{Binding DisplayName}" Width="2*"/>
                            <DataGridTextColumn Header="Internal name" Binding="{Binding Name}" Width="2*"/>
                            <DataGridTextColumn Header="Type" Binding="{Binding ObjectType}" Width="120"/>
                            <DataGridTextColumn Header="Parent / group" Binding="{Binding ParentDisplayName}" Width="1.4*"/>
                            <DataGridTextColumn Header="Created by" Binding="{Binding CreatedBy}" Width="1.5*"/>
                            <DataGridTextColumn Header="Priority" Binding="{Binding Priority}" Width="85"/>
                            <DataGridTextColumn Header="GUID / identity" Binding="{Binding Guid}" Width="2*"/>
                        </DataGrid.Columns>
                    </DataGrid>
                    <StackPanel Grid.Row="2" Orientation="Horizontal">
                        <Button x:Name="BtnUnpublishLabels" Content="UNPUBLISH SELECTED LABELS" Style="{StaticResource ActionButton}"/>
                        <Button x:Name="BtnUnpublishGroups" Content="UNPUBLISH GROUPS + CHILDREN" Style="{StaticResource ActionButton}"/>
                    </StackPanel>
                </Grid>
            </Border>

            <Border x:Name="PanelPolicies" Visibility="Collapsed" Background="{StaticResource PanelBrush}"
                    BorderBrush="{StaticResource PanelBorderBrush}" BorderThickness="1" CornerRadius="5" Padding="14">
                <Grid>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>
                    <StackPanel>
                        <TextBlock Text="2. Publishing Policies" FontSize="18" FontWeight="Bold" Foreground="White"/>
                        <TextBlock Text="Review and remove label publishing policies. Purview propagation can be delayed; the log verifies removal separately."
                                   Foreground="{StaticResource MutedBrush}" Margin="0,4,0,0"/>
                    </StackPanel>
                    <DataGrid x:Name="GridPolicies" Grid.Row="1">
                        <DataGrid.Columns>
                            <DataGridTextColumn Header="Policy name" Binding="{Binding Name}" Width="2*"/>
                            <DataGridTextColumn Header="Created by" Binding="{Binding CreatedBy}" Width="1.5*"/>
                            <DataGridTextColumn Header="Published references" Binding="{Binding LabelCount}" Width="150"/>
                            <DataGridTextColumn Header="GUID / identity" Binding="{Binding Guid}" Width="2*"/>
                        </DataGrid.Columns>
                    </DataGrid>
                    <StackPanel Grid.Row="2" Orientation="Horizontal">
                        <Button x:Name="BtnDeletePolicies" Content="DELETE SELECTED POLICIES" Style="{StaticResource ActionButton}"/>
                    </StackPanel>
                </Grid>
            </Border>

            <Border x:Name="PanelDelete" Visibility="Collapsed" Background="{StaticResource PanelBrush}"
                    BorderBrush="{StaticResource PanelBorderBrush}" BorderThickness="1" CornerRadius="5" Padding="14">
                <Grid>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>
                    <StackPanel>
                        <TextBlock Text="3. Delete Groups &amp; Labels" FontSize="18" FontWeight="Bold" Foreground="White"/>
                        <TextBlock Text="Delete individual labels, or delete selected groups after their members. Published objects are blocked until their policy references are removed."
                                   Foreground="{StaticResource MutedBrush}" Margin="0,4,0,0"/>
                    </StackPanel>
                    <DataGrid x:Name="GridDelete" Grid.Row="1">
                        <DataGrid.Columns>
                            <DataGridTextColumn Header="Display name" Binding="{Binding DisplayName}" Width="2*"/>
                            <DataGridTextColumn Header="Internal name" Binding="{Binding Name}" Width="2*"/>
                            <DataGridTextColumn Header="Type" Binding="{Binding ObjectType}" Width="120"/>
                            <DataGridTextColumn Header="Parent / group" Binding="{Binding ParentDisplayName}" Width="1.4*"/>
                            <DataGridTextColumn Header="Created by" Binding="{Binding CreatedBy}" Width="1.5*"/>
                            <DataGridTextColumn Header="Priority" Binding="{Binding Priority}" Width="85"/>
                            <DataGridTextColumn Header="GUID / identity" Binding="{Binding Guid}" Width="2*"/>
                        </DataGrid.Columns>
                    </DataGrid>
                    <StackPanel Grid.Row="2" Orientation="Horizontal">
                        <Button x:Name="BtnDeleteLabels" Content="DELETE SELECTED LABELS" Style="{StaticResource ActionButton}"/>
                        <Button x:Name="BtnDeleteGroups" Content="DELETE GROUPS + CHILDREN" Style="{StaticResource ActionButton}"/>
                    </StackPanel>
                </Grid>
            </Border>

            <Border x:Name="PanelRename" Visibility="Collapsed" Background="{StaticResource PanelBrush}"
                    BorderBrush="{StaticResource PanelBorderBrush}" BorderThickness="1" CornerRadius="5" Padding="14">
                <Grid>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>
                    <StackPanel>
                        <TextBlock Text="Rename Sensitivity Labels" FontSize="18" FontWeight="Bold" Foreground="White"/>
                        <TextBlock Text="Select exactly one sensitivity label, then change its display name, priority, or both. Its immutable identity is not changed."
                                   Foreground="{StaticResource MutedBrush}" Margin="0,4,0,0"/>
                    </StackPanel>
                    <DataGrid x:Name="GridRename" Grid.Row="1" SelectionMode="Single">
                        <DataGrid.Columns>
                            <DataGridTextColumn Header="Display name" Binding="{Binding DisplayName}" Width="2*"/>
                            <DataGridTextColumn Header="Internal name" Binding="{Binding Name}" Width="2*"/>
                            <DataGridTextColumn Header="Type" Binding="{Binding ObjectType}" Width="120"/>
                            <DataGridTextColumn Header="Created by" Binding="{Binding CreatedBy}" Width="1.5*"/>
                            <DataGridTextColumn Header="Priority" Binding="{Binding Priority}" Width="85"/>
                            <DataGridTextColumn Header="GUID / identity" Binding="{Binding Guid}" Width="2*"/>
                        </DataGrid.Columns>
                    </DataGrid>
                    <StackPanel Grid.Row="2" Orientation="Horizontal">
                        <Button x:Name="BtnEditLabel" Content="EDIT DISPLAY NAME / PRIORITY" Style="{StaticResource ActionButton}"/>
                    </StackPanel>
                </Grid>
            </Border>
        </Grid>

        <Border Grid.Row="3" Background="#080D13" BorderBrush="#263448" BorderThickness="1"
                CornerRadius="5" Padding="10" Margin="0,10,0,0">
            <Grid>
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="*"/>
                </Grid.RowDefinitions>
                <TextBlock Text="ACTIVITY LOG" Foreground="#74B9FF" FontWeight="Bold"/>
                <TextBox x:Name="TxtLog" Grid.Row="1" Margin="0,5,0,0" IsReadOnly="True"
                         AcceptsReturn="True" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto"
                         TextWrapping="NoWrap" FontFamily="Consolas" FontSize="12" BorderThickness="0"/>
            </Grid>
        </Border>

        <TextBlock x:Name="TxtFooter" Grid.Row="4" Margin="0,7,0,0"
                   Text="Ready. Use Connect, then follow buttons 1 through 3. Rename Sensitivity Labels is available at any time."
                   Foreground="#8295AA"/>
    </Grid>
</Window>
'@

$reader = [System.Xml.XmlNodeReader]::new($MainXaml)
$Window = [Windows.Markup.XamlReader]::Load($reader)
$reader.Close()

$controlNames = @(
    'BtnConnect','BtnNav1','BtnNav2','BtnNav3','BtnNavRename','BtnExport','BtnHelp','BtnStatus','BtnExit',
    'PanelUnpublish','PanelPolicies','PanelDelete','PanelRename',
    'GridUnpublish','GridPolicies','GridDelete','GridRename',
    'BtnUnpublishLabels','BtnUnpublishGroups','BtnDeletePolicies','BtnDeleteLabels','BtnDeleteGroups','BtnEditLabel',
    'TxtLog','TxtFooter'
)
foreach ($name in $controlNames) {
    Set-Variable -Name $name -Value $Window.FindName($name) -Scope Script
}

$State = [ordered]@{
    Connected      = $false
    Busy           = $false
    ActivePanel    = 'Unpublish'
    RawLabels      = @()
    RawPolicies    = @()
    LabelRows      = @()
    PolicyRows     = @()
    LastScan       = $null
}

function Invoke-UiPump {
    try {
        $Window.Dispatcher.Invoke([Action]{}, [Windows.Threading.DispatcherPriority]::Background)
    } catch { }
}

function Write-Activity {
    param(
        [Parameter(Mandatory)][string]$Message,
        [ValidateSet('INFO','OK','WARN','ERROR')][string]$Level = 'INFO'
    )
    $symbol = switch ($Level) {
        'OK'    { '[+]' }
        'WARN'  { '[!]' }
        'ERROR' { '[X]' }
        default { '[-]' }
    }
    $line = '{0} {1} {2}' -f (Get-Date -Format 'HH:mm:ss'), $symbol, $Message
    $TxtLog.AppendText($line + [Environment]::NewLine)
    $TxtLog.ScrollToEnd()
    Invoke-UiPump
}

function Set-BusyState {
    param([bool]$Busy, [string]$Footer = '')
    $State.Busy = $Busy
    if ($Busy) {
        $BtnStatus.Content = 'PROCESSING'
        $BtnStatus.Background = '#E88914'
        $BtnStatus.BorderBrush = '#FFAA36'
        $TxtFooter.Text = if ($Footer) { $Footer } else { 'An operation is running. See the activity log for details.' }
    } else {
        $BtnStatus.Content = 'READY'
        $BtnStatus.Background = '#148A42'
        $BtnStatus.BorderBrush = '#1DBA5B'
        $TxtFooter.Text = if ($Footer) { $Footer } else { 'Ready.' }
    }
    foreach ($button in @($BtnConnect,$BtnNav1,$BtnNav2,$BtnNav3,$BtnNavRename,$BtnExport,$BtnHelp,
                         $BtnUnpublishLabels,$BtnUnpublishGroups,$BtnDeletePolicies,$BtnDeleteLabels,$BtnDeleteGroups,$BtnEditLabel)) {
        $button.IsEnabled = -not $Busy
    }
    Invoke-UiPump
}

function Invoke-Operation {
    param([Parameter(Mandatory)][scriptblock]$Action, [string]$Description = 'Processing...')
    if ($State.Busy) { return }
    Set-BusyState -Busy $true -Footer $Description
    try {
        & $Action
    } catch {
        Write-Activity -Level ERROR -Message $_.Exception.Message
    } finally {
        Set-BusyState -Busy $false -Footer 'Ready. Review the activity log for operation results.'
    }
}

function Set-ActivePanel {
    param([ValidateSet('Unpublish','Policies','Delete','Rename')][string]$Name)
    $State.ActivePanel = $Name
    $PanelUnpublish.Visibility = if ($Name -eq 'Unpublish') { 'Visible' } else { 'Collapsed' }
    $PanelPolicies.Visibility  = if ($Name -eq 'Policies')  { 'Visible' } else { 'Collapsed' }
    $PanelDelete.Visibility    = if ($Name -eq 'Delete')    { 'Visible' } else { 'Collapsed' }
    $PanelRename.Visibility    = if ($Name -eq 'Rename')    { 'Visible' } else { 'Collapsed' }

    $navigation = @{
        Unpublish = $BtnNav1
        Policies  = $BtnNav2
        Delete    = $BtnNav3
        Rename    = $BtnNavRename
    }
    foreach ($entry in $navigation.GetEnumerator()) {
        if ($entry.Key -eq $Name) {
            $entry.Value.Background = '#F4F6F9'
            $entry.Value.Foreground = '#000000'
            $entry.Value.BorderBrush = '#FFFFFF'
        } else {
            $entry.Value.Background = '#1D2A3A'
            $entry.Value.Foreground = '#F3F7FC'
            $entry.Value.BorderBrush = '#304258'
        }
    }
}

function Get-DirectPropertyValue {
    param([AllowNull()]$InputObject, [Parameter(Mandatory)][string[]]$Names)
    if ($null -eq $InputObject) { return $null }
    foreach ($name in $Names) {
        $property = $InputObject.PSObject.Properties | Where-Object { $_.Name -ieq $name } | Select-Object -First 1
        if ($property -and $null -ne $property.Value -and [string]$property.Value -ne '') {
            return $property.Value
        }
    }
    return $null
}

function Get-ObjectValue {
    param([AllowNull()]$InputObject, [Parameter(Mandatory)][string[]]$Names)
    $direct = Get-DirectPropertyValue -InputObject $InputObject -Names $Names
    if ($null -ne $direct) { return $direct }

    $settings = Get-DirectPropertyValue -InputObject $InputObject -Names @('Settings','AdvancedSettings','Properties')
    if ($null -eq $settings) { return $null }

    if ($settings -is [System.Collections.IDictionary]) {
        foreach ($name in $Names) {
            foreach ($key in $settings.Keys) {
                if ([string]$key -ieq $name -and $null -ne $settings[$key] -and [string]$settings[$key] -ne '') {
                    return $settings[$key]
                }
            }
        }
    }

    foreach ($setting in @($settings)) {
        $settingName = Get-DirectPropertyValue -InputObject $setting -Names @('Name','Key','SettingName')
        if ($settingName -and ($Names | Where-Object { $_ -ieq [string]$settingName })) {
            $value = Get-DirectPropertyValue -InputObject $setting -Names @('Value','SettingValue')
            if ($null -ne $value -and [string]$value -ne '') { return $value }
        }
    }
    return $null
}

function ConvertTo-NormalizedKey {
    param([AllowNull()]$Value)
    if ($null -eq $Value) { return '' }
    return ([string]$Value).Trim().Trim('{','}').ToLowerInvariant()
}

function Get-IdentityValues {
    param([Parameter(Mandatory)]$InputObject)
    $values = [System.Collections.Generic.List[string]]::new()
    foreach ($propertyName in @('Identity','Guid','ImmutableId','Id','Name','DisplayName')) {
        $value = Get-ObjectValue -InputObject $InputObject -Names @($propertyName)
        if ($null -ne $value) {
            $normalized = ConvertTo-NormalizedKey $value
            if ($normalized -and -not $values.Contains($normalized)) { $values.Add($normalized) }
        }
    }
    return @($values)
}

function Get-PrimaryIdentity {
    param([Parameter(Mandatory)]$InputObject)
    foreach ($name in @('Identity','ImmutableId','Guid','Id','Name')) {
        $value = Get-ObjectValue -InputObject $InputObject -Names @($name)
        if ($null -ne $value -and [string]$value -ne '') { return [string]$value }
    }
    return [string](Get-ObjectValue -InputObject $InputObject -Names @('DisplayName'))
}

function Get-CreatedByValue {
    param([Parameter(Mandatory)]$InputObject)
    $value = Get-ObjectValue -InputObject $InputObject -Names @(
        'CreatedBy','Creator','CreatedByUser','CreatedByDisplayName','CreatedByUserPrincipalName','Owner'
    )
    if ($value -is [System.Collections.IEnumerable] -and $value -isnot [string]) {
        $value = @($value) -join ', '
    }
    if ([string]::IsNullOrWhiteSpace([string]$value)) { return 'Not exposed by Purview' }
    return [string]$value
}

function ConvertTo-Bool {
    param([AllowNull()]$Value)
    if ($Value -is [bool]) { return $Value }
    if ($null -eq $Value) { return $false }
    return ([string]$Value -match '^(?i:true|yes|1)$')
}

function Get-ModernLabels {
    $command = Get-Command Get-Label -ErrorAction Stop
    if ($command.Parameters.ContainsKey('ReturnModernLabelScheme')) {
        Write-Activity 'Modern label scheme requested from Purview.'
        return @(Get-Label -ReturnModernLabelScheme -ErrorAction Stop)
    }
    Write-Activity -Level WARN 'This Get-Label version does not expose -ReturnModernLabelScheme; using the standard label response.'
    return @(Get-Label -ErrorAction Stop)
}

function Get-ParentReference {
    param([Parameter(Mandatory)]$Label)
    $value = Get-ObjectValue -InputObject $Label -Names @(
        'ParentId','ParentLabelId','ParentGuid','ParentIdentity','ParentLabel','GroupId','LabelGroupId'
    )
    if ($null -eq $value) { return '' }
    return [string]$value
}

function Test-ExplicitGroup {
    param([Parameter(Mandatory)]$Label)
    foreach ($name in @('IsLabelGroup','IsGroup','IsParent','IsContainer','IsLabelGroupContainer')) {
        if (ConvertTo-Bool (Get-ObjectValue -InputObject $Label -Names @($name))) { return $true }
    }
    $type = [string](Get-ObjectValue -InputObject $Label -Names @('ObjectType','Type','LabelType','ModernLabelType'))
    return ($type -match '(?i)group|parent|container')
}

function New-LabelRows {
    param([Parameter(Mandatory)][AllowEmptyCollection()][array]$Labels)
    $metadata = foreach ($label in $Labels) {
        [pscustomobject]@{
            Raw       = $label
            Keys      = @(Get-IdentityValues $label)
            ParentRef = Get-ParentReference $label
        }
    }

    $rows = foreach ($item in $metadata) {
        $raw = $item.Raw
        $displayName = [string](Get-ObjectValue $raw @('DisplayName','Name'))
        $name = [string](Get-ObjectValue $raw @('Name','DisplayName'))
        $identity = Get-PrimaryIdentity $raw
        $guid = Get-ObjectValue $raw @('Guid','ImmutableId','Id','Identity')
        $priority = Get-ObjectValue $raw @('Priority')
        $parentItem = $null
        $parentKey = ConvertTo-NormalizedKey $item.ParentRef
        if ($parentKey) {
            $parentItem = $metadata | Where-Object { $_.Keys -contains $parentKey } | Select-Object -First 1
        }
        $isParentByReference = $false
        foreach ($other in $metadata) {
            $otherParent = ConvertTo-NormalizedKey $other.ParentRef
            if ($otherParent -and ($item.Keys -contains $otherParent)) {
                $isParentByReference = $true
                break
            }
        }
        $isGroup = (Test-ExplicitGroup $raw) -or $isParentByReference
        [pscustomobject]@{
            DisplayName       = $displayName
            Name              = $name
            ObjectType        = if ($isGroup) { 'Label group' } else { 'Sensitivity label' }
            IsGroup           = $isGroup
            ParentReference   = $item.ParentRef
            ParentDisplayName = if ($parentItem) { [string](Get-ObjectValue $parentItem.Raw @('DisplayName','Name')) } else { '' }
            CreatedBy         = Get-CreatedByValue $raw
            Priority          = $priority
            Guid              = [string]$guid
            Identity          = $identity
            Keys              = $item.Keys
            Raw               = $raw
        }
    }
    return @($rows | Sort-Object @{Expression='IsGroup';Descending=$true}, Priority, DisplayName)
}

function Get-PolicyLabelReferences {
    param([Parameter(Mandatory)]$Policy)
    $references = Get-ObjectValue -InputObject $Policy -Names @('Labels','LabelIds','PublishedLabels')
    $result = [System.Collections.Generic.List[string]]::new()
    foreach ($reference in @($references)) {
        if ($null -eq $reference) { continue }
        if ($reference -is [string]) {
            foreach ($piece in ($reference -split '[,;]')) {
                $trimmed = $piece.Trim()
                if ($trimmed -and -not $result.Contains($trimmed)) { $result.Add($trimmed) }
            }
        } else {
            $identity = Get-PrimaryIdentity $reference
            if ($identity -and -not $result.Contains($identity)) { $result.Add($identity) }
        }
    }
    return @($result)
}

function New-PolicyRows {
    param([Parameter(Mandatory)][AllowEmptyCollection()][array]$Policies)

    # A new tenant can legitimately have no publishing policies. PowerShell
    # rejects an empty array for a mandatory collection parameter unless the
    # parameter explicitly allows it. Return an empty row set so the policy
    # grid remains available and the rest of the scan can complete normally.
    if ($Policies.Count -eq 0) { return @() }

    return @($Policies | ForEach-Object {
        $refs = @(Get-PolicyLabelReferences $_)
        [pscustomobject]@{
            Name       = [string](Get-ObjectValue $_ @('Name','DisplayName'))
            CreatedBy  = Get-CreatedByValue $_
            LabelCount = $refs.Count
            Guid       = [string](Get-ObjectValue $_ @('Guid','ImmutableId','Id','Identity'))
            Identity   = Get-PrimaryIdentity $_
            Labels     = $refs
            Raw        = $_
        }
    } | Sort-Object Name)
}

function Update-GridSources {
    $GridUnpublish.ItemsSource = $null
    $GridDelete.ItemsSource = $null
    $GridRename.ItemsSource = $null
    $GridPolicies.ItemsSource = $null

    $GridUnpublish.ItemsSource = $State.LabelRows
    $GridDelete.ItemsSource = $State.LabelRows
    $GridRename.ItemsSource = $State.LabelRows
    $GridPolicies.ItemsSource = $State.PolicyRows
}

function Scan-Purview {
    if (-not $State.Connected) { throw 'Connect to Purview first.' }
    $State.RawLabels = @(Get-ModernLabels)
    $State.RawPolicies = @(Get-LabelPolicy -ErrorAction Stop)
    $State.LabelRows = @(New-LabelRows -Labels $State.RawLabels)
    $State.PolicyRows = @(New-PolicyRows -Policies $State.RawPolicies)
    $State.LastScan = Get-Date
    Update-GridSources

    $groupCount = @($State.LabelRows | Where-Object IsGroup).Count
    $labelCount = $State.LabelRows.Count - $groupCount
    Write-Activity -Level OK -Message ("Scan complete: {0} sensitivity label(s), {1} group(s), {2} publishing policy/policies." -f $labelCount,$groupCount,$State.PolicyRows.Count)
}

function Connect-OrRefresh {
    if (-not $State.Connected) {
        Write-Activity 'Checking ExchangeOnlineManagement module...'
        $module = Get-Module -ListAvailable ExchangeOnlineManagement | Sort-Object Version -Descending | Select-Object -First 1
        if (-not $module) {
            throw 'ExchangeOnlineManagement is not installed. Run: Install-Module ExchangeOnlineManagement -Scope CurrentUser'
        }
        Import-Module ExchangeOnlineManagement -ErrorAction Stop
        Write-Activity ("Using ExchangeOnlineManagement {0}." -f $module.Version)
        Connect-IPPSSession -ShowBanner:$false -ErrorAction Stop | Out-Null
        $State.Connected = $true
        $BtnConnect.Content = 'REFRESH'
        Write-Activity -Level OK 'Purview session connected. No tenant settings changed.'
    } else {
        Write-Activity 'Refreshing data from the existing Purview session.'
    }
    Scan-Purview
}

function Get-SelectedRows {
    param([Parameter(Mandatory)]$Grid)
    return @($Grid.SelectedItems | ForEach-Object { $_ })
}

function Get-ChildRows {
    param([Parameter(Mandatory)]$ParentRow, [switch]$Recursive)
    $results = [System.Collections.Generic.List[object]]::new()
    $queue = [System.Collections.Generic.Queue[object]]::new()
    $queue.Enqueue($ParentRow)
    while ($queue.Count -gt 0) {
        $current = $queue.Dequeue()
        foreach ($row in $State.LabelRows) {
            $parentKey = ConvertTo-NormalizedKey $row.ParentReference
            if ($parentKey -and ($current.Keys -contains $parentKey)) {
                if (-not ($results | Where-Object Identity -eq $row.Identity)) {
                    $results.Add($row)
                    if ($Recursive) { $queue.Enqueue($row) }
                }
            }
        }
        if (-not $Recursive) { break }
    }
    return @($results)
}

function Expand-LabelSelection {
    param([Parameter(Mandatory)][AllowEmptyCollection()][array]$Rows, [switch]$IncludeChildren)
    $byIdentity = [ordered]@{}
    foreach ($row in $Rows) {
        if (-not $byIdentity.Contains($row.Identity)) { $byIdentity[$row.Identity] = $row }
        if ($IncludeChildren -and $row.IsGroup) {
            foreach ($child in @(Get-ChildRows -ParentRow $row -Recursive)) {
                if (-not $byIdentity.Contains($child.Identity)) { $byIdentity[$child.Identity] = $child }
            }
        }
    }
    return @($byIdentity.Values)
}

function Get-PolicyMatchesForRow {
    param([Parameter(Mandatory)]$Row, [array]$Policies = $State.PolicyRows)
    $matches = [System.Collections.Generic.List[object]]::new()
    foreach ($policy in @($Policies)) {
        $matchedReferences = [System.Collections.Generic.List[string]]::new()
        foreach ($reference in @($policy.Labels)) {
            $normalized = ConvertTo-NormalizedKey $reference
            if ($normalized -and ($Row.Keys -contains $normalized)) {
                $matchedReferences.Add([string]$reference)
            }
        }
        if ($matchedReferences.Count -gt 0) {
            $matches.Add([pscustomobject]@{ Policy = $policy; References = @($matchedReferences) })
        }
    }
    return @($matches)
}

function Invoke-Unpublish {
    param([Parameter(Mandatory)][AllowEmptyCollection()][array]$SelectedRows, [switch]$IncludeChildren)
    if ($SelectedRows.Count -eq 0) {
        Write-Activity -Level WARN 'Select at least one label or group.'
        return
    }
    $targets = @(Expand-LabelSelection -Rows $SelectedRows -IncludeChildren:$IncludeChildren)
    Write-Activity ("Bulk unpublish started: {0} target label/group object(s)." -f $targets.Count)

    $policyWork = [ordered]@{}
    foreach ($target in $targets) {
        $matches = @(Get-PolicyMatchesForRow -Row $target)
        if ($matches.Count -eq 0) {
            Write-Activity -Level WARN -Message ("NO MATCHING POLICY: {0}" -f $target.DisplayName)
            continue
        }
        foreach ($match in $matches) {
            $policy = $match.Policy
            if (-not $policyWork.Contains($policy.Identity)) {
                $policyWork[$policy.Identity] = [pscustomobject]@{
                    Policy     = $policy
                    References = [System.Collections.Generic.List[string]]::new()
                }
            }
            foreach ($reference in @($match.References)) {
                if (-not $policyWork[$policy.Identity].References.Contains($reference)) {
                    $policyWork[$policy.Identity].References.Add($reference)
                }
            }
        }
    }

    $success = 0; $failed = 0
    foreach ($work in $policyWork.Values) {
        try {
            $remove = @($work.References)
            Set-LabelPolicy -Identity $work.Policy.Identity -RemoveLabels $remove -ErrorAction Stop
            Write-Activity -Level OK -Message ("SUBMITTED unpublish: {0} reference(s) from policy '{1}'." -f $remove.Count,$work.Policy.Name)
            $success++
        } catch {
            Write-Activity -Level ERROR -Message ("FAILED unpublish from policy '{0}': {1}" -f $work.Policy.Name,$_.Exception.Message)
            $failed++
        }
    }
    Write-Activity ("Bulk unpublish finished: {0} policy update(s) submitted, {1} failed." -f $success,$failed)
    Start-Sleep -Seconds 2
    Scan-Purview
}

function Wait-PolicyRemoval {
    param([Parameter(Mandatory)][AllowEmptyCollection()][string[]]$Identities, [int]$TimeoutSeconds = 30)
    $remaining = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($identity in $Identities) { [void]$remaining.Add((ConvertTo-NormalizedKey $identity)) }
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    do {
        Start-Sleep -Seconds 3
        $current = @(Get-LabelPolicy -ErrorAction Stop)
        foreach ($requested in @($remaining)) {
            $exists = $false
            foreach ($policy in $current) {
                if ((Get-IdentityValues $policy) -contains $requested) { $exists = $true; break }
            }
            if (-not $exists) { [void]$remaining.Remove($requested) }
        }
        if ($remaining.Count -eq 0) { break }
        Invoke-UiPump
    } while ((Get-Date) -lt $deadline)
    return @($remaining)
}

function Invoke-DeletePolicies {
    param([Parameter(Mandatory)][AllowEmptyCollection()][array]$Rows)
    if ($Rows.Count -eq 0) {
        Write-Activity -Level WARN 'Select at least one publishing policy.'
        return
    }
    Write-Activity ("Bulk policy deletion started: {0} selected policy/policies. No confirmation prompts." -f $Rows.Count)
    $submitted = [System.Collections.Generic.List[object]]::new()
    foreach ($row in $Rows) {
        try {
            Remove-LabelPolicy -Identity $row.Identity -Confirm:$false -ErrorAction Stop
            $submitted.Add($row)
            Write-Activity -Level OK -Message ("SUBMITTED POLICY DELETE: {0}" -f $row.Name)
        } catch {
            Write-Activity -Level ERROR -Message ("FAILED POLICY DELETE '{0}': {1}" -f $row.Name,$_.Exception.Message)
        }
    }
    if ($submitted.Count -gt 0) {
        $remaining = @(Wait-PolicyRemoval -Identities @($submitted.Identity))
        foreach ($row in $submitted) {
            if ($remaining -contains (ConvertTo-NormalizedKey $row.Identity)) {
                Write-Activity -Level WARN -Message ("PENDING POLICY DELETE: {0} is still visible after the verification window." -f $row.Name)
            } else {
                Write-Activity -Level OK -Message ("VERIFIED POLICY DELETE: {0}" -f $row.Name)
            }
        }
    }
    Scan-Purview
}

function Test-RowPublished {
    param([Parameter(Mandatory)]$Row)
    return (@(Get-PolicyMatchesForRow -Row $Row).Count -gt 0)
}

function Submit-LabelRemoval {
    param([Parameter(Mandatory)]$Row)
    if (Test-RowPublished $Row) {
        Write-Activity -Level WARN -Message ("BLOCKED: '{0}' is still referenced by a publishing policy." -f $Row.DisplayName)
        return $false
    }
    try {
        Remove-Label -Identity $Row.Identity -Confirm:$false -ErrorAction Stop
        Write-Activity -Level OK -Message ("SUBMITTED LABEL DELETE: {0}" -f $Row.DisplayName)
        return $true
    } catch {
        Write-Activity -Level ERROR -Message ("FAILED LABEL DELETE '{0}': {1}" -f $Row.DisplayName,$_.Exception.Message)
        return $false
    }
}

function Get-RemainingLabelKeys {
    $labels = @(Get-ModernLabels)
    $keys = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($label in $labels) {
        foreach ($key in @(Get-IdentityValues $label)) { [void]$keys.Add($key) }
    }
    return $keys
}

function Wait-LabelRemoval {
    param([Parameter(Mandatory)][AllowEmptyCollection()][array]$Rows, [int]$TimeoutSeconds = 36)
    $pending = [ordered]@{}
    foreach ($row in $Rows) { $pending[$row.Identity] = $row }
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    do {
        Start-Sleep -Seconds 3
        $currentKeys = Get-RemainingLabelKeys
        foreach ($identity in @($pending.Keys)) {
            $row = $pending[$identity]
            $exists = $false
            foreach ($key in $row.Keys) {
                if ($currentKeys.Contains($key)) { $exists = $true; break }
            }
            if (-not $exists) { $pending.Remove($identity) }
        }
        if ($pending.Count -eq 0) { break }
        Invoke-UiPump
    } while ((Get-Date) -lt $deadline)
    return @($pending.Values)
}

function Invoke-DeleteLabels {
    param([Parameter(Mandatory)][AllowEmptyCollection()][array]$Rows)
    if ($Rows.Count -eq 0) {
        Write-Activity -Level WARN 'Select at least one sensitivity label.'
        return
    }
    $targets = @($Rows | Sort-Object IsGroup, Priority -Descending)
    Write-Activity ("Bulk label deletion started: {0} selected object(s). No confirmation prompts." -f $targets.Count)
    $submitted = [System.Collections.Generic.List[object]]::new()
    foreach ($row in $targets) {
        if ($row.IsGroup -and @(Get-ChildRows -ParentRow $row -Recursive).Count -gt 0) {
            Write-Activity -Level WARN -Message ("SKIPPED GROUP: '{0}' still has members. Use DELETE GROUPS + CHILDREN." -f $row.DisplayName)
            continue
        }
        if (Submit-LabelRemoval $row) { $submitted.Add($row) }
    }
    if ($submitted.Count -gt 0) {
        $pending = @(Wait-LabelRemoval -Rows @($submitted))
        foreach ($row in $submitted) {
            if ($pending.Identity -contains $row.Identity) {
                Write-Activity -Level WARN -Message ("PENDING LABEL DELETE: {0}" -f $row.DisplayName)
            } else {
                Write-Activity -Level OK -Message ("VERIFIED LABEL DELETE: {0}" -f $row.DisplayName)
            }
        }
    }
    Scan-Purview
}

function Invoke-DeleteGroups {
    param([Parameter(Mandatory)][AllowEmptyCollection()][array]$Rows)
    $groups = @($Rows | Where-Object IsGroup)
    if ($groups.Count -eq 0) {
        Write-Activity -Level WARN 'Select at least one row detected as a label group.'
        return
    }

    foreach ($group in $groups) {
        Write-Activity ("Group deletion started: {0}" -f $group.DisplayName)
        $children = @(Get-ChildRows -ParentRow $group -Recursive | Sort-Object @{Expression='IsGroup';Descending=$false}, @{Expression='Priority';Descending=$true})
        $submittedChildren = [System.Collections.Generic.List[object]]::new()
        foreach ($child in $children) {
            if (Submit-LabelRemoval $child) { $submittedChildren.Add($child) }
        }

        if ($submittedChildren.Count -gt 0) {
            $pendingChildren = @(Wait-LabelRemoval -Rows @($submittedChildren) -TimeoutSeconds 45)
            foreach ($child in $submittedChildren) {
                if ($pendingChildren.Identity -contains $child.Identity) {
                    Write-Activity -Level WARN -Message ("PENDING CHILD DELETE: {0}" -f $child.DisplayName)
                } else {
                    Write-Activity -Level OK -Message ("VERIFIED CHILD DELETE: {0}" -f $child.DisplayName)
                }
            }
            if ($pendingChildren.Count -gt 0) {
                Write-Activity -Level WARN -Message ("SKIPPED GROUP: '{0}' was not removed because {1} member(s) remain visible." -f $group.DisplayName,$pendingChildren.Count)
                continue
            }
        }

        # Empty modern groups are valid deletion targets; ParentId is not required.
        if (Submit-LabelRemoval $group) {
            $pendingGroup = @(Wait-LabelRemoval -Rows @($group) -TimeoutSeconds 45)
            if ($pendingGroup.Count -eq 0) {
                Write-Activity -Level OK -Message ("VERIFIED GROUP DELETE: {0}" -f $group.DisplayName)
            } else {
                Write-Activity -Level WARN -Message ("PENDING GROUP DELETE: {0}" -f $group.DisplayName)
            }
        }
    }
    Scan-Purview
}

function Show-EditLabelDialog {
    param([Parameter(Mandatory)]$Row)
    if ($Row.IsGroup) {
        Write-Activity -Level WARN 'Select a sensitivity label rather than a label group for display-name or priority editing.'
        return
    }

    [xml]$dialogXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Edit sensitivity label" Width="650" Height="510" MinWidth="620" MinHeight="490"
        ResizeMode="CanResize" WindowStartupLocation="CenterOwner"
        Background="#121A25" Foreground="#EEF4FB" FontFamily="Segoe UI" FontSize="13">
    <Grid Margin="20">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>
        <TextBlock Text="Edit sensitivity label" FontSize="21" FontWeight="Bold"/>
        <TextBlock x:Name="TxtCurrent" Grid.Row="1" Margin="0,12,0,14" Foreground="#AFC0D4" TextWrapping="Wrap"/>
        <StackPanel Grid.Row="2">
            <TextBlock Text="New display name" FontWeight="SemiBold"/>
            <TextBox x:Name="TxtDisplayName" Margin="0,5,0,13" Padding="8,6" Background="#F7F9FC" Foreground="#111111"/>
            <TextBlock Text="Priority" FontWeight="SemiBold"/>
            <TextBox x:Name="TxtPriority" Margin="0,5,0,0" Padding="8,6" Background="#F7F9FC" Foreground="#111111"/>
        </StackPanel>
        <Border Grid.Row="3" Margin="0,15,0,0" Padding="12" CornerRadius="4" Background="#0C2438" BorderBrush="#28587C" BorderThickness="1">
            <StackPanel>
                <TextBlock Text="How Microsoft interprets priority" FontWeight="Bold" Foreground="#7CC4FF"/>
                <TextBlock Margin="0,5,0,0" TextWrapping="Wrap"
                           Text="Purview shows priority 0 at the top and calls it the lowest priority. Larger numbers appear lower in the list and are treated as higher priority. This is why Microsoft's 'Move to the top (lowest priority)' wording can feel reversed. Use a unique whole number and review the final order after saving."/>
            </StackPanel>
        </Border>
        <TextBlock Grid.Row="4" Margin="0,13,0,0" Foreground="#9DAFC3" TextWrapping="Wrap"
                   Text="You may change the display name, the priority, or both. The label's internal name, GUID, and immutable identity are preserved."/>
        <StackPanel Grid.Row="5" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,18,0,0">
            <Button x:Name="BtnCancel" Content="CANCEL" MinWidth="110" Padding="13,8" Margin="0,0,9,0"/>
            <Button x:Name="BtnSave" Content="SAVE CHANGES" MinWidth="145" Padding="13,8" Background="#1976D2" Foreground="White" FontWeight="Bold"/>
        </StackPanel>
    </Grid>
</Window>
'@
    $dialogReader = [System.Xml.XmlNodeReader]::new($dialogXaml)
    $dialog = [Windows.Markup.XamlReader]::Load($dialogReader)
    $dialogReader.Close()
    $dialog.Owner = $Window
    $txtCurrent = $dialog.FindName('TxtCurrent')
    $txtDisplayName = $dialog.FindName('TxtDisplayName')
    $txtPriority = $dialog.FindName('TxtPriority')
    $btnCancel = $dialog.FindName('BtnCancel')
    $btnSave = $dialog.FindName('BtnSave')

    $txtCurrent.Text = "Current display name: $($Row.DisplayName)`nCurrent priority: $($Row.Priority)`nInternal identity: $($Row.Identity)"
    $txtDisplayName.Text = $Row.DisplayName
    $txtPriority.Text = [string]$Row.Priority
    $btnCancel.Add_Click({ $dialog.DialogResult = $false; $dialog.Close() })
    $btnSave.Add_Click({
        $priorityValue = 0
        if (-not [int]::TryParse($txtPriority.Text.Trim(), [ref]$priorityValue) -or $priorityValue -lt 0) {
            [Windows.MessageBox]::Show($dialog, 'Priority must be a non-negative 32-bit whole number.', 'Invalid priority', 'OK', 'Warning') | Out-Null
            return
        }
        if ([string]::IsNullOrWhiteSpace($txtDisplayName.Text)) {
            [Windows.MessageBox]::Show($dialog, 'Display name cannot be blank.', 'Invalid display name', 'OK', 'Warning') | Out-Null
            return
        }
        $dialog.Tag = [pscustomobject]@{ DisplayName = $txtDisplayName.Text.Trim(); Priority = $priorityValue }
        $dialog.DialogResult = $true
        $dialog.Close()
    })

    if ($dialog.ShowDialog() -eq $true) {
        $changes = $dialog.Tag
        $parameters = @{ Identity = $Row.Identity; ErrorAction = 'Stop' }
        if ($changes.DisplayName -ne $Row.DisplayName) { $parameters.DisplayName = $changes.DisplayName }
        if ([string]$changes.Priority -ne [string]$Row.Priority) { $parameters.Priority = $changes.Priority }
        if ($parameters.Count -eq 2) {
            Write-Activity -Level WARN 'No display-name or priority change was entered.'
            return
        }
        Set-Label @parameters
        Write-Activity -Level OK -Message ("SUBMITTED LABEL UPDATE: {0}" -f $Row.DisplayName)
        Start-Sleep -Seconds 2
        Scan-Purview
    }
}

function Export-Snapshot {
    if (-not $State.Connected -or -not $State.LastScan) {
        Write-Activity -Level WARN 'Connect and scan before exporting a snapshot.'
        return
    }
    $dialog = [Microsoft.Win32.SaveFileDialog]::new()
    $dialog.Title = 'Export Purview label snapshot'
    $dialog.Filter = 'JSON snapshot (*.json)|*.json|All files (*.*)|*.*'
    $dialog.FileName = 'ProtectionSets-Purview-Snapshot-{0}.json' -f (Get-Date -Format 'yyyyMMdd-HHmmss')
    if ($dialog.ShowDialog($Window) -ne $true) { return }

    $snapshot = [ordered]@{
        GeneratedAt = (Get-Date).ToString('o')
        Tool        = 'ProtectionSets | Purview Sensitivity Label Cleanup'
        Labels      = @($State.LabelRows | Select-Object DisplayName,Name,ObjectType,ParentDisplayName,CreatedBy,Priority,Guid,Identity)
        Policies    = @($State.PolicyRows | Select-Object Name,CreatedBy,LabelCount,Guid,Identity,Labels)
    }
    $snapshot | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $dialog.FileName -Encoding utf8
    Write-Activity -Level OK -Message ("Snapshot exported: {0}" -f $dialog.FileName)
}

function Show-HelpDialog {
    [xml]$helpXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="ProtectionSets | Help" Width="790" Height="700" MinWidth="650" MinHeight="520"
        WindowStartupLocation="CenterOwner" Background="#121A25" Foreground="#ECF3FA"
        FontFamily="Segoe UI" FontSize="13">
    <Grid Margin="18">
        <Grid.RowDefinitions><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
        <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel Margin="3">
                <TextBlock Text="ProtectionSets | Purview Sensitivity Label Cleanup" FontSize="22" FontWeight="Bold"/>
                <TextBlock Margin="0,6,0,16" Foreground="#78BEFF" TextWrapping="Wrap"
                           Text="Review, unpublish, remove publishing policies, delete unwanted labels or label groups, and rename or reprioritize labels."/>

                <TextBlock Text="Recommended order" FontSize="17" FontWeight="Bold"/>
                <TextBlock Margin="0,5,0,14" TextWrapping="Wrap"
                           Text="CONNECT → 1. Unpublish → 2. Remove publishing policies if required → 3. Delete groups and labels. Export a snapshot before destructive work. Each completed operation refreshes the displayed results."/>

                <TextBlock Text="Top-row navigation" FontSize="17" FontWeight="Bold"/>
                <TextBlock Margin="0,5,0,14" TextWrapping="Wrap"
                           Text="Buttons 1, 2, 3, and RENAME switch the content panel below the toolbar. There is no second row of tabs. CONNECT establishes the Purview session on first use and refreshes it afterward. EXPORT writes the latest scan to JSON. READY turns orange and reads PROCESSING while work is running."/>

                <TextBlock Text="1. Unpublish Labels &amp; Groups" FontSize="17" FontWeight="Bold"/>
                <TextBlock Margin="0,5,0,14" TextWrapping="Wrap"
                           Text="Select multiple rows with Ctrl-click or Shift-click. Unpublish Selected Labels removes matching references from publishing policies. Unpublish Groups + Children expands detected group membership before updating policies."/>

                <TextBlock Text="2. Publishing Policies" FontSize="17" FontWeight="Bold"/>
                <TextBlock Margin="0,5,0,14" TextWrapping="Wrap"
                           Text="Shows discovered publishing policies. Delete Selected Policies submits removal without a confirmation prompt, then checks whether Purview still exposes the policy. Backend propagation can be delayed."/>

                <TextBlock Text="3. Delete Groups &amp; Labels" FontSize="17" FontWeight="Bold"/>
                <TextBlock Margin="0,5,0,14" TextWrapping="Wrap"
                           Text="Delete Selected Labels removes selected items that are not still published. Delete Groups + Children removes detected members first, verifies their removal, and then removes the empty group. Empty modern groups are valid targets even if no ParentId relationship is exposed."/>

                <TextBlock Text="Rename Sensitivity Labels" FontSize="17" FontWeight="Bold"/>
                <TextBlock Margin="0,5,0,14" TextWrapping="Wrap"
                           Text="Select one sensitivity label to change its display name, priority, or both. Priority 0 appears at the top and is called the lowest priority by Microsoft; larger numbers appear lower and are treated as higher priority. Internal identity and GUID remain unchanged."/>

                <TextBlock Text="Result words" FontSize="17" FontWeight="Bold"/>
                <TextBlock Margin="0,5,0,14" TextWrapping="Wrap"
                           Text="SUBMITTED means Purview accepted the command. VERIFIED means a later query no longer found the object. PENDING means it remained visible after the verification window. BLOCKED means a publishing dependency remains. SKIPPED means the tool avoided an unsafe order. FAILED contains the returned error."/>

                <TextBlock Text="Created by" FontSize="17" FontWeight="Bold"/>
                <TextBlock Margin="0,5,0,14" TextWrapping="Wrap"
                           Text="The Created by column is shown in every view. Purview does not expose creator information consistently, so the tool displays 'Not exposed by Purview' rather than guessing."/>

                <TextBlock Text="Requirements and safeguards" FontSize="17" FontWeight="Bold"/>
                <TextBlock Margin="0,5,0,5" TextWrapping="Wrap"
                           Text="Run on Windows with PowerShell 7, the ExchangeOnlineManagement module, and appropriate Purview permissions. No automatic cleanup occurs. Deletion actions intentionally have no confirmation prompt. Review selections and export a snapshot first."/>
            </StackPanel>
        </ScrollViewer>
        <Button x:Name="BtnClose" Grid.Row="1" Content="CLOSE" HorizontalAlignment="Right" MinWidth="120"
                Padding="14,8" Margin="0,14,0,0" Background="#1976D2" Foreground="White" FontWeight="Bold"/>
    </Grid>
</Window>
'@
    $helpReader = [System.Xml.XmlNodeReader]::new($helpXaml)
    $help = [Windows.Markup.XamlReader]::Load($helpReader)
    $helpReader.Close()
    $help.Owner = $Window
    $help.FindName('BtnClose').Add_Click({ $help.Close() })
    [void]$help.ShowDialog()
}

$BtnConnect.Add_Click({ Invoke-Operation -Description 'Connecting to Purview or refreshing the current scan...' -Action { Connect-OrRefresh } })
$BtnNav1.Add_Click({ Set-ActivePanel 'Unpublish' })
$BtnNav2.Add_Click({ Set-ActivePanel 'Policies' })
$BtnNav3.Add_Click({ Set-ActivePanel 'Delete' })
$BtnNavRename.Add_Click({ Set-ActivePanel 'Rename' })
$BtnExport.Add_Click({ Invoke-Operation -Description 'Exporting the current snapshot...' -Action { Export-Snapshot } })
$BtnHelp.Add_Click({ Show-HelpDialog })
$BtnExit.Add_Click({ $Window.Close() })

$BtnUnpublishLabels.Add_Click({
    $selected = @(Get-SelectedRows $GridUnpublish)
    Invoke-Operation -Description 'Unpublishing selected sensitivity labels...' -Action { Invoke-Unpublish -SelectedRows $selected }
})
$BtnUnpublishGroups.Add_Click({
    $selected = @(Get-SelectedRows $GridUnpublish)
    Invoke-Operation -Description 'Unpublishing selected groups and their members...' -Action { Invoke-Unpublish -SelectedRows $selected -IncludeChildren }
})
$BtnDeletePolicies.Add_Click({
    $selected = @(Get-SelectedRows $GridPolicies)
    Invoke-Operation -Description 'Deleting selected publishing policies and verifying results...' -Action { Invoke-DeletePolicies -Rows $selected }
})
$BtnDeleteLabels.Add_Click({
    $selected = @(Get-SelectedRows $GridDelete)
    Invoke-Operation -Description 'Deleting selected sensitivity labels and verifying results...' -Action { Invoke-DeleteLabels -Rows $selected }
})
$BtnDeleteGroups.Add_Click({
    $selected = @(Get-SelectedRows $GridDelete)
    Invoke-Operation -Description 'Deleting selected label groups, members first...' -Action { Invoke-DeleteGroups -Rows $selected }
})
$BtnEditLabel.Add_Click({
    $selected = @(Get-SelectedRows $GridRename)
    if ($selected.Count -ne 1) {
        Write-Activity -Level WARN 'Select exactly one sensitivity label to edit.'
        return
    }
    Invoke-Operation -Description 'Updating the selected sensitivity label...' -Action { Show-EditLabelDialog -Row $selected[0] }
})

$Window.Add_Closing({
    try {
        if (Get-Command Disconnect-ExchangeOnline -ErrorAction SilentlyContinue) {
            Disconnect-ExchangeOnline -Confirm:$false -ErrorAction SilentlyContinue | Out-Null
        }
    } catch { }
})

Set-ActivePanel 'Unpublish'
Write-Activity 'Ready. Use Connect, then follow buttons 1 through 3. Rename Sensitivity Labels is available from the top row.'
Write-Activity -Level WARN 'Ctrl/Shift-click enables bulk selection. Destructive actions have no confirmation prompts; export a snapshot first.'
[void]$Window.ShowDialog()
