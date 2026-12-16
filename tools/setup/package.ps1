# From the project root after exporting build/release/Bloodveil.exe
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/../..").Path
Push-Location $root
try {
    dotnet publish launcher/Bloodveil.Launcher.csproj -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -o build/release/launcher
    if ($LASTEXITCODE) { throw 'Launcher build failed' }
    $game = 'build/release/Bloodveil-Windows-x64.zip'
    $launcher = 'build/release/launcher/Bloodveil.Launcher.exe'
    Compress-Archive -LiteralPath 'build/release/Bloodveil.exe' -DestinationPath $game -CompressionLevel Fastest -Force
    Copy-Item launcher/install.ps1 build/release/launcher/Install-BloodveilLauncher.ps1
    Compress-Archive -LiteralPath $launcher,'build/release/launcher/Install-BloodveilLauncher.ps1','launcher/uninstall.ps1' -DestinationPath 'build/release/BloodveilLauncher-win-x64.zip' -Force
    $a = (Get-FileHash $game).Hash
    $b = (Get-FileHash $launcher).Hash
    Set-Content build/release/Checksums.cs "static class Checksums { public const string Game = `"$a`", Launcher = `"$b`"; }"
    dotnet publish tools/setup/Bloodveil.Setup.csproj -c Release -o build/release/setup
    if ($LASTEXITCODE) { throw 'Setup build failed' }
    $file = 'build/release/Bloodveil-Setup-0.4.4.exe'
    Copy-Item build/release/setup/Bloodveil.Setup.exe $file -Force
    Get-FileHash $file,$game,'build/release/BloodveilLauncher-win-x64.zip' | ForEach-Object { "$($_.Hash)  $(Split-Path $_.Path -Leaf)" } | Set-Content build/release/SHA256SUMS.txt
} finally {
    Pop-Location
}
