using System.Diagnostics;
using System.IO.Compression;
using System.Text.Json;

namespace Bloodveil.Launcher;

public static class GameInstallService
{
    public const string GameAssetName = "Bloodveil-Windows-x64.zip";
    public const string LauncherAssetName = "BloodveilLauncher-win-x64.zip";
    private const string GameExecutableName = "Bloodveil.exe";
    private const string LauncherExecutableName = "Bloodveil.Launcher.exe";
    private static readonly JsonSerializerOptions JsonOptions = new() { WriteIndented = true };

    public static GameInstallInfo? ReadInstalledGame(string installRoot)
    {
        var versionsRoot = Path.GetFullPath(Path.Combine(installRoot, "Game", "versions"));
        var pointerPath = Path.Combine(installRoot, "Game", "current.json");
        if (!File.Exists(pointerPath))
            return null;

        try
        {
            var data = JsonSerializer.Deserialize<GameInstallInfo>(File.ReadAllText(pointerPath));
            if (data is null || string.IsNullOrWhiteSpace(data.Version) || string.IsNullOrWhiteSpace(data.ExecutableRelativePath))
                return null;

            // Version installs are immutable so an already running game never locks
            // the folder that an update needs to replace. Older launcher manifests
            // do not have VersionDirectory, so keep their original layout readable.
            var versionDirectory = string.IsNullOrWhiteSpace(data.VersionDirectory)
                ? SafeSegment(data.Version)
                : SafeSegment(data.VersionDirectory);
            var versionRoot = Path.GetFullPath(Path.Combine(versionsRoot, versionDirectory));
            if (!IsWithin(versionRoot, versionsRoot))
                return null;
            var executable = Path.GetFullPath(Path.Combine(versionRoot, data.ExecutableRelativePath));
            if (!IsWithin(executable, versionRoot) || !File.Exists(executable))
                return null;

            data.ExecutablePath = executable;
            data.VersionRoot = versionRoot;
            return data;
        }
        catch (Exception ex) when (ex is IOException or JsonException or UnauthorizedAccessException or ArgumentException)
        {
            return null;
        }
    }

    public static async Task<GameInstallInfo> InstallGameAsync(
        string installRoot,
        GitHubRelease release,
        GitHubReleaseAsset asset,
        GitHubReleaseClient releaseClient,
        IProgress<double>? progress = null,
        CancellationToken cancellationToken = default)
    {
        var updatesRoot = Path.Combine(installRoot, "Updates");
        var versionsRoot = Path.Combine(installRoot, "Game", "versions");
        var safeVersion = SafeSegment(release.TagName);
        var archivePath = Path.Combine(updatesRoot, "game-" + safeVersion + "-" + Guid.NewGuid().ToString("N") + ".zip");
        Directory.CreateDirectory(versionsRoot);
        Directory.CreateDirectory(updatesRoot);

        await releaseClient.DownloadAndVerifyAsync(asset, archivePath, progress, cancellationToken);
        try
        {
            cancellationToken.ThrowIfCancellationRequested();
            using var archive = File.OpenRead(archivePath);
            return InstallArchive(installRoot, release.TagName, archive);
        }
        finally
        {
            try { File.Delete(archivePath); } catch (IOException) { } catch (UnauthorizedAccessException) { }
        }
    }

