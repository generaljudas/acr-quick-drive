// Read-only ACR build 26756580 metadata. Compiled into the launcher or loaded on demand in source runs.
// No extraction, external executables, game writes or loading code from mods.
using System;
using System.Collections.Generic;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;

namespace QuickDrive {
    public static class StageDiscovery {
        public sealed class Stage {
            public string Id, Name, World, Region;
            public float LengthKm;
        }

        const string Root = "acr/Content/";
        const string Database = "Data/Database/Main/";
        static readonly string[] Tables = {
            Database + "Common/DT_Levels", Database + "TrackSelection/DT_Tracks",
            Database + "TrackSelection/DT_TracksVariants", Database + "TrackSelection/DT_TracksLocations"
        };
        static readonly StringComparer IgnoreCase = StringComparer.OrdinalIgnoreCase;
        static readonly Regex Key = new Regex(@"\A[A-Za-z][A-Za-z0-9_]{0,119}\z");
        static void Require(bool condition) {
            if (!condition) throw new InvalidDataException();
        }
        static int Limit(int n, int max) {
            Require(n >= 0 && n <= max);
            return n;
        }
        static byte[] Take(BinaryReader reader, int count) {
            byte[] bytes = reader.ReadBytes(count);
            Require(bytes.Length == count);
            return bytes;
        }
        static string FString(BinaryReader r) {
            int n = r.ReadInt32();
            if (n == 0) return "";
            Require(n >= -1024 && n <= 1024);
            string s = n < 0 ? Encoding.Unicode.GetString(Take(r, -2*n)) :
                               Encoding.GetEncoding(28591).GetString(Take(r, n));
            Require(s[s.Length-1] == 0);
            return s.Substring(0, s.Length-1);
        }
        static long Offset40(BinaryReader r) {
            long n = 0;
            for (int i = 0; i < 5; i++) n = (n << 8) | r.ReadByte();
            return n;
        }
        static long RegularFile(string path) {
            var file = new FileInfo(path);
            Require(file.Exists && (file.Attributes & FileAttributes.ReparsePoint) == 0 && file.Length > 0);
            return file.Length;
        }

        sealed class Index {
            public int Rank;
            public readonly Dictionary<string,int> Files = new Dictionary<string,int>(IgnoreCase);
            readonly string toc, data;
            readonly long offsets, blocks;
            readonly int entries, blockSize, blockCount;

            public Index(string path) {
                toc = path;
                data = Path.ChangeExtension(path, ".ucas");
                Require(RegularFile(toc) <= 128*1024*1024);
                RegularFile(Path.ChangeExtension(path, ".pak"));
                long size = RegularFile(data);
                Match rank = Regex.Match(Path.GetFileNameWithoutExtension(path), @"(?:_(\d{1,9}))?_P$", RegexOptions.IgnoreCase);
                Rank = rank.Groups[1].Success ? int.Parse(rank.Groups[1].Value) : rank.Success ? 0 : -1;
                using (var r = new BinaryReader(File.OpenRead(toc))) {
                    Require(Encoding.ASCII.GetString(Take(r,16)) == "-==--==--==--==-");
                    int version = r.ReadInt32();
                    Require(version >= 5 && version <= 8);
                    int header = Limit(r.ReadInt32(), 4096);
                    entries = Limit(r.ReadInt32(), 500000);
                    blockCount = Limit(r.ReadInt32(), 1000000);
                    Require(header >= 100 && entries > 0 && blockCount > 0 && r.ReadInt32() == 12);
                    int methods = Limit(r.ReadInt32(), 16), width = Limit(r.ReadInt32(), 256);
                    blockSize = Limit(r.ReadInt32(), 1024*1024);
                    int directorySize = Limit(r.ReadInt32(), 16*1024*1024);
                    Require(blockSize > 0 && r.ReadInt32() == 1);
                    r.BaseStream.Position = 80;
                    Require((r.ReadInt32() & 14) == 8); // indexed, unsigned and unencrypted
                    int seeds = Limit(r.ReadInt32(), 500000);
                    r.BaseStream.Position = 96;
                    int overflow = Limit(r.ReadInt32(), 500000);
                    offsets = header + entries*12L;
                    blocks = offsets + entries*10L + (seeds+overflow)*4L;
                    r.BaseStream.Position = blocks + 12L*(blockCount-1);
                    byte[] last = Take(r,12);
                    Require(BlockEnd(last) <= size);
                    r.BaseStream.Position += methods*width;
                    using (var dir = new BinaryReader(new MemoryStream(Take(r,directorySize)))) ReadDirectory(dir);
                }
            }

