using System;
using System.Diagnostics;
using System.Drawing;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;
using Map = System.Collections.Generic.Dictionary<string,object>;

namespace QuickDrive.Rally {
    public sealed class DriverWindow : Form {
        readonly ComboBox car=new ComboBox(), division=new ComboBox();
        readonly Button go=new Button(), board=new Button();
        readonly Label status=new Label(), identity=new Label();
        readonly RallyClient client;
        Map entry;
        bool busy, ready;
        [STAThread]
        static int Main(string[] args) {
            using (var gate=new Mutex(false,@"Local\ContourChristmasRally2026")) {
                if (!gate.WaitOne(0)) return 1;
                try {
                    Environment.SetEnvironmentVariable("PSModulePath",
                        System.IO.Path.Combine(Environment.SystemDirectory,@"WindowsPowerShell\v1.0\Modules"));
                    System.Net.ServicePointManager.SecurityProtocol=System.Net.SecurityProtocolType.Tls12;
                    Application.EnableVisualStyles();
                    Application.SetCompatibleTextRenderingDefault(false);
                    using (var window=new DriverWindow()) {
                        if (args.Length==0) Application.Run(window);
                        else if (args[0]=="--inspect") Console.WriteLine(RallyClient.Inspect(args[1]));
                        else if (args[0]=="--check") {
                            window.CreateControl();
                            if (window.car.Items.Count!=RallyClient.Cars.Length) throw new Exception("Form mismatch.");
                            Console.WriteLine("Client form ready");
                        } else return 1;
                    }
                    return 0;
                } catch (Exception ex) {
                    if (args.Length==0) MessageBox.Show(ex.Message,"Contour Christmas Rally");
                    else Console.Error.WriteLine(ex);
                    return 1;
                } finally { gate.ReleaseMutex(); }
            }
        }
        void Place(Control c,string text,int x,int y,int w,int h) {
            c.SetBounds(x,y,w,h); c.Text=text; Controls.Add(c);
        }
        public DriverWindow() {
            Text="Contour  /  Christmas Rally"; StartPosition=FormStartPosition.CenterScreen;
            Font=new Font("Segoe UI",10); AutoScaleMode=AutoScaleMode.Dpi;
            FormBorderStyle=FormBorderStyle.FixedSingle; MaximizeBox=false;
            ClientSize=new Size(590,554);
            ContourHeader.Add(this,"Rally launcher");
            Place(new Label{Font=new Font(Font.FontFamily,20,FontStyle.Bold)},"Christmas Rally",26,80,340,46);
            Place(new Label{TextAlign=ContentAlignment.MiddleRight},"21–27 Dec 2026 · Pacific time",355,86,205,30);
            Place(identity,"Choose one car and division for all stages.",28,133,535,29);
            var labelFont=new Font(Font.FontFamily,9,FontStyle.Bold);
            Place(new Label{Font=labelFont},"Car and class",28,175,356,22);
            Place(new Label{Font=labelFont},"Driver division",394,175,164,22);
            Place(car,"",30,199,356,34); Place(division,"",396,199,164,34);
            car.AccessibleName="Car and class"; division.AccessibleName="Driver division";
            foreach (var box in new[]{car,division}) box.DropDownStyle=ComboBoxStyle.DropDownList;
            foreach (var c in RallyClient.Cars) car.Items.Add(c["name"]+"    /    "+c["class"]);
            division.Items.AddRange(((System.Collections.IEnumerable)RallyClient.Event["divisions"]).Cast<object>().ToArray());
            car.SelectedIndex=Array.FindIndex(RallyClient.Cars,c=>(string)c["id"]=="SubaruImprezaS3"); division.SelectedIndex=0;
            Place(new Label(),
                "Close Assetto Corsa Rally before setup and each launch. Review each stage installation. The leaderboard shows your driver number, car and division. The launcher sends your times and splits automatically.",28,244,534,88);
            Place(status,"Checking event status…",30,337,530,94);
            status.BackColor=ColorTranslator.FromHtml("#e6eee3");
            status.Padding=new Padding(13,6,13,6);
            status.TextAlign=ContentAlignment.MiddleLeft;
            status.ForeColor=ContourHeader.Forest;
            Place(go,"Connecting…",30,451,340,48); Place(board,"Leaderboard  ↗",381,451,179,48);
            go.BackColor=ContourHeader.Action; go.ForeColor=ContourHeader.ButtonText; go.Font=new Font(Font,FontStyle.Bold);
            go.FlatStyle=board.FlatStyle=FlatStyle.Flat; go.FlatAppearance.BorderSize=0;
            board.FlatAppearance.BorderColor=ColorTranslator.FromHtml("#788d81");
            board.BackColor=Color.White;
            Place(new Label{Font=new Font(Font.FontFamily,9)},"Local Free Practice   /   No uploads to ACR   /   Keep this window open while driving",28,515,545,29);
            client=new RallyClient(msg=>BeginInvoke(new Action(()=>status.Text=msg)));
            board.Click+=(s,e)=>Process.Start(RallyClient.Site+"/#board");
            go.Click+=(s,e)=>Run(false);
            Shown+=(s,e)=>Run(true);
            FormClosing+=(s,e)=>{if (busy && e.CloseReason==CloseReason.UserClosing)
                e.Cancel=MessageBox.Show("Close the rally window? This interrupts setup or timing. ACR will stay open.","Christmas Rally",
                    MessageBoxButtons.YesNo,MessageBoxIcon.Warning)==DialogResult.No;};
        }
        async void Run(bool refresh) {
            if (busy) return;
            busy=true;
            go.Enabled=car.Enabled=division.Enabled=false;
            status.Text="Checking event status…";
            string chosen=(string)RallyClient.Cars[car.SelectedIndex]["id"], group=(string)division.SelectedItem;
            try {
                bool action=ready && !refresh;
                var next=await Task.Run(()=>{
                    var result=client.Status();
                    if (!action) return result;
                    if (client.Pending) return client.SendReceipt();
                    if ((bool)result["closed"]) return result;
                    var current=(Map)result["entry"];
                    if (current==null && entry==null) return client.Join(chosen,group);
                    if (current!=null && entry!=null && RallyClient.Done(current)==RallyClient.Done(entry) &&
                        !(bool)current["retired"] && RallyClient.Done(current)<RallyClient.Stages.Length) return client.Drive(current);
                    return result;
                });
                ready=true;
                entry=(Map)next["entry"];
                var done=entry==null?0:RallyClient.Done(entry);
                var complete=done==RallyClient.Stages.Length;
                if (entry!=null) {
                    car.SelectedIndex=Array.FindIndex(RallyClient.Cars,c=>(string)c["id"]==(string)entry["car"]);
                    division.SelectedItem=entry["division"];
                    identity.Text="Driver "+entry["name"]+"     /     "+done+" of "+RallyClient.Stages.Length+" results received";
                }
                go.Enabled=true;
                if (client.Pending) { go.Text="Retry submission"; status.Text="A result is saved on this PC. Send it before the deadline."; }
                else if (complete || (bool)next["closed"] || (entry!=null && (bool)entry["retired"])) {
                    go.Text=complete?"Finished":"Closed"; go.Enabled=false;
                    status.Text=complete?"Every result was received. See your total on the leaderboard.":"This entry is closed.";
                } else if (entry==null) {
                    go.Text="Join rally"; car.Enabled=division.Enabled=true;
                    status.Text="Choose Join rally to check all stages and download Quick Drive and any missing Contour installers from GitHub (up to 632 MB).";
                } else {
                    var stage=RallyClient.Stages[done];
                    go.Text=(entry["active"]==null?"Drive SS":"Resume timing for SS")+(done+1);
                    var weather=((string)stage["weather"]).Replace("lightrain","light rain").Replace("heavyclouds","heavy clouds");
                    status.Text=stage["name"]+"   /   "+stage["clock"]+"   /   "+weather+"   /   "+stage["wetness"]+"% wet\r\nOne attempt. Wait at the results screen for confirmation.";
                }
            } catch (Exception ex) {
                ready=false; go.Enabled=true; go.Text="Refresh status"; status.Text=ex.Message;
            } finally { busy=false; }
        }
    }
}
