// Development prototype, loaded only by TryStagePreviews.ps1.
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows.Forms;

public sealed class StagePreview : Panel
{
    // Native list hover may change the highlighted row without firing SelectedIndexChanged.
    [StructLayout(LayoutKind.Sequential)]
    private struct ComboInfo
    {
        public int size;
        public Rectangle item, button;
        public int state;
        public IntPtr combo, edit, list;
    }

    [DllImport("user32.dll")]
    private static extern bool GetComboBoxInfo(IntPtr hwnd, ref ComboInfo info);

    [DllImport("user32.dll")]
    private static extern IntPtr SendMessage(IntPtr hwnd, int msg, IntPtr w, IntPtr l);

    // Exercise just the demo list, without moving the desktop pointer.
    public static void SimulateHover(ComboBox picker)
    {
        var info = new ComboInfo { size = Marshal.SizeOf(typeof(ComboInfo)) };
        if (!picker.DroppedDown || !GetComboBoxInfo(picker.Handle, ref info) || info.list == IntPtr.Zero)
            throw new InvalidOperationException("Stage list unavailable");
        int y = picker.ItemHeight + picker.ItemHeight / 2;
        SendMessage(info.list, 0x0200, IntPtr.Zero, new IntPtr((y << 16) | 12)); // WM_MOUSEMOVE
    }

    public static void SimulateKey(ComboBox picker, Keys key)
    {
        SendMessage(picker.Handle, 0x0100, new IntPtr((int)key), IntPtr.Zero); // WM_KEYDOWN
    }

    private Image photo, route;
    private string title, detail;
    public bool HasPair { get { return photo != null && route != null; } }

    public StagePreview()
    {
        DoubleBuffered = true;
        ResizeRedraw = true;
        BackColor = Color.FromArgb(30, 39, 50);
        AccessibleRole = AccessibleRole.Graphic;
    }

    private static Image LoadPreview(string path)
    {
        if (!File.Exists(path)) return null;
        try { using (var source = Image.FromFile(path)) return new Bitmap(source); }
        catch (IOException) { return null; }
        catch (ArgumentException) { return null; }
        catch (OutOfMemoryException) { return null; } // GDI+ invalid image
    }

    public void Display(string path, string name, string metadata)
    {
        ClearImages();
        photo = LoadPreview(path + ".photo.png");
        route = LoadPreview(path + ".route.png");
        title = name;
        detail = metadata;
        AccessibleName = name + ", " + detail + (HasPair ? ", stage photo and route" : ", preview unavailable");
        Invalidate();
    }

    private void ClearImages()
    {
        if (photo != null) photo.Dispose();
        if (route != null) route.Dispose();
        photo = route = null;
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing) ClearImages();
        base.Dispose(disposing);
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics;
        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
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
            TextRenderer.DrawText(g, "No route preview available", Font, area,
                Color.LightGray, flags | TextFormatFlags.HorizontalCenter);
    }
}
