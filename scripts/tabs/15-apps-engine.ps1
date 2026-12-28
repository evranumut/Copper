# --- YUKLU UYGULAMALARI TARAMA ---
$script:BtnCheckInstalled.Add_Click({
    Start-BackgroundTask (Decode-U "Yuklu uygulamalar taraniyor...") @{} {
        Refresh-InstalledAppsBg
    }
})

# --- WINGET KUR / KALDIR / GUNCELLE MOTORU ---
function Get-SelectedAppList {
    $list = @()
    foreach ($cat in $script:AppCategories) {
        foreach ($app in $cat.Apps) {
            if ($script:SelectedApps[$app.Id] -eq $true) {
                $list += [pscustomobject]@{ Name = $app.Name; Id = (Resolve-WingetId $app.Id) }
            }
        }
    }
    return $list
}

function Start-PackageQueue([string]$mode, [array]$targets) {
    if ($sync.IsBusy) { Write-UiLog '[!] Devam eden islemi bekleyin.'; return }
    if (!$targets.Count) { Write-UiLog '[!] Uygulama secin.'; return }
    if (!(Test-WingetAvailable)) { Write-UiLog $script:WingetMissingMessage; return }
    $labels = @{install='Kurulum'; uninstall='Kaldirma'; upgrade='Guncelleme'}
    $title = $labels[$mode]
    $items = @($targets | Sort-Object Id -Unique)
    if (!(Confirm-CopperPlan "$title ($($items.Count))" $items.Name)) { return }
    $script:QueueMode = $mode
    $script:QueueItems = $items
    $script:QueueFailed = @{}
    $sync.CancelQueue = $false
    $script:QueueRows.Items.Clear()
    foreach ($item in $items) { [void]$script:QueueRows.Items.Add("Bekliyor   $($item.Name)") }
    Switch-Tab Home
    $script:StopQueue.IsEnabled = $true
    $script:RetryQueue.IsEnabled = $false
    Start-BackgroundTask $title @{Mode=$mode; Apps=$items} {
        param($p)
        $total = $p.Apps.Count
        $failed = 0
        $skips = 0
        $done = 0
        function Row($state) {
            $sync.UiQueue.Enqueue(@{Kind='row'; Index=$i; Text=$state; Failed=($state -like 'Hata*')})
        }
        if ($p.Mode -eq 'install') {
            try { Refresh-InstalledAppsBg } catch {
                for ($i=0; $i -lt $total; $i++) { Row 'Hata / tarama' }
                throw
            }
        }
        for ($i=0; $i -lt $total; $i++) {
            $item = $p.Apps[$i]
            if ($sync.CancelQueue) { Row 'Iptal'; continue }
            if ($p.Mode -eq 'install' -and $sync.InstalledApps[$item.Id]) {
                Row 'Zaten kurulu'
                $skips++
                continue
            }
            Row 'Isleniyor'
            Status-Bg "$TaskName ($($i+1)/$total) $($item.Name)" (5+85*$i/$total)
            $options = @($p.Mode,'--id',$item.Id,'--exact','--silent','--accept-source-agreements','--disable-interactivity')
            if ($p.Mode -ne 'uninstall') { $options += '--accept-package-agreements' }
            if (Test-StoreProductId $item.Id) { $options += @('--source','msstore') }
            try {
                $null = winget @options
                $code = $LASTEXITCODE
                if ($code -eq 0) { Row 'Tamam'; $done++; Log-Bg "[OK] $TaskName / $($item.Name)" }
                elseif ($p.Mode -eq 'upgrade' -and $code -eq -1978335189) { Row 'Guncel'; $skips++ }
                else { throw "winget: $code" }
            } catch {
                Row "Hata / $($_.Exception.Message)"
                $failed++
                Log-Bg "[!] $($item.Name) / $($_.Exception.Message)"
            }
        }
        $tag = if ($failed -or $sync.CancelQueue) { '[!]' } else { '[OK]' }
        Log-Bg "$tag $TaskName / $done tamam, $skips atlandi, $failed hata, $($total-$done-$failed-$skips) iptal"
        if ($done -or $failed) { Refresh-InstalledAppsBg }
    }
}
$script:BtnInstall.Add_Click({ Start-PackageQueue install @(Get-SelectedAppList) })
$script:BtnUninstall.Add_Click({ Start-PackageQueue uninstall @(Get-SelectedAppList) })
$script:BtnUpgradeSelected.Add_Click({ Start-PackageQueue upgrade @(Get-SelectedAppList) })

$script:BtnUpgradeAll.Add_Click({
    if (-not (Test-WingetAvailable)) { Write-UiLog $script:WingetMissingMessage; return }
    if (!(Confirm-Action 'Katalog disindakiler dahil tum winget guncellemeleri uygulanacak. Bu toplu islem tek tek durdurulamaz. Devam edilsin mi?')) { return }
    Start-BackgroundTask (Decode-U "Tum sistem uygulamalari guncelleniyor...") @{} {
        Log-Bg "[*] Winget Upgrade --all baslatildi..."
        winget upgrade --all --include-unknown --silent --accept-package-agreements --accept-source-agreements
        $code = $LASTEXITCODE
        if ($code -eq 0) {
            Log-Bg "[OK] Tum guncellemeler tamamlandi."
        } elseif ($code -eq -1978335189) {
            Log-Bg "[i] Guncellenecek uygulama bulunamadi (tum paketler zaten guncel)."
        } else {
            Log-Bg ("[!] Guncelleme tamamlandi ancak bazi paketler basarisiz oldu (Cikis Kodu: $code).")
        }
        Refresh-InstalledAppsBg
    }
})
