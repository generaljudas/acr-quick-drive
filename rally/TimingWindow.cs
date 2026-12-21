using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Web.Script.Serialization;
using System.Windows.Forms;

namespace QuickDrive.Rally {
    public sealed class TimingWindow : Form {
        public class Route { public string name { get; set; } public string world { get; set; } }
        public class Car { public string id { get; set; } public string name { get; set; } }
        public class Event { public Route[] stages { get; set; } public Car[] cars { get; set; } }
        readonly Dictionary<string,string> titles;
        readonly Dictionary<string,string> cars;
        readonly string path;
        readonly Observer observer = new Observer();
        readonly Label status = new Label();
        readonly Label detail = new Label();
        readonly ListView board = new ListView();
        readonly Timer timer = new Timer { Interval = 1000 };
        readonly HashSet<string> fresh = new HashSet<string>();
        DateTime lastWrite;
        string pending;

        static string Clock(int ms) {
            return String.Format("{0}:{1:00}.{2:000}", ms / 60000, ms / 1000 % 60, ms % 1000);
        }

        public TimingWindow(string save) {
            path = save;
            using (var stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("christmas.json"))
            using (var reader = new StreamReader(stream)) {
                var data = new JavaScriptSerializer().Deserialize<Event>(reader.ReadToEnd());
                titles = data.stages.GroupBy(s => s.world).ToDictionary(g => g.Key + "FullForward", g => g.First().name);
                cars = data.cars.ToDictionary(c => c.id, c => c.name);
            }
            Text = "Contour  /  Local timing";
            StartPosition = FormStartPosition.CenterScreen;
            Font = new Font("Segoe UI", 10);
            ClientSize = new Size(1050, 536);
            MinimumSize = new Size(780, 400);
            ContourHeader.Add(this,"Local timing");
            var green = ContourHeader.Forest;
            status.SetBounds(0, 59, 1050, 51);
            status.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
            status.BackColor = ContourHeader.Paper;
            status.ForeColor = green;
            status.TextAlign = ContentAlignment.MiddleLeft;
            status.Font = new Font(Font.FontFamily, 17, FontStyle.Bold);
            status.Padding = new Padding(18,0,0,0);
            status.Text = "Checking the local leaderboard...";
            detail.SetBounds(20, 112, 1010, 50);
            detail.Anchor = status.Anchor;
            detail.ForeColor = green;
            detail.Text = "Read-only rehearsal. Leave this open while you drive a timed Contour stage in local Free Practice.";
            board.SetBounds(20, 164, 1010, 302);
            board.Anchor = status.Anchor | AnchorStyles.Bottom;
            board.View = View.Details;
            board.FullRowSelect = true;
            board.MultiSelect = false;
            board.HideSelection = false;
            board.HeaderStyle = ColumnHeaderStyle.Nonclickable;
            board.Columns.Add("Source", 82);
            board.Columns.Add("Stage", 195);
            board.Columns.Add("Car", 170);
            board.Columns.Add("Weather", 110);
            board.Columns.Add("Driving", 98, HorizontalAlignment.Right);
            board.Columns.Add("Penalty", 93, HorizontalAlignment.Right);
            board.Columns.Add("Total", 98, HorizontalAlignment.Right);
            board.Columns.Add("Saved", 132);
            var note = new Label { ForeColor = green };
            note.SetBounds(20, 479, 1010, 55);
            note.Anchor = AnchorStyles.Bottom | AnchorStyles.Left | AnchorStyles.Right;
            note.Text = "The game may replace or omit runs. New means first seen since this window opened. Totals include penalties.\r\nLocal only. No game changes, uploads or official entries. Supports ACR build 26756580.";
            Controls.AddRange(new Control[] {status, detail, board, note});
            board.SelectedIndexChanged += delegate {
                if (board.SelectedItems.Count != 1) return;
                var r = (LocalResult)board.SelectedItems[0].Tag;
                detail.Text = "Sectors    " + String.Join("    /    ", r.Sectors.Select(Clock)) +
                    "\r\nDriving " + Clock(r.TimeMs) + "    +    penalty " + Clock(r.PenaltyMs) + "    =    " + Clock(r.TotalMs);
            };
            timer.Tick += delegate { RefreshSave(); };
            Shown += delegate { RefreshSave(); timer.Start(); };
            FormClosed += delegate { timer.Dispose(); };
        }

        public void RefreshSave() {
            try {
                var modified = File.GetLastWriteTimeUtc(path);
                if (modified == lastWrite && pending == null) return;
                var rows = lastWrite == default(DateTime) ? LocalResults.ReadHistory(path) : LocalResults.Read(path);
                // A writer can replace the file during the read. Require two
                // consecutive matching sets before changing the display.
                string signature = String.Join(";", rows.Select(r => r.Key));
                if (pending != signature) { pending = signature; return; }
                lastWrite = modified;
                pending = null;
                ShowRows(rows);
            } catch (Exception ex) {
                if (!(ex is IOException || ex is UnauthorizedAccessException || ex is InvalidDataException)) throw;
                pending = null;
                lastWrite = DateTime.MinValue;
                status.Text = "Waiting for a readable local leaderboard";
                detail.Text = "No complete leaderboard found. The first readable set becomes history. Any rows below are from the last successful read.";
            }
        }

        public void ShowRows(LocalResult[] rows) {
            var added = observer.Update(rows);
            foreach (var r in added) fresh.Add(r.Key);
            board.BeginUpdate();
            board.Items.Clear();
            foreach (var r in rows.OrderByDescending(r => fresh.Contains(r.Key)).ThenByDescending(r => r.Saved)) {
                string title;
                if (!titles.TryGetValue(r.Stage, out title)) title = "Contour " + r.Stage.Substring(12,12);
                bool isNew = fresh.Contains(r.Key);
                string car;
                if (!cars.TryGetValue(r.Car, out car)) car = r.Car;
                var item = new ListViewItem(new string[] {isNew ? "New" : "History", title, car, r.Weather,
                    Clock(r.TimeMs), Clock(r.PenaltyMs), Clock(r.TotalMs), r.Saved.ToString("MMM dd  HH:mm:ss")});
                item.Tag = r;
                if (isNew) item.BackColor = Color.FromArgb(255, 242, 190);
                board.Items.Add(item);
            }
            board.EndUpdate();
            status.Text = String.Format("Contour timing     /     {0} saved     /     {1} new this session", rows.Length, fresh.Count);
            detail.Text = added.Length == 1 ? "New saved total    " + Clock(added[0].TotalMs) +
                "    including    " + Clock(added[0].PenaltyMs) + "    in penalties. Compare with the results screen." :
                added.Length > 1 ? "Multiple new results. Select a row to inspect its sector times." :
                "Watching for a new save. Drive a timed Contour stage in local Free Practice. Select a row to inspect sectors.";
        }

        [STAThread]
        static void Main(string[] args) {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            var window = new TimingWindow(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                @"acr\Saved\SaveGames\PlayerDataSaveSlot.sav"));
            if (args.Length == 1 && System.Text.RegularExpressions.Regex.IsMatch(args[0], @"^ContourLidar[a-f0-9]{12}FullForward\z"))
                window.titles[args[0]] = "Fencing / Cones test";
            Application.Run(window);
        }
    }
}