            static long BlockEnd(byte[] b) {
                return (BitConverter.ToInt64(b,0) & 0xffffffffffL) + (BitConverter.ToInt32(b,5) & 0xffffff);
            }

            // Directory entries are (name, child, sibling, file), files are
            // (name, sibling, chunk). Never turn an embedded path into a disk path.
            void ReadDirectory(BinaryReader r) {
                string mount = FString(r).Replace('\\','/').TrimStart('.','/');
                int[] dirs = new int[4*Limit(r.ReadInt32(), 200000)];
                for (int i=0; i<dirs.Length; i++) dirs[i] = r.ReadInt32();
                int[] files = new int[3*Limit(r.ReadInt32(), entries)];
                for (int i=0; i<files.Length; i++) files[i] = r.ReadInt32();
                string[] names = new string[Limit(r.ReadInt32(), 700000)];
                for (int i=0; i<names.Length; i++) names[i] = FString(r);
                var seenDirs = new HashSet<int>();
                var seenFiles = new HashSet<int>();
                var stack = new Stack<KeyValuePair<int,string>>();
                stack.Push(new KeyValuePair<int,string>(0,mount));
                while (stack.Count > 0) {
                    var node = stack.Pop();
                    int d = checked(node.Key*4);
                    Require(seenDirs.Add(d));
                    string prefix = node.Value + (d == 0 ? "" : names[dirs[d]] + "/");
                    Require(prefix.Length <= 1024);
                    if (dirs[d+2] != -1) stack.Push(new KeyValuePair<int,string>(dirs[d+2], node.Value));
                    if (dirs[d+1] != -1) stack.Push(new KeyValuePair<int,string>(dirs[d+1], prefix));
                    for (int f=dirs[d+3]; f != -1; f=files[3*f+1]) {
                        Require(f >= 0 && f < files.Length/3 && seenFiles.Add(f));
                        string name = names[files[3*f]];
                        if (!name.EndsWith(".umap",StringComparison.OrdinalIgnoreCase) &&
                            !name.StartsWith("DT_",StringComparison.OrdinalIgnoreCase)) continue;
                        int entry = Limit(files[3*f+2], entries-1);
                        Files.Add(prefix + name, entry);
                        Require(Files.Count <= 8192);
                    }
                }
            }

            // Read only the small uncompressed menu assets, even for multi-GB stages.
            public byte[] Asset(int entry) {
                using (var r = new BinaryReader(File.OpenRead(toc)))
                using (var payload = new BinaryReader(File.OpenRead(data))) {
                    r.BaseStream.Position = offsets + 10L*entry;
                    long offset = Offset40(r), size = Offset40(r);
                    Require(size > 0 && size <= 2097152 && offset+size <= (long)blockSize*blockCount);
                    var result = new byte[size];
                    int written = 0;
                    for (int i=0; written < size; i++) {
                        Require(i < 256);
                        r.BaseStream.Position = blocks + (offset/blockSize)*12;
                        byte[] b = Take(r,12);
                        int length = BitConverter.ToInt32(b,8), skip = (int)(offset%blockSize);
                        Require(b[11] == 0 && length == (BitConverter.ToInt32(b,5) & 0xffffff)
                            && length <= blockSize && length > skip);
                        int n = Math.Min(length-skip, result.Length-written);
                        Require(written+n == size || skip+n == blockSize);
                        payload.BaseStream.Position = BlockEnd(b)-length+skip;
                        Buffer.BlockCopy(Take(payload,n),0,result,written,n);
                        written += n;
                        offset += n;
                    }
                    return result;
                }
            }
        }

        sealed class Row {
            public string Id, Label, Map, World;
            public float Length;
            public HashSet<string> Variants = new HashSet<string>(IgnoreCase);
            public HashSet<string> Tracks = new HashSet<string>(IgnoreCase);
            public string Level, Location, Track;
        }

