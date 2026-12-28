# Dashboard controls and shared UI helpers
foreach ($name in ('ViewHome BtnNavHome HomeSystem StatTotal StatInstalled StatUpdates OpenCatalog HomeScan OpenUpdates CheckRelease ScanNote StopQueue RetryQueue History QueueRows Hardware Storage Battery Errors Startup Cleanup Network DnsBench OpenDns ReportTitle ReportBody CleanNow SaveUpdate SaveReport AccentDefault AccentMint AccentBlue AccentLilac SaveSet LoadSet ShowQueue Notice' -split ' ')) {
    $control = $script:window.FindName($name)
    if (!$control) { throw "Missing control: $name" }
    Set-Variable -Scope Script -Name $name -Value $control
}

function Save-CopperOption($key,$value) {
    $settings = Read-CopperSettings
    if (!$settings) { $settings = [pscustomobject]@{} }
    $settings | Add-Member -NotePropertyName $key -NotePropertyValue $value -Force
    if (!(Save-CopperSettings $settings)) { Write-UiLog '[!] Tercih kaydedilemedi.' }
}

function Update-CopperStats {
    $script:StatTotal.Text = "$script:TotalAppCount"
    if ($sync.ScanTime) {
        $script:StatInstalled.Text = [string]$sync.InstalledApps.Count
        $script:StatUpdates.Text = if ($sync.UpdatesOK) { [string]$sync.Available.Count } else { '?' }
        $script:ScanNote.Text = Decode-U ("Son tarama " + $sync.ScanTime.ToString('HH:mm') + '   /   Katalogdaki winget e\u015fle\u015fmeleri')
    }
}

function Confirm-CopperPlan($title,$lines) {
    $dialog = New-Object Windows.Window
    $dialog.Owner = $script:window
    $dialog.WindowStartupLocation = 'CenterOwner'
    $dialog.Title = "Copper / $title"
    $dialog.Width = 470
    $dialog.Height = 440
    $dialog.Background = $script:window.Resources['CardBg']
    $panel = New-Object Windows.Controls.DockPanel
    $panel.Margin = '18'
    $dialog.Content = $panel
    $actions = New-Object Windows.Controls.StackPanel
    $actions.Orientation = 'Horizontal'
    $actions.HorizontalAlignment = 'Right'
    [Windows.Controls.DockPanel]::SetDock($actions,'Bottom')
    [void]$panel.Children.Add($actions)
    foreach ($caption in 'Vazgec','Onayla') {
        $button = New-Object Windows.Controls.Button
        $button.Margin = '8,12,0,0'
        $button.Padding = '16,7'
        $button.Content = $caption
        $button.IsCancel = $caption -eq 'Vazgec'
        $button.Add_Click({param($sender,$e) $dialog.DialogResult = !$sender.IsCancel })
        [void]$actions.Children.Add($button)
    }
    $body = New-Object Windows.Controls.TextBox
    $body.IsReadOnly = $true
    $body.Background = $dialog.Background
    $body.Foreground = Get-Brush '#FAFAFA'
    $body.BorderThickness = '0'
    $body.VerticalScrollBarVisibility = 'Auto'
    $body.TextWrapping = 'Wrap'
    $body.Text = "$title`r`n`r`n" + ($lines -join "`r`n")
    [void]$panel.Children.Add($body)
    return $dialog.ShowDialog()
}

function Open-CopperFilter($key) {
    if (($key -eq 'MISSING' -and !$sync.ScanTime) -or ($key -eq 'UPDATES' -and !$sync.UpdatesOK)) {
        Write-UiLog '[!] Once uygulamalari tarayin.'
        return
    }
    $script:ActiveCategory = $key
    $script:TxtSearch.Text = ''
    Switch-Tab Apps
    Update-CategoryPillStyles
    Apply-AppFilter
}

