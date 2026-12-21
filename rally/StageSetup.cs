using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Management.Automation;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Web.Script.Serialization;
using Map = System.Collections.Generic.Dictionary<string,object>;

namespace QuickDrive.Rally {
    public sealed partial class RallyClient {
        const string Launcher = "ACR-Quick-Drive-v0.2.3-windows.zip";
        const string ExeHash = "cc6ab3ca587a87de9a8eab904f93fc88f07fa563eb3dfd3779804beca550a26b";
        static readonly string Local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
        public static readonly Map Event = Resource("christmas.json");
        public static readonly Map[] Stages = Rows(Event,"stages"), Cars = Rows(Event,"cars");
        static readonly Map Assets = Resource("downloads.json"), Pins = Resource("stage-files.json");
        static readonly string Root = Path.Combine(Local,"ContourRally",(string)Event["id"]);
        static string QuickDrive { get { return Path.Combine(Root, "launcher", "ACR-Quick-Drive","Quick Drive.exe"); } }
        readonly Action<string> report;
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

        static Map Game(bool closed) {
            using (var ps=PowerShell.Create()) {
                var result=ps.AddScript("$ErrorActionPreference='Stop'\n"+Text("Game.ps1")+
                    (closed?"\nAssert-QuickDriveGameClosed":"")+"\nFind-QuickDriveGame").Invoke();
                Require(result.Count==1 && result[0].Properties["Build"].Value.ToString()==(string)Event["build"],
                    "Check the installed Steam build.");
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
        public void SetupStages(string car) {
            Require(Cars.Any(c=>(string)c["id"]==car),"Choose a listed car.");
            Directory.CreateDirectory(Root);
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
        }
        // Partner verification uses the same pinned local launcher. This build
        // has no rally account, result parser or score submission client.
        public string StartLocalStage(int index,string car) {
            Require(index>=0 && index<Stages.Length && Cars.Any(c=>(string)c["id"]==car),"Choose a stage and car.");
            Require(!File.Exists(Path.Combine(Root,"watch.bin")) && !File.Exists(Path.Combine(Root,"receipt.bin")),
                "Finish your current rally attempt in Christmas Rally before starting a separate session.");
            var mods=(string)Game(true)["mods"];
            var stage=Stages[index];
            report("Verifying "+stage["name"]+" and starting conditions");
            Require(Verify(mods,stage,Pins) && Preview(QuickDrive,stage,car),"Run stage setup again.");
            report("Starting ACR through Steam. Wait for the service park.");
            var state=Cli(QuickDrive,"-Action Start"+Options(stage,car));
            Require((string)state["state"]=="park","Quick Drive did not confirm the service park.");
            return (string)state["detail"];
        }
    }
}
