using Bloodveil.Launcher;
using Xunit;

namespace Bloodveil.Launcher.Tests;

public class SaveProfileServiceTests
{
    [Fact]
    public void ParsesProfileAndLastRunLoot()
    {
        const string json = """
        {
          "player_name": "Testjäger",
          "gold": 120,
          "stats": { "total_runs": 4, "total_wins": 2, "total_kills": 99 },
          "last_run_loot": [
            { "name": "Blutklinge", "bonus_text": "+5 Schaden", "rarity": 3, "slot": "weapon" }
          ]
        }
        """;

        var profile = SaveProfileService.ParseProfile(json);

        Assert.NotNull(profile);
        Assert.Equal("Testjäger", profile!.PlayerName);
        Assert.Equal(120, profile.Gold);
        Assert.Equal(4, profile.Runs);
        Assert.Equal(2, profile.Wins);
        Assert.Equal(99, profile.Kills);
        var item = Assert.Single(profile.LastRunLoot);
        Assert.Equal("Blutklinge", item.Name);
        Assert.Equal(3, item.Rarity);
        Assert.Equal("weapon", item.Slot);
    }

    [Fact]
    public void MissingFieldsFallBackToDefaults()
    {
        var profile = SaveProfileService.ParseProfile("{}");

        Assert.NotNull(profile);
        Assert.Equal("Vampirjäger", profile!.PlayerName);
        Assert.Equal(0, profile.Gold);
        Assert.Empty(profile.LastRunLoot);
    }

    [Fact]
    public void SkipsNonObjectLootEntries()
    {
        var profile = SaveProfileService.ParseProfile("""{ "last_run_loot": [42, "x", { "name": "Ring" }] }""");

        Assert.NotNull(profile);
        var item = Assert.Single(profile!.LastRunLoot);
        Assert.Equal("Ring", item.Name);
        Assert.Equal("relic", item.Slot);
    }

    [Fact]
    public void InvalidJsonReturnsNull()
    {
        Assert.Null(SaveProfileService.ParseProfile("{ kaputt"));
    }
}
