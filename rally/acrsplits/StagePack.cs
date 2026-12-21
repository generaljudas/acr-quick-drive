using System;
using System.Diagnostics;
using System.Drawing;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace QuickDrive.Rally {
    public sealed class StagePack : Form {
        readonly ComboBox route=new ComboBox(), car=new ComboBox();
        readonly Label conditions=new Label(), status=new Label();
        readonly Button action=new Button();
        readonly RallyClient client;
        bool prepared, busy;

        [STAThread]
        static int Main(string[] args) {
            using (var gate=new Mutex(false,@"Local\ContourChristmasRally2026")) {
                try {
                    if(!gate.WaitOne(0)) {
                        if(args.Length==0) MessageBox.Show("Close the other Christmas Rally window first.");
                        return 1;
                    }
                } catch (AbandonedMutexException) { /* The previous window exited. */ }
                try {
                    Environment.SetEnvironmentVariable("PSModulePath",
                        System.IO.Path.Combine(Environment.SystemDirectory,@"WindowsPowerShell\v1.0\Modules"));
                    System.Net.ServicePointManager.SecurityProtocol=System.Net.SecurityProtocolType.Tls12;
                    Application.EnableVisualStyles();
                    Application.SetCompatibleTextRenderingDefault(false);
                    using(var form=new StagePack()) {
                        if(args.Length==0) Application.Run(form);
                        else if(args.Length==1 && args[0]=="--check") {
                            form.CreateControl();
                            if(form.route.Items.Count!=RallyClient.Stages.Length || form.car.SelectedIndex<0) return 1;
                        } else return 1;
                    }
                    return 0;
                } catch(Exception ex) {
                    if(args.Length==0) MessageBox.Show(ex.Message,"Contour");
                    else Console.Error.WriteLine(ex);
                    return 1;
                } finally { gate.ReleaseMutex(); }
            }
        }

        void Place(Control c,string text,int x,int y,int w,int h) {
            c.SetBounds(x,y,w,h); c.Text=text; Controls.Add(c);
        }
        public StagePack() {
            Text="Contour  /  Christmas Rally stage pack";
            Font=new Font("Segoe UI",10); AutoScaleMode=AutoScaleMode.Dpi;
            FormBorderStyle=FormBorderStyle.FixedSingle; MaximizeBox=false;
            StartPosition=FormStartPosition.CenterScreen;
            ClientSize=new Size(612,535);
            ContourHeader.Add(this,"Stage pack");
            Place(new Label{Font=new Font(Font.FontFamily,20,FontStyle.Bold)},"Christmas Rally",26,79,550,46);
            Place(new Label(),"Set up the stages and drive in local Free Practice. This tool does not enter the rally or submit times. Close Assetto Corsa Rally before each launch.",28,130,554,58);
            var bold=new Font(Font.FontFamily,9,FontStyle.Bold);
            Place(new Label{Font=bold},"Stage",28,196,268,23);
            Place(new Label{Font=bold},"Car",314,196,260,23);
            Place(route,"",30,220,275,32); Place(car,"",316,220,266,32);
            route.DropDownStyle=car.DropDownStyle=ComboBoxStyle.DropDownList;
            route.AccessibleName="Stage"; car.AccessibleName="Car";
            foreach(var s in RallyClient.Stages) route.Items.Add("SS"+(route.Items.Count+1)+"    "+s["name"]);
            foreach(var c in RallyClient.Cars) car.Items.Add(c["name"]);
            Place(conditions,"",28,260,554,32);
            route.SelectedIndexChanged+=(s,e)=>RefreshStage();
            route.SelectedIndex=0;
            car.SelectedIndex=Array.FindIndex(RallyClient.Cars,c=>(string)c["id"]=="SubaruImprezaS3");
            status.BackColor=ColorTranslator.FromHtml("#e6eee3"); status.Padding=new Padding(12,7,12,7);
            status.TextAlign=ContentAlignment.MiddleLeft;
            Place(status,"Checks every stage. Downloads Quick Drive and missing Contour installers from GitHub (up to 632 MB). Review each setup window, then close it.",30,296,552,88);
            action.FlatStyle=FlatStyle.Flat; action.FlatAppearance.BorderSize=0;
            action.BackColor=ContourHeader.Action; action.ForeColor=ContourHeader.ButtonText;
            action.Font=new Font(Font,FontStyle.Bold);
            Place(action,"Set up all stages",30,401,326,48);
            var releases=new Button{FlatStyle=FlatStyle.Flat,BackColor=Color.White};
            Place(releases,"ACR Splits releases  ↗",369,401,213,48);
            releases.Click+=(s,e)=>Process.Start("https://github.com/Faviogames/ACR-Splits/releases");
            Place(new Label{Font=new Font(Font.FontFamily,9)},
                "For ACR Splits testing, open a build with Contour support before driving. Leave the results screen so the game saves. Confirm uploads only in ACR LAPS ONLINE.",28,466,554,59);
            client=new RallyClient(msg=>BeginInvoke(new Action(()=>status.Text=msg)));
            action.Click+=(s,e)=>Run();
            FormClosing+=(s,e)=>{ if(busy && e.CloseReason==CloseReason.UserClosing)
                e.Cancel=MessageBox.Show("Close during setup or launch? Other windows will stay open.","Christmas Rally",
                    MessageBoxButtons.YesNo,MessageBoxIcon.Warning)==DialogResult.No; };
        }
        void RefreshStage() {
            var s=RallyClient.Stages[route.SelectedIndex];
            var weather=((string)s["weather"]).Replace("lightrain","light rain").Replace("heavyclouds","heavy clouds");
            conditions.Text="Forward   /   "+s["clock"]+"   /   "+weather+"   /   "+s["wetness"]+"% wet   /   "+s["snow"]+"% snow";
            if(prepared) action.Text="Drive SS"+(route.SelectedIndex+1);
        }
        async void Run() {
            if(busy) return;
            busy=true;
            action.Enabled=route.Enabled=car.Enabled=false;
            int index=route.SelectedIndex;
            var id=(string)RallyClient.Cars[car.SelectedIndex]["id"];
            try {
                if(!prepared) {
                    await Task.Run(()=>client.SetupStages(id));
                    prepared=true;
                    RefreshStage();
                    status.Text="All stages verified. Open the updated ACR LAPS ONLINE client before driving. Check that capture is ready in the service park.";
                } else {
                    status.Text=await Task.Run(()=>client.StartLocalStage(index,id));
                }
            } catch(Exception ex) {
                status.Text=ex.Message;
                prepared=false;
                action.Text="Check all stages again";
            } finally { action.Enabled=route.Enabled=car.Enabled=true; busy=false; }
        }
    }
}
