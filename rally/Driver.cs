using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Web.Script.Serialization;
using Map = System.Collections.Generic.Dictionary<string,object>;

namespace QuickDrive.Rally {
    public sealed partial class RallyClient {
        public const string Site = "https://contour-christmas-rally.cooldell8192.chatgpt.site";
        public static readonly string Save = Path.Combine(Local, @"acr\Saved\SaveGames\PlayerDataSaveSlot.sav");
        string key;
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
        static LocalResult[] Baseline() {
            try { return LocalResults.ReadHistory(Save); }
            catch (IOException) { throw new InvalidOperationException("Could not read the ACR profile. Let Steam finish syncing and try again."); }
            catch (InvalidDataException) { throw new InvalidOperationException("The ACR profile has an unexpected format. Check the game build and let Steam finish syncing."); }
        }
        public Map Join(string car,string division) {
            SetupStages(car);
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
