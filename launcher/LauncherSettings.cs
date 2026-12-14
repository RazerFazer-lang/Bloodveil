using System.Text.Json;

namespace Bloodveil.Launcher;

public sealed class LauncherSettings
{
    public string GitHubOwner { get; set; } = "RazerFazer-lang";
    public string GitHubRepository { get; set; } = "Bloodveil";
    public string InstallRoot { get; set; } = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Bloodveil");
    public string DeveloperProjectRoot { get; set; } = "";
    public bool CheckForUpdatesOnStartup { get; set; } = true;
}

public static class LauncherSettingsStore
{
    private static readonly JsonSerializerOptions JsonOptions = new() { WriteIndented = true };

    public static string SettingsPath => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Bloodveil", "launcher.settings.json");

    public static LauncherSettings Load()
    {
        try
        {
            if (File.Exists(SettingsPath))
            {
                var loaded = JsonSerializer.Deserialize<LauncherSettings>(File.ReadAllText(SettingsPath));
                if (loaded is not null)
                {
                    if (string.IsNullOrWhiteSpace(loaded.GitHubOwner))
                        loaded.GitHubOwner = "RazerFazer-lang";
                    if (string.IsNullOrWhiteSpace(loaded.GitHubRepository))
                        loaded.GitHubRepository = "Bloodveil";
                    return loaded;
                }
            }
        }
        catch (Exception ex) when (ex is IOException or JsonException or UnauthorizedAccessException)
        {
            // A malformed preference file should never prevent the launcher from opening.
        }

        return new LauncherSettings();
    }

    public static void Save(LauncherSettings settings)
    {
        var folder = Path.GetDirectoryName(SettingsPath)!;
        Directory.CreateDirectory(folder);
        var temp = SettingsPath + ".tmp";
        File.WriteAllText(temp, JsonSerializer.Serialize(settings, JsonOptions));
        File.Move(temp, SettingsPath, overwrite: true);
    }
}
