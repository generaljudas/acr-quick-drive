using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

// OwnerDrawFixed covers the list rows, but Windows still paints the closed
// combo's frame and arrow. Paint the whole face in dark mode while keeping
// native keyboard navigation, hit testing, accessibility and popup behavior.
public sealed class QuickDrivePicker : ComboBox
{
    private bool hovered;

    public bool DarkMode
    {
        get { return GetStyle(ControlStyles.UserPaint); }
        set
        {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint |
                     ControlStyles.OptimizedDoubleBuffer, value);
            DrawMode = value ? DrawMode.OwnerDrawFixed : DrawMode.Normal;
            Invalidate();
        }
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        if (!DarkMode) { base.OnPaint(e); return; }

        Graphics g = e.Graphics;
        bool active = Enabled && (Focused || DroppedDown);
        Color edge = active ? Color.FromArgb(125, 191, 241)
                   : Enabled && hovered ? Color.FromArgb(108, 138, 166)
                   : Color.FromArgb(74, 90, 108);
        Color ink = Enabled ? ForeColor : Color.FromArgb(166, 177, 189);
        g.Clear(BackColor);
        int button = Math.Max(Height, SystemInformation.VerticalScrollBarWidth);
        int pad = Math.Max(3, Height / 6);
        var label = new Rectangle(pad, 0, Math.Max(0, Width - button - pad), Height);
        TextRenderer.DrawText(g, Text, Font, label, ink, TextFormatFlags.NoPrefix |
            TextFormatFlags.SingleLine | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis);

        using (var pen = new Pen(edge))
            g.DrawRectangle(pen, 0, 0, Width - 1, Height - 1);

        float x = Width - button / 2f;
        float y = Height / 2f;
        float radius = Height * 0.16f;
        float offset = (DroppedDown ? -1 : 1) * radius / 2;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        using (var pen = new Pen(active ? edge : ink, Math.Max(1.4f, Height / 16f)))
            g.DrawLines(pen, new[] { new PointF(x - radius, y - offset),
                new PointF(x, y + offset), new PointF(x + radius, y - offset) });
    }

    protected override void OnMouseEnter(EventArgs e) { hovered = true; base.OnMouseEnter(e); Invalidate(); }
    protected override void OnMouseLeave(EventArgs e) { hovered = false; base.OnMouseLeave(e); Invalidate(); }
    protected override void OnGotFocus(EventArgs e) { base.OnGotFocus(e); Invalidate(); }
    protected override void OnLostFocus(EventArgs e) { base.OnLostFocus(e); Invalidate(); }
    protected override void OnDropDown(EventArgs e) { base.OnDropDown(e); Invalidate(); }
    protected override void OnDropDownClosed(EventArgs e) { base.OnDropDownClosed(e); Invalidate(); }
    protected override void OnSelectedIndexChanged(EventArgs e) { base.OnSelectedIndexChanged(e); Invalidate(); }
}
