$ErrorActionPreference = 'Stop'

$sourceExe = Join-Path $PSScriptRoot 'Bloodveil.Launcher.exe'
if (-not (Test-Path -LiteralPath $sourceExe)) {
    throw 'Bloodveil.Launcher.exe was not found next to this installer.'
}

$launcherDirectory = Join-Path $env:LOCALAPPDATA 'Bloodveil\Launcher'
New-Item -ItemType Directory -Force -Path $launcherDirectory | Out-Null
$launcherExe = Join-Path $launcherDirectory 'Bloodveil.Launcher.exe'
Copy-Item -LiteralPath $sourceExe -Destination $launcherExe -Force

$shell = New-Object -ComObject WScript.Shell
$shortcutPaths = @(
    (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Bloodveil.lnk'),
    (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Bloodveil.lnk')
)
foreach ($shortcutPath in $shortcutPaths) {
    $shortcut = $shell.CreateShortcut($shortcutPath)
    $shortcut.TargetPath = $launcherExe
    $shortcut.WorkingDirectory = $launcherDirectory
    $shortcut.Description = 'Bloodveil Game Launcher'
    $shortcut.Save()
}

Start-Process -FilePath $launcherExe
Write-Host 'Bloodveil Launcher installed. A desktop and Start Menu shortcut were created.'
