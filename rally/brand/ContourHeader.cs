using System.Drawing;
using System.Windows.Forms;

namespace QuickDrive.Rally {
    // Brand Kit 1.0 supplies the lettering as artwork so the signature doesn't
    // depend on variable-font support in Windows Forms.
    internal static class ContourHeader {
        public static readonly Color Forest = ColorTranslator.FromHtml("#123c31");
        public static readonly Color Ink = ColorTranslator.FromHtml("#22382f");
        public static readonly Color Paper = ColorTranslator.FromHtml("#f6f5ef");
        public static readonly Color Action = ColorTranslator.FromHtml("#ec9b63");
        public static readonly Color ButtonText = ColorTranslator.FromHtml("#24392e");

        public static void Add(Form window, string product) {
            window.BackColor = Paper;
            window.ForeColor = Ink;
            window.Icon = Icon.ExtractAssociatedIcon(typeof(ContourHeader).Assembly.Location);
            var bar = new Panel { BackColor=Forest, ForeColor=Color.White,
                Anchor=AnchorStyles.Left | AnchorStyles.Top | AnchorStyles.Right };
            bar.SetBounds(0,0,window.ClientSize.Width,59);
            var logo = new PictureBox { SizeMode=PictureBoxSizeMode.Zoom, AccessibleName="Contour" };
            using (var file = typeof(ContourHeader).Assembly.GetManifestResourceStream("Contour-primary.png"))
            using (var image = Image.FromStream(file)) logo.Image = new Bitmap(image);
            logo.Disposed += delegate { logo.Image.Dispose(); };
            logo.SetBounds(20,12,134,35);
            var rule = new Panel { BackColor=ColorTranslator.FromHtml("#608175") };
            rule.SetBounds(166,21,1,17);
            var name = new Label { Text=product, TextAlign=ContentAlignment.MiddleLeft,
                Font=new Font("Segoe UI",9,FontStyle.Bold) };
            name.SetBounds(179,0,220,59);
            bar.Controls.AddRange(new Control[] {logo, rule, name});
            window.Controls.Add(bar);
        }
    }
}
