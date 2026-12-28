# --- YEREL IKON ONBELLEK MOTORU (JPEG 0xFF 0xD9 HATASINI ENGELLEYEN SISTEM) ---
$script:IconCacheDir = Join-Path $env:TEMP "Copper_IconCache"
if (!(Test-Path $script:IconCacheDir)) {
    New-Item -Path $script:IconCacheDir -ItemType Directory -Force | Out-Null
}
$script:IconMemoryCache = @{}
$script:IconTargets = New-Object System.Collections.ArrayList
$sync.IconDownloadsReady = $false
$sync.IconFailures = [Hashtable]::Synchronized(@{})
# Arka plan runspace'leri UI'ye dogrudan Dispatcher.Invoke ile degil, bu kuyruk uzerinden yazar.
$sync.UiQueue = [System.Collections.Queue]::Synchronized((New-Object System.Collections.Queue))

function Get-CachedImageSource([string]$url) {
    if ([string]::IsNullOrWhiteSpace($url)) { return $null }
    if ($script:IconMemoryCache.ContainsKey($url)) { return $script:IconMemoryCache[$url] }
    if ($sync.IconFailures.ContainsKey($url)) { return $null }
    try {
        $hash = [System.BitConverter]::ToString([System.Security.Cryptography.MD5]::Create().ComputeHash([System.Text.Encoding]::UTF8.GetBytes($url))).Replace("-", "")
        $cachedFile = Join-Path $script:IconCacheDir "$hash.png"
        $hasCachedFile = (Test-Path $cachedFile) -and ((Get-Item $cachedFile).Length -gt 0)

        # Indirme islemi yalnizca arka plan onbelleginde yapilir; UI thread'i asla beklemez.
        if (-not $hasCachedFile) { return $null }

        $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
        $bmp.BeginInit()
        $bmp.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $bmp.DecodePixelWidth = 64
        $bmp.UriSource = New-Object System.Uri($cachedFile, [System.UriKind]::Absolute)
        $bmp.EndInit()
        $bmp.Freeze()
        $script:IconMemoryCache[$url] = $bmp
        return $bmp
    } catch {
        $script:IconMemoryCache[$url] = $null
        return $null
    }
}

