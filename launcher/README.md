# Bloodveil Launcher

Bloodveil Launcher is a Windows desktop app for starting the installed game or a local Godot development build. It checks the newest GitHub Release, shows release notes, verifies update archives against GitHub's SHA-256 asset digest, installs game builds side by side for rollback, creates save backups, and can replace its own installed executable.

## Run while developing

```powershell
dotnet run --project launcher/Bloodveil.Launcher.csproj
```

When opened from this checkout, the launcher searches parent folders for `project.godot` and a Godot Windows executable. If the editor is installed elsewhere, put the project path in **Settings → Local Godot Project**. Set `GODOT_EXE` or add a configured Godot path if automatic discovery cannot find the engine.

## Configure releases

The launcher is preconfigured for the public `RazerFazer-lang/Bloodveil` release feed. Change the owner or repository in the gear menu only when using a fork. The release repository must publish these two assets:

- `Bloodveil-Windows-x64.zip`, containing `Bloodveil.exe`.
- `BloodveilLauncher-win-x64.zip`, containing `Bloodveil.Launcher.exe` and `Install-BloodveilLauncher.ps1`.

A v* tag push runs .github/workflows/release.yml. It builds both archives, the offline installer and SHA256SUMS.txt, verifies the installer with a locked previous install, then creates a draft. Publish the draft with release notes after checking all four assets.

The update feed uses GitHub's public latest-release endpoint. The launcher expects the repository's releases and assets to be publicly downloadable, and refuses an archive when GitHub does not provide its SHA-256 digest.

## Publish and install the launcher manually

Run `launcher/publish.ps1`, extract the published launcher archive, and run `Install-BloodveilLauncher.ps1`. It installs under `%LOCALAPPDATA%\Bloodveil\Launcher` and creates Start Menu and desktop shortcuts. It does not need administrator access.

Game installs live under `%LOCALAPPDATA%\Bloodveil\Game\versions`. The active version is switched only after the new archive has downloaded, passed its digest check, and extracted successfully. Previous versions remain available on disk for recovery. Local save files stay in Godot's app data folder; the launcher can create dated ZIP backups without moving them.
