# Offline UI smoke test. No elevation, downloads, installers or settings changes.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$source = [IO.File]::ReadAllText("$root\Copper.ps1")
$first = $source.IndexOf('$sync = [Hashtable]::Synchronized')
$last = $source.LastIndexOf('[void]$script:window.ShowDialog()')
if ($first -lt 0 -or $last -le $first) { throw 'Missing build boundaries' }
$body = $source.Substring($first,$last-$first).Replace('try { Start-IconPreloader }','try { $sync.IconDownloadsReady = $true }')
$env:LOCALAPPDATA = Join-Path $env:TEMP ([guid]::NewGuid())
$isAdmin = $false
. ([scriptblock]::Create($body)) *> $null
$ErrorActionPreference = 'Stop'
if (!$script:ViewHome -or $script:StatTotal.Text -ne '280' -or $script:AppsBuilt) { throw 'Home initialization failed' }
function Click-Control($widget) {
    $widget.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
}
if ($script:window.FindName('BtnNavLicense') -or $script:window.FindName('ViewLicense')) { throw 'Removed license page is still present' }
if (!$script:ViewHardware -or !$script:BtnNavHardware -or !$script:HardwareGrid) { throw 'Hardware view missing' }
$sampleHardware = @{
    Time = '28.12.2026 12:00'
    Sections = @(
        @{ Title = 'CPU'; Rows = @(@{ Label = 'Name'; Value = 'Test CPU' }, @{ Label = 'Cores'; Value = '8 / 16' }) }
        @{ Title = 'Memory'; Rows = @(@{ Label = 'Total'; Value = '16.0 GB' }) }
    )
}
Receive-CopperMessage @{ Kind = 'hardware'; Data = $sampleHardware }
if ($script:HardwareGrid.Children.Count -ne 2) { throw "Hardware cards: $($script:HardwareGrid.Children.Count)" }
$hardwareReport = Get-HardwareReportText
if ($hardwareReport -notmatch 'Test CPU' -or $hardwareReport -notmatch '\[Memory\]') { throw 'Hardware report failed' }
$sync.IsBusy = $true
Click-Control $script:BtnNavHardware
$sync.IsBusy = $false
if ($script:ActiveTab -ne 'Hardware' -or $script:ViewHardware.Visibility -ne 'Visible') { throw 'Hardware tab failed' }
$watch = [Diagnostics.Stopwatch]::StartNew()
Click-Control $script:OpenCatalog
$script:MainStackPanel.Measure([Windows.Size]::new(640,420))
$script:MainStackPanel.Arrange([Windows.Rect]::new(0,0,640,420))
if ($script:ActiveTab -ne 'Apps' -or $script:AppCheckboxes.Count -lt 270 -or $script:AppCards.Count -gt 60) { throw "Cards: $($script:AppCards.Count)" }
foreach ($slot in $script:AppCategoryGroups[0].Cards[0..7].Card) {
    $slot.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.FrameworkElement]::LoadedEvent))
    if (!$slot.Child) { throw 'Empty visible card' }
}
Write-Host "First eight cards: $($watch.ElapsedMilliseconds) ms"
$script:SelectedApps['Git.Git'] = $true
$script:Favorites = @('Valve.Steam')
$sync.ScanTime = Get-Date
$sync.UpdatesOK = $true
$sync.InstalledApps['Valve.Steam'] = $true
$sync.Available['Valve.Steam'] = $true
foreach ($key in 'SELECTED','FAVORITES','UPDATES','INSTALLED') {
    Open-CopperFilter $key
    if ($script:AppCheckboxes.Count -ne 1) { throw "$key count: $($script:AppCheckboxes.Count)" }
    if ($key -eq 'SELECTED') {
        $slot = $script:MainStackPanel.Items[1].Children[0]
        $slot.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.FrameworkElement]::LoadedEvent))
        if (!$script:AllAppCheckboxes['Git.Git'].IsChecked) { throw 'Deferred selection lost' }
    }
}
Open-CopperFilter MISSING
if ($script:AppCheckboxes.ContainsKey('Valve.Steam')) { throw 'Installed package incorrectly shown' }
Click-Control $script:ShowQueue
$script:QueueItems = @(@{Id='Git.Git';Name='Git'})
Receive-CopperMessage @{Kind='row';Index=0;Text='Hata';Failed=$true}
Receive-CopperMessage @{Kind='finished'}
if (!$script:RetryQueue.IsEnabled -or $script:ActiveTab -ne 'Home') { throw 'Queue failure' }
Receive-CopperMessage @{Kind='report';Title='Test';Text='OK'}
if ($script:ReportBody.Text -ne 'OK') { throw 'Report failure' }
Start-BackgroundTask 'Test' @{} {
    $sync.UiQueue.Enqueue(@{Kind='report';Title='Test';Text='Ready'})
}
if (!$script:CopperJob.Handle.AsyncWaitHandle.WaitOne(10000)) { throw 'Background job timeout' }
while ($sync.UiQueue.Count) { Receive-CopperMessage $sync.UiQueue.Dequeue() }
Complete-CopperJob
if ($sync.IsBusy -or $script:ReportBody.Text -ne 'Ready') { throw 'Background job failed' }

