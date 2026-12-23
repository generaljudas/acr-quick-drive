using System;
using System.Collections;
using System.IO;
using System.Management.Automation;
using System.Management.Automation.Language;
using System.Management.Automation.Runspaces;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

// The desktop host can also tint native window chrome. Unsupported Windows
// versions keep their default chrome and the form still uses its own palette.
public static class QuickDriveTheme
{
    [DllImport("dwmapi.dll")]
    private static extern int DwmSetWindowAttribute(IntPtr handle, int attribute, ref int value, int size);

    public static void SetTitleBar(Form window, bool dark)
    {
        const int UseImmersiveDarkMode = 20;
        int enabled = dark ? 1 : 0;
        DwmSetWindowAttribute(window.Handle, UseImmersiveDarkMode, ref enabled, sizeof(int));
    }
}

// Background runspaces use the same resources as the main window. Give the
// parser a source path for $PSScriptRoot and diagnostics, without opening it.
public static class QuickDriveScripts
{
    public static ScriptBlock Load(string name)
    {
        using (var stream = typeof(QuickDriveScripts).Assembly.GetManifestResourceStream(name))
        {
            if (stream == null) throw new InvalidOperationException("Missing launcher resource: " + name);
            using (var reader = new StreamReader(stream))
            {
                Token[] tokens;
                ParseError[] errors;
                var path = Path.Combine(Path.GetDirectoryName(typeof(QuickDriveScripts).Assembly.Location), "app", name);
                var script = Parser.ParseInput(reader.ReadToEnd(), path, out tokens, out errors);
                if (errors.Length != 0) throw new ParseException(errors);
                return script.GetScriptBlock();
            }
        }
    }
}

internal static class QuickDriveLauncher
{
    [STAThread]
    private static int Main(string[] args)
    {
        bool cli = args.Length > 0 && args[0] != "--after-update";
        try
        {
            // A parent PowerShell 7 session can point module discovery at
            // incompatible versions of the Windows PowerShell cmdlets.
            Environment.SetEnvironmentVariable("PSModulePath",
                Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\Modules"));
            if (cli)
            {
                Console.SetOut(new StreamWriter(Console.OpenStandardOutput(), new System.Text.UTF8Encoding(false)) { AutoFlush = true });
                return RunLauncher(null, null, ReadOptions(args));
            }
            var updater = new DesktopUpdate(AppDomain.CurrentDomain.BaseDirectory);
            using (var gate = updater.Enter())
            {
                if (gate == null) return 0;
                try {
                    if (updater.RecoverIfPending()) return 0;
                    RunLauncher(updater, updater.FinishStartup(args), new Hashtable());
                } finally { gate.ReleaseMutex(); }
            }
            return 0;
        }
        catch (Exception error)
        {
            if (cli) Console.Error.WriteLine(error.Message);
            else MessageBox.Show(error.Message, "Quick Drive could not open", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }

    private static readonly string[] OptionNames = {
        "Action", "Stage", "Car", "Mode", "TimeOfDay", "Weather", "Wetness", "Snow",
        "KeepLogos", "Calendar", "RequestId", "PlanId", "Approval", "CheckForm"
    };

    private static Hashtable ReadOptions(string[] args)
    {
        var options = new Hashtable(StringComparer.OrdinalIgnoreCase);
        for (int i = 0; i < args.Length; ++i)
        {
            if (!args[i].StartsWith("-")) throw new ArgumentException("Expected a named option.");
            string key = args[i].Substring(1);
            if (Array.FindIndex(OptionNames, name => name.Equals(key, StringComparison.OrdinalIgnoreCase)) < 0)
                throw new ArgumentException("Unknown option: " + key);
            if (key.Equals("CheckForm", StringComparison.OrdinalIgnoreCase) ||
                key.Equals("KeepLogos", StringComparison.OrdinalIgnoreCase))
                options.Add(key, true);
            else if (++i < args.Length)
                options.Add(key, args[i]);
            else throw new ArgumentException("Missing value for " + key);
        }
        if (options.ContainsKey("CheckForm"))
        {
            if (options.Count != 1) throw new ArgumentException("Use -CheckForm alone.");
        }
        else if (!options.ContainsKey("Action") || "UI".Equals((string)options["Action"], StringComparison.OrdinalIgnoreCase))
            throw new ArgumentException("Specify -Action with its options.");
        return options;
    }

    private static int RunLauncher(DesktopUpdate updater, string resume, Hashtable options)
    {
        if (!File.Exists(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "app", "QuickDrive.ico")))
            throw new FileNotFoundException("Extract the complete Quick Drive ZIP and open Quick Drive.exe from the extracted folder.");

        using (var runspace = RunspaceFactory.CreateRunspace())
        {
            runspace.ApartmentState = ApartmentState.STA;
            runspace.ThreadOptions = PSThreadOptions.UseCurrentThread;
            runspace.Open();
            runspace.SessionStateProxy.SetVariable("QDDesktopUpdate", updater);
            runspace.SessionStateProxy.SetVariable("QDUpdateResume", resume);
            runspace.SessionStateProxy.SetVariable("QDOptions", options);
            runspace.SessionStateProxy.SetVariable("QDEntry", QuickDriveScripts.Load("QuickDrive.ps1"));
            using (var command = PowerShell.Create())
            {
                command.Runspace = runspace;
                command.AddScript(updater == null
                    ? "& $QDEntry @QDOptions | ForEach-Object { [Console]::WriteLine([string]$_) }"
                    : "& $QDEntry");
                command.Invoke();
                if (command.HadErrors)
                    throw new InvalidOperationException(command.Streams.Error[0].ToString());
                return (int)(runspace.SessionStateProxy.GetVariable("QDExitCode") ?? 0);
            }
        }
    }
}
