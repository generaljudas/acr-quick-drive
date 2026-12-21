using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Management.Automation;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows.Forms;
using Map = System.Collections.Generic.Dictionary<string,object>;

namespace QuickDrive.Rally {
    public sealed class RallyClient {
        public const string Site = "https://contour-christmas-rally.cooldell8192.chatgpt.site";
        const string Launcher = "ACR-Quick-Drive-v0.2.3-windows.zip";
        const string ExeHash = "cc6ab3ca587a87de9a8eab904f93fc88f07fa563eb3dfd3779804beca550a26b";
        static readonly string Local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
        public static readonly string Save = Path.Combine(Local, @"acr\Saved\SaveGames\PlayerDataSaveSlot.sav");
        public static readonly Map Event = Resource("christmas.json");
        public static readonly Map[] Stages = Rows(Event,"stages"), Cars = Rows(Event,"cars");
        static readonly Map Assets = Resource("downloads.json"), Pins = Resource("stage-files.json");
        static readonly string Root = Path.Combine(Local,"ContourRally",(string)Event["id"]);
        static string QuickDrive { get { return Path.Combine(Root, "launcher", "ACR-Quick-Drive","Quick Drive.exe"); } }
        readonly Action<string> report;
        string key;
        public RallyClient(Action<string> progress) { report = progress; }
        static string Text(string file) {
            using (var r = new StreamReader(typeof(RallyClient).Assembly.GetManifestResourceStream(file))) return r.ReadToEnd();
        }
        static Map Resource(string file) { return Parse(Text(file)); }
        static Map Parse(string input) { return new JavaScriptSerializer().Deserialize<Map>(input); }
        static Map[] Rows(Map map, string field) { return ((System.Collections.IEnumerable)map[field]).Cast<Map>().ToArray(); }
        static string Hex(byte[] data) { return BitConverter.ToString(data).Replace("-","").ToLowerInvariant(); }
        static string Hash(string path) {
            using (var f = File.OpenRead(path))
            using (var sha = SHA256.Create()) return Hex(sha.ComputeHash(f));
        }
        static void Require(bool ok, string why) { if (!ok) throw new InvalidOperationException(why); }

