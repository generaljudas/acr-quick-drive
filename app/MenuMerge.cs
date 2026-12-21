// Small out-of-process .NET 10 bridge. Quick Drive itself hosts Windows
// PowerShell 5.1. Never load a mod-provided assembly into either process.
using System;
using System.Collections;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;

internal static class MenuMerge {
    const string Build = "26756580";
    const string Folder = "AcrLauncher Merged Tables";
    static readonly string Local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
    static readonly string Tools = Path.Combine(Local, "Programs", "ACR Launcher");
    static readonly string State = Path.Combine(Local, "AcrLauncher");

    static void Require(bool condition, string message) {
        if (!condition) throw new InvalidOperationException(message);
    }

    static string Checked(string root, string file, string pin) {
        string path = Path.Combine(root,file);
        Require(File.Exists(path), "Missing " + file + ". Install ACR Launcher 0.1.0 and its local menu tools.");
        using (var sha = SHA256.Create())
        using (var stream = File.OpenRead(path))
            Require(BitConverter.ToString(sha.ComputeHash(stream)).Replace("-","") == pin,
                "Unsupported " + file + ". This Quick Drive version needs the tested ACR Launcher tools.");
        return path;
    }

    static void Plain(string path) {
        Require((File.GetAttributes(path) & FileAttributes.ReparsePoint) == 0,
            "Cannot merge through a linked child: " + path);
    }

    static void CheckTree(string dir) {
        foreach (string item in Directory.EnumerateFileSystemEntries(dir)) {
            Plain(item);
            if (Directory.Exists(item)) CheckTree(item);
        }
    }

    // The shared merger owns its entire output directory. Never hand it a
    // directory containing unrelated files or a partial/disabled installation.
    internal static void CheckOutput(string output) {
        Require(!File.Exists(output), "A file occupies the merged menu directory.");
        if (!Directory.Exists(output)) return;
        Plain(output);
        string stem = null;
        int count = 0;
        foreach (string file in Directory.EnumerateFileSystemEntries(output)) {
            Plain(file);
            string name = Path.GetFileNameWithoutExtension(file);
            Require(File.Exists(file) && new FileInfo(file).Length > 0 &&
                Regex.IsMatch(Path.GetFileName(file), @"\A(?:zz_)?AcrLauncherTables_[1-9][0-9]{0,8}_P\.(pak|utoc|ucas)\z",
                    RegexOptions.IgnoreCase | RegexOptions.CultureInvariant) &&
                (stem == null || stem == name), "Unexpected files in " + Folder + ". No menu change made.");
            stem = name;
            count++;
        }
        Require(count == 0 || (count == 3 && File.Exists(Path.Combine(output,stem+".pak")) &&
            File.Exists(Path.Combine(output,stem+".utoc")) && File.Exists(Path.Combine(output,stem+".ucas"))),
            "Incomplete shared menu. Repair it in ACR Launcher first.");
    }

    static void Idle(string root) {
        foreach (Process process in Process.GetProcesses()) {
            using (process) {
                string name = process.ProcessName;
                Require(!Regex.IsMatch(name, @"^(acr($|-)|AssettoCorsaRally|AcrLauncher$|Contour$)", RegexOptions.IgnoreCase),
                    "Close ACR, ACR Launcher and Contour before merging the stage menu.");
            }
        }
        // The engine clears this location at startup. An existing directory
        // may belong to another in-progress or interrupted operation.
        string work = Path.Combine(root,"AcrLauncher-work");
        Require(!Directory.Exists(work) && !File.Exists(work), "ACR Launcher's working folder is in use. Check it before retrying.");
    }

    static object Get(object target, string property) {
        return target.GetType().GetProperty(property).GetValue(target,null);
    }

    static object Status(Type scanner, Type tables, object game) {
        object mods = scanner.GetMethod("ScanAll").Invoke(null,new object[]{game});
        return tables.GetMethod("Check").Invoke(null,new object[]{game,mods});
    }

