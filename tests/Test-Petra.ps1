$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$output = Join-Path $root 'UmutEvranTools.ps1'
$release = Get-Content "$root/release.json" -Raw | ConvertFrom-Json
if ((Get-FileHash $output).Hash -ne $release.sha256) { throw 'Release hash mismatch' }

# Stop before UAC and WPF. Verify the launch buffer including wrapper and args.
$text = [IO.File]::ReadAllText($output)
$boundary = $text.IndexOf('if ((-not $isAdmin) -or (-not $isSta))')
if ($boundary -lt 0) { throw 'Missing startup boundary' }
$probe = $text.Insert($boundary, 'return @($source, $args[0])' + "`r`n")
& {
    $result = $probe | Invoke-Expression
    if ($result[0] -cne $probe) { throw 'IEX startup mismatch' }
}
$result = & ([scriptblock]::Create($probe)) dev
if ($result[0] -cne $probe -or $result[1] -ne 'dev') { throw 'ScriptBlock startup mismatch' }
$xml = [xml](Get-Content "$root/xaml/input.xaml" -Raw -Encoding UTF8)
if ($xml.Window.Title -cne 'PETRA') { throw 'Window title mismatch' }

# Execute only the background handlers with simulated Windows commands.
$ast = [Management.Automation.Language.Parser]::ParseFile(
    "$root/scripts/tabs/30-features.ps1", [ref]$null, [ref]$null)
function Log-Bg($message) { $script:log += $message }
function Disable-WindowsOptionalFeature([switch]$Online,$FeatureName,[switch]$NoRestart,$ErrorAction) {
    $script:calls += $FeatureName
    if ($FeatureName -eq 'Fail') { throw 'Simulated DISM failure' }
}
function Enable-WindowsOptionalFeature([switch]$Online,$FeatureName,[switch]$All,[switch]$NoRestart,$ErrorAction) {
    if ($FeatureName -eq 'Shared') { throw 'Simulated dependency failure' }
}
foreach ($verb in 'Disable','Enable') {
    $cmd = $ast.Find({param($n) $n -is [Management.Automation.Language.CommandAst] -and
        $n.GetCommandName() -eq "$verb-WindowsOptionalFeature"}, $true)
    $block = $cmd.Parent
    while ($block -and $block -isnot [Management.Automation.Language.ScriptBlockExpressionAst]) {
        $block = $block.Parent
    }
    if (!$block) { throw "Missing $verb handler" }
    $script:calls = @()
    $script:log = @()
    $items = @(@{Feature='Main';ExtraFeatures=@('Shared')}, @{Feature='Fail';ExtraFeatures=@()})
    & ($block.ScriptBlock.GetScriptBlock()) @{Items=$items}
    if ($verb -eq 'Disable' -and ($calls -join ',') -ne 'Main,Fail') { throw 'Unexpected disable targets' }
    if ($log[-1] -notmatch '1 basarili, 1 basarisiz') { throw "$verb summary: $($log[-1])" }
}
& {
    . "$root/scripts/core/00-preamble.ps1"
    . "$root/scripts/core/30-winget-map.ps1"
    $catalog = (Get-Content "$root/config/apps.json" -Raw -Encoding UTF8 | ConvertFrom-Json).Apps
    function winget {
        $script:installed += $args[2]
        $script:LASTEXITCODE = 0
    }
    foreach ($alias in 'standart','standard','oyuncu','gamer','dev','gelistirici','umut','device') {
        $script:installed = @()
        . "$root/scripts/core/40-cli-preset.ps1" $alias *> $null
        if ($alias -in 'umut','device') {
            if ($script:installed.Count) { throw "Unexpected install for $alias" }
            continue
        }
        $key = Resolve-AppPreset $alias
        $ids = $script:AppPresets[$key]
        if (!$ids.Count -or ($ids -join ',') -ne ($script:installed -join ',')) { throw "CLI mismatch: $alias" }
        if (@($ids | Sort-Object -Unique).Count -ne $ids.Count) { throw "Duplicate: $alias" }
        foreach ($id in $ids) {
            if ($id -cnotin $catalog.Id) { throw "Missing app: $id" }
        }
    }
    $buttons = $xml.SelectNodes("//*[starts-with(@*[local-name()='Name'],'BtnPreset')]")
    if ($buttons.Count -or $xml.OuterXml.Contains('NavGroupPresets')) { throw 'Preset UI restored' }
    foreach ($required in 'BtnClearSelection','BtnTweakPresetStandard','BtnNavGroupModules') {
        if (!$xml.SelectSingleNode("//*[@*[local-name()='Name']='$required']")) { throw "Missing $required" }
    }
}
Write-Host '[OK] PETRA release, title, features and presets'
