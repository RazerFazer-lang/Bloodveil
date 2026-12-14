$launcherDirectory = Join-Path $env:LOCALAPPDATA 'Bloodveil\Launcher'
$shortcutPaths = @(
    (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Bloodveil.lnk'),
    (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Bloodveil.lnk')
)
foreach ($shortcutPath in $shortcutPaths) {
    Remove-Item -LiteralPath $shortcutPath -Force -ErrorAction SilentlyContinue
}
if (Test-Path -LiteralPath $launcherDirectory) {
    Remove-Item -LiteralPath $launcherDirectory -Recurse -Force
}
Write-Host 'Bloodveil Launcher removed. Game installs and save data were kept.'