    // The last mod was removed. Keep the complete generated trio off the
    // mount so the next scan sees stock tables. Never delete launcher state.
    internal static string ArchiveMenu(string root, string mods) {
        string parent = root;
        if ((File.GetAttributes(mods) & FileAttributes.ReparsePoint) != 0) {
            // Compile with Framework csc, run under the pinned .NET 10 host.
            var resolve = typeof(DirectoryInfo).GetMethod("ResolveLinkTarget",new[]{typeof(bool)});
            Require(resolve != null, "Cannot resolve the mod mount.");
            mods = ((DirectoryInfo)resolve.Invoke(new DirectoryInfo(mods),new object[]{true})).FullName;
            if (!String.Equals(Path.GetPathRoot(mods),Path.GetPathRoot(root),StringComparison.OrdinalIgnoreCase))
                parent = Path.GetDirectoryName(mods);
            Require(!String.IsNullOrEmpty(parent), "Cannot archive beside a drive root.");
        }
        Require(!(parent + Path.DirectorySeparatorChar).StartsWith(mods + Path.DirectorySeparatorChar,
                StringComparison.OrdinalIgnoreCase), "The recovery folder must be outside the mod mount.");
        Plain(parent);
        Plain(mods);
        string output = Path.Combine(mods,Folder);
        CheckOutput(output);
        string[] indexes = Directory.GetFiles(output,"*.utoc");
        Require(indexes.Length == 1 && new FileInfo(indexes[0]).Length <= 1024*1024,
                "Unexpected shared menu index.");
        string index = Encoding.ASCII.GetString(File.ReadAllBytes(indexes[0]));
        Require(index.StartsWith("-==--==--==--==-",StringComparison.Ordinal)
                && index.Contains("DT_TracksVariants.uasset") && index.Contains("DT_Levels.uasset"),
                "Cannot identify the old stage menu. Left it in place.");
        string archive = Path.Combine(parent,"QuickDrive-previous-menu-" + Guid.NewGuid().ToString("N"));
        Directory.Move(output,archive);
        return archive;
    }

