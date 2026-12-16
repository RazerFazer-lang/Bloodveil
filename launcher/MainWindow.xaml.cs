using System.Diagnostics;
using System.Net.Http;
using System.Reflection;
using System.Windows;
using System.Windows.Input;

namespace Bloodveil.Launcher;

public partial class MainWindow : Window
{
    private const string ReleasePageBase = "https://github.com/";
    private readonly GitHubReleaseClient _releaseClient = new();
    private LauncherSettings _settings = new();
    private GitHubRelease? _latestRelease;
    private GitHubReleaseAsset? _gameAsset;
    private GitHubReleaseAsset? _launcherAsset;
    private GameInstallInfo? _installedGame;
    private string? _projectRoot;
    private string? _godotExecutable;
    private bool _canUpdateGame;
    private bool _canUpdateLauncher;
    private bool _busy;

    private static string CurrentLauncherVersion
        => Assembly.GetExecutingAssembly().GetName().Version?.ToString(3) ?? "0.4.2";

    public MainWindow()
    {
        InitializeComponent();
    }

    private async void Window_Loaded(object sender, RoutedEventArgs e)
    {
        _settings = LauncherSettingsStore.Load();
        RefreshLocalState();
        if (_settings.CheckForUpdatesOnStartup && HasReleaseFeed())
            await CheckUpdatesAsync(showErrors: false);
        else if (!HasReleaseFeed())
            StatusLabel.Text = "GitHub-Release-Feed in den Einstellungen verknüpfen.";
    }

    private void RefreshLocalState()
    {
        _installedGame = GameInstallService.ReadInstalledGame(_settings.InstallRoot);
        _projectRoot = GameInstallService.FindProjectRoot(_settings.DeveloperProjectRoot);
        _godotExecutable = GameInstallService.FindGodotExecutable(_projectRoot);
        UpdateFeedFooterLabel.Text = HasReleaseFeed() ? "GITHUB-FEED VERKNÜPFT" : "UPDATE-FEED NICHT VERKNÜPFT";
        var canLaunchDev = _projectRoot is not null && _godotExecutable is not null;

        VersionLabel.Text = _installedGame?.Version ?? $"v{CurrentLauncherVersion}";
        BuildLabel.Text = _installedGame is null ? "LOKALER BUILD" : "INSTALLIERTE VERSION";
        InstallStateLabel.Text = _installedGame is not null
            ? $"SPIEL INSTALLIERT · {_installedGame.Version.ToUpperInvariant()}"
            : canLaunchDev ? "ENTWICKLUNGSBUILD BEREIT" : "SPIEL NICHT INSTALLIERT";
        PlayHintLabel.Text = _installedGame is not null
            ? "Dein Spielstand bleibt lokal gespeichert."
            : canLaunchDev ? "Lokales Godot-Projekt erkannt · startet ohne Editor." : "Verknüpfe einen Release oder einen lokalen Godot-Build.";

        var profile = SaveProfileService.ReadProfile();
        if (profile is null)
        {
            ProfileLabel.Text = "Vampirjäger";
            StatsLabel.Text = "Noch keine Runs aufgezeichnet";
            LastLootButton.Visibility = Visibility.Collapsed;
        }
        else
        {
            ProfileLabel.Text = profile.PlayerName;
            StatsLabel.Text = $"{profile.Runs} Runs  ·  {profile.Wins} Siege  ·  {profile.Kills:N0} Kills  ·  {profile.Gold:N0} Gold";
            LastLootButton.Visibility = profile.LastRunLoot.Count > 0 ? Visibility.Visible : Visibility.Collapsed;
        }

        RefreshActionButtons();
    }

