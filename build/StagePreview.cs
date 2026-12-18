// Development prototype, loaded only by TryStagePreviews.ps1.
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows.Forms;

public static class PreviewTest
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

}