function Add-CopperAppMenu($card,$app,$label) {
    $menu = New-Object Windows.Controls.ContextMenu
    $fav = New-Object Windows.Controls.MenuItem
    $fav.Tag = @{Id=$app.Id; Label=$label}
    $fav.Header = 'Favori'
    $fav.IsCheckable = $true
    $fav.IsChecked = $script:Favorites -contains $app.Id
    if ($fav.IsChecked) { $label.Text = (Decode-U '\u2605 ') + $app.Id }
    $fav.Add_Click({
        param($sender,$eventArgs)
        $id = $sender.Tag.Id
        $script:Favorites = @($script:Favorites | Where-Object { $_ -ne $id })
        $sender.Tag.Label.Text = $id
        if ($sender.IsChecked) {
            $script:Favorites += $id
            $sender.Tag.Label.Text = (Decode-U '\u2605 ') + $id
        }
        Save-CopperOption Favorites $script:Favorites
        if ($script:ActiveCategory -eq 'FAVORITES') { Apply-AppFilter }
    })
    [void]$menu.Items.Add($fav)
    $info = New-Object Windows.Controls.MenuItem
    $info.Header = Decode-U 'Paket bilgileri ve resmi ba\u011flant\u0131lar'
    $info.Tag = $app
    $info.Add_Click({
        param($sender,$eventArgs)
        $entry = $sender.Tag
        if (!(Test-WingetAvailable)) { Write-UiLog $script:WingetMissingMessage; return }
        Switch-Tab Home
        Start-BackgroundTask 'Paket bilgileri' @{Id=$entry.Id; Title=$entry.Name} {
            param($p)
            $argsList = @('show','--id',$p.Id,'--exact','--accept-source-agreements','--disable-interactivity')
            if (Test-StoreProductId $p.Id) { $argsList += @('--source','msstore') }
            $details = (winget @argsList 2>&1 | Out-String).Trim()
            if ($LASTEXITCODE) { $details = "winget: $LASTEXITCODE`n$details" }
            $sync.UiQueue.Enqueue(@{Kind='report';Title=$p.Title;Text=$details})
        }
    })
    [void]$menu.Items.Add($info)
    $card.ContextMenu = $menu
    $card.ToolTip = Decode-U 'Sa\u011f t\u0131k: Favori ve paket ayr\u0131nt\u0131lar\u0131'
}

function Show-CopperReport($title,$text) {
    $script:ReportTitle.Text = $title
    $script:ReportBody.Text = $text
    $script:ReportBody.ScrollToHome()
    $script:ReportBody.BringIntoView()
    $script:CleanNow.Visibility = 'Collapsed'
    $script:SaveUpdate.Visibility = 'Collapsed'
}

function Receive-CopperMessage($msg) {
    switch ($msg.Kind) {
        'row' {
            $item = $script:QueueItems[$msg.Index]
            $script:QueueRows.Items[$msg.Index] = "$($msg.Text)   /   $($item.Name)"
            $script:QueueRows.ScrollIntoView($script:QueueRows.Items[$msg.Index])
            if ($msg.Failed) { $script:QueueFailed[$item.Id] = $item }
        }
        'hardware' {
            $script:HardwareData = $msg.Data
            $script:HardwareLoaded = $true
            Render-Hardware $msg.Data
        }
        'report' {
            Show-CopperReport $msg.Title $msg.Text
            if ($msg.Files.Count) {
                $script:PreviewFiles = $msg.Files
                $script:CleanNow.Visibility = 'Visible'
            }
            if ($msg.Hash) {
                $script:ReleaseHash = $msg.Hash
                $script:SaveUpdate.Visibility = 'Visible'
            }
        }
        'finished' {
            $script:StopQueue.IsEnabled = $false
            $script:RetryQueue.IsEnabled = $script:QueueFailed.Count -gt 0
            Update-CopperTweakStates
        }
    }
}