    private async Task CheckUpdatesAsync(bool showErrors)
    {
        if (_busy)
            return;
        if (!HasReleaseFeed())
        {
            _latestRelease = null;
            _gameAsset = null;
            _launcherAsset = null;
            _canUpdateGame = false;
            _canUpdateLauncher = false;
            FeedStatusLabel.Text = "FEED EINRICHTEN";
            UpdateFeedFooterLabel.Text = "UPDATE-FEED NICHT VERKNÜPFT";
            ReleaseTitleLabel.Text = "Die Tore sind geschlossen";
            ReleaseBodyLabel.Text = "Verknüpfe in den Einstellungen ein GitHub-Repository mit veröffentlichten Releases.";
            PatchNotesButton.IsEnabled = false;
            StatusLabel.Text = "GitHub-Benutzer und Repository fehlen noch. Öffne ⚙ Einstellungen.";
            RefreshActionButtons();
            if (showErrors)
                Settings_Click(this, new RoutedEventArgs());
            return;
        }

        _latestRelease = null;
        _gameAsset = null;
        _launcherAsset = null;
        _canUpdateGame = false;
        _canUpdateLauncher = false;
        SetBusy(true);
        FeedStatusLabel.Text = "PRÜFE UPDATES";
        UpdateFeedFooterLabel.Text = "UPDATE-FEED WIRD GEPRÜFT";
        StatusLabel.Text = "Prüfe den neuesten Bloodveil-Release …";
        DownloadProgress.Visibility = Visibility.Visible;
        DownloadProgress.IsIndeterminate = true;
        try
        {
            _latestRelease = await _releaseClient.GetLatestReleaseAsync(_settings.GitHubOwner, _settings.GitHubRepository);
            _gameAsset = _latestRelease.Assets.FirstOrDefault(a => a.Name.Equals(GameInstallService.GameAssetName, StringComparison.OrdinalIgnoreCase));
            _launcherAsset = _latestRelease.Assets.FirstOrDefault(a => a.Name.Equals(GameInstallService.LauncherAssetName, StringComparison.OrdinalIgnoreCase));

            BuildLabel.Text = _latestRelease.Name.Length > 0 ? _latestRelease.Name : "LATEST RELEASE";
            VersionLabel.Text = _installedGame?.Version ?? _latestRelease.TagName;
            ReleaseTitleLabel.Text = _latestRelease.Name.Length > 0 ? _latestRelease.Name : $"Bloodveil {_latestRelease.TagName}";
            ReleaseBodyLabel.Text = FormatReleaseNotes(_latestRelease.Body);
            PatchNotesButton.IsEnabled = Uri.TryCreate(_latestRelease.HtmlUrl, UriKind.Absolute, out _);

            var installed = GameInstallService.ReadInstalledGame(_settings.InstallRoot);
            _installedGame = installed;
            _canUpdateGame = _gameAsset is not null && (installed is null || IsNewer(_latestRelease.TagName, installed.Version));
            var processPath = Environment.ProcessPath;
            _canUpdateLauncher = _launcherAsset is not null
                && GameInstallService.IsInstalledLauncher(_settings.InstallRoot, processPath)
                && IsNewer(_latestRelease.TagName, CurrentLauncherVersion);

            FeedStatusLabel.Text = _canUpdateGame || _canUpdateLauncher ? "UPDATE" : "AKTUELL";
            UpdateFeedFooterLabel.Text = "GITHUB-FEED AKTIV";
            StatusLabel.Text = _canUpdateLauncher
                ? $"Launcher-Update {_latestRelease.TagName} verfügbar."
                : _canUpdateGame ? $"Spiel-Update {_latestRelease.TagName} verfügbar."
                : $"Installierte Version: {installed?.Version ?? CurrentLauncherVersion}.";
            _settings.GitHubRepository = _settings.GitHubRepository.Trim();
            RefreshActionButtons();
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or InvalidOperationException or InvalidDataException or System.Text.Json.JsonException)
        {
            FeedStatusLabel.Text = "OFFLINE";
            UpdateFeedFooterLabel.Text = "UPDATE-FEED OFFLINE";
            ReleaseTitleLabel.Text = "Release-Feed nicht erreichbar";
            ReleaseBodyLabel.Text = "Prüfe Repository, Internetverbindung und die veröffentlichten Release-Dateien.";
            PatchNotesButton.IsEnabled = false;
            StatusLabel.Text = ex.Message;
            if (showErrors)
                MessageBox.Show(this, ex.Message, "Bloodveil Update", MessageBoxButton.OK, MessageBoxImage.Information);
        }
        finally
        {
            DownloadProgress.IsIndeterminate = false;
            DownloadProgress.Visibility = Visibility.Collapsed;
            SetBusy(false);
            RefreshActionButtons();
        }
    }

    private void RefreshActionButtons()
    {
        var canLaunch = _installedGame is not null || (_projectRoot is not null && _godotExecutable is not null);
        PlayButton.IsEnabled = !_busy && (canLaunch || _canUpdateGame);
        if (_canUpdateGame && _installedGame is null)
            PlayButton.Content = "SPIEL INSTALLIEREN";
        else if (_canUpdateGame)
            PlayButton.Content = "SPIELEN";
        else
            PlayButton.Content = "SPIELEN";

        GameUpdateButton.Visibility = _canUpdateGame ? Visibility.Visible : Visibility.Collapsed;
        GameUpdateButton.Content = _installedGame is null ? "SPIEL INSTALLIEREN" : "SPIEL UPDATE";
        GameUpdateButton.IsEnabled = !_busy;
        LauncherUpdateButton.Visibility = _canUpdateLauncher ? Visibility.Visible : Visibility.Collapsed;
        LauncherUpdateButton.Content = "LAUNCHER UPDATE";
        LauncherUpdateButton.IsEnabled = !_busy && _canUpdateLauncher;
    }

