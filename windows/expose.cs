using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;

namespace OmarchyExpose
{
    static class Win32
    {
        [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
        [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
        [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
        [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam);
        [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
        [DllImport("kernel32.dll")] public static extern bool SetProcessWorkingSetSize(IntPtr hProcess, IntPtr minSize, IntPtr maxSize);
        public static void TrimMemory() { try { SetProcessWorkingSetSize(Process.GetCurrentProcess().Handle, new IntPtr(-1), new IntPtr(-1)); } catch { } }
        public const int SW_RESTORE = 9;
        public const uint WM_CLOSE = 0x0010;
        public const int WM_XBUTTONDOWN = 0x020B;
        public const int WM_MOUSEHWHEEL = 0x020E;
    }

    class WinItem
    {
        public string Workspace = "";
        public string Id = "";
        public IntPtr Hwnd = IntPtr.Zero;
        public int Pid = 0;
        public string ProcessName = "";
        public string Title = "";
        public Image IconImg = null;
        public override string ToString() { return Title; }
    }

    class ExposeForm : Form
    {
        private readonly Color Bg = Color.FromArgb(26, 27, 38);
        private readonly Color Card = Color.FromArgb(36, 40, 59);
        private readonly Color Sel = Color.FromArgb(65, 72, 104);
        private readonly Color Fg = Color.FromArgb(192, 202, 245);
        private readonly Color Muted = Color.FromArgb(115, 125, 165);
        private readonly Color Accent = Color.FromArgb(122, 162, 247);
        private readonly Color Cyan = Color.FromArgb(125, 207, 255);

        private readonly double DpiScale = 1.0;
        private readonly Label Header;
        private readonly TextBox Filter;
        private readonly ListBox List;
        private readonly Label Footer;
        private readonly List<WinItem> AllWins = new List<WinItem>();
        private readonly List<WinItem> Filtered = new List<WinItem>();
        private readonly Dictionary<string, Image> IconCache = new Dictionary<string, Image>(StringComparer.OrdinalIgnoreCase);
        private readonly System.Windows.Forms.Timer Watcher;
        private bool AutoShown = false;
        private readonly string GlazeCli = @"C:\Program Files\glzr.io\GlazeWM\cli\glazewm.exe";

        private int Px(double v) { return (int)Math.Round(v * DpiScale); }

        public ExposeForm(bool daemon)
        {
            using (var bmp = new Bitmap(1, 1))
            using (var g = Graphics.FromImage(bmp))
            {
                DpiScale = Math.Max(1.0, g.DpiX / 96.0);
            }

            Text = "Expose";
            FormBorderStyle = FormBorderStyle.None;
            TopMost = true;
            ShowInTaskbar = false;
            BackColor = Bg;
            ForeColor = Fg;
            KeyPreview = true;
            StartPosition = FormStartPosition.Manual;

            Header = new Label
            {
                Text = "ALL APPS · EXPOSE",
                Font = new Font("Segoe UI", 9.5f, FontStyle.Bold),
                ForeColor = Accent,
                BackColor = Bg,
                Location = new Point(Px(16), Px(12)),
                AutoSize = true
            };
            Controls.Add(Header);

            Filter = new TextBox
            {
                Font = new Font("Segoe UI", 10f),
                BackColor = Card,
                ForeColor = Fg,
                BorderStyle = BorderStyle.FixedSingle,
                Location = new Point(Px(16), Px(38))
            };
            Filter.TextChanged += (s, e) => ApplyFilter();
            Controls.Add(Filter);

            List = new ListBox
            {
                DrawMode = DrawMode.OwnerDrawFixed,
                ItemHeight = Px(42),
                BorderStyle = BorderStyle.None,
                BackColor = Card,
                ForeColor = Fg,
                IntegralHeight = false,
                Location = new Point(Px(16), Px(72))
            };
            List.DrawItem += DrawRow;
            List.MouseMove += (s, e) =>
            {
                int idx = List.IndexFromPoint(e.Location);
                if (idx >= 0 && idx < Filtered.Count && idx != List.SelectedIndex)
                    List.SelectedIndex = idx;
            };
            List.MouseDown += (s, e) =>
            {
                if (e.Button != MouseButtons.Left) return;
                int idx = List.IndexFromPoint(e.Location);
                if (idx >= 0 && idx < Filtered.Count)
                {
                    List.SelectedIndex = idx;
                    FocusSelected();
                }
            };
            Controls.Add(List);

            Footer = new Label
            {
                Text = "Enter / Click focus  ·  Del close  ·  Esc hide",
                Font = new Font("Segoe UI", 8.5f),
                ForeColor = Muted,
                BackColor = Bg,
                AutoSize = true
            };
            Controls.Add(Footer);

            KeyDown += OnKey;
            Resize += (s, e) => LayoutControls();

            Watcher = new System.Windows.Forms.Timer { Interval = 120 };
            if (daemon)
            {
                Watcher.Tick += OnWatchTick;
                Watcher.Start();
            }
        }

        private void LayoutControls()
        {
            int pad = Px(16);
            Filter.Location = new Point(pad, Px(38));
            Filter.Width = Math.Max(100, ClientSize.Width - pad * 2);
            List.Location = new Point(pad, Px(74));
            List.Width = Math.Max(100, ClientSize.Width - pad * 2);
            List.Height = Math.Max(100, ClientSize.Height - Px(110));
            Footer.Location = new Point(pad, ClientSize.Height - Px(28));
        }

        private void PositionOnRight()
        {
            Rectangle wa = Screen.PrimaryScreen.WorkingArea;
            int taskbarReserve = Px(56);
            int availH = Math.Max(Px(260), wa.Height - taskbarReserve - Px(16));
            int w = Math.Min(Px(520), Math.Max(Px(360), wa.Width / 2 - Px(24)));
            int h = Math.Min(Px(600), availH);
            int x = wa.Right - w - Px(12);
            int y = wa.Top + Px(8) + Math.Max(0, (availH - h) / 2);
            Size = new Size(w, h);
            Location = new Point(x, y);
            LayoutControls();
        }

        private Image GetIcon(int pid, string procName)
        {
            try
            {
                if (IconCache.ContainsKey(procName)) return IconCache[procName];
                var p = Process.GetProcessById(pid);
                string path = null;
                try { path = p.MainModule.FileName; } catch { }
                Image img = null;
                if (!string.IsNullOrEmpty(path) && File.Exists(path))
                {
                    using (Icon ic = Icon.ExtractAssociatedIcon(path))
                    {
                        if (ic != null) img = new Bitmap(ic.ToBitmap(), new Size(Px(24), Px(24)));
                    }
                }
                IconCache[procName] = img;
                return img;
            }
            catch
            {
                return null;
            }
        }

        private Color GetWorkspaceColor(string ws)
        {
            if (string.IsNullOrEmpty(ws)) return Accent;
            if (ws.Equals("scratch", StringComparison.OrdinalIgnoreCase)) return Color.FromArgb(15, 20, 38);
            switch (ws)
            {
                case "1": return Color.FromArgb(158, 206, 106); // Green
                case "2": return Color.FromArgb(247, 118, 142); // Red
                case "3": return Color.FromArgb(224, 175, 104); // Yellow
                case "4": return Color.FromArgb(255, 158, 100); // Orange
                case "5": return Color.FromArgb(187, 154, 247); // Purple
                case "6": return Color.FromArgb(125, 207, 255); // Cyan
                case "7": return Color.FromArgb(115, 218, 202); // Teal
                case "8": return Color.FromArgb(255, 122, 147); // Rose
                case "9": return Color.FromArgb(157, 124, 216); // Lavender
                default: return Accent;                         // Default blue
            }
        }

        private string QueryGlaze(string args)
        {
            try
            {
                var psi = new ProcessStartInfo
                {
                    FileName = GlazeCli,
                    Arguments = args,
                    UseShellExecute = false,
                    RedirectStandardOutput = true,
                    CreateNoWindow = true,
                    StandardOutputEncoding = Encoding.UTF8
                };
                using (var proc = Process.Start(psi))
                {
                    string output = proc.StandardOutput.ReadToEnd();
                    proc.WaitForExit(1500);
                    return output;
                }
            }
            catch { return ""; }
        }

        private void LoadWindows()
        {
            AllWins.Clear();
            bool loadedFromGlaze = false;
            try
            {
                if (File.Exists(GlazeCli))
                {
                    var idToWs = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
                    string wsJson = QueryGlaze("query workspaces");
                    if (!string.IsNullOrEmpty(wsJson))
                    {
                        var wsParts = Regex.Split(wsJson, "\"type\":\"workspace\"");
                        for (int i = 1; i < wsParts.Length; i++)
                        {
                            var nameMatch = Regex.Match(wsParts[i], "\"name\":\"([^\"]+)\"");
                            if (!nameMatch.Success) continue;
                            string wsName = nameMatch.Groups[1].Value;
                            foreach (Match winMatch in Regex.Matches(wsParts[i], "\"type\":\"window\"[^{}]*?\"id\":\"([^\"]+)\""))
                                idToWs[winMatch.Groups[1].Value] = wsName;
                            foreach (Match idMatch in Regex.Matches(wsParts[i], "\"id\":\"([^\"]+)\""))
                            {
                                string wid = idMatch.Groups[1].Value;
                                if (!idToWs.ContainsKey(wid)) idToWs[wid] = wsName;
                            }
                        }
                    }

                    string json = QueryGlaze("query windows");
                    if (!string.IsNullOrEmpty(json))
                    {
                        // Extract windows with lightweight regex to avoid external JSON deps
                        var matches = Regex.Matches(json, "\"id\":\"([^\"]+)\".*?\"handle\":(\\d+),\"title\":\"((?:\\\\.|[^\"])*)\",\"className\":\"[^\"]*\",\"processName\":\"((?:\\\\.|[^\"])*)\"");
                        foreach (Match m in matches)
                        {
                            string id = m.Groups[1].Value;
                            long handleVal = 0;
                            long.TryParse(m.Groups[2].Value, out handleVal);
                            IntPtr hwnd = new IntPtr(handleVal);
                            string title = Regex.Unescape(m.Groups[3].Value);
                            string pname = Regex.Unescape(m.Groups[4].Value);
                            if (string.IsNullOrWhiteSpace(title)) continue;
                            if (pname.Equals("zebar", StringComparison.OrdinalIgnoreCase) ||
                                pname.Equals("glazewm", StringComparison.OrdinalIgnoreCase) ||
                                pname.Equals("TextInputHost", StringComparison.OrdinalIgnoreCase) ||
                                pname.Equals("expose", StringComparison.OrdinalIgnoreCase)) continue;
                            uint pid = 0;
                            Win32.GetWindowThreadProcessId(hwnd, out pid);
                            string ws = idToWs.ContainsKey(id) ? idToWs[id] : "";
                            AllWins.Add(new WinItem
                            {
                                Workspace = ws,
                                Id = id,
                                Hwnd = hwnd,
                                Pid = (int)pid,
                                ProcessName = pname,
                                Title = title,
                                IconImg = GetIcon((int)pid, pname)
                            });
                        }
                        if (AllWins.Count > 0) loadedFromGlaze = true;
                    }
                }
            }
            catch { }

            if (!loadedFromGlaze)
            {
                foreach (var p in Process.GetProcesses())
                {
                    try
                    {
                        if (p.MainWindowHandle == IntPtr.Zero || string.IsNullOrWhiteSpace(p.MainWindowTitle)) continue;
                        if (p.Id == Process.GetCurrentProcess().Id) continue;
                        if (p.ProcessName.Equals("zebar", StringComparison.OrdinalIgnoreCase) ||
                            p.ProcessName.Equals("glazewm", StringComparison.OrdinalIgnoreCase) ||
                            p.ProcessName.Equals("TextInputHost", StringComparison.OrdinalIgnoreCase)) continue;
                        AllWins.Add(new WinItem
                        {
                            Hwnd = p.MainWindowHandle,
                            Pid = p.Id,
                            ProcessName = p.ProcessName,
                            Title = p.MainWindowTitle,
                            IconImg = GetIcon(p.Id, p.ProcessName)
                        });
                    }
                    catch { }
                }
            }
            AllWins.Sort((a, b) => string.Compare(a.ProcessName, b.ProcessName, StringComparison.OrdinalIgnoreCase));
        }

        private void ApplyFilter()
        {
            string q = (Filter.Text ?? "").Trim();
            Filtered.Clear();
            List.BeginUpdate();
            List.Items.Clear();
            foreach (var w in AllWins)
            {
                if (q.Length == 0 ||
                    w.Title.IndexOf(q, StringComparison.OrdinalIgnoreCase) >= 0 ||
                    w.ProcessName.IndexOf(q, StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    Filtered.Add(w);
                    List.Items.Add(w);
                }
            }
            List.EndUpdate();
            if (Filtered.Count > 0) List.SelectedIndex = 0;
        }

        private void DrawRow(object sender, DrawItemEventArgs e)
        {
            if (e.Index < 0 || e.Index >= Filtered.Count) return;
            var item = Filtered[e.Index];
            bool selected = (e.State & DrawItemState.Selected) != 0;
            using (var bgBrush = new SolidBrush(selected ? Sel : Card))
                e.Graphics.FillRectangle(bgBrush, e.Bounds);

            int iconSize = Px(24);
            int ix = e.Bounds.X + Px(10);
            int iy = e.Bounds.Y + (e.Bounds.Height - iconSize) / 2;
            if (item.IconImg != null)
            {
                e.Graphics.DrawImage(item.IconImg, new Rectangle(ix, iy, iconSize, iconSize));
            }
            else
            {
                using (var dotBrush = new SolidBrush(Accent))
                    e.Graphics.FillEllipse(dotBrush, ix + Px(4), iy + Px(4), iconSize - Px(8), iconSize - Px(8));
            }

            int badgeReserve = 0;
            if (!string.IsNullOrEmpty(item.Workspace))
            {
                bool isScratch = item.Workspace.Equals("scratch", StringComparison.OrdinalIgnoreCase);
                string badgeText = isScratch ? "S" : item.Workspace;
                Color wsCol = GetWorkspaceColor(item.Workspace);
                int bSize = Px(22);
                int bx = e.Bounds.Right - bSize - Px(10);
                int by = e.Bounds.Y + (e.Bounds.Height - bSize) / 2;
                var bRect = new Rectangle(bx, by, bSize, bSize);
                using (var bBrush = new SolidBrush(wsCol))
                    e.Graphics.FillRectangle(bBrush, bRect);
                if (isScratch)
                {
                    using (var pen = new Pen(Muted, 1))
                        e.Graphics.DrawRectangle(pen, bRect.X, bRect.Y, bRect.Width - 1, bRect.Height - 1);
                }
                using (var bFont = new Font("Segoe UI", 8.5f, FontStyle.Bold))
                using (var bTextBrush = new SolidBrush(isScratch ? Fg : Bg))
                {
                    var bFmt = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center };
                    e.Graphics.DrawString(badgeText, bFont, bTextBrush, bRect, bFmt);
                }
                badgeReserve = bSize + Px(14);
            }

            int tx = ix + iconSize + Px(10);
            int tw = Math.Max(40, e.Bounds.Width - tx - Px(10) - badgeReserve);
            using (var nameFont = new Font("Segoe UI", 9.5f, FontStyle.Bold))
            using (var subFont = new Font("Segoe UI", 8.25f))
            using (var nameBrush = new SolidBrush(selected ? Color.White : Fg))
            using (var subBrush = new SolidBrush(selected ? Cyan : Muted))
            {
                var fmt = new StringFormat { Trimming = StringTrimming.EllipsisCharacter, FormatFlags = StringFormatFlags.NoWrap };
                e.Graphics.DrawString(item.Title, nameFont, nameBrush, new RectangleF(tx, e.Bounds.Y + Px(4), tw, Px(19)), fmt);
                e.Graphics.DrawString(item.ProcessName, subFont, subBrush, new RectangleF(tx, e.Bounds.Y + Px(22), tw, Px(16)), fmt);
            }
        }

        private void FocusSelected()
        {
            int idx = List.SelectedIndex;
            if (idx < 0 || idx >= Filtered.Count) return;
            var item = Filtered[idx];
            HideOverlay();
            try
            {
                if (!string.IsNullOrEmpty(item.Id) && File.Exists(GlazeCli))
                {
                    var psi = new ProcessStartInfo
                    {
                        FileName = GlazeCli,
                        Arguments = "command --id " + item.Id + " focus",
                        UseShellExecute = false,
                        CreateNoWindow = true
                    };
                    using (Process.Start(psi)) { }
                }
                if (Win32.IsIconic(item.Hwnd)) Win32.ShowWindow(item.Hwnd, Win32.SW_RESTORE);
                Win32.SetForegroundWindow(item.Hwnd);
            }
            catch { }
        }

        private void CloseSelected()
        {
            int idx = List.SelectedIndex;
            if (idx < 0 || idx >= Filtered.Count) return;
            var item = Filtered[idx];
            Win32.PostMessage(item.Hwnd, Win32.WM_CLOSE, IntPtr.Zero, IntPtr.Zero);
            AllWins.Remove(item);
            ApplyFilter();
        }

        private void OnKey(object sender, KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Escape)
            {
                e.SuppressKeyPress = true;
                HideOverlay();
            }
            else if (e.KeyCode == Keys.Enter)
            {
                e.SuppressKeyPress = true;
                FocusSelected();
            }
            else if (e.KeyCode == Keys.Delete && Filter.Text.Length == 0)
            {
                e.SuppressKeyPress = true;
                CloseSelected();
            }
            else if (e.KeyCode == Keys.Down)
            {
                e.SuppressKeyPress = true;
                if (Filtered.Count > 0) List.SelectedIndex = Math.Min(Filtered.Count - 1, List.SelectedIndex + 1);
            }
            else if (e.KeyCode == Keys.Up)
            {
                e.SuppressKeyPress = true;
                if (Filtered.Count > 0) List.SelectedIndex = Math.Max(0, List.SelectedIndex - 1);
            }
        }

        public void ShowOverlay(bool autoFromStart)
        {
            AutoShown = autoFromStart;
            LoadWindows();
            PositionOnRight();
            Filter.Text = "";
            ApplyFilter();
            Show();
            if (!autoFromStart)
            {
                Activate();
                Filter.Focus();
            }
        }

        public void HideOverlay()
        {
            AutoShown = false;
            Hide();
            Win32.TrimMemory();
        }

        public void ToggleOverlay()
        {
            if (Visible) HideOverlay();
            else ShowOverlay(false);
        }

        private void StepSelection(int delta)
        {
            if (Filtered.Count == 0) return;
            int next = Math.Max(0, Math.Min(Filtered.Count - 1, List.SelectedIndex + delta));
            List.SelectedIndex = next;
        }

        protected override void WndProc(ref Message m)
        {
            if (m.Msg == Win32.WM_MOUSEHWHEEL)
            {
                short delta = (short)((m.WParam.ToInt64() >> 16) & 0xFFFF);
                if (delta > 0) StepSelection(1);
                else if (delta < 0) StepSelection(-1);
                return;
            }
            if (m.Msg == Win32.WM_XBUTTONDOWN)
            {
                int button = (int)((m.WParam.ToInt64() >> 16) & 0xFFFF);
                if (button == 1) HideOverlay(); // Back button dismisses
                else if (button == 2) FocusSelected(); // Forward button focuses selected
                return;
            }
            base.WndProc(ref m);
        }

        private string GetForegroundProcessName()
        {
            IntPtr fg = Win32.GetForegroundWindow();
            if (fg == IntPtr.Zero) return "";
            uint pid = 0;
            Win32.GetWindowThreadProcessId(fg, out pid);
            if (pid == 0) return "";
            try { return Process.GetProcessById((int)pid).ProcessName; }
            catch { return ""; }
        }

        private void OnWatchTick(object sender, EventArgs e)
        {
            string fgName = GetForegroundProcessName();
            bool isStart = fgName.Equals("StartMenuExperienceHost", StringComparison.OrdinalIgnoreCase) ||
                           fgName.Equals("SearchHost", StringComparison.OrdinalIgnoreCase);
            if (isStart && !Visible)
            {
                ShowOverlay(true);
            }
            else if (!isStart && Visible && AutoShown)
            {
                if (!fgName.Equals("expose", StringComparison.OrdinalIgnoreCase))
                    HideOverlay();
            }
        }
    }

    static class Program
    {
        private const string ToggleEventName = "Global\\OmarchyExposeToggle";
        private const string MutexName = "Global\\OmarchyExposeDaemon";

        [STAThread]
        static void Main(string[] args)
        {
            bool isToggle = false;
            bool isDaemon = false;
            foreach (var a in args)
            {
                if (a.Equals("--toggle", StringComparison.OrdinalIgnoreCase)) isToggle = true;
                if (a.Equals("--daemon", StringComparison.OrdinalIgnoreCase)) isDaemon = true;
            }

            if (isToggle)
            {
                EventWaitHandle ev;
                if (EventWaitHandle.TryOpenExisting(ToggleEventName, out ev))
                {
                    ev.Set();
                    return;
                }
            }

            bool createdNew;
            using (var mutex = new Mutex(true, MutexName, out createdNew))
            {
                if (!createdNew)
                {
                    EventWaitHandle ev;
                    if (EventWaitHandle.TryOpenExisting(ToggleEventName, out ev)) ev.Set();
                    return;
                }

                Win32.SetProcessDPIAware();
                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);

                var form = new ExposeForm(isDaemon || !isToggle);
                var toggleEv = new EventWaitHandle(false, EventResetMode.AutoReset, ToggleEventName);
                var pollThread = new Thread(() =>
                {
                    while (true)
                    {
                        toggleEv.WaitOne();
                        try
                        {
                            if (!form.IsDisposed)
                                form.BeginInvoke((Action)(() => form.ToggleOverlay()));
                        }
                        catch { break; }
                    }
                }) { IsBackground = true };
                pollThread.Start();

                if (isDaemon)
                {
                    // Start hidden in background watching Start Menu + toggle event
                    form.CreateControl();
                    Application.Run();
                }
                else
                {
                    form.ShowOverlay(false);
                    Application.Run(form);
                }
            }
        }
    }
}