function Initialize-CopperHome {
    $prefs = Read-CopperSettings
    $auto = $script:window.FindName('AutoCheck')
    $auto.IsChecked = $prefs.AutoCheck -eq $true
    $auto.Add_Click({ param($sender,$e) Save-CopperOption AutoCheck ([bool]$sender.IsChecked) })
    if ($auto.IsChecked) {
        $script:window.Add_ContentRendered({
            if (!$script:ReleaseChecked -and !$sync.IsBusy) {
                $script:ReleaseChecked = $true
                Start-CopperReport CheckRelease 'Copper' $null
            }
        })
    }
    $script:Favorites = @($prefs.Favorites | Where-Object { $_ -in $sync.AllAppIds })
    if ($prefs.Accent -match '^#[0-9a-f]{6}$') {
        $script:AccentOverride = $prefs.Accent
        Set-CopperThemeResources
    }
    $sync.Available = @{}
    $script:QueueFailed = @{}
    $script:StopQueue.IsEnabled = $false
    $script:RetryQueue.IsEnabled = $false
    $script:CleanNow.Visibility = 'Collapsed'
    $script:SaveUpdate.Visibility = 'Collapsed'
    $script:HomeSystem.Text = $script:TxtSysInfo.Text + '   /   ' + $env:COMPUTERNAME
    Update-CopperStats
    Update-CopperTweakStates
    [void]$script:QueueRows.Items.Add((Decode-U 'Hen\u00fcz i\u015flem yok.'))
    $script:HistoryPath = Join-Path (Get-CopperSettingsDir) 'activity.log'
    $script:NoticeTimer = New-Object Windows.Threading.DispatcherTimer
    $script:NoticeTimer.Interval = [timespan]::FromSeconds(6)
    $script:NoticeTimer.Add_Tick({ $script:Notice.Visibility = 'Collapsed'; $script:NoticeTimer.Stop() })
}

$script:BtnNavHome.Add_Click({ Switch-Tab Home })
$script:ShowQueue.Add_Click({ Switch-Tab Home; $script:QueueRows.BringIntoView() })
$script:OpenCatalog.Add_Click({ Open-CopperFilter ALL })
$script:OpenUpdates.Add_Click({ Open-CopperFilter UPDATES })
$script:HomeScan.Add_Click({ Start-BackgroundTask 'Uygulama taramasi' @{} { Refresh-InstalledAppsBg } })
$script:StopQueue.ToolTip = 'Devam eden paketi tamamlar, bekleyenleri iptal eder.'
$script:Network.ToolTip = 'Cloudflare sunucusundan 5 MB indirir ve 1.1.1.1 gecikmesini olcer.'
$script:StopQueue.Add_Click({
    $sync.CancelQueue = $true
    $script:StopQueue.IsEnabled = $false
    Write-UiLog '[!] Calisan paket bitince sira duracak.'
})
$script:RetryQueue.Add_Click({ Start-PackageQueue $script:QueueMode @($script:QueueFailed.Values) })
$script:Startup.Add_Click({ Start-Process 'ms-settings:startupapps' })
$script:OpenDns.Add_Click({ Switch-Tab Features })
$script:History.Add_Click({
    $lines = if (Test-Path -LiteralPath $script:HistoryPath) { Get-Content -LiteralPath $script:HistoryPath -Tail 200 -Encoding UTF8 } else { 'Kayit yok.' }
    Show-CopperReport 'Son 200 islem' ($lines -join "`r`n")
})
foreach ($id in 'AccentDefault','AccentMint','AccentBlue','AccentLilac') {
    $script:window.FindName($id).Add_Click({
        param($sender,$e)
        $script:AccentOverride = @{AccentMint='#5EEAD4'; AccentBlue='#93C5FD'; AccentLilac='#C4B5FD'}[$sender.Name]
        Save-CopperOption Accent $script:AccentOverride
        Set-CopperThemeResources
    })
}
$script:SaveSet.Add_Click({
    $ids = @((Get-SelectedAppList).Id)
    if (!$ids[0]) { Write-UiLog '[!] Once uygulama secin.'; return }
    $dlg = New-Object Microsoft.Win32.SaveFileDialog
    $dlg.Filter = 'Copper |*.json'
    $dlg.FileName = 'Copper-apps.json'
    if ($dlg.ShowDialog()) {
        try { [IO.File]::WriteAllText($dlg.FileName,(@{Apps=$ids} | ConvertTo-Json)); Write-UiLog '[OK] Liste kaydedildi.' }
        catch { Write-UiLog "[!] $_" }
    }
})
$script:LoadSet.Add_Click({
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Filter = 'Copper |*.json'
    if (!$dlg.ShowDialog()) { return }
    try {
        $ids = @(([IO.File]::ReadAllText($dlg.FileName) | ConvertFrom-Json -ErrorAction Stop).Apps)
        $valid = @($sync.AllAppIds | Where-Object { $_ -in $ids })
        if (!$valid.Count) { throw 'Katalogda eslesme yok.' }
        foreach ($id in $valid) {
            $script:SelectedApps[$id] = $true
            if ($script:AllAppCheckboxes.ContainsKey($id)) { $script:AllAppCheckboxes[$id].IsChecked = $true }
        }
        Open-CopperFilter SELECTED
        Write-UiLog "[OK] $($valid.Count) uygulama listeye eklendi."
    } catch { Write-UiLog "[!] $_" }
})
$script:SaveReport.Add_Click({
    $dlg = New-Object Microsoft.Win32.SaveFileDialog
    $dlg.Filter = 'Metin |*.txt'
    $dlg.FileName = 'Copper.txt'
    if ($dlg.ShowDialog()) {
        try { [IO.File]::WriteAllText($dlg.FileName,$script:ReportBody.Text) }
        catch { Write-UiLog "[!] $_" }
    }
})