# Run the package loop with a simulated package manager and synthetic rows.
function Confirm-CopperPlan { return $true }
function Test-WingetAvailable { return $true }
function Start-BackgroundTask($TaskName,$Params,$WorkBlock) {
    function Log-Bg {}
    function Status-Bg {}
    function Refresh-InstalledAppsBg {}
    function winget {
        $script:ran += $args[2]
        $script:LASTEXITCODE = if ($args[2] -eq 'B') { 1 } else { 0 }
        if ($args[2] -eq 'C') { $sync.CancelQueue = $true }
    }
    & $WorkBlock $Params
}
$script:ran = @()
$sync.InstalledApps['A'] = $true
$items = @('A','B','C','D' | ForEach-Object { [pscustomobject]@{Id=$_;Name=$_} })
Start-PackageQueue install $items
while ($sync.UiQueue.Count) { Receive-CopperMessage $sync.UiQueue.Dequeue() }
if (($script:ran -join ',') -ne 'B,C' -or !$script:QueueFailed['B'] -or $script:QueueRows.Items[3] -notlike 'Iptal*') {
    throw "Skip, retry or cancellation failed: $script:ran"
}
# Only exercise FileExt, with a fake key and intercepted write operations.
$script:TweakCheckboxes = @{Tweak_FileExt=[pscustomobject]@{IsChecked=$true; IsEnabled=$true}}
$script:TrackedTweaks = @{Tweak_FileExt=@('Mock:Test','HideFileExt',0)}
function Start-BackgroundTask($TaskName,$Params,$WorkBlock) {
    function Log-Bg {}
    function Status-Bg {}
    function Test-Path { return $true }
    function Get-Item {
        $reg = [pscustomobject]@{}
        $reg | Add-Member ScriptMethod GetValueNames { @('HideFileExt') }
        $reg | Add-Member ScriptMethod GetValueKind { 'DWord' }
        $reg | Add-Member ScriptMethod GetValue { $script:mockValue }
        return $reg
    }
    function Set-RegSafe($path,$name,$kind,$value) { $script:mockValue = $value }
    function New-ItemProperty($LiteralPath,$Name,$PropertyType,$Value,[switch]$Force,$ErrorAction) {
        $script:mockValue = $Value
    }
    & $WorkBlock $Params
}
$script:mockValue = 1
Invoke-SelectedTweaks $false
if ($script:mockValue -ne 0) { throw 'Mock tweak failed' }
Invoke-SelectedTweaks $false
Invoke-SelectedTweaks $true
if ($script:mockValue -ne 1) { throw 'Snapshot restore failed' }
$script:IconRefreshTimer.Stop()
$script:window.Close()
Write-Host '[OK] Offline WPF home, filters, queue, reports'
