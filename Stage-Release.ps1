$ErrorActionPreference = 'Stop'
$files = @(
    '.gitignore', '.gitattributes', 'README.md', 'DEVELOPMENT.md', 'compile.ps1', 'Deploy.ps1',
    'Setup-GitHub.ps1', 'Stage-Release.ps1', 'worker.js', 'wrangler.toml',
    'release.json', 'UmutEvranTools.ps1', 'assets/logo.ico', 'xaml/input.xaml',
    'config/apps.json', 'config/features.json', 'config/tweaks.json',
    'config/bloatware.json', 'scripts/main.ps1', 'scripts/modules.psd1',
    'scripts/uet.pas.cmd', 'tests/Test-Home.ps1', 'tests/Test-Petra.ps1', 'tests/worker.mjs'
)
foreach ($item in (Import-PowerShellDataFile "$PSScriptRoot/scripts/modules.psd1").Order) {
    if ($item -notmatch '^(core|tabs)/[a-z0-9-]+\.ps1$') { throw "Invalid module: $item" }
    $files += "scripts/$item"
}
# A previous release may have the old name staged for deletion.
$staged = git diff --cached --no-renames --name-status
if ($LASTEXITCODE) { throw 'Cannot inspect staged files.' }
foreach ($entry in $staged) {
    if ($entry -ceq "D`tscripts/mas.aio.cmd") { continue }
    if (($entry -split "`t",2)[1] -cnotin $files) { throw "Unexpected staged change: $entry" }
}
git --literal-pathspecs add -- @files
if ($LASTEXITCODE) { throw 'Cannot stage PETRA release.' }