# Reports run off the dispatcher. Files are never opened or executed automatically.
function Start-CopperReport($kind,$title,$data) {
    Start-BackgroundTask $title @{Kind=$kind; Data=$data; Current=$script:CopperHash} {
        param($p)
        $ErrorActionPreference = 'Stop'
        $result = @{Kind='report';Title=$TaskName}
        $base = 'https://raw.githubusercontent.com/evranumut/Copper/main/'
        try {
            $lines = switch ($p.Kind) {
                'Hardware' {
                    (Get-CimInstance Win32_Processor).Name
                    (Get-CimInstance Win32_VideoController).Name
                    Get-CimInstance Win32_PnPSignedDriver | Where-Object DeviceName |
                        Sort-Object DeviceName | ForEach-Object { "$($_.DeviceName) / $($_.DriverVersion)" }
                }
                'Storage' {
                    Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object {
                        '{0}    {1:N1} / {2:N1} GB bos' -f $_.DeviceID,($_.FreeSpace/1GB),($_.Size/1GB)
                    }
                    try {
                        Get-PhysicalDisk | ForEach-Object { "$($_.FriendlyName) / $($_.MediaType) / $($_.HealthStatus)" }
                    } catch { "Disk sagligi okunamadi: $_" }
                }
                'Battery' {
                    $batteries = @(Get-CimInstance Win32_Battery)
                    if (!$batteries.Count) { 'Pil bulunamadi.'; break }
                    foreach ($b in $batteries) { "$($b.Name) / Sarj: %$($b.EstimatedChargeRemaining)" }
                    try {
                        $design = Get-CimInstance -Namespace root/wmi -ClassName BatteryStaticData
                        foreach ($full in Get-CimInstance -Namespace root/wmi -ClassName BatteryFullChargedCapacity) {
                            $spec = $design | Where-Object InstanceName -eq $full.InstanceName | Select-Object -First 1
                            if ($spec.DesignedCapacity -gt 0 -and $full.FullChargedCapacity -gt 0) {
                                'Tam dolum / tasarim: {0} / {1} mWh (%{2:N1})' -f $full.FullChargedCapacity,$spec.DesignedCapacity,(100*$full.FullChargedCapacity/$spec.DesignedCapacity)
                            } else { 'Kapasite verisi yok.' }
                        }
                    } catch { 'Pil kapasitesi okunamadi.' }
                }
                'Errors' {
                    try {
                        Get-WinEvent -FilterHashtable @{LogName='System','Application';Level=1,2;StartTime=(Get-Date).AddDays(-7)} -MaxEvents 20 |
                            ForEach-Object { "$($_.TimeCreated) / $($_.ProviderName) / $($_.Id)`n$($_.Message)`n" }
                    } catch { if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*') { 'Son 7 gunde hata yok.' } else { throw } }
                }
                'Network' {
                    $ping = New-Object Net.NetworkInformation.Ping
                    try {
                        $times = @(1..3 | ForEach-Object { $r=$ping.Send('1.1.1.1',1500); if ($r.Status -eq 'Success') { $r.RoundtripTime } })
                        if ($times.Count) { '1.1.1.1 / {0:N1} ms ({1}/3)' -f ($times | Measure-Object -Average).Average,$times.Count }
                        else { 'Ping yaniti yok.' }
                    } catch { 'Ping olculemedi.' } finally { $ping.Dispose() }
                    $timer = [Diagnostics.Stopwatch]::StartNew()
                    $sample = Invoke-WebRequest 'https://speed.cloudflare.com/__down?bytes=5000000' -UseBasicParsing -TimeoutSec 25
                    $timer.Stop()
                    if ($sample.RawContentLength -ne 5000000) { throw 'Eksik indirme.' }
                    'Cloudflare / 5 MB ornek indirme: {0:N1} Mbit/s' -f (40/$timer.Elapsed.TotalSeconds)
                }
                'DnsBench' {
                    foreach ($server in '1.1.1.1','8.8.8.8','9.9.9.9','94.140.14.14') {
                        $elapsed = @(foreach ($domain in 'example.org','example.com','example.net') {
                            try {
                                $timer = [Diagnostics.Stopwatch]::StartNew()
                                $null = Resolve-DnsName $domain -Server $server -Type A -DnsOnly -QuickTimeout -NoHostsFile
                                $timer.Elapsed.TotalMilliseconds
                            } catch {}
                        })
                        if ($elapsed.Count) { '{0} / {1:N1} ms ({2}/3)' -f $server,($elapsed|Measure-Object -Average).Average,$elapsed.Count }
                        else { "$server / yanit yok" }
                    }
                }
                'Cleanup' {
                    $files = @(Get-ChildItem -LiteralPath $env:TEMP -File -Filter '*.tmp' | Where-Object {
                        $_.LastWriteTime -lt (Get-Date).AddDays(-7) -and !($_.Attributes -band [IO.FileAttributes]::ReparsePoint)
                    } | Select-Object FullName,Length,LastWriteTimeUtc)
                    $result.Files = $files
                    $bytesTotal = 0
                    foreach ($file in $files) { $bytesTotal += $file.Length }
                    '{0} dosya / {1:N2} MB / TEMP, 7 gunden eski .tmp dosyalari' -f $files.Count,($bytesTotal/1MB)
                    foreach ($file in $files) { $file.FullName }
                }
                'CleanNow' {
                    $count = 0
                    foreach ($file in $p.Data) {
                        try {
                            $current = Get-Item -LiteralPath $file.FullName
                            if ($current.DirectoryName -ne [IO.Path]::GetFullPath($env:TEMP).TrimEnd('\') -or
                                $current.Extension -ne '.tmp' -or $current.PSIsContainer -or
                                ($current.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
                                $current.Length -ne $file.Length -or $current.LastWriteTimeUtc -ne $file.LastWriteTimeUtc) { continue }
                            Remove-Item -LiteralPath $current.FullName -ErrorAction Stop
                            $count++
                        } catch { "Atlandi: $($file.FullName)" }
                    }
                    "$count silindi, $($p.Data.Count-$count) atlandi."
                }
                'CheckRelease' {
                    $manifest = Invoke-RestMethod ($base+'release.json') -TimeoutSec 15
                    if ($manifest.sha256 -notmatch '^[0-9A-F]{64}$') { throw 'Gecersiz yayin kaydi.' }
                    if ($p.Current -eq $manifest.sha256) { 'Copper yayindaki surumle ayni.' }
                    else {
                        $result.Hash = $manifest.sha256
                        'Yayindaki dosya farkli. Daha eski bir surum de olabilir. Kaydetme otomatik calistirmaz.'
                    }
                    "GitHub SHA-256: $($manifest.sha256)"
                    "Yerel SHA-256: $($p.Current)"
                }
                'SaveUpdate' {
                    $payload = (Invoke-WebRequest ($base+'Copper.ps1') -UseBasicParsing -TimeoutSec 25).RawContentStream.ToArray()
                    $actual = [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($payload)).Replace('-','')
                    if ($actual -ne $p.Data.Hash) { throw 'SHA-256 uyusmuyor. Kaydedilmedi.' }
                    $stream = [IO.File]::Open($p.Data.Path,'CreateNew','Write','None')
                    try { $stream.Write($payload,0,$payload.Length) } finally { $stream.Dispose() }
                    "SHA-256 dogrulandi. Kaydedildi: $($p.Data.Path)"
                }
            }
            $result.Text = $lines -join "`r`n"
            Log-Bg "[OK] $TaskName"
        } catch {
            $result.Text = $_.Exception.Message
            Log-Bg "[!] $TaskName / $($_.Exception.Message)"
        }
        $sync.UiQueue.Enqueue($result)
    }
}
foreach ($name in 'Hardware','Storage','Battery','Errors','Cleanup','Network','DnsBench','CheckRelease') {
    $script:window.FindName($name).Add_Click({
        param($sender,$e)
        Start-CopperReport $sender.Name $sender.Content $null
    })
}
$script:CleanNow.Add_Click({
    if ($script:PreviewFiles.Count -and (Confirm-CopperPlan 'Kalici olarak silinecek dosyalar' $script:PreviewFiles.FullName)) {
        Start-CopperReport CleanNow 'Gecici dosya temizligi' $script:PreviewFiles
    }
})
$script:SaveUpdate.Add_Click({
    $dlg = New-Object Microsoft.Win32.SaveFileDialog
    $dlg.Filter = 'PowerShell |*.ps1'
    $dlg.FileName = "Copper-$($script:ReleaseHash.Substring(0,8)).ps1"
    if ($dlg.ShowDialog()) {
        if (Test-Path -LiteralPath $dlg.FileName) { Write-UiLog '[!] Yeni bir dosya adi secin.'; return }
        Start-CopperReport SaveUpdate 'Copper' @{Path=$dlg.FileName;Hash=$script:ReleaseHash}
    }
})

# Only simple, single DWORD tweaks use the snapshot path. Registry targets
# always come from this table, never from the saved JSON.
$explorerKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$controlKey = 'HKLM:\SYSTEM\CurrentControlSet\Control'
$script:TrackedTweaks = @{
    Tweak_FileExt = @($explorerKey,'HideFileExt',0)
    Tweak_HiddenFiles = @($explorerKey,'Hidden',1)
    Tweak_TaskbarLeft = @($explorerKey,'TaskbarAl',0)
    Tweak_EndTaskOnTaskbar = @("$explorerKey\TaskbarDeveloperSettings",'TaskbarEndTask',1)
    Tweak_LongPaths = @("$controlKey\FileSystem",'LongPathsEnabled',1)
    Tweak_UTC = @("$controlKey\TimeZoneInformation",'RealTimeIsUniversal',1)
    Tweak_HAGS = @("$controlKey\GraphicsDrivers",'HwSchMode',2)
    Tweak_PowerThrottling = @("$controlKey\Power\PowerThrottling",'PowerThrottlingOff',1)
    Tweak_FastStartup = @("$controlKey\Session Manager\Power",'HiberbootEnabled',0)
    Tweak_MultiplaneOverlay = @('HKLM:\SOFTWARE\Microsoft\Windows\Dwm','OverlayTestMode',5)
    Tweak_StorageSense = @('HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy','01',0)
    Tweak_DisableNotifications = @('HKCU:\Software\Policies\Microsoft\Windows\Explorer','DisableNotificationCenter',1)
}
function Update-CopperTweakStates {
    try { $build = [int](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue).CurrentBuildNumber } catch { $build = 0 }
    foreach ($id in $script:TweakCheckboxes.Keys) {
        $box = $script:TweakCheckboxes[$id]
        $risk = if ($id -match 'BitLocker|Remove|DeepOneDrive|Services|DisableIPv6|DiskCleanup|BlockAdobe|S3Sleep|S0Standby|PeripheralBlock') { 'Yuksek risk' }
                elseif ($id -match 'FileExt|HiddenFiles|DarkMode|TaskbarLeft|RestorePoint') { 'Dusuk risk' } else { 'Orta risk' }
        $state = 'Elle kontrol'
        $spec = $script:TrackedTweaks[$id]
        if ($spec) {
            try { $current = Get-ItemPropertyValue -LiteralPath $spec[0] -Name $spec[1] -ErrorAction Stop }
            catch { $current = $null }
            $state = if ($null -eq $current) { 'Belirsiz' } elseif ($current -eq $spec[2]) { 'Uygulandi' } else { 'Farkli' }
        }
        if ($build -and (($build -lt 22000 -and $id -in 'Tweak_TaskbarLeft','Tweak_RemoveWidgets','Tweak_RemoveHomeGallery','Tweak_BatteryPct','Tweak_HideSettingsHome') -or ($build -lt 22621 -and $id -eq 'Tweak_EndTaskOnTaskbar'))) {
            $state = 'Bu surumde desteklenmiyor'
            $box.IsChecked = $false
            $box.IsEnabled = $false
            $script:TweakCards[$id].IsEnabled = $false
        }
        $desc = $script:TweakCards[$id].Child.Children[1]
        $desc.Text = "$risk  /  $state  -  " + (Decode-U $box.Tag.Desc)
    }
}
