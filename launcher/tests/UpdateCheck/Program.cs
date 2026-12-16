using Bloodveil.Launcher;
using System.IO.Compression;
using System.Security.Cryptography;

var dir = Directory.CreateTempSubdirectory("Bloodveil-Update-");
var root = dir.FullName;
var bytes = new MemoryStream();
using (var zip = new ZipArchive(bytes, ZipArchiveMode.Create, true))
{
    foreach (var name in new[]{"Bloodveil.exe","Bloodveil.Launcher.exe"})
    {
        using var entry = zip.CreateEntry(name).Open();
        entry.Write(new byte[]{1,2,3,4});
    }
}
var data = bytes.ToArray();
using var http = new HttpClient(new FakeDownload(data));
var client = new GitHubReleaseClient(http);
var release = new GitHubRelease { TagName="v0.4.3" };
var asset = new GitHubReleaseAsset { BrowserDownloadUrl="https://example.invalid/mock", Digest="sha256:"+Convert.ToHexString(SHA256.HashData(data)) };
try
{
    var first = await GameInstallService.InstallGameAsync(root, release,asset,client);
    using var locked = File.OpenRead(first.ExecutablePath);
    var pointer = Path.Combine(root,"Game","current.json");
    using var reader = File.OpenRead(pointer);
    var unlock = Task.Run(async () => { await Task.Delay(350); reader.Dispose(); });
    var next = await GameInstallService.InstallGameAsync(root,release,asset,client);
    await unlock;
    if (next.VersionDirectory==first.VersionDirectory || GameInstallService.ReadInstalledGame(root)?.ExecutablePath != next.ExecutablePath)
        throw new Exception("Update pointer failure");
    var staged=await GameInstallService.DownloadLauncherUpdateAsync(root,release,asset,client);
    using var stagedLock=File.OpenRead(staged);
    await GameInstallService.DownloadLauncherUpdateAsync(root,release,asset,client);
    asset.Digest="sha256:"+new string('0',64);
    try
    {
        await GameInstallService.InstallGameAsync(root,release,asset,client);
        throw new Exception("Bad hash accepted");
    }
    catch (InvalidDataException) {}
    if (Directory.EnumerateFiles(root,"*.part",SearchOption.AllDirectories).Any() ||
        GameInstallService.ReadInstalledGame(root)?.ExecutablePath!=next.ExecutablePath)
        throw new Exception("Failed update modified installed game");
    Console.WriteLine("PASS verified download, locked game, busy pointer, locked launcher staging, invalid hash rollback");
}
finally { dir.Delete(true); }

sealed class FakeDownload(byte[] data) : HttpMessageHandler
{
    protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request,CancellationToken token) =>
        Task.FromResult(new HttpResponseMessage(System.Net.HttpStatusCode.OK) { Content = new ByteArrayContent(data) });
}
