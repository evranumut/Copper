# Local inventory and Windows servicing. No calls into the activation script.
$script:ViewLicense = $script:window.FindName('ViewLicense')
$script:BtnNavLicense = $script:window.FindName('BtnNavLicense')
$script:BtnNavLicense.Add_Click({ Switch-Tab License })
$script:LicenseReport = $script:window.FindName('LicenseReport')
$script:LicenseSummary = $script:window.FindName('LicenseSummary')
$script:LicenseSave = $script:window.FindName('LicenseSave')

function Show-LicenseResult($msg) {
    $script:LicenseSummary.Text = Decode-U $msg.Title
    $script:LicenseReport.Text = Decode-U $msg.Text
    $script:LicenseReport.ScrollToHome()
    $script:LicenseSave.IsEnabled = $true
}

$script:LicenseSave.Add_Click({
    $dlg = New-Object Microsoft.Win32.SaveFileDialog
    $dlg.Filter = 'PETRA |*.txt'
    $dlg.FileName = "PETRA-Lisans-$(Get-Date -Format yyyyMMdd-HHmmss).txt"
    if ($dlg.ShowDialog($script:window)) {
        try {
            [IO.File]::WriteAllText($dlg.FileName, ($script:LicenseSummary.Text + [Environment]::NewLine + $script:LicenseReport.Text),[Text.Encoding]::UTF8)
            Write-UiLog '[OK] Lisans raporu kaydedildi.'
        } catch { Write-UiLog "[!] $_" }
    }
})
foreach ($link in @{
    LicenseWindows='ms-settings:activation'
    LicenseOffice='https://account.microsoft.com/services'
    LicenseApps='ms-settings:appsfeatures'
}.GetEnumerator()) {
    $button = $script:window.FindName($link.Key)
    $button.Tag = $link.Value
    $button.Add_Click({
        param($sender,$e)
        try { Start-Process -FilePath $sender.Tag -ErrorAction Stop } catch { Write-UiLog "[!] $_" }
    })
}

