using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;

namespace Bloodveil.Launcher;

public partial class LootWindow : Window
{
    private static readonly string[] RarityNames = ["Gewöhnlich", "Ungewöhnlich", "Selten", "Episch", "Legendär", "Mythisch"];
    private static readonly string[] RarityColors = ["#D6DEE8", "#57E07A", "#48A8FF", "#C76CFF", "#FFBA38", "#FF3D52"];
    private static readonly Dictionary<string, string> SlotNames = new(StringComparer.OrdinalIgnoreCase)
    {
        ["head"] = "KOPF", ["chest"] = "BRUST", ["boots"] = "STIEFEL", ["ring"] = "RING",
        ["charm"] = "AMULETT", ["relic"] = "RELIKT"
    };

    public LootWindow(IReadOnlyList<LauncherLootItem> loot)
    {
        InitializeComponent();
        SummaryLabel.Text = $"{loot.Count} Gegenstand{(loot.Count == 1 ? "" : "e")} aus deinem letzten Run";
        foreach (var item in loot.OrderByDescending(item => item.Rarity))
            LootList.Children.Add(CreateLootCard(item));
    }

    private static UIElement CreateLootCard(LauncherLootItem item)
    {
        var rarity = Math.Clamp(item.Rarity, 0, RarityNames.Length - 1);
        var color = (Brush)new BrushConverter().ConvertFromString(RarityColors[rarity])!;
        var content = new StackPanel();
        var header = new Grid();
        header.Children.Add(new TextBlock
        {
            Text = RarityNames[rarity].ToUpperInvariant(), FontSize = 10,
            FontWeight = FontWeights.Bold, Foreground = color
        });
        var slot = new TextBlock
        {
            Text = SlotNames.GetValueOrDefault(item.Slot, item.Slot.ToUpperInvariant()),
            FontSize = 9, Foreground = new SolidColorBrush(Color.FromRgb(150, 135, 145)),
            HorizontalAlignment = HorizontalAlignment.Right
        };
        header.Children.Add(slot);
        content.Children.Add(header);
        content.Children.Add(new TextBlock
        {
            Text = item.Name, FontSize = 16, FontWeight = FontWeights.SemiBold,
            Foreground = new SolidColorBrush(Color.FromRgb(243, 233, 233)), Margin = new Thickness(0, 5, 0, 3)
        });
        content.Children.Add(new TextBlock
        {
            Text = item.Bonus, FontSize = 12, TextWrapping = TextWrapping.Wrap,
            Foreground = new SolidColorBrush(Color.FromRgb(177, 164, 172))
        });
        return new Border
        {
            Background = new SolidColorBrush(Color.FromArgb(224, 20, 16, 24)),
            BorderBrush = new SolidColorBrush(Color.FromArgb(150, 83, 57, 68)),
            BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(10),
            Padding = new Thickness(15, 13, 15, 13), Margin = new Thickness(0, 0, 0, 9), Child = content
        };
    }

    private void Close_Click(object sender, RoutedEventArgs e) => Close();
}
