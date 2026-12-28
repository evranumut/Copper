# CLI-only application presets.
$script:AppPresets = [ordered]@{
    Standard = @(
        'Google.Chrome', '7zip.7zip', 'VideoLAN.VLC', 'SumatraPDF.SumatraPDF',
        'TheDocumentFoundation.LibreOffice', 'voidtools.Everything', 'ShareX.ShareX'
    )
    Gamer = @(
        'Valve.Steam', 'EpicGames.EpicGamesLauncher', 'Discord.Discord',
        '7zip.7zip', 'Microsoft.VCRedist.2015+.x64', 'Microsoft.VCRedist.2015+.x86'
    )
    Dev = @(
        'Microsoft.VisualStudioCode', 'Git.Git', 'GitHub.cli', 'OpenJS.NodeJS.LTS',
        'Python.Python.3.13', 'Microsoft.WindowsTerminal', 'Microsoft.PowerShell', '7zip.7zip'
    )
}

function Resolve-AppPreset([string]$name) {
    switch ($name.Trim().ToLowerInvariant().Replace([char]0x015F, [char]'s').Replace([string][char]0x0130, 'i')) {
        'standard'    { return 'Standard' }
        'standart'    { return 'Standard' }
        'gamer'       { return 'Gamer' }
        'oyuncu'      { return 'Gamer' }
        'dev'         { return 'Dev' }
        'gelistirici' { return 'Dev' }
    }
}

$cliArgs = @($args)
if ($cliArgs.Count -eq 0 -and $script:CopperArgs) { $cliArgs = @($script:CopperArgs) }
if ($cliArgs.Count -gt 0) {
    $script:CopperCliOnly = $true
    $presetArg = Resolve-AppPreset $cliArgs[0]
    if (-not $presetArg -or $cliArgs.Count -ne 1) {
        Write-Warning 'Gecersiz paket. Kullanilabilir paketler: standart, oyuncu, gelistirici.'
        return
    }
    $cliIds = $script:AppPresets[$presetArg]
    $failed = 0
    if (-not (Test-WingetAvailable)) {
        Write-Host "[HATA] winget bulunamadi. Microsoft Store'dan 'App Installer' paketini guncelleyin." -ForegroundColor Red
        return
    }
    Write-Host "[+] CLI Preset Kurulumu Baslatiliyor: $presetArg" -ForegroundColor Cyan
    foreach ($rawId in $cliIds) {
        $id = Resolve-WingetId $rawId
        Write-Host " -> Kuruluyor: $id" -ForegroundColor Yellow
        if (Test-StoreProductId $id) {
            winget install --id $id --source msstore --silent --accept-package-agreements --accept-source-agreements
        } else {
            winget install --id $id -e --silent --accept-package-agreements --accept-source-agreements
        }
        if ($LASTEXITCODE -ne 0) {
            $failed++
            Write-Warning "Kurulum uyarisi ($id) - Cikis Kodu: $LASTEXITCODE"
        }
    }
    if ($failed) {
        Write-Warning "$failed kurulum basarisiz veya tamamlanamadi."
    } else {
        Write-Host "[OK] CLI Kurulumu Tamamlandi!" -ForegroundColor Green
    }
    return
}

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms

$brushConverter = New-Object System.Windows.Media.BrushConverter
function Get-Brush([string]$hex) {
    return $brushConverter.ConvertFromString($hex)
}