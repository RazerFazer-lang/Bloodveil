using Bloodveil.Launcher;
using System.Reflection;
using System.Security.Cryptography;
using System.Diagnostics;

static class Program
{
    static readonly string Version = "v" + Assembly.GetExecutingAssembly().GetName().Version!.ToString(3);

    [STAThread]
    static int Main(string[] args)
    {
        if (args is ["--verify-setup"])
        {
            // Exercise the real packaged resources without touching profiles or shortcuts.
            string root = Path.Combine(AppContext.BaseDirectory, "SetupCheck-" + Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(root);
            try
            {
                var old = Install(root);
                using var lockedGame = File.OpenRead(old.game.ExecutablePath);
                using var lockedLauncher = File.OpenRead(old.launcher);
                var next = Install(root);
                var current = GameInstallService.ReadInstalledGame(root);
                if (current?.ExecutablePath != next.game.ExecutablePath || current.Version != Version ||
                    current.ExecutablePath == old.game.ExecutablePath) throw new InvalidDataException("Invalid update pointer");
                File.WriteAllText(Path.Combine(root,"passed.txt"),current.ExecutablePath);
                return 0;
            }
            catch(Exception e) { File.WriteAllText(Path.Combine(root,"failed.txt"), e.ToString()); return 1; }
        }
        ApplicationConfiguration.Initialize();
        string target = LauncherSettingsStore.Load().InstallRoot;
        using var form = new Form {
            Text = "Bloodveil  ·  Setup", ClientSize = new Size(540, 283),
            FormBorderStyle = FormBorderStyle.FixedDialog, MaximizeBox = false,
            StartPosition = FormStartPosition.CenterScreen, BackColor = Color.FromArgb(17,17,25),
            ForeColor = Color.AntiqueWhite, Font = new Font("Segoe UI", 10)
        };
        var title = new Label {Text="BLOODVEIL", Bounds=new Rectangle(28,21,480,53), Font=new Font("Georgia",26), ForeColor=Color.BurlyWood};
        var status = new Label {Text="Spiel und Launcher  ·  " + Version + "  ·  Windows x64\n\n"+target+"\nSpielstände bleiben erhalten.", Bounds=new Rectangle(30,83,480,100)};
        var bar = new ProgressBar {Bounds=new Rectangle(30,183,480,4),Visible=false,Style=ProgressBarStyle.Marquee};
        var button = new Button {Text="Installieren",Bounds=new Rectangle(30,209,480,47),BackColor=Color.FromArgb(123,23,48),FlatStyle=FlatStyle.Flat};
        form.Controls.AddRange([title,status,bar,button]);
        form.FormClosing += (_,e) => e.Cancel = !button.Enabled;
        string? launcher = null;
        button.Click += async (_,_) => {
            try
            {
                if (launcher != null) {
                    Process.Start(new ProcessStartInfo(launcher){UseShellExecute=true,WorkingDirectory=Path.GetDirectoryName(launcher)!});
                    form.Close();
                    return;
                }
                button.Enabled=false;
                bar.Visible=true;
                status.Text="Dateien werden geprüft und installiert …";
                var result = await Task.Run(() => Install(target));
                Shortcut(Environment.SpecialFolder.DesktopDirectory, result.launcher);
                Shortcut(Environment.SpecialFolder.Programs, result.launcher);
                launcher=result.launcher;
                status.Text="Bloodveil " + Version + " ist installiert.\n\nBlütenfurt und Lavendeltal findest du unter Welten.";
                button.Text="Launcher öffnen";
            }
            catch(Exception e) {
                status.Text="Installation oder Start fehlgeschlagen.\n"+e.Message;
                MessageBox.Show(form,e.Message,"Bloodveil",MessageBoxButtons.OK,MessageBoxIcon.Error);
            }
            finally { if (!form.IsDisposed) { button.Enabled=true; bar.Visible=false; } }
        };
        Application.Run(form);
        return 0;
    }

    static Stream Verified(string name,string expected)
    {
        var stream=Assembly.GetExecutingAssembly().GetManifestResourceStream(name)!;
        if(Convert.ToHexString(SHA256.HashData(stream))!=expected)
            throw new InvalidDataException("Beschädigtes Paket: "+name);
        stream.Position=0;
        return stream;
    }

    static (string launcher, GameInstallInfo game) Install(string root)
    {
        using var game=Verified("game",Checksums.Game);
        using var launcher=Verified("launcher",Checksums.Launcher);
        var dir=Path.Combine(root,"Launcher",Version+"-"+Guid.NewGuid().ToString("N")[..8]);
        Directory.CreateDirectory(dir);
        var path=Path.Combine(dir,"Bloodveil.Launcher.exe");
        using(var output=File.Open(path,FileMode.CreateNew,FileAccess.Write,FileShare.None))
            launcher.CopyTo(output);
        return (path,GameInstallService.InstallArchive(root,Version,game));
    }

    static void Shortcut(Environment.SpecialFolder folder,string exe)
    {
        dynamic shell=Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell")!)!;
        dynamic link=shell.CreateShortcut(Path.Combine(Environment.GetFolderPath(folder),"Bloodveil.lnk"));
        link.TargetPath=exe;
        link.WorkingDirectory=Path.GetDirectoryName(exe);
        link.Description="Bloodveil " + Version;
        link.Save();
    }
}
