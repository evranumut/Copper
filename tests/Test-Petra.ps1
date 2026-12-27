$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$output = Join-Path $root 'UmutEvranTools.ps1'
$release = Get-Content "$root/release.json" -Raw | ConvertFrom-Json
if ((Get-FileHash $output).Hash -ne $release.sha256) { throw 'Release hash mismatch' }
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
Write-Host '[OK] PETRA release, title and feature tests'
