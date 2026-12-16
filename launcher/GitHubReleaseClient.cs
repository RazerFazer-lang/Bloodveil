using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Security.Cryptography;
using System.Text.Json;
using System.Text.Json.Serialization;
using System.Text.RegularExpressions;

namespace Bloodveil.Launcher;

public sealed class GitHubReleaseClient
{
    private static readonly HttpClient SharedClient = CreateClient();
    private readonly HttpClient Client;
    public GitHubReleaseClient() : this(SharedClient) { }
    internal GitHubReleaseClient(HttpClient client) => Client = client;
    private static readonly Regex RepositoryPart = new("^[A-Za-z0-9._-]+$", RegexOptions.Compiled);
    private static readonly JsonSerializerOptions JsonOptions = new() { PropertyNameCaseInsensitive = true };

    private static HttpClient CreateClient()
    {
        var client = new HttpClient { Timeout = TimeSpan.FromMinutes(15) };
        client.DefaultRequestHeaders.UserAgent.Add(new ProductInfoHeaderValue("BloodveilLauncher",
            typeof(GitHubReleaseClient).Assembly.GetName().Version!.ToString(3)));
        client.DefaultRequestHeaders.Accept.Add(new MediaTypeWithQualityHeaderValue("application/vnd.github+json"));
        client.DefaultRequestHeaders.Add("X-GitHub-Api-Version", "2022-11-28");
        return client;
    }

    public async Task<GitHubRelease> GetLatestReleaseAsync(string owner, string repository, CancellationToken cancellationToken = default)
    {
        ValidateRepository(owner, repository);
        var url = $"https://api.github.com/repos/{Uri.EscapeDataString(owner)}/{Uri.EscapeDataString(repository)}/releases/latest";
        using var response = await Client.GetAsync(url, HttpCompletionOption.ResponseHeadersRead, cancellationToken);
        if (response.StatusCode == HttpStatusCode.NotFound)
            throw new InvalidOperationException("Für dieses Repository gibt es noch keinen veröffentlichten Release.");
        if (response.StatusCode == HttpStatusCode.Forbidden)
            throw new InvalidOperationException("GitHub hat das Update-Limit erreicht. Versuche es später erneut.");

        response.EnsureSuccessStatusCode();
        await using var stream = await response.Content.ReadAsStreamAsync(cancellationToken);
        var release = await JsonSerializer.DeserializeAsync<GitHubRelease>(stream, JsonOptions, cancellationToken);
        return release ?? throw new InvalidDataException("GitHub hat keine Release-Daten zurückgegeben.");
    }

    public async Task DownloadAndVerifyAsync(
        GitHubReleaseAsset asset,
        string destinationPath,
        IProgress<double>? progress = null,
        CancellationToken cancellationToken = default)
    {
        if (!Uri.TryCreate(asset.BrowserDownloadUrl, UriKind.Absolute, out var uri) || uri.Scheme != Uri.UriSchemeHttps)
            throw new InvalidDataException("Der Release enthält keinen gültigen HTTPS-Download-Link.");

        var expectedHash = GetExpectedSha256(asset.Digest);
        Directory.CreateDirectory(Path.GetDirectoryName(destinationPath)!);
        var partialPath = destinationPath + "." + Guid.NewGuid().ToString("N") + ".part";
        try
        {
            using var response = await Client.GetAsync(uri, HttpCompletionOption.ResponseHeadersRead, cancellationToken);
            response.EnsureSuccessStatusCode();
            var totalBytes = response.Content.Headers.ContentLength ?? asset.Size;
            await using var input = await response.Content.ReadAsStreamAsync(cancellationToken);
            await using (var output = new FileStream(partialPath, FileMode.Create, FileAccess.Write, FileShare.None, 128 * 1024, useAsync: true))
            {
                var buffer = new byte[128 * 1024];
                long received = 0;
                int read;
                while ((read = await input.ReadAsync(buffer, cancellationToken)) > 0)
                {
                    await output.WriteAsync(buffer.AsMemory(0, read), cancellationToken);
                    received += read;
                    if (totalBytes > 0)
                        progress?.Report(Math.Clamp((double)received / totalBytes, 0.0, 1.0));
                }
                await output.FlushAsync(cancellationToken);
            }

            byte[] actualHash;
            // Windows denies rename and cleanup while the verification stream is open.
            await using (var hashStream = File.OpenRead(partialPath))
                actualHash = await SHA256.HashDataAsync(hashStream, cancellationToken);
            if (!CryptographicOperations.FixedTimeEquals(Convert.FromHexString(expectedHash), actualHash))
                throw new InvalidDataException("Der SHA-256-Prüfwert des Downloads stimmt nicht mit GitHub überein.");

            File.Move(partialPath, destinationPath, overwrite: true);
            progress?.Report(1.0);
        }
        catch
        {
            if (File.Exists(partialPath))
                File.Delete(partialPath);
            throw;
        }
    }

    private static void ValidateRepository(string owner, string repository)
    {
        if (!RepositoryPart.IsMatch(owner) || !RepositoryPart.IsMatch(repository))
            throw new InvalidOperationException("Bitte einen gültigen GitHub Owner und Repository-Namen eintragen.");
    }

    private static string GetExpectedSha256(string? digest)
    {
        if (string.IsNullOrWhiteSpace(digest) || !digest.StartsWith("sha256:", StringComparison.OrdinalIgnoreCase))
            throw new InvalidDataException("GitHub liefert für dieses Release keinen SHA-256-Prüfwert.");
        var hash = digest["sha256:".Length..].Trim();
        if (hash.Length != 64 || !hash.All(Uri.IsHexDigit))
            throw new InvalidDataException("Der SHA-256-Prüfwert des Release-Assets ist ungültig.");
        return hash;
    }
}

public sealed class GitHubRelease
{
    [JsonPropertyName("tag_name")]
    public string TagName { get; set; } = "";

    [JsonPropertyName("name")]
    public string Name { get; set; } = "";

    [JsonPropertyName("body")]
    public string Body { get; set; } = "";

    [JsonPropertyName("html_url")]
    public string HtmlUrl { get; set; } = "";

    [JsonPropertyName("published_at")]
    public DateTimeOffset? PublishedAt { get; set; }

    [JsonPropertyName("assets")]
    public List<GitHubReleaseAsset> Assets { get; set; } = [];
}

public sealed class GitHubReleaseAsset
{
    [JsonPropertyName("name")]
    public string Name { get; set; } = "";

    [JsonPropertyName("browser_download_url")]
    public string BrowserDownloadUrl { get; set; } = "";

    [JsonPropertyName("size")]
    public long Size { get; set; }

    [JsonPropertyName("digest")]
    public string? Digest { get; set; }
}