        // Build-specific Zen name map and single DataTable export. Reject a changed
        // schema unless every row boundary and the serialized row count agree.
        sealed class Table : Dictionary<string,Row> {
            readonly byte[] bytes;
            readonly string[] names;
            int Int(int pos) { return BitConverter.ToInt32(bytes,pos); }
            string Name(int pos) {
                int n = Int(pos);
                return n >= 0 && n < names.Length && Int(pos+4) == 0 ? names[n] : "";
            }
            public Table(string path, byte[] b, int properties) : base(IgnoreCase) {
                bytes = b;
                int header = Limit(Int(4),b.Length), export = Limit(Int(32),header);
                Require(Int(0) == 0 && Int(36)-export == 72 && export+72 <= header);
                names = new string[Limit(Int(60),32768)];
                int lengths = 76+8*names.Length, pos = lengths+2*names.Length;
                for (int i=0; i<names.Length; i++) {
                    int n = (b[lengths+2*i]<<8) | b[lengths+2*i+1];
                    bool wide = (n & 32768) != 0;
                    int size = Limit(n & 32767,1024)*(wide ? 2 : 1);
                    Require(pos+size <= export);
                    names[i] = (wide ? Encoding.Unicode : Encoding.UTF8).GetString(b,pos,size);
                    pos += size;
                }
                Require(IgnoreCase.Equals(Name(8),"/Game/"+path));
                long skip = BitConverter.ToInt64(b,export), length = BitConverter.ToInt64(b,export+8);
                Require(skip >= 0 && skip <= b.Length && length >= 24 && length <= b.Length && header+skip+length <= b.Length);
                int start = header+(int)skip, end = start+(int)length;
                int count = Limit(Int(start+10),4096);
                var rows = new List<int>();
                // Levels are fixed 30-byte soft references on this build.
                // An object name inside the reference can look like a second row.
                int stride = properties == 1 ? 30 : 1;
                if (properties == 1) Require(end-start-14 == count*stride);
                for (int i=start+14; i+10<=end; i+=stride) {
                    // One unversioned property fragment, with or without a zero mask.
                    if ((b[i+8] & 127) != 0 || (b[i+9] != 2*properties+1 &&
                        !(properties == 22 && b[i+9] == 43))) continue;
                    string id = Name(i);
                    if (id.Length == 0 || !Key.IsMatch(id)) continue;
                    Require(rows.Count < count);
                    rows.Add(i);
                }
                Require(count > 0 && rows.Count == count && rows[0] == start+14);
                rows.Add(end);
                for (int i=0; i<count; i++) {
                    Row row = ReadRow(rows[i], rows[i+1], properties);
                    Add(row.Id,row);
                }
            }
            Row ReadRow(int start, int end, int properties) {
                var row = new Row { Id=Name(start) };
                Require(end >= start+10);
                if (properties == 1) {
                    Require(end == start+30 && Int(start+26) == 0);
                    row.Map = Name(start+10);
                    row.World = Name(start+18);
                    return row;
                }
                int p = start+10;
                // Rows synthesized by the shared builder have a 32-bit zero
                // mask before the first FText. Bit 0 means the label is absent.
                bool masked = bytes[start+8] == 128;
                int label = masked ? p+4 : p;
                if (properties == 22 && label+9 <= end && (!masked || (bytes[p] & 1) == 0)) {
                    // Invariant text carries one string. A localized FText stores
                    // namespace, key and source text, including UTF-16 names.
                    using (var text = new BinaryReader(new MemoryStream(bytes,label+5,end-label-5))) {
                        if (bytes[label+4] == 255 && text.ReadInt32() == 1)
                            row.Label = FString(text);
                        else if (bytes[label+4] == 0) {
                            FString(text);
                            FString(text);
                            row.Label = FString(text);
                        }
                    }
                }
                // ACR row handles store two FNames after a two-property header.
                for (; p+18<=end; p++) {
                    if (bytes[p] != 0 || bytes[p+1] != 5) continue;
                    string target = Name(p+10);
                    if (!Key.IsMatch(target)) continue;
                    switch (Name(p+2)) {
                        case "Levels": row.Level = row.Level == null ? target : ""; break;
                        case "TracksLocations": row.Location = row.Location == null ? target : ""; break;
                        case "TracksVariants": row.Variants.Add(target); break;
                        case "Tracks":
                            row.Tracks.Add(target);
                            row.Track = row.Track == null ? target : "";
                            break;
                        case "TireCompoundsSets":
                            if (p+22 <= end) row.Length = BitConverter.ToSingle(bytes,p+18);
                            break;
                    }
                }
                return row;
            }
        }

