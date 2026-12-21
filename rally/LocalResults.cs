// Read-only local leaderboard diagnostics for Steam build 26756580.
using System;
using System.IO;
using System.Linq;
using System.Text;
using System.Collections.Generic;
using System.Text.RegularExpressions;

namespace QuickDrive.Rally {
    public sealed class LocalResult {
        public string Stage, Car, Weather;
        public int TotalMs, PenaltyMs;
        public int[] Sectors;
        public DateTime Saved;
        public int TimeMs { get { return TotalMs - PenaltyMs; } }
        public string Key {
            get { return String.Join("|", Stage, Car, Weather, Saved.Ticks, TotalMs, PenaltyMs, String.Join(",", Sectors)); }
        }
    }

    public static class LocalResults {
        const int Limit = 16 * 1024 * 1024;
        const string Marker = "EWeatherType::WT_";
        static readonly Regex Id = new Regex(@"^[a-zA-Z0-9_]+\z");
        static readonly Regex Contour = new Regex(@"^ContourLidar[a-f0-9]{12}FullForward\z");
        static readonly string[] Weather = { "CLEAR", "LIGHT_CLOUDS", "HEAVY_CLOUDS", "LIGHT_FOG",
            "HEAVY_FOG", "LIGHT_RAIN", "HEAVY_RAIN", "STORM", "LIGHT_SNOW", "HEAVY_SNOW", "BLIZZARD" };

        static void Check(bool ok) {
            if (!ok) throw new InvalidDataException("Unsupported or incomplete ACR leaderboard.");
        }

        static int Count(BinaryReader input, int max) {
            int value = input.ReadInt32();
            Check(value > 0 && value <= max);
            return value;
        }

        static string Name(BinaryReader input) {
            int length = Count(input, 128);
            var data = input.ReadBytes(length);
            Check(data.Length == length && data[length - 1] == 0);
            string value = Encoding.ASCII.GetString(data, 0, length - 1);
            Check(Id.IsMatch(value));
            return value;
        }

        // Parse the whole map, including stock rows, so a malformed or unrelated
        // block cannot silently turn into an empty set of previous results.
        static LocalResult[] Map(BinaryReader input, int marker, int expectedRows) {
            var rows = new List<LocalResult>();
            var stages = new HashSet<string>();
            int tracks = Count(input, 4096);
            Check(tracks <= expectedRows);
            for (int i = 0; i < tracks; i++) {
                string stage = Name(input);
                Check(stages.Add(stage));
                int count = Count(input, 1024);
                Check(rows.Count + count <= expectedRows);
                for (int j = 0; j < count; j++) {
                    var row = new LocalResult { Stage = stage, Car = Name(input) };
                    Name(input); // car class
                    int size = Count(input, 64);
                    if (rows.Count == 0) Check(input.BaseStream.Position == marker);
                    var weather = input.ReadBytes(size);
                    Check(weather.Length == size && weather[size - 1] == 0);
                    string preset = Encoding.ASCII.GetString(weather, 0, size - 1);
                    Check(preset.StartsWith(Marker, StringComparison.Ordinal));
                    string suffix = preset.Substring(Marker.Length);
                    Check(Weather.Contains(suffix));
                    row.Weather = suffix.Replace("_", "").ToLowerInvariant();
                    row.TotalMs = Count(input, 86400000);
                    row.PenaltyMs = input.ReadInt32();
                    Check(row.PenaltyMs >= 0 && row.PenaltyMs < row.TotalMs);
                    int gates = Count(input, 128);
                    Check(gates >= 2);
                    row.Sectors = new int[gates - 1];
                    Check(input.ReadInt32() == 0); // start gate
                    long sum = 0;
                    for (int k = 0; k < row.Sectors.Length; k++) {
                        row.Sectors[k] = Count(input, row.TotalMs);
                        sum += row.Sectors[k];
                    }
                    Check(sum == row.TimeMs);
                    long ticks = input.ReadInt64();
                    Check(ticks > 0 && ticks <= DateTime.MaxValue.Ticks);
                    row.Saved = new DateTime(ticks, DateTimeKind.Unspecified);
                    rows.Add(row);
                }
            }
            Check(rows.Count == expectedRows && rows.Select(r => r.Key).Distinct().Count() == rows.Count);
            return rows.Where(r => Contour.IsMatch(r.Stage)).ToArray();
        }

        public static LocalResult[] Parse(byte[] bytes) {
            return Parse(bytes, false);
        }

        static LocalResult[] Parse(byte[] bytes, bool historyOnly) {
            Check(bytes != null && bytes.Length >= 32 && bytes.Length <= Limit &&
                Encoding.ASCII.GetString(bytes, 0, 4) == "GVAS" && BitConverter.ToInt32(bytes, 4) == 3);
            string text = Encoding.ASCII.GetString(bytes);
            int first = text.IndexOf(Marker, StringComparison.Ordinal);
            // An initialized profile can have no results yet. Only the pre-race
            // history scan may yield an empty list without a leaderboard.
            if (historyOnly && first < 0 && !text.Contains("EWeatherType")) return new LocalResult[0];
            Check(first >= 0);
            int rows = 0;
            for (int pos = first; pos >= 0; pos = text.IndexOf(Marker, pos + Marker.Length, StringComparison.Ordinal))
                Check(++rows <= 32768);
            // Walk back at most three bounded FStrings plus their lengths and counts.
            LocalResult[] found = null;
            using (var input = new BinaryReader(new MemoryStream(bytes, false))) {
                for (int offset = Math.Max(8, first - 408); offset < first - 20; offset++) {
                    uint count = BitConverter.ToUInt32(bytes, offset);
                    if (count == 0 || count > rows) continue;
                    input.BaseStream.Position = offset;
                    LocalResult[] candidate;
                    try { candidate = Map(input, first, rows); }
                    catch (InvalidDataException) { continue; }
                    catch (EndOfStreamException) { continue; }
                    Check(found == null);
                    found = candidate;
                }
            }
            Check(found != null);
            return found;
        }

        public static LocalResult[] Read(string path) {
            return Read(path, false);
        }

        public static LocalResult[] ReadHistory(string path) {
            try { return Read(path, true); }
            catch (FileNotFoundException) { return new LocalResult[0]; }
            catch (DirectoryNotFoundException) { return new LocalResult[0]; }
        }

        static LocalResult[] Read(string path, bool historyOnly) {
            using (var file = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
            using (var reader = new BinaryReader(file)) {
                long size = file.Length;
                Check(size > 0 && size <= Limit);
                byte[] bytes = reader.ReadBytes((int)size);
                Check(bytes.Length == size && file.Length == size);
                return Parse(bytes, historyOnly);
            }
        }
    }

    // Keep history and observed rows separate, even if an old save reappears.
    public sealed class Observer {
        readonly HashSet<string> seen = new HashSet<string>();
        bool initialized;
        public LocalResult[] Update(LocalResult[] rows) {
            var added = rows.Where(row => seen.Add(row.Key)).ToArray();
            if (initialized) return added;
            initialized = true;
            return new LocalResult[0];
        }
    }
}