function Start-IconPreloader {
    $urls = New-Object System.Collections.Generic.List[string]
    $seen = @{}
    foreach ($cat in $script:AppCategories) {
        foreach ($app in $cat.Apps) {
            if (-not [string]::IsNullOrWhiteSpace($app.Icon) -and -not $seen.ContainsKey($app.Icon)) {
                $seen[$app.Icon] = $true
                $urls.Add($app.Icon)
            }
        }
    }
    if ($urls.Count -eq 0) { $sync.IconDownloadsReady = $true; return }

    # Onbellek bosken ilk acilisin dakikalarca bos gorunmemesi icin indirmeler
    # paralel yapilir ve tamamlanan her ikon arayuze aninda yansitilir.
    # (Timer tarafi $sync.IconDownloadLog.Count uzerinden ilerlemeyi izler.)
    $sync.IconDownloadLog = [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList))
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        # Varsayilan 2 baglanti siniri paralel indirmeyi kisitlar.
        [Net.ServicePointManager]::DefaultConnectionLimit = 12
    } catch {}

    $urlArray = $urls.ToArray()
    $sync.IconDownloadTotal = $urlArray.Count
    $workerCount = [Math]::Min(8, [Math]::Max(1, $urlArray.Count))
    $sync.IconCountdown = New-Object System.Threading.CountdownEvent($workerCount)

    $downloadBlock = {
        $wc = $null
        try {
            $wc = New-Object System.Net.WebClient
            $wc.Headers.Add("User-Agent", "Mozilla/5.0 (Windows NT 10.0; Win64; x64)")
        } catch { $wc = $null }

        foreach ($u in $IconUrls) {
            try {
                $hash = [System.BitConverter]::ToString([System.Security.Cryptography.MD5]::Create().ComputeHash([System.Text.Encoding]::UTF8.GetBytes($u))).Replace("-", "")
                $file = Join-Path $IconDir "$hash.png"
                $cached = Get-Item -LiteralPath $file -ErrorAction SilentlyContinue
                if ($cached -and $cached.Length -gt 100 -and $cached.LastWriteTimeUtc -gt [datetime]::UtcNow.AddDays(-30)) { continue }

                if ($null -eq $wc) {
                    $wc = New-Object System.Net.WebClient
                    $wc.Headers.Add("User-Agent", "Mozilla/5.0 (Windows NT 10.0; Win64; x64)")
                }
                $bytes = $wc.DownloadData($u)
                if ($bytes -and $bytes.Length -gt 100) {
                    # Once gecici dosyaya yaz, sonra tek adimda tasi: UI thread'i
                    # yarim yazilmis bir PNG'yi okuyup kalici olarak basarisiz
                    # saymasin.
                    $tmpFile = "$file.$PID.$([System.Threading.Thread]::CurrentThread.ManagedThreadId).tmp"
                    try {
                        [System.IO.File]::WriteAllBytes($tmpFile, $bytes)
                        if ($cached) {
                            [IO.File]::Replace($tmpFile,$file,[System.Management.Automation.Language.NullString]::Value)
                        } else {
                            [IO.File]::Move($tmpFile, $file)
                        }
                        $sync.IconFailures.Remove($u)
                    } catch {
                        try { if (Test-Path $tmpFile) { Remove-Item $tmpFile -Force -ErrorAction SilentlyContinue } } catch {}
                        if (Test-Path $file) { $sync.IconFailures.Remove($u) } else { $sync.IconFailures[$u] = $true }
                    }
                } else {
                    $sync.IconFailures[$u] = $true
                }
            } catch {
                $sync.IconFailures[$u] = $true
            } finally {
                # Bu URL denendi; UI timer'i bu sayac artisini gorup
                # yeni inen ikonlari beklemeden ekrana tasir.
                try { [void]$sync.IconDownloadLog.Add($u) } catch {}
            }
        }

        if ($null -ne $wc) {
            try { $wc.Dispose() } catch {}
        }
        try {
            [void]$sync.IconCountdown.Signal()
            if ($sync.IconCountdown.IsSet) { $sync.IconDownloadsReady = $true }
        } catch {}
    }

    for ($w = 0; $w -lt $workerCount; $w++) {
        $slice = New-Object System.Collections.Generic.List[string]
        for ($i = $w; $i -lt $urlArray.Count; $i += $workerCount) {
            $slice.Add($urlArray[$i])
        }

        $rs = $null
        $ps = $null
        try {
            $rs = [runspacefactory]::CreateRunspace()
            $rs.ApartmentState = "MTA"
            $rs.ThreadOptions = "ReuseThread"
            $rs.Open()
            $rs.SessionStateProxy.SetVariable("sync", $sync)
            $rs.SessionStateProxy.SetVariable("IconUrls", $slice.ToArray())
            $rs.SessionStateProxy.SetVariable("IconDir", $script:IconCacheDir)

            $ps = [powershell]::Create()
            $ps.Runspace = $rs
            [void]$ps.AddScript($downloadBlock)
            $null = $ps.BeginInvoke()
        } catch {
            # Bir isci acilamazsa kalanlar devam eder; sayac yine de tamamlanmali.
            try { [void]$sync.IconCountdown.Signal() } catch {}
            try { if ($rs) { $rs.Close(); $rs.Dispose() } } catch {}
            try { if ($ps) { $ps.Dispose() } } catch {}
            continue
        }

        $null = Register-ObjectEvent -InputObject $ps -EventName InvocationStateChanged -Action {
            if ($EventArgs.InvocationStateInfo.State -in @('Completed', 'Failed', 'Stopped')) {
                try {
                    if ($Sender.Runspace) {
                        $Sender.Runspace.Close()
                        $Sender.Runspace.Dispose()
                    }
                    $Sender.Dispose()
                } catch {}
                Unregister-Event -SubscriptionId $EventSubscriber.SubscriptionId -ErrorAction SilentlyContinue
            }
        }
    }
}