    private async void Play_Click(object sender, RoutedEventArgs e)
    {
        if (_canUpdateGame && _installedGame is null)
        {
            await UpdateGameAsync();
            return;
        }
        try
        {
            var installed = GameInstallService.ReadInstalledGame(_settings.InstallRoot);
            if (installed is not null)
            {
                GameInstallService.LaunchInstalledGame(installed);
                StatusLabel.Text = $"Blutmond gestartet · {installed.Version}";
                return;
            }
            var projectRoot = GameInstallService.FindProjectRoot(_settings.DeveloperProjectRoot);
            var godotExe = GameInstallService.FindGodotExecutable(projectRoot);
            if (projectRoot is not null && godotExe is not null)
            {
                var start = new ProcessStartInfo(godotExe) { UseShellExecute = false, WorkingDirectory = projectRoot, CreateNoWindow = true };
                start.ArgumentList.Add("--path");
                start.ArgumentList.Add(projectRoot);
                Process.Start(start);
                StatusLabel.Text = "Lokaler Bloodveil-Build gestartet.";
                return;
            }
            StatusLabel.Text = "Kein Spiel-Build gefunden. Verknüpfe einen GitHub-Release oder den Godot-Pfad.";
        }
        catch (Exception ex) when (ex is InvalidOperationException or System.ComponentModel.Win32Exception or IOException)
        {
            StatusLabel.Text = "Spielstart fehlgeschlagen: " + ex.Message;
        }
    }

    private async void GameUpdate_Click(object sender, RoutedEventArgs e) => await UpdateGameAsync();

    private async Task UpdateGameAsync()
    {
        if (_latestRelease is null || _gameAsset is null)
        {
            await CheckUpdatesAsync(showErrors: true);
            if (_latestRelease is null || _gameAsset is null)
                return;
        }

        SetBusy(true);
        DownloadProgress.Visibility = Visibility.Visible;
        DownloadProgress.IsIndeterminate = false;
        StatusLabel.Text = $"Lade {_latestRelease.TagName} …";
        try
        {
            var progress = new Progress<double>(value => DownloadProgress.Value = value * 100.0);
            var installed = await GameInstallService.InstallGameAsync(_settings.InstallRoot, _latestRelease, _gameAsset, _releaseClient, progress);
            _installedGame = installed;
            _canUpdateGame = false;
            FeedStatusLabel.Text = "SPIEL AKTUELL";
            StatusLabel.Text = $"Bloodveil {_latestRelease.TagName} wurde installiert.";
            RefreshLocalState();
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or IOException or InvalidDataException or UnauthorizedAccessException)
        {
            StatusLabel.Text = "Update fehlgeschlagen: " + ex.Message;
            MessageBox.Show(this, ex.Message, "Bloodveil Update", MessageBoxButton.OK, MessageBoxImage.Error);
        }
        finally
        {
            DownloadProgress.Visibility = Visibility.Collapsed;
            SetBusy(false);
            RefreshActionButtons();
        }
    }

    private async void LauncherUpdate_Click(object sender, RoutedEventArgs e)
    {
        if (_latestRelease is null || _launcherAsset is null)
            return;
        var processPath = Environment.ProcessPath;
        if (string.IsNullOrWhiteSpace(processPath) || !GameInstallService.IsInstalledLauncher(_settings.InstallRoot, processPath))
        {
            StatusLabel.Text = "Self-Update wird nach der Installation des Launchers aktiviert.";
            return;
        }

        SetBusy(true);
        DownloadProgress.Visibility = Visibility.Visible;
        DownloadProgress.IsIndeterminate = false;
        StatusLabel.Text = $"Bereite Launcher-Update {_latestRelease.TagName} vor …";
        try
        {
            var progress = new Progress<double>(value => DownloadProgress.Value = value * 100.0);
            var staged = await GameInstallService.DownloadLauncherUpdateAsync(
                _settings.InstallRoot, _latestRelease, _launcherAsset, _releaseClient, progress);
            GameInstallService.ScheduleLauncherReplacement(staged, processPath);
            StatusLabel.Text = "Launcher wird aktualisiert und neu gestartet.";
            Close();
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or IOException or InvalidDataException or UnauthorizedAccessException)
        {
            StatusLabel.Text = "Launcher-Update fehlgeschlagen: " + ex.Message;
            MessageBox.Show(this, ex.Message, "Bloodveil Launcher", MessageBoxButton.OK, MessageBoxImage.Error);
        }
        finally
        {
            DownloadProgress.Visibility = Visibility.Collapsed;
            SetBusy(false);
        }
    }