    static void Run(string root, string action) {
        string paks = Path.Combine(root,@"acr\Content\Paks");
        string mods = Path.Combine(paks,"~mods");
        string output = Path.Combine(mods,Folder);
        Require(Directory.Exists(mods), "No installed mods found.");
        Idle(root);
        // Only the ~mods root may redirect to another volume.
        CheckTree(mods);
        CheckOutput(output);
        string disabled = Path.Combine(root,"ACR-Disabled-Mods");
        if (Directory.Exists(disabled)) {
            Plain(disabled);
            CheckTree(disabled);
            Require(!Directory.Exists(Path.Combine(disabled,Folder)), "The shared menu is disabled in ACR Launcher. Enable it there first.");
        }
        Plain(State);
        foreach (string file in new[]{"tables_merge.json","tables_merge_report.txt"}) {
            string path = Path.Combine(State,file);
            Require(!Directory.Exists(path),"Unexpected launcher state directory.");
            if (File.Exists(path)) Plain(path);
        }
        string corePath = Checked(Tools,"AcrLauncher.Core.dll","D359E85B5F729F164135D6A5BE3AD1728FF1D927D929F2B408D73BD6D64536F0");
        string contentPath = Checked(Tools,"AcrLauncher.Content.dll","A3D5E8758008BE7E9A9C03367838B4F08CE2735D509A30DD2856AF504E9DD840");
        Checked(Tools,"UAssetAPI.dll","1E73A866A6BC6D21A14F2556158160968FAF5BBC59AE6C48B8F2F360ACDAD0C9");
        Checked(Tools,"Newtonsoft.Json.dll","A28C251DFE36D881E9E2462E171441B8B0EC156FE3F452602C9149B1B9EFE05B");
        string retoc = Checked(Tools,@"tools\retoc\retoc.exe","A145F3557EC60B163ED1B78B2F380232D2753FA30350C8013C98E171DB3AE7E7");
        Checked(Tools,@"tools\retoc\oo2core_9_win64.dll","CBA19529D0A3B5EC9C630E95652AF01E123AE29A34A8A5F7507F5BCF23D9E82B");
        string map = Checked(State,"acr_"+Build+".usmap","8D9CACA08581E01845D1221445267432F9F8A244814A7F8C0CAA97907BC19B60");

        Assembly core = Assembly.LoadFrom(corePath);
        Type tables = core.GetType("AcrLauncher.Core.TableMods",true);
        Type scanner = core.GetType("AcrLauncher.Core.ModScanner",true);
        object game = Activator.CreateInstance(core.GetType("AcrLauncher.Core.GameInstall",true),root,Build);
        Require((bool)Get(game,"LooksValid") &&
            (string)tables.GetMethod("Dir").Invoke(null,new[]{game}) == output &&
            (string)tables.GetProperty("StatePath").GetValue(null,null) == Path.Combine(State,"tables_merge.json") &&
            (string)tables.GetProperty("ReportPath").GetValue(null,null) == Path.Combine(State,"tables_merge_report.txt"),
            "Unexpected game or shared menu paths.");

        object status = Status(scanner,tables,game);
        if (!(bool)Get(status,"NeedsMerge")) {
            Console.WriteLine("Current|No stage menu changes needed.");
            return;
        }
        if (Get(status,"Need").ToString() == "OwnPakLeft") {
            if (action == "Check") {
                Console.WriteLine("Obsolete|Archive the unused shared menu from " + output);
                return;
            }
            Require(action == "Archive", "The mod list changed. Check the menu again.");
            Idle(root);
            Require(Get(Status(scanner,tables,game),"Need").ToString() == "OwnPakLeft",
                    "The mod list changed. Check the menu again.");
            Console.WriteLine("Merged|Unused menu moved to " + ArchiveMenu(root,mods));
            return;
        }
        Require(action != "Archive","The mod list changed. Check the menu again.");
        string stem = (string)tables.GetMethod("StemAfter").Invoke(null,new[]{Get(status,"Mods")});
        if (action == "Check") {
            Console.WriteLine("Needed|"+Path.Combine(output,stem)+" (.pak, .utoc, .ucas)");
            return;
        }

        // Use the same generation, validation, installation and fingerprint
        // writer as ACR Launcher. No second override or independent cache.
        Type engine = Assembly.LoadFrom(contentPath).GetType("AcrLauncher.Content.TableMerge",true);
        Idle(root);
        CheckOutput(output);
        object report = engine.GetMethod("Run",BindingFlags.Static|BindingFlags.Public).Invoke(null,
            new object[]{game,map,retoc,null,CancellationToken.None,null,null});
        Require((bool)Get(report,"Ok"),(string)Get(report,"Summary"));
        CheckOutput(output);
        Require(File.Exists(Path.Combine(output,stem+".utoc")) &&
            !(bool)Get(Status(scanner,tables,game),"NeedsMerge"),
            "The shared menu is not current. Check the launcher report and retry after stage changes finish.");
        int warnings = ((ICollection)Get(report,"Problems")).Count;
        Console.WriteLine("Merged|Stage menu merged." + (warnings == 0 ? "" :
            " Review "+warnings+" warnings in "+Path.Combine(State,"tables_merge_report.txt")));
    }

    public static int Main(string[] args) {
        Console.OutputEncoding = new UTF8Encoding(false);
        try {
            Require(args.Length == 3 && args[1] == Build && (args[2] == "Check" || args[2] == "Merge" || args[2] == "Archive"),
                "Unsupported build or menu command.");
            bool created;
            using (var mutex = new Mutex(true,@"Local\QuickDriveSharedMenu",out created)) {
                Require(created,"A menu operation is already running.");
                Run(Path.GetFullPath(args[0]),args[2]);
            }
            return 0;
        } catch (Exception e) {
            Console.WriteLine("Error|"+e.GetBaseException().Message);
            return 1;
        }
    }
}
