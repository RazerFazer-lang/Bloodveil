using System.Windows;

namespace Bloodveil.Launcher;

public partial class SettingsWindow : Window
{
    public LauncherSettings SettingsResult { get; private set; }

    public SettingsWindow(LauncherSettings current)
    {
        InitializeComponent();
        SettingsResult = new LauncherSettings
        {
            GitHubOwner = current.GitHubOwner,
            GitHubRepository = current.GitHubRepository,
            InstallRoot = current.InstallRoot,
            DeveloperProjectRoot = current.DeveloperProjectRoot,
            CheckForUpdatesOnStartup = current.CheckForUpdatesOnStartup,
        };
        OwnerBox.Text = SettingsResult.GitHubOwner;
        RepositoryBox.Text = SettingsResult.GitHubRepository;
        InstallRootBox.Text = SettingsResult.InstallRoot;
        ProjectRootBox.Text = SettingsResult.DeveloperProjectRoot;
        AutoCheckBox.IsChecked = SettingsResult.CheckForUpdatesOnStartup;
    }

    private void Save_Click(object sender, RoutedEventArgs e)
    {
        SettingsResult.GitHubOwner = OwnerBox.Text.Trim();
        SettingsResult.GitHubRepository = RepositoryBox.Text.Trim();
        SettingsResult.InstallRoot = string.IsNullOrWhiteSpace(InstallRootBox.Text)
            ? new LauncherSettings().InstallRoot : InstallRootBox.Text.Trim();
        SettingsResult.DeveloperProjectRoot = ProjectRootBox.Text.Trim();
        SettingsResult.CheckForUpdatesOnStartup = AutoCheckBox.IsChecked ?? true;
        DialogResult = true;
    }

    private void Cancel_Click(object sender, RoutedEventArgs e) => DialogResult = false;
}