        static string Title(string id) {
            if (id == "ContourCommunityStages") return "Contour Stages";
            if (id == "AcrLauncherModStages") return "Mod Stages";
            return Regex.Replace(id.Replace('_',' '), @"(?<=[a-z])(?=[A-Z])", " ");
        }

        public static Stage[] Read(string[] paths, string[] stockWorlds) {
            var stock = new HashSet<string>(stockWorlds, IgnoreCase);
            var maps = new Dictionary<string,string>(IgnoreCase);
            var providers = new Index[4];
            var tied = new bool[4];
            foreach (string path in paths) {
                Index index;
                try { index = new Index(path); }
                catch (Exception) { continue; } // Unrelated, unsupported or incomplete mod.
                foreach (string file in index.Files.Keys) {
                    if (!file.StartsWith(Root,StringComparison.OrdinalIgnoreCase) ||
                        !file.EndsWith(".umap",StringComparison.OrdinalIgnoreCase)) continue;
                    string map = "/Game/" + file.Substring(Root.Length,file.Length-Root.Length-5);
                    string world = map.Substring(map.LastIndexOf('/')+1);
                    if (!Key.IsMatch(world) || stock.Contains(world) ||
                        map.IndexOf("/_Generated_/",StringComparison.OrdinalIgnoreCase) >= 0) continue;
                    maps[world] = maps.ContainsKey(world) ? null : map;
                }
                for (int i=0; i<4; i++) {
                    if (!index.Files.ContainsKey(Root+Tables[i]+".uasset")) continue;
                    if (providers[i] == null || index.Rank > providers[i].Rank) {
                        providers[i] = index;
                        tied[i] = false;
                    } else if (index.Rank == providers[i].Rank) tied[i] = true;
                }
            }
            var result = new List<Stage>();
            var ready = new HashSet<string>(IgnoreCase);
            if (maps.Count == 0) return result.ToArray();
            var tables = new Table[4];
            int[] fields = {1,11,22,10};
            for (int i=0; i<4; i++) {
                if (providers[i] == null || tied[i]) break;
                try {
                    Index provider = providers[i];
                    int entry = provider.Files[Root+Tables[i]+".uasset"];
                    tables[i] = new Table(Tables[i],provider.Asset(entry),fields[i]);
                } catch (Exception) { break; } // Never fall back to a superseded menu.
            }
            if (tables[3] != null) {
                foreach (Row variant in tables[2].Values) {
                    Row track, level, location;
                    string map;
                    if (variant.Track == null || !tables[1].TryGetValue(variant.Track,out track) ||
                        !track.Variants.Contains(variant.Id) || track.Level == null || track.Location == null ||
                        !tables[0].TryGetValue(track.Level,out level) ||
                        !tables[3].TryGetValue(track.Location,out location) || !location.Tracks.Contains(track.Id) ||
                        !maps.TryGetValue(level.World,out map) || map == null || !IgnoreCase.Equals(map,level.Map)) continue;
                    string name = variant.Label;
                    // ACR Launcher labels these two distinct maps with their
                    // internal names. Preserve custom labels supplied by authors.
                    if (name == "Sando Chile - SandoChlBio" && level.World == "SandoChlBio")
                        name = "Sando Chile - Bio Bio Forward";
                    if (name == "Sando Chile - SandoChlBioRev" && level.World == "SandoChlBioRev")
                        name = "Sando Chile - Bio Bio Reverse";
                    if (String.IsNullOrWhiteSpace(name) || name.Length > 160 || Regex.IsMatch(name,@"\p{C}"))
                        name = Title(variant.Id);
                    result.Add(new Stage { Id=variant.Id, World=level.World, Name=name,
                                           Region=Title(location.Id), LengthKm=variant.Length });
                    ready.Add(level.World);
                }
            }
            // Map-only releases need the game's merged menu before we have a
            // session ID. Report these separately, never infer a variant name.
            foreach (var pair in maps) {
                if (pair.Value != null && !ready.Contains(pair.Key) &&
                    pair.Value.EndsWith("/Levels/"+pair.Key,StringComparison.OrdinalIgnoreCase))
                    result.Add(new Stage { World=pair.Key, Name=Title(pair.Key) });
            }
            return result.ToArray();
        }
    }
}