$script:LicenseWorker = {
    param($p)
    $ErrorActionPreference = 'Stop'
    $lines = [Collections.Generic.List[string]]::new()
    $warnings = 0
    function Add-Product($item) {
        $states = @('Lisanss\u0131z','Lisansl\u0131','\u0130lk kullan\u0131m s\u00fcresi','Ek kullan\u0131m s\u00fcresi',
                    'Orijinallik do\u011frulama s\u00fcresi','Bildirim modunda','Uzat\u0131lm\u0131\u015f s\u00fcre')
        $state = 'Bilinmiyor'
        if ($null -ne $item.LicenseStatus -and [int]$item.LicenseStatus -in 0..6) {
            $state = $states[[int]$item.LicenseStatus]
        }
        $lines.Add("$($item.Name)  /  $state")
        if ($item.Description) { $lines.Add("Kanal bilgisi: $($item.Description)") }
        if ($item.GracePeriodRemaining -gt 0) {
            $lines.Add("Bildirilen kalan s\u00fcre: $($item.GracePeriodRemaining) dakika")
        }
        if ($item.LicenseStatusReason) {
            $lines.Add(('Durum kodu: 0x{0:X8}' -f $item.LicenseStatusReason))
        }
    }
    try {
        switch ($p.Action) {
            'LicenseScan' {
                Status-Bg 'Windows ve Office' 15
                $lines.Add('WINDOWS')
                try {
                    $os = Get-CimInstance Win32_OperatingSystem -OperationTimeoutSec 10
                    $lines.Add("$($os.Caption) / $($os.OSArchitecture) / $($os.Version)")
                    $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
                    $lines.Add("S\u00fcr\u00fcm: $($cv.DisplayVersion) / $($cv.EditionID) / $($os.BuildNumber).$($cv.UBR)")
                } catch { $warnings++; $lines.Add('Windows s\u00fcr\u00fcm\u00fc okunamad\u0131.') }
                $products = @()
                try {
                    $products = @(Get-CimInstance SoftwareLicensingProduct -Filter 'PartialProductKey IS NOT NULL' -Property Name,Description,ApplicationID,LicenseStatus,LicenseStatusReason,GracePeriodRemaining -OperationTimeoutSec 20)
                    $windows = @($products | Where-Object ApplicationID -eq '55c92734-d682-4d71-983e-d6ec3f16059f')
                    foreach ($entry in $windows) { Add-Product $entry }
                    if (!$windows.Count) { $lines.Add('Windows lisans kayd\u0131 bulunamad\u0131.') }
                } catch { $warnings++; $lines.Add('Lisans sa\u011flay\u0131c\u0131s\u0131 yan\u0131t vermedi. WMI do\u011frulamas\u0131n\u0131 deneyin.') }
                Status-Bg 'Office' 50
                $lines.Add('')
                $lines.Add('OFFICE')
                $office = @($products | Where-Object { $_.Name -match 'Office|Visio|Project|Microsoft 365' })
                try {
                    $office += @(Get-CimInstance OfficeSoftwareProtectionProduct -Filter 'PartialProductKey IS NOT NULL' -Property Name,Description,LicenseStatus,LicenseStatusReason,GracePeriodRemaining -OperationTimeoutSec 10)
                } catch { $lines.Add('Eski Office lisans sa\u011flay\u0131c\u0131s\u0131na eri\u015filemedi.') }
                foreach ($entry in $office) { Add-Product $entry }
                $hasC2R = $false
                foreach ($root in 'HKLM:\SOFTWARE','HKLM:\SOFTWARE\WOW6432Node') {
                    $key = "$root\Microsoft\Office\ClickToRun\Configuration"
                    if (!(Test-Path -LiteralPath $key)) { continue }
                    $cfg = Get-ItemProperty -LiteralPath $key
                    $hasC2R = $true
                    $lines.Add("\u00dcr\u00fcn: $($cfg.ProductReleaseIds) / $($cfg.Platform) / $($cfg.VersionToReport)")
                    $channel = if ($cfg.UpdateChannel) { $cfg.UpdateChannel } else { $cfg.CDNBaseUrl }
                    if ($channel) {
                        $name = switch -Regex ($channel) {
                            '492350f6-3a01-4f97-b9c0-c7c6ddf67d60' { 'G\u00fcncel' }
                            '55336b82-a18d-4dd6-b5f6-9e5095c314a6' { 'Ayl\u0131k Kurumsal' }
                            '7ffbc6bf-bc32-4f92-8982-f9dd17fd3114' { 'Alt\u0131 Ayl\u0131k Kurumsal' }
                            default { 'Di\u011fer veya \u00f6zel kanal' }
                        }
                        $lines.Add("G\u00fcncelleme kanal\u0131: $name")
                    }
                    break
                }
                if (!$hasC2R) {
                    $seen = @{}
                    foreach ($root in 'HKLM:\SOFTWARE','HKLM:\SOFTWARE\WOW6432Node') {
                        $uninstall = "$root\Microsoft\Windows\CurrentVersion\Uninstall"
                        if (!(Test-Path -LiteralPath $uninstall)) { continue }
                        foreach ($app in Get-ItemProperty "$uninstall\*" -ErrorAction SilentlyContinue) {
                            if ($app.DisplayName -notmatch '^Microsoft (Office|Visio|Project|365)\b' -or $app.SystemComponent -eq 1) { continue }
                            $label = "$($app.DisplayName) / $($app.DisplayVersion)"
                            if (!$seen[$label]) { $lines.Add($label); $seen[$label]=$true }
                        }
                    }
                }
                if (!$office.Count) { $lines.Add('Yerel Office lisans kayd\u0131 bulunamad\u0131. Bu durum lisanss\u0131z oldu\u011fu anlam\u0131na gelmez.') }
                $lines.Add('Microsoft 365 aboneli\u011fini Office > Dosya > Hesap \u00fczerinden do\u011frulay\u0131n.')
                Status-Bg 'Hizmetler' 75
                $lines.Add('')
                $lines.Add('H\u0130ZMETLER')
                foreach ($svc in 'sppsvc','ClipSVC','LicenseManager','Winmgmt','osppsvc','ClickToRunSvc') {
                    try {
                        $service = Get-Service -Name $svc
                        $state = switch ([string]$service.Status) {
                            Running { '\u00c7al\u0131\u015f\u0131yor' }
                            Stopped { 'Durduruldu' }
                            default { [string]$service.Status }
                        }
                        $lines.Add("$svc / $state")
                    } catch { $lines.Add("$svc / Bulunamad\u0131 veya eri\u015filemiyor") }
                }
                $lines.Add('\u0130ste\u011fe ba\u011fl\u0131 hizmetlerin durmas\u0131 tek ba\u015f\u0131na hata de\u011fildir.')
                $lines.Add('')
                $lines.Add('SON 7 G\u00dcN / L\u0130SANS OLAYLARI')
                try {
                    $events = Get-WinEvent -FilterHashtable @{ LogName='Application';ProviderName='Microsoft-Windows-Security-SPP';Level=2,3;StartTime=(Get-Date).AddDays(-7) } -MaxEvents 10
                    foreach ($event in $events) {
                        $code = [regex]::Match([string]$event.Message,'(?i)0x[0-9a-f]{8}').Value
                        $lines.Add("$($event.TimeCreated) / Olay $($event.Id) / $code")
                    }
                } catch {
                    if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*') { $lines.Add('Hata veya uyar\u0131 bulunamad\u0131.') }
                    else { $warnings++; $lines.Add('Olay g\u00fcnl\u00fc\u011f\u00fc okunamad\u0131.') }
                }
            }
            'LicenseLogs' {
                $dest = Join-Path $p.Folder ("PETRA-" + [guid]::NewGuid().ToString('N'))
                [void][IO.Directory]::CreateDirectory($dest)
                foreach ($file in 'CBS\CBS.log','DISM\dism.log') {
                    try {
                        Copy-Item -LiteralPath "$env:SystemRoot\Logs\$file" -Destination $dest
                        $lines.Add("Yedeklendi: $file")
                    } catch { $warnings++; $lines.Add("Kopyalanamad\u0131: $file") }
                }
                $lines.Add($dest)
            }
            'LicenseVerify' {
                $out = & "$env:SystemRoot\System32\wbem\winmgmt.exe" /verifyrepository 2>&1
                if ($LASTEXITCODE) { $warnings++ }
                $lines.Add("WMI do\u011frulama \u00e7\u0131k\u0131\u015f kodu: $LASTEXITCODE")
                $lines.Add(($out -join [Environment]::NewLine))
                $lines.Add('Depo de\u011fi\u015ftirilmedi.')
            }
            'LicenseRepair' {
                Status-Bg 'DISM' 15
                $null = & "$env:SystemRoot\System32\dism.exe" /Online /Cleanup-Image /RestoreHealth /NoRestart
                $lines.Add("DISM \u00e7\u0131k\u0131\u015f kodu: $LASTEXITCODE")
                if ($LASTEXITCODE -ne 0) {
                    $warnings++
                    $lines.Add('SFC ba\u015flat\u0131lmad\u0131. DISM g\u00fcnl\u00fc\u011f\u00fcn\u00fc ve yeniden ba\u015flatma gereksinimini kontrol edin.')
                    break
                }
                Status-Bg 'SFC' 65
                $null = & "$env:SystemRoot\System32\sfc.exe" /scannow
                if ($LASTEXITCODE) { $warnings++ }
                $lines.Add("SFC \u00e7\u0131k\u0131\u015f kodu: $LASTEXITCODE")
                $lines.Add('Ayr\u0131nt\u0131lar i\u00e7in CBS ve DISM g\u00fcnl\u00fcklerini inceleyin.')
            }
        }
    } catch { $warnings++; $lines.Add("\u0130\u015flem kesildi: $($_.Exception.Message)") }
    $summary = "$($p.Title) / $(Get-Date -Format 'dd.MM.yyyy HH:mm')"
    if ($warnings) { $summary += " / $warnings uyar\u0131"; Log-Bg "[!] $summary" }
    else { Log-Bg "[i] $summary" }
    $sync.UiQueue.Enqueue(@{Kind='license';Title=$summary;Text=($lines -join [Environment]::NewLine)})
}
foreach ($id in 'LicenseScan','LicenseVerify','LicenseRepair','LicenseLogs') {
    $script:window.FindName($id).Add_Click({
        param($sender,$e)
        if ($sync.IsBusy) { Write-UiLog '[!] Devam eden islemi bekleyin.'; return }
        $params = @{Action=$sender.Name;Title=$sender.Content}
        if ($sender.Name -eq 'LicenseRepair') {
            if (!(Confirm-Action (Decode-U 'DISM ve SFC Windows sistem dosyalar\u0131n\u0131 de\u011fi\u015ftirebilir ve internet kullanabilir. Onar\u0131m ba\u015flat\u0131ls\u0131n m\u0131?'))) { return }
        }
        if ($sender.Name -eq 'LicenseLogs') {
            $picker = New-Object System.Windows.Forms.FolderBrowserDialog
            try {
                $picker.Description = Decode-U 'CBS ve DISM g\u00fcnl\u00fckleri kullan\u0131c\u0131 adlar\u0131 ve dosya yollar\u0131 i\u00e7erebilir. Yedek klas\u00f6r\u00fcn\u00fc se\u00e7in.'
                if ($picker.ShowDialog() -ne 'OK') { return }
                $params.Folder = $picker.SelectedPath
            } finally { $picker.Dispose() }
        }
        Start-BackgroundTask $sender.Content $params $script:LicenseWorker
    })
}
