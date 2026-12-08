using System;
using System.IO;
using System.Management.Automation;
using System.Management.Automation.Runspaces;
using System.Threading;
using System.Windows.Forms;

internal static class QuickDriveLauncher
{
    [STAThread]
    private static int Main()
    {
        try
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
                using (var command = PowerShell.Create())
                {
                    command.Runspace = runspace;
                    command.AddCommand(script);
                    command.Invoke();
                    if (command.HadErrors)
                        throw new InvalidOperationException(command.Streams.Error[0].ToString());
                }
            }
            return 0;
        }
        catch (Exception error)
        {
            MessageBox.Show(error.Message, "Quick Drive could not open", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }
}
