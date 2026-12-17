using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Runtime.InteropServices;
using System.Diagnostics;
using System.Drawing.Imaging;
using System.Threading.Tasks;
using System.Windows.Forms;

public sealed class StagePreview : Panel
{
    private Image photo, route;
    private string title, detail, livery, customPhoto;
    private string[] specs;
    public bool HasPhoto { get { return photo != null; } }
    public bool Vehicle { get { return specs != null; } }
    private bool customShown, hasCustom;
    public bool HasPair { get { return photo != null && route != null; } }

    public StagePreview()
    {
        tick.Tick += Advance;
        DoubleBuffered = true;
        ResizeRedraw = true;
        BackColor = Color.FromArgb(30, 39, 50);
        AccessibleRole = AccessibleRole.Graphic;
    }

    private sealed class Frames : IDisposable
    {
        public Image Photo, Route;
        public bool Custom;
        public void Dispose()
        {
            if (Photo != null) Photo.Dispose();
            if (Route != null) Route.Dispose();
        }
    }

    private static Bitmap ReadFrame(BinaryReader input)
    {
        int w = input.ReadInt32(), h = input.ReadInt32();
        if (w < 1 || h < 1 || w > 3600 || h > 1800) throw new InvalidDataException();
        byte[] bytes = input.ReadBytes(w * h * 4);
        if (bytes.Length != w * h * 4) throw new EndOfStreamException();
        using (var full = new Bitmap(w, h, PixelFormat.Format32bppArgb))
        {
            var data = full.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, full.PixelFormat);
            try { Marshal.Copy(bytes, 0, data.Scan0, bytes.Length); }
            finally { full.UnlockBits(data); }
            float scale = Math.Min(1f, 840f / Math.Max(w, h));
            var image = new Bitmap(Math.Max(1,(int)(w * scale)), Math.Max(1,(int)(h * scale)));
            using (var g = Graphics.FromImage(image))
            {
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.DrawImage(full, 0, 0, image.Width, image.Height);
            }
            return image;
        }
    }

    private static Frames Read(string app, string game, string id, bool vehicle, string screenshot)
    {
        var pair = new Frames();
        try
        {
            if (vehicle && !String.IsNullOrEmpty(screenshot))
            {
                try
                {
                    using (var stream = File.OpenRead(screenshot))
                    {
                        if (stream.Length <= 6 * 1024 * 1024)
                        {
                            using (var source = Image.FromStream(stream, false, true))
                            {
                                if (source.Width <= 4096 && source.Height <= 4096)
                                {
                                    pair.Photo = new Bitmap(source);
                                    pair.Custom = true;
                                    return pair;
                                }
                            }
                        }
                    }
                }
                catch (Exception) { /* Optional thumbnail. Use the factory image. */ }
            }
            string sample = null;
            switch (id)
            {
                case "ContourLidar83d59aac2cc7FullForward": sample = "ElHabal"; break;
                case "ContourLidarb757e67b50c8FullForward": sample = "CastleCreek"; break;
                case "ContourLidar50fc9107d53dFullForward":
                case "ContourLidar7b4228f03bd2FullForward": sample = "Panuco"; break;
            }
            if (sample != null)
            {
                string path = Path.Combine(app, "showcases", sample);
                pair.Photo = Image.FromFile(path + ".photo.jpg");
                pair.Route = Image.FromFile(path + ".route.png");
                return pair;
            }
            // Only the fixed embedded index can select a range. Never use
            // descriptor values as filenames or run a command through a shell.
            if (!System.Text.RegularExpressions.Regex.IsMatch(id, @"\A[A-Za-z][A-Za-z0-9_]{0,119}\z"))
                return pair;
            var info = new ProcessStartInfo(Path.Combine(app, "preview.exe"),
                "\"" + Path.GetFullPath(game).TrimEnd('\\') + "\" " + id + (vehicle ? " car" : "")) {
                UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = true, RedirectStandardError = true
            };
            using (var process = Process.Start(info))
            using (var input = new BinaryReader(process.StandardOutput.BaseStream))
            {
                pair.Photo = ReadFrame(input);
                if (!vehicle) pair.Route = ReadFrame(input);
                if (!process.WaitForExit(3000) || process.ExitCode != 0) throw new InvalidDataException();
            }
            return pair;
        }
        catch (Exception)
        {
            pair.Dispose();
            return new Frames();
        }
    }

    private readonly Timer tick = new Timer { Interval = 30 };
    private Task<Frames> active;
    private string requested, current, application, folder;
    private bool pending;
    public bool Busy { get { return pending || active != null; } }

    public void Display(string app, string game, string id, string name, string metadata)
    {
        if (!Vehicle && id == requested && game == folder && title == name && detail == metadata) return;
        specs = null;
        customPhoto = null;
        Request(app, game, id, name, metadata);
    }

    public void DisplayCar(string app, string game, string id, string name, string metadata,
                           string[] values, string selected, string screenshot)
    {
        if (Vehicle && id == requested && folder == game && selected == livery && screenshot == customPhoto) return;
        specs = values;
        hasCustom = selected != "Factory livery" && selected != "Game setting";
        livery = selected;
        customPhoto = screenshot;
        Request(app, game, id, name, metadata);
        AccessibleName += ", " + String.Join(", ", values) + ", Livery " + livery;
    }

    private void Request(string app, string game, string id, string name, string metadata)
    {
        application = app;
        folder = game;
        requested = id;
        title = name;
        detail = metadata;
        AccessibleName = name + ", " + detail;
        ClearImages();
        pending = !String.IsNullOrEmpty(id);
        tick.Start();
        Invalidate();
    }

    // Only one decode may run at a time. Coalesce rapid changes and dispose
    // an obsolete result on the UI thread without ever showing it.
    private void Advance(object sender, EventArgs args)
    {
        if (active != null)
        {
            if (!active.IsCompleted) return;
            var pair = active.Result;
            active = null;
            if (!pending && requested == current)
            {
                photo = pair.Photo;
                customShown = pair.Custom;
                route = pair.Route;
                Invalidate();
            }
            else pair.Dispose();
        }
        if (!pending) { tick.Stop(); return; }
        pending = false;
        string app = application, game = folder, id = current = requested;
        bool vehicle = Vehicle;
        string screenshot = customPhoto;
        active = Task.Run(() => Read(app, game, id, vehicle, screenshot));
    }

    private void ClearImages()
    {
        if (photo != null) photo.Dispose();
        if (route != null) route.Dispose();
        photo = route = null;
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            tick.Dispose();
            ClearImages();
            if (active != null) active.ContinueWith(t => t.Result.Dispose());
            active = null;
        }
        base.Dispose(disposing);
    }

    private void PaintCar(Graphics g)
    {
        int pad = Width / 22;
        int band = Height * 36 / 100;
        int line = (Height - band - pad) / (specs.Length + 3);
        var flags = TextFormatFlags.NoPrefix | TextFormatFlags.VerticalCenter |
                    TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis;
        var ice = Color.FromArgb(152,207,249);
        if (photo != null)
        {
            float scale = Math.Min((float)(Width - pad) / photo.Width, (float)band / photo.Height);
            int w = (int)(photo.Width * scale), h = (int)(photo.Height * scale);
            g.DrawImage(photo, (Width - w) / 2, (band - h) / 2, w, h);
        }
        else TextRenderer.DrawText(g, Busy ? "Loading car..." : "Image unavailable", Font,
                new Rectangle(0,0,Width,band), ice, flags | TextFormatFlags.HorizontalCenter);
        int y = band;
        var box = new Rectangle(pad, y, Width - pad * 2, line);
        using (var heading = new Font(Font.FontFamily, Font.Size * 1.17f, FontStyle.Bold))
            TextRenderer.DrawText(g, title, heading, box, Color.White, flags);
        box.Y += line;
        TextRenderer.DrawText(g, detail, Font, box, ice, flags);
        box.Y += line;
        foreach (var spec in specs)
        {
            var parts = spec.Split('|');
            TextRenderer.DrawText(g, parts[0], Font, box, Color.LightSteelBlue, flags);
            TextRenderer.DrawText(g, parts[1], Font, new Rectangle(box.X + Width/5, box.Y,
                box.Width - Width/5, line), Color.White, flags | TextFormatFlags.Right);
            box.Y += line;
        }
        string suffix = hasCustom && !customShown && photo != null ? " (stock image)" : "";
        TextRenderer.DrawText(g, "Livery   " + livery + suffix, Font, box, ice, flags);
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics;
        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
        if (Vehicle) { PaintCar(g); return; }
        int banner = Height * 31 / 100;
        int pad = Width / 22;
        if (photo != null)
        {
            float scale = Math.Max((float)Width / photo.Width, (float)banner / photo.Height);
            float w = Width / scale, h = banner / scale;
            g.DrawImage(photo, new Rectangle(0, 0, Width, banner),
                (photo.Width - w) / 2, (photo.Height - h) / 2, w, h, GraphicsUnit.Pixel);
        }
        else banner = 0;

        var flags = TextFormatFlags.NoPrefix | TextFormatFlags.VerticalCenter |
                    TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis;
        int top = banner + pad / 2;
        using (var heading = new Font(Font.FontFamily, Font.Size * 1.2f, FontStyle.Bold))
            TextRenderer.DrawText(g, title, heading, new Rectangle(pad, top, Width - 2 * pad, 2 * pad),
                Color.White, flags);
        TextRenderer.DrawText(g, detail, Font, new Rectangle(pad, top + 2 * pad, Width - 2 * pad, 3 * pad / 2),
            Color.FromArgb(152, 207, 249), flags);
        top += 4 * pad;
        var area = new Rectangle(pad, top, Width - 2 * pad, Height - top - pad);
        if (route != null)
        {
            float scale = Math.Min((float)area.Width / route.Width, (float)area.Height / route.Height);
            int w = (int)(route.Width * scale), h = (int)(route.Height * scale);
            g.DrawImage(route, area.X + (area.Width - w) / 2, area.Y + (area.Height - h) / 2, w, h);
        }
        else
            TextRenderer.DrawText(g, Busy ? "Loading preview..." : "No route preview available", Font, area,
                Color.LightGray, flags | TextFormatFlags.HorizontalCenter);
    }
}