        // Persist the device key and the current attempt only on this Windows profile.
        static string FileFor(string name) { return Path.Combine(Root, name + ".bin"); }
        static void Store(string name, Map data) {
            var path = FileFor(name);
            var bytes = Encoding.UTF8.GetBytes(new JavaScriptSerializer().Serialize(data));
            File.WriteAllBytes(path+".part", ProtectedData.Protect(bytes,null,DataProtectionScope.CurrentUser));
            if (File.Exists(path)) File.Replace(path+".part",path,null);
            else File.Move(path+".part",path);
        }
        static Map Load(string name) {
            if (!File.Exists(FileFor(name))) return null;
            return Parse(Encoding.UTF8.GetString(ProtectedData.Unprotect(File.ReadAllBytes(FileFor(name)),null,DataProtectionScope.CurrentUser)));
        }
        public bool Pending { get { return File.Exists(FileFor("receipt")); } }
        public Map Post(Map body) {
            if (key == null) {
                Directory.CreateDirectory(Root);
                if (!File.Exists(FileFor("driver"))) {
                    var bytes = new byte[32];
                    using (var generator = RandomNumberGenerator.Create()) generator.GetBytes(bytes);
                    Store("driver", new Map {{"key",Hex(bytes)}});
                }
                key = (string)Load("driver")["key"];
            }
            body["event"] = Event["id"];
            var req = (HttpWebRequest)WebRequest.Create(Site+"/api/entry");
            req.Method="POST"; req.ContentType="application/json"; req.AllowAutoRedirect=false;
            req.Headers["X-Rally-Key"]=key;
            req.Timeout=15000; req.ReadWriteTimeout=15000;
            var bytesOut = Encoding.UTF8.GetBytes(new JavaScriptSerializer().Serialize(body));
            req.ContentLength=bytesOut.Length;
            using (var stream=req.GetRequestStream()) stream.Write(bytesOut,0,bytesOut.Length);
            try {
                using (var res=(HttpWebResponse)req.GetResponse())
                using (var r=new StreamReader(res.GetResponseStream())) {
                    Require(res.StatusCode==HttpStatusCode.OK && res.ContentType.StartsWith("application/json"),"Rally server unavailable.");
                    return Parse(r.ReadToEnd());
                }
            } catch (WebException ex) {
                if (ex.Response==null) throw;
                using (var res=ex.Response)
                using (var r=new StreamReader(res.GetResponseStream())) {
                    if (res.ContentType.StartsWith("application/json")) throw new InvalidOperationException((string)Parse(r.ReadToEnd())["error"]);
                }
                throw;
            }
        }
        public Map Status() { return Post(new Map {{"type","status"}}); }
        static Map Game(bool closed) {
            using (var ps=PowerShell.Create()) {
                var result=ps.AddScript("$ErrorActionPreference='Stop'\n"+Text("Game.ps1")+
                    (closed?"\nAssert-QuickDriveGameClosed":"")+"\nFind-QuickDriveGame").Invoke();
                Require(result.Count==1 && result[0].Properties["Build"].Value.ToString()==(string)Event["build"],
                    "Check the installed Steam build before joining.");
                return new Map {{"mods",Path.Combine(result[0].Properties["Paks"].Value.ToString(),"~mods")}};
            }
        }
        string Download(string name) {
            var asset=(Map)Assets[name];
            var file=Path.Combine(Root,name);
            report("Checking download  /  "+name);
            if (File.Exists(file) && Hash(file)==(string)asset["sha"]) return file;
            using (var web=new WebClient()) {
                web.Headers["User-Agent"]="Contour-Christmas-Rally";
                web.DownloadFile((string)asset["url"],file+".part");
            }
            Require(Hash(file+".part")== (string)asset["sha"],"Download checksum failed. Nothing was run.");
            if (File.Exists(file)) File.Replace(file+".part",file,null);
            else File.Move(file+".part",file);
            return file;
        }
        void PrepareLauncher() {
            if (!File.Exists(QuickDrive)) {
                var temp=Path.Combine(Root,Guid.NewGuid().ToString("N"));
                var file=Download(Launcher);
                report("Preparing Quick Drive 0.2.3");
                ZipFile.ExtractToDirectory(file,temp);
                Directory.Move(temp,Path.Combine(Root,"launcher"));
            }
            Require(Hash(QuickDrive)==ExeHash,"Unexpected Quick Drive version. Use the pinned rally download.");
        }
        static ProcessStartInfo ProcessInfo(string path, string args) {
            return new ProcessStartInfo(path,args){WorkingDirectory=Path.GetDirectoryName(path),UseShellExecute=false};
        }
        static Map Cli(string path,string args) {
            Require(Hash(path)==ExeHash,"Unexpected Quick Drive executable.");
            var info=ProcessInfo(path,args);
            info.RedirectStandardOutput=true; info.RedirectStandardError=true;
            info.StandardOutputEncoding=Encoding.UTF8; info.CreateNoWindow=true;
            using (var process=Process.Start(info)) {
                var err=process.StandardError.ReadToEndAsync();
                var lines=process.StandardOutput.ReadToEnd().Split(new[]{'\r','\n'},StringSplitOptions.RemoveEmptyEntries);
                process.WaitForExit();
                Require(lines.Length>0,"Quick Drive could not run. "+err.Result);
                var result=Parse(lines.Last());
                if (process.ExitCode!=0) throw new InvalidOperationException(result.ContainsKey("detail")?(string)result["detail"]:lines.Last());
                return result;
            }
        }
        static string Options(Map stage,string car) {
            return " -Stage "+stage["world"]+"FullForward -Car "+car+" -Mode hotlap -TimeOfDay "+stage["time"]+
                " -Weather "+stage["weather"]+" -Wetness "+stage["wetness"]+" -Snow "+stage["snow"];
        }
        public static bool Verify(string mods,Map stage,Map pins) {
            var slug=(string)stage["slug"];
            var key=((string)stage["world"]).Substring(12);
            var files=(Map)pins[slug];
            Require(files.Count==6,"Missing release checksums.");
            if (!Directory.Exists(mods)) return false;
            var found=Directory.GetFiles(mods).Where(p=>Path.GetFileName(p).IndexOf(key,StringComparison.OrdinalIgnoreCase)>=0).ToArray();
            if (found.Length==0) return false;
            Require(found.Length==6 && files.All(kv=>File.Exists(Path.Combine(mods,kv.Key)) &&
                Hash(Path.Combine(mods,kv.Key))==(string)kv.Value),
                stage["name"]+" differs from public edition "+stage["edition"]+". Check your stages in Contour before joining. No files replaced.");
            return true;
        }
        static bool Preview(string exe,Map stage,string car) {
            var response=Cli(exe,"-Action Preview"+Options(stage,car));
            var s=(Map)response["selection"];
            Require((string)s["build"]==(string)Event["build"] && (string)s["stage"]==stage["world"]+"FullForward" &&
                (string)s["world"]==(string)stage["world"] && (string)s["mode"]=="hotlap" && (string)s["car"]==car &&
                (string)s["start_clock"]==(string)stage["clock"] && (string)s["weather"]==(string)stage["weather"] &&
                s["wetness_percent"].Equals(stage["wetness"]) && s["snow_percent"].Equals(stage["snow"]),"Session preview mismatch.");
            return (bool)response["adapter_ready"];
        }
        static LocalResult[] Baseline() {
            try { return LocalResults.ReadHistory(Save); }
            catch (IOException) { throw new InvalidOperationException("Could not read the ACR profile. Let Steam finish syncing and try again."); }
            catch (InvalidDataException) { throw new InvalidOperationException("The ACR profile has an unexpected format. Check the game build and let Steam finish syncing."); }
        }
        public Map Join(string car,string division) {
            var mods=(string)Game(true)["mods"];
            report("Checking installed stage files");
            var missing=Stages.Where(s=>!Verify(mods,s,Pins)).ToList();
            PrepareLauncher();
            foreach (var stage in missing) {
                var installer=Download((string)stage["installer"]);
                Game(true);
                report("Review "+stage["name"]+" in Contour Setup. Close Setup when finished.");
                using (var p=Process.Start(ProcessInfo(installer,""))) p.WaitForExit();
                Require(Verify(mods,stage,Pins),"Stage missing. Finish setup and try again.");
            }
            if (!(bool)Cli(QuickDrive,"-Action Catalog")["adapter_ready"]) {
                report("Use Quick Drive to set up the session add-on, then close Quick Drive.");
                using (var p=Process.Start(ProcessInfo(QuickDrive,""))) p.WaitForExit();
            }
            Game(true);
            foreach (var s in Stages) {
                report("Verifying "+s["name"]+" and session settings");
                Require(Verify(mods,s,Pins) && Preview(QuickDrive,s,car),"Check stage installation and Quick Drive setup.");
            }
            return Post(new Map{{"type","join"},{"car",car},{"division",division},{"checked",true}});
        }
        public static int Done(Map entry) { return Rows(entry,"results").Length; }
        public static LocalResult Match(LocalResult[] rows,HashSet<string> history,Map stage,string car) {
            var added=rows.Where(r=>!history.Contains(r.Key)).ToArray();
            if (added.Length==0) return null;
            Require(added.Length==1 && added[0].Stage==stage["world"]+"FullForward" && added[0].Car==car &&
                added[0].Weather==(string)stage["weather"] && added[0].Sectors.Length==3,
                "Unexpected result or multiple times. No score sent.");
            return added[0];
        }
        public Map SendReceipt() {
            var answer=Post(Load("receipt"));
            File.Delete(FileFor("receipt")); File.Delete(FileFor("watch"));
            return answer;
        }
        public Map Drive(Map entry) {
            var idx=Done(entry);
            var s=Stages[idx];
            var car=(string)entry["car"];
            var watch=Load("watch");
            var running=entry["active"]!=null;
            PrepareLauncher();
            if (watch!=null && (int)watch["ss"]!=idx+1) watch=null;
            if (watch==null) {
                Require(!running,"This attempt started on another installation. No local session to resume.");
                var mods=(string)Game(true)["mods"];
                report("Checking "+s["name"]+" before launch");
                Require(Verify(mods,s,Pins) && Preview(QuickDrive,s,car),"Check your stage and Quick Drive add-on.");
                var before=new HashSet<string>(Baseline().Select(r=>r.Key));
                report("Launching ACR. Wait for the service park and keep this window open.");
                var session=Cli(QuickDrive,"-Action Start"+Options(s,car));
                Require((string)session["state"]=="park","Service park unconfirmed.");
                // Steam can restore an old profile during launch. Ignore records
                // already present when Quick Drive confirms the service park.
                before.UnionWith(Baseline().Select(r=>r.Key));
                watch=new Map{{"ss",idx+1},{"park",session["detail"]},{"id",session["id"]},{"history",before.ToArray()}};
                Store("watch",watch);
            }
            var request=new Map{{"type","start"},{"ss",idx+1},{"park",watch["park"]},{"edition",s["edition"]},{"build",Event["build"]}};
            Confirm(watch);
            var current=(Map)Post(request)["entry"];
            Require(Done(current)==idx && current["active"]!=null,"Refresh driver status.");
            report("SS"+(idx+1)+" live. Finish once and wait on the results screen. Leave this window open.");
            var seen=new HashSet<string>(((System.Collections.IEnumerable)watch["history"]).Cast<string>());
            string last=null;
            var end=DateTime.UtcNow.AddMinutes(45);
            while (DateTime.UtcNow<end) {
                System.Threading.Thread.Sleep(1200);
                LocalResult[] rows;
                try { rows=LocalResults.Read(Save); }
                catch (IOException) { last=null; continue; }
                catch (InvalidDataException) { last=null; continue; }
                var signature=String.Join(";",rows.Select(r=>r.Key));
                if (signature!=last) { last=signature; continue; }
                var row=Match(rows,seen,s,car);
                if (row==null) continue;
                Confirm(watch);
                request["type"]="finish"; request["token"]=((Map)current["active"])["token"];
                request["timeMs"]=row.TimeMs; request["sectors"]=row.Sectors; request["totalMs"]=row.TotalMs;
                request["penaltyMs"]=row.PenaltyMs; request["stage"]=row.Stage; request["car"]=row.Car; request["weather"]=row.Weather;
                Store("receipt",request);
                report("Sending your result");
                return SendReceipt();
            }
            throw new InvalidOperationException("No new saved result yet. Resume to check again.");
        }
        static void Confirm(Map watch) {
            var status=Cli(QuickDrive,"-Action Status");
            Require((string)status["id"]==(string)watch["id"] && (string)status["state"]=="park" &&
                (string)status["detail"]==(string)watch["park"],"The original Quick Drive request could not be confirmed. No score sent.");
        }
        public static string Inspect(string exe) {
            var mods=(string)Game(false)["mods"];
            var lines=new List<string>();
            foreach (var s in Stages) {
                foreach (var c in Cars) Require(Preview(exe,s,(string)c["id"]),"Adapter unavailable");
                try { lines.Add(s["slug"]+": "+Verify(mods,s,Pins)); }
                catch (InvalidOperationException e) { lines.Add(e.Message); }
            }
            lines.Add("Local records: "+Baseline().Length);
            return String.Join("\n",lines);
        }
    }
}
