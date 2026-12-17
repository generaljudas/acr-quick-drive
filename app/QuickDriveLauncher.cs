using System;
using System.IO;
using System.Management.Automation;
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

internal static class QuickDriveLauncher
{
    [STAThread]
    private static int Main(string[] args)
    {
        try
        {
            var updater = new DesktopUpdate(AppDomain.CurrentDomain.BaseDirectory);
            using (var gate = updater.Enter())
            {
                if (gate == null) return 0;
                try {
                    if (updater.RecoverIfPending()) return 0;
                    RunLauncher(updater, updater.FinishStartup(args));
                } finally { gate.ReleaseMutex(); }
            }
            return 0;
        }
        catch (Exception error)
        {
            MessageBox.Show(error.Message, "Quick Drive could not open", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }

    private static void RunLauncher(DesktopUpdate updater, string resume)
    {
        string script = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "app", "QuickDrive.ps1");
        if (!File.Exists(script))
            throw new FileNotFoundException("Extract the complete Quick Drive ZIP and open Quick Drive.exe from the extracted folder.");

        var settings = InitialSessionState.CreateDefault();
        settings.ExecutionPolicy = Microsoft.PowerShell.ExecutionPolicy.RemoteSigned;
        using (var runspace = RunspaceFactory.CreateRunspace(settings))
        {
            runspace.ApartmentState = ApartmentState.STA;
            runspace.ThreadOptions = PSThreadOptions.UseCurrentThread;
            runspace.Open();
            runspace.SessionStateProxy.SetVariable("QDDesktopUpdate", updater);
            runspace.SessionStateProxy.SetVariable("QDUpdateResume", resume);
            using (var command = PowerShell.Create())
            {
                command.Runspace = runspace;
                command.AddCommand(script);
                command.Invoke();
                if (command.HadErrors)
                    throw new InvalidOperationException(command.Streams.Error[0].ToString());
            }
        }
    }
}