    private async void CheckUpdates_Click(object sender, RoutedEventArgs e) => await CheckUpdatesAsync(showErrors: true);

    private void Settings_Click(object sender, RoutedEventArgs e)
    {
        var dialog = new SettingsWindow(_settings) { Owner = this };
        if (dialog.ShowDialog() != true)
            return;
        _settings = dialog.SettingsResult;
        LauncherSettingsStore.Save(_settings);
        RefreshLocalState();
        _ = CheckUpdatesAsync(showErrors: false);
    }

    private void PatchNotes_Click(object sender, RoutedEventArgs e)
    {
        var url = _latestRelease?.HtmlUrl;
        if (string.IsNullOrWhiteSpace(url) && HasReleaseFeed())
            url = $"{ReleasePageBase}{_settings.GitHubOwner}/{_settings.GitHubRepository}/releases";
        OpenUrl(url);
    }

    private void LastLoot_Click(object sender, RoutedEventArgs e)
    {
        var profile = SaveProfileService.ReadProfile();
        if (profile is null || profile.LastRunLoot.Count == 0)
        {
            LastLootButton.Visibility = Visibility.Collapsed;
            StatusLabel.Text = "Noch keine Beute aus deinem letzten Run gespeichert.";
            return;
        }

        new LootWindow(profile.LastRunLoot) { Owner = this }.ShowDialog();
    }

    private void OpenGameFolder_Click(object sender, RoutedEventArgs e)
    {
        var folder = _installedGame?.VersionRoot ?? _projectRoot ?? _settings.InstallRoot;
        Directory.CreateDirectory(folder);
        Process.Start(new ProcessStartInfo("explorer.exe", folder) { UseShellExecute = true });
    }

    private void Backup_Click(object sender, RoutedEventArgs e)
    {
        try
        {
            var path = SaveProfileService.CreateBackup(_settings.InstallRoot);
            StatusLabel.Text = "Save-Backup erstellt · " + Path.GetFileName(path);
            Process.Start(new ProcessStartInfo("explorer.exe", Path.GetDirectoryName(path)!) { UseShellExecute = true });
        }
        catch (DirectoryNotFoundException ex)
        {
            StatusLabel.Text = ex.Message;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            StatusLabel.Text = "Backup fehlgeschlagen: " + ex.Message;
        }
    }

    private void TopBar_MouseLeftButtonDown(object sender, MouseButtonEventArgs e)
    {
        if (e.ButtonState == MouseButtonState.Pressed)
            DragMove();
    }

    private void Minimize_Click(object sender, RoutedEventArgs e) => WindowState = WindowState.Minimized;
    private void Close_Click(object sender, RoutedEventArgs e) => Close();

    private bool HasReleaseFeed()
        => !string.IsNullOrWhiteSpace(_settings.GitHubOwner) && !string.IsNullOrWhiteSpace(_settings.GitHubRepository);

    private void SetBusy(bool busy)
    {
        _busy = busy;
        RefreshActionButtons();
    }

    private static string FormatReleaseNotes(string body)
    {
        var compact = string.Join("\n", (body ?? "").Split('\n').Select(line => line.Trim()).Where(line => line.Length > 0));
        if (compact.Length == 0)
            return "Patchnotes folgen mit dem nächsten Release.";
        return compact.Length > 460 ? compact[..457] + "…" : compact;
    }

    private static bool IsNewer(string candidate, string current)
    {
        var candidateVersion = ParseVersion(candidate);
        var currentVersion = ParseVersion(current);
        if (candidateVersion is not null && currentVersion is not null)
            return candidateVersion > currentVersion;
        return !candidate.Equals(current, StringComparison.OrdinalIgnoreCase);
    }

    private static Version? ParseVersion(string value)
    {
        var versionPart = value.Trim().TrimStart('v', 'V').Split('-', '+')[0];
        return Version.TryParse(versionPart, out var version) ? version : null;
    }

    private static void OpenUrl(string? url)
    {
        if (string.IsNullOrWhiteSpace(url) || !Uri.TryCreate(url, UriKind.Absolute, out var uri) || uri.Scheme != Uri.UriSchemeHttps)
            return;
        Process.Start(new ProcessStartInfo(uri.ToString()) { UseShellExecute = true });
    }
}