    public static GameInstallInfo InstallArchive(string installRoot, string tag, Stream archive)
    {
        var safeVersion = SafeSegment(tag);
        var versionsRoot = Path.Combine(installRoot, "Game", "versions");
        var stagingRoot = Path.Combine(versionsRoot, ".staging-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(stagingRoot);
        try
        {
            ZipFile.ExtractToDirectory(archive, stagingRoot);
            var executable = Directory.EnumerateFiles(stagingRoot, GameExecutableName, SearchOption.AllDirectories)
                .OrderBy(path => path.Count(ch => ch == Path.DirectorySeparatorChar))
                .FirstOrDefault();
            if (executable is null)
                throw new InvalidDataException($"Das Update enthält keine {GameExecutableName}-Datei.");

            // Never delete/overwrite an installed version folder: the game may
            // still be running from it, or a previous install may have left it locked.
            // Publish each verified extraction into its own immutable directory and
            // switch current.json only after the complete game is ready.
            var versionDirectory = safeVersion + "-" + Guid.NewGuid().ToString("N")[..8];
            var versionRoot = Path.Combine(versionsRoot, versionDirectory);
            Directory.Move(stagingRoot, versionRoot);

            var installedExe = Path.GetFullPath(Path.Combine(versionRoot, Path.GetRelativePath(stagingRoot, executable)));
            var installInfo = new GameInstallInfo
            {
                Version = tag,
                VersionDirectory = versionDirectory,
                ExecutableRelativePath = Path.GetRelativePath(versionRoot, installedExe),
                InstalledAtUtc = DateTimeOffset.UtcNow,
                ExecutablePath = installedExe,
                VersionRoot = versionRoot,
            };
            WriteCurrentPointer(Path.Combine(installRoot, "Game", "current.json"), installInfo);
            return installInfo;
        }
        catch
        {
            if (Directory.Exists(stagingRoot))
                Directory.Delete(stagingRoot, recursive: true);
            throw;
        }
    }

    public static void LaunchInstalledGame(GameInstallInfo game)
    {
        var startInfo = new ProcessStartInfo(game.ExecutablePath)
        {
            WorkingDirectory = Path.GetDirectoryName(game.ExecutablePath)!,
            UseShellExecute = true,
        };
        Process.Start(startInfo);
    }

    public static string? FindProjectRoot(string? preferredPath = null)
    {
        foreach (var start in new[] { preferredPath, AppContext.BaseDirectory, Environment.CurrentDirectory })
        {
            if (string.IsNullOrWhiteSpace(start))
                continue;

            var current = new DirectoryInfo(Path.GetFullPath(start));
            if (current.Exists && current.Name.Contains('.', StringComparison.Ordinal))
                current = current.Parent ?? current;
            while (current is not null)
            {
                if (File.Exists(Path.Combine(current.FullName, "project.godot")))
                    return current.FullName;
                current = current.Parent;
            }
        }
        return null;
    }

    public static string? FindGodotExecutable(string? projectRoot, string? configuredPath = null)
    {
        if (!string.IsNullOrWhiteSpace(configuredPath) && File.Exists(configuredPath))
            return Path.GetFullPath(configuredPath);
        var environmentPath = Environment.GetEnvironmentVariable("GODOT_EXE");
        if (!string.IsNullOrWhiteSpace(environmentPath) && File.Exists(environmentPath))
            return Path.GetFullPath(environmentPath);

        var starts = new List<string?> { projectRoot, AppContext.BaseDirectory };
        foreach (var start in starts)
        {
            if (string.IsNullOrWhiteSpace(start))
                continue;
            var current = new DirectoryInfo(Path.GetFullPath(start));
            while (current is not null)
            {
                try
                {
                    var candidates = Directory.EnumerateFiles(current.FullName, "Godot*.exe", SearchOption.TopDirectoryOnly)
                        .Where(file => Path.GetFileName(file).Contains("win64", StringComparison.OrdinalIgnoreCase)
                                    || Path.GetFileName(file).Equals("godot.exe", StringComparison.OrdinalIgnoreCase))
                        .OrderByDescending(file => Path.GetFileName(file).Contains("4.8", StringComparison.OrdinalIgnoreCase))
                        .ToArray();
                    if (candidates.Length > 0)
                        return candidates[0];
                }
                catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
                {
                    // Skip folders the current user cannot inspect.
                }
                current = current.Parent;
            }
        }
        return null;
    }

    public static bool IsInstalledLauncher(string installRoot, string? processPath)
    {
        if (string.IsNullOrWhiteSpace(processPath))
            return false;
        var launcherRoot = Path.GetFullPath(Path.Combine(installRoot, "Launcher"));
        return IsWithin(Path.GetFullPath(processPath), launcherRoot);
    }

    public static async Task<string> DownloadLauncherUpdateAsync(
        string installRoot,
        GitHubRelease release,
        GitHubReleaseAsset asset,
        GitHubReleaseClient releaseClient,
        IProgress<double>? progress = null,
        CancellationToken cancellationToken = default)
    {
        var updateFolder = Path.Combine(installRoot, "Updates", "launcher-" + SafeSegment(release.TagName) + "-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(updateFolder);
        var archivePath = Path.Combine(updateFolder, "launcher.zip");
        await releaseClient.DownloadAndVerifyAsync(asset, archivePath, progress, cancellationToken);
        var extractRoot = Path.Combine(updateFolder, "extracted");

        Directory.CreateDirectory(extractRoot);
        ZipFile.ExtractToDirectory(archivePath, extractRoot, overwriteFiles: true);
        var executable = Directory.EnumerateFiles(extractRoot, LauncherExecutableName, SearchOption.AllDirectories).FirstOrDefault();
        if (executable is null)
            throw new InvalidDataException($"Das Launcher-Update enthält keine {LauncherExecutableName}-Datei.");
        return executable;
    }

    public static void ScheduleLauncherReplacement(string stagedExecutable, string targetExecutable)
    {
        var scriptPath = Path.Combine(Path.GetTempPath(), "bloodveil-launcher-update-" + Guid.NewGuid().ToString("N") + ".ps1");
        const string script = """
            param([int]$ParentPid, [string]$StagedPath, [string]$TargetPath)
            $ErrorActionPreference = 'Stop'
            $running = Get-Process -Id $ParentPid -ErrorAction SilentlyContinue
            if ($running) { $running.WaitForExit() }
            $targetDirectory = Split-Path -Parent $TargetPath
            $tempTarget = "$TargetPath.$PID.replacement"
            Copy-Item -LiteralPath $StagedPath -Destination $tempTarget
            for ($attempt=0; ; $attempt++) {
                try {
                    [IO.File]::Replace($tempTarget, $TargetPath, "$tempTarget.bak")
                    break
                } catch {
                    if ($attempt -ge 30) { throw }
                    Start-Sleep -Milliseconds 300
                }
            }
            Start-Process -FilePath $TargetPath
            Remove-Item -LiteralPath $StagedPath -Force -ErrorAction SilentlyContinue
            Remove-Item -LiteralPath $PSCommandPath -Force -ErrorAction SilentlyContinue
            """;
        File.WriteAllText(scriptPath, script);
        var updater = new ProcessStartInfo("powershell.exe")
        {
            UseShellExecute = false,
            CreateNoWindow = true,
        };
        updater.ArgumentList.Add("-NoProfile");
        updater.ArgumentList.Add("-ExecutionPolicy");
        updater.ArgumentList.Add("Bypass");
        updater.ArgumentList.Add("-File");
        updater.ArgumentList.Add(scriptPath);
        updater.ArgumentList.Add("-ParentPid");
        updater.ArgumentList.Add(Environment.ProcessId.ToString());
        updater.ArgumentList.Add("-StagedPath");
        updater.ArgumentList.Add(Path.GetFullPath(stagedExecutable));
        updater.ArgumentList.Add("-TargetPath");
        updater.ArgumentList.Add(Path.GetFullPath(targetExecutable));
        Process.Start(updater);
    }

    public static void WriteCurrentPointer(string path, GameInstallInfo info)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        var serialized = JsonSerializer.Serialize(new GameInstallInfo
        {
            Version = info.Version,
            VersionDirectory = info.VersionDirectory,
            ExecutableRelativePath = info.ExecutableRelativePath,
            InstalledAtUtc = info.InstalledAtUtc,
        }, JsonOptions);
        var temp = path + "." + Guid.NewGuid().ToString("N") + ".tmp";
        File.WriteAllText(temp, serialized);
        for (var attempt = 0; ; attempt++)
        {
            try { File.Move(temp, path, overwrite: true); break; }
            // Windows can return ERROR_ACCESS_DENIED instead of SHARING_VIOLATION
            // when replacing a manifest that another launcher is reading.
            catch (Exception ex) when (attempt < 20 && (ex is UnauthorizedAccessException ||
                ex is IOException && (ex.HResult & 0xFFFF) is 32 or 33))
            {
                Thread.Sleep(100);
            }
        }
    }

    private static bool IsWithin(string path, string basePath)
    {
        var normalizedBase = Path.GetFullPath(basePath).TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar;
        return Path.GetFullPath(path).StartsWith(normalizedBase, StringComparison.OrdinalIgnoreCase);
    }

    private static string SafeSegment(string value)
    {
        var invalid = Path.GetInvalidFileNameChars();
        var sanitized = new string(value.Select(ch => invalid.Contains(ch) ? '_' : ch).ToArray()).Trim('.', ' ');
        return string.IsNullOrWhiteSpace(sanitized) ? "release" : sanitized;
    }
}

public sealed class GameInstallInfo
{
    public string Version { get; set; } = "";
    public string VersionDirectory { get; set; } = "";
    public string ExecutableRelativePath { get; set; } = "";
    public DateTimeOffset InstalledAtUtc { get; set; }
    [System.Text.Json.Serialization.JsonIgnore]
    public string ExecutablePath { get; set; } = "";
    [System.Text.Json.Serialization.JsonIgnore]
    public string VersionRoot { get; set; } = "";
}
