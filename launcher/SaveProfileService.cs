using System.IO.Compression;
using System.Text.Json;

namespace Bloodveil.Launcher;

public static class SaveProfileService
{
    public static string SaveDirectory => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Godot", "app_userdata", "Bloodveil", "saves");

    public static SaveProfile? ReadProfile()
    {
        var path = Path.Combine(SaveDirectory, "slot_1.json");
        if (!File.Exists(path))
            return null;
        try
        {
            return ParseProfile(File.ReadAllText(path));
        }
        catch (Exception ex) when (ex is IOException or JsonException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    public static SaveProfile? ParseProfile(string json)
    {
        try
        {
            using var document = JsonDocument.Parse(json);
            var root = document.RootElement;
            var stats = root.TryGetProperty("stats", out var statsNode) ? statsNode : default;
            var loot = new List<LauncherLootItem>();
            if (root.TryGetProperty("last_run_loot", out var lootNode) && lootNode.ValueKind == JsonValueKind.Array)
            {
                foreach (var item in lootNode.EnumerateArray())
                {
                    if (item.ValueKind != JsonValueKind.Object)
                        continue;
                    loot.Add(new LauncherLootItem(
                        GetString(item, "name", "Unbekanntes Relikt"),
                        GetString(item, "bonus_text", "Kein Bonus angegeben"),
                        GetInt(item, "rarity", 0),
                        GetString(item, "slot", "relic")));
                }
            }
            return new SaveProfile(
                GetString(root, "player_name", "Vampirjäger"),
                GetInt(root, "gold", 0),
                GetInt(stats, "total_runs", 0),
                GetInt(stats, "total_wins", 0),
                GetInt(stats, "total_kills", 0),
                loot);
        }
        catch (JsonException)
        {
            return null;
        }
    }

    public static string CreateBackup(string installRoot)
    {
        if (!Directory.Exists(SaveDirectory))
            throw new DirectoryNotFoundException("Es wurde noch kein Bloodveil-Spielstand angelegt.");
        var backupDirectory = Path.Combine(installRoot, "Backups");
        Directory.CreateDirectory(backupDirectory);
        var name = "bloodveil-saves-" + DateTime.Now.ToString("yyyyMMdd-HHmmss") + ".zip";
        var archivePath = Path.Combine(backupDirectory, name);
        ZipFile.CreateFromDirectory(SaveDirectory, archivePath, CompressionLevel.Optimal, includeBaseDirectory: true);
        return archivePath;
    }

    private static string GetString(JsonElement node, string key, string fallback)
        => node.ValueKind == JsonValueKind.Object && node.TryGetProperty(key, out var value) && value.ValueKind == JsonValueKind.String
            ? value.GetString() ?? fallback : fallback;

    private static int GetInt(JsonElement node, string key, int fallback)
        => node.ValueKind == JsonValueKind.Object && node.TryGetProperty(key, out var value) && value.TryGetInt32(out var number)
            ? number : fallback;
}

public sealed record SaveProfile(string PlayerName, int Gold, int Runs, int Wins, int Kills, IReadOnlyList<LauncherLootItem> LastRunLoot);
public sealed record LauncherLootItem(string Name, string Bonus, int Rarity, string Slot);
