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

namespace OmarchyTopBar
{
    static class Win32
    {
        [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
        [DllImport("shell32.dll")] public static extern uint SHAppBarMessage(uint dwMessage, ref APPBARDATA pData);
        [DllImport("kernel32.dll", SetLastError = true)]
        public static extern bool GlobalMemoryStatusEx([In, Out] MEMORYSTATUSEX lpBuffer);
        [DllImport("kernel32.dll")] public static extern bool SetProcessWorkingSetSize(IntPtr hProcess, IntPtr minSize, IntPtr maxSize);
        public static void TrimMemory() { try { SetProcessWorkingSetSize(Process.GetCurrentProcess().Handle, new IntPtr(-1), new IntPtr(-1)); } catch { } }

        public const uint ABM_NEW = 0;
        public const uint ABM_REMOVE = 1;
        public const uint ABM_QUERYPOS = 2;
        public const uint ABM_SETPOS = 3;
        public const uint ABE_TOP = 1;
        public const int GWL_EXSTYLE = -20;
        public const int WS_EX_TOOLWINDOW = 0x00000080;
        public const int WS_EX_NOACTIVATE = 0x08000000;

        [StructLayout(LayoutKind.Sequential)]
        public struct RECT { public int left, top, right, bottom; }

        [StructLayout(LayoutKind.Sequential)]
        public struct APPBARDATA
        {
            public uint cbSize;
            public IntPtr hWnd;
            public uint uCallbackMessage;
            public uint uEdge;
            public RECT rc;
            public IntPtr lParam;
        }

        [StructLayout(LayoutKind.Sequential)]
        public class MEMORYSTATUSEX
        {
            public uint dwLength = (uint)Marshal.SizeOf(typeof(MEMORYSTATUSEX));
            public uint dwMemoryLoad;
            public ulong ullTotalPhys;
            public ulong ullAvailPhys;
            public ulong ullTotalPageFile;
            public ulong ullAvailPageFile;
            public ulong ullTotalVirtual;
            public ulong ullAvailVirtual;
            public ulong ullAvailExtendedVirtual;
        }
    }

    class WorkspaceInfo
    {
        public string Name = "";
        public bool HasFocus;
        public bool IsDisplayed;
        public Rectangle HitRect;
    }

    class TopBarForm : Form
    {
        private readonly Color Bg = Color.FromArgb(26, 27, 38);
        private readonly Color Fg = Color.FromArgb(192, 202, 245);
        private readonly Color TitleFg = Color.FromArgb(169, 177, 214);
        private readonly Color Muted = Color.FromArgb(86, 95, 137);
        private readonly Color Accent = Color.FromArgb(122, 162, 247);
        private readonly Color Cyan = Color.FromArgb(125, 207, 255);
        private readonly Color Critical = Color.FromArgb(247, 118, 142);

        private readonly double DpiScale = 1.0;
        private readonly int BarHeight;
        private readonly Font BarFont;
        private readonly Font IconFont;
        private readonly string GlazeCli = @"C:\Program Files\glzr.io\GlazeWM\cli\glazewm.exe";
        private readonly string ConfigDir = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.UserProfile),
            ".config", "omarchy-setup");

        private readonly object StateLock = new object();
        private List<WorkspaceInfo> Workspaces = new List<WorkspaceInfo>();
        private string FocusedTitle = "";
        private bool FocusLocked = false;
        private int CpuPct = 0;
        private double MemUsedG = 0;
        private double MemTotalG = 0;
        private int BatPct = 100;
        private bool BatCharging = true;
        private bool OpenDisplayRunning = false;
        private string ClockText = "";

        private Rectangle RectMenu;
        private Rectangle RectApps;
        private Rectangle RectOpenDisplay;
        private Rectangle RectFocus;
        private Rectangle RectCtrl;
        private ScratchpadForm Scratchpad;
        private System.Windows.Forms.Timer ScratchHoverTimer;
        private string HoverId = "";
        private bool AppBarRegistered = false;
        private readonly uint CallbackMsg = 0x0400 + 42;
        private readonly System.Windows.Forms.Timer UiTimer;
        private readonly Thread PollThread;
        private volatile bool Running = true;
        private PerformanceCounter CpuCounter;

        private int Px(double v) { return (int)Math.Round(v * DpiScale); }

        protected override CreateParams CreateParams
        {
            get
            {
                var cp = base.CreateParams;
                cp.ExStyle |= Win32.WS_EX_TOOLWINDOW | Win32.WS_EX_NOACTIVATE;
                return cp;
            }
        }

        public TopBarForm()
        {
            using (var bmp = new Bitmap(1, 1))
            using (var g = Graphics.FromImage(bmp))
            {
                DpiScale = Math.Max(1.0, g.DpiX / 96.0);
            }

            BarHeight = Px(24);
            BarFont = new Font("Consolas", 9.0f, FontStyle.Regular);
            IconFont = new Font("Segoe UI Symbol", 9.5f, FontStyle.Regular);

            Text = "TopBar";
            FormBorderStyle = FormBorderStyle.None;
            StartPosition = FormStartPosition.Manual;
            ShowInTaskbar = false;
            TopMost = false;
            BackColor = Bg;
            ForeColor = Fg;
            DoubleBuffered = true;
            SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint, true);

            var bounds = Screen.PrimaryScreen.Bounds;
            Bounds = new Rectangle(bounds.X, bounds.Y, bounds.Width, BarHeight);

            try
            {
                CpuCounter = new PerformanceCounter("Processor", "% Processor Time", "_Total", true);
                CpuCounter.NextValue();
            }
            catch { }

            ClockText = DateTime.Now.ToString("ddd HH:mm:ss");
            UpdateSystemStats();

            UiTimer = new System.Windows.Forms.Timer { Interval = 1000 };
            UiTimer.Tick += (s, e) =>
            {
                ClockText = DateTime.Now.ToString("ddd HH:mm:ss");
                UpdateSystemStats();
                Invalidate();
            };
            UiTimer.Start();

            PollThread = new Thread(PollGlazeLoop) { IsBackground = true };
            PollThread.Start();

            MouseMove += OnMouseMove;
            MouseLeave += (s, e) => { if (HoverId != "") { HoverId = ""; Invalidate(); } };
            MouseDown += OnMouseDown;
            FormClosing += (s, e) =>
            {
                Running = false;
                UiTimer.Stop();
                UnregisterAppBar();
                if (CpuCounter != null) CpuCounter.Dispose();
            };
            Load += (s, e) => RegisterAppBar();
            Scratchpad = new ScratchpadForm(Bg, Fg, Muted, Accent, Cyan, ConfigDir, DpiScale);
            ScratchHoverTimer = new System.Windows.Forms.Timer { Interval = 250 };
            ScratchHoverTimer.Tick += (s, e) =>
            {
                if (Scratchpad == null || !Scratchpad.Visible) { ScratchHoverTimer.Stop(); return; }
                Point cur = Cursor.Position;
                Point local = PointToClient(cur);
                if (!RectApps.Contains(local) && !Scratchpad.Bounds.Contains(cur) && !Scratchpad.ContainsFocus)
                {
                    Scratchpad.Hide();
                    ScratchHoverTimer.Stop();
                }
            };
        }

        private void RegisterAppBar()
        {
            if (AppBarRegistered) return;
            var abd = new Win32.APPBARDATA();
            abd.cbSize = (uint)Marshal.SizeOf(typeof(Win32.APPBARDATA));
            abd.hWnd = Handle;
            abd.uCallbackMessage = CallbackMsg;
            Win32.SHAppBarMessage(Win32.ABM_NEW, ref abd);
            AppBarRegistered = true;
            SetAppBarPosition();
        }

        private void SetAppBarPosition()
        {
            var bounds = Screen.PrimaryScreen.Bounds;
            var abd = new Win32.APPBARDATA();
            abd.cbSize = (uint)Marshal.SizeOf(typeof(Win32.APPBARDATA));
            abd.hWnd = Handle;
            abd.uEdge = Win32.ABE_TOP;
            abd.rc = new Win32.RECT
            {
                left = bounds.Left,
                top = bounds.Top,
                right = bounds.Right,
                bottom = bounds.Top + BarHeight
            };
            Win32.SHAppBarMessage(Win32.ABM_QUERYPOS, ref abd);
            abd.rc.bottom = abd.rc.top + BarHeight;
            Win32.SHAppBarMessage(Win32.ABM_SETPOS, ref abd);
            Bounds = new Rectangle(abd.rc.left, abd.rc.top, abd.rc.right - abd.rc.left, BarHeight);
            RunGlazeCommand("command wm-redraw");
            Win32.TrimMemory();
        }

        private void UnregisterAppBar()
        {
            if (!AppBarRegistered) return;
            var abd = new Win32.APPBARDATA();
            abd.cbSize = (uint)Marshal.SizeOf(typeof(Win32.APPBARDATA));
            abd.hWnd = Handle;
            Win32.SHAppBarMessage(Win32.ABM_REMOVE, ref abd);
            AppBarRegistered = false;
        }

        private void UpdateSystemStats()
        {
            try { if (CpuCounter != null) CpuPct = (int)Math.Round(CpuCounter.NextValue()); } catch { }
            try
            {
                var mem = new Win32.MEMORYSTATUSEX();
                if (Win32.GlobalMemoryStatusEx(mem))
                {
                    MemTotalG = mem.ullTotalPhys / 1e9;
                    MemUsedG = (mem.ullTotalPhys - mem.ullAvailPhys) / 1e9;
                }
            }
            catch { }
            try
            {
                var ps = SystemInformation.PowerStatus;
                BatPct = (int)Math.Round(ps.BatteryLifePercent * 100);
                BatCharging = (ps.PowerLineStatus == PowerLineStatus.Online) ||
                              ((ps.BatteryChargeStatus & BatteryChargeStatus.Charging) != 0);
            }
            catch { }
            try
            {
                OpenDisplayRunning = Process.GetProcessesByName("od-sender").Length > 0;
            }
            catch { OpenDisplayRunning = false; }
        }

        private string RunGlazeQuery(string args)
        {
            if (!File.Exists(GlazeCli)) return "";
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
                using (var p = Process.Start(psi))
                {
                    string output = p.StandardOutput.ReadToEnd();
                    p.WaitForExit(1200);
                    return output;
                }
            }
            catch { return ""; }
        }

        private void RunGlazeCommand(string args)
        {
            if (!File.Exists(GlazeCli)) return;
            try
            {
                var psi = new ProcessStartInfo
                {
                    FileName = GlazeCli,
                    Arguments = args,
                    UseShellExecute = false,
                    CreateNoWindow = true
                };
                using (Process.Start(psi)) { }
            }
            catch { }
        }

        private void SignalEvent(string name)
        {
            try
            {
                EventWaitHandle ev;
                if (EventWaitHandle.TryOpenExisting(name, out ev))
                {
                    ev.Set();
                    ev.Dispose();
                    return;
                }
            }
            catch { }
        }

        private void LaunchExe(string file, string args)
        {
            try
            {
                if (!File.Exists(file)) return;
                var psi = new ProcessStartInfo
                {
                    FileName = file,
                    Arguments = args,
                    UseShellExecute = false,
                    CreateNoWindow = true
                };
                using (Process.Start(psi)) { }
            }
            catch { }
        }

        private void PollGlazeLoop()
        {
            string lastSig = "";
            while (Running)
            {
                try
                {
                    string wsJson = RunGlazeQuery("query workspaces");
                    if (!string.IsNullOrEmpty(wsJson))
                    {
                        var list = new List<WorkspaceInfo>();
                        string title = "";
                        foreach (Match wm in Regex.Matches(wsJson, "\"type\":\"workspace\".*?\"name\":\"([^\"]+)\".*?\"hasFocus\":(true|false),\"isDisplayed\":(true|false)"))
                        {
                            string name = wm.Groups[1].Value;
                            if (name.Equals("scratch", StringComparison.OrdinalIgnoreCase)) continue;
                            list.Add(new WorkspaceInfo
                            {
                                Name = name,
                                HasFocus = wm.Groups[2].Value == "true",
                                IsDisplayed = wm.Groups[3].Value == "true"
                            });
                        }
                        var fm = Regex.Match(wsJson, "\"hasFocus\":true,\"tilingSize\":[^}]*?\"title\":\"((?:\\\\.|[^\"])*)\"");
                        if (!fm.Success)
                            fm = Regex.Match(wsJson, "\"hasFocus\":true[^\n]*?\"title\":\"((?:\\\\.|[^\"])*)\"");
                        if (fm.Success)
                        {
                            try { title = Regex.Unescape(fm.Groups[1].Value); } catch { title = fm.Groups[1].Value; }
                            if (title.Length > 48) title = title.Substring(0, 48);
                        }

                        string modeJson = RunGlazeQuery("query binding-modes");
                        bool locked = modeJson.Contains("\"name\":\"focus-lock\"");

                        string sig = title + "|" + locked + "|";
                        foreach (var w in list) sig += w.Name + (w.HasFocus ? "*" : w.IsDisplayed ? "+" : "") + ",";
                        if (sig != lastSig)
                        {
                            lastSig = sig;
                            lock (StateLock)
                            {
                                Workspaces = list;
                                FocusedTitle = title;
                                FocusLocked = locked;
                            }
                            if (!IsDisposed && IsHandleCreated)
                                BeginInvoke((Action)(() => Invalidate()));
                        }
                    }
                }
                catch { }
                Thread.Sleep(500);
            }
        }

        private string HitTest(Point pt)
        {
            if (RectMenu.Contains(pt)) return "menu";
            if (RectApps.Contains(pt)) return "apps";
            if (RectOpenDisplay.Contains(pt)) return "od";
            if (RectFocus.Contains(pt)) return "focus";
            if (RectCtrl.Contains(pt)) return "ctrl";
            lock (StateLock)
            {
                foreach (var w in Workspaces)
                    if (w.HitRect.Contains(pt)) return "ws:" + w.Name;
            }
            return "";
        }

        private void OnMouseMove(object sender, MouseEventArgs e)
        {
            string id = HitTest(e.Location);
            if (id != HoverId)
            {
                HoverId = id;
                Cursor = id.Length > 0 ? Cursors.Hand : Cursors.Default;
                if (id == "apps" && Scratchpad != null)
                {
                    int x = Left + RectApps.Left + (RectApps.Width - Scratchpad.Width) / 2;
                    int y = Bottom;
                    Scratchpad.Location = new Point(Math.Max(0, x), y);
                    if (!Scratchpad.Visible) Scratchpad.Show(this);
                    if (!ScratchHoverTimer.Enabled) ScratchHoverTimer.Start();
                }
                Invalidate();
            }
        }

        private void OnMouseDown(object sender, MouseEventArgs e)
        {
            if (e.Button != MouseButtons.Left && e.Button != MouseButtons.Right) return;
            string id = HitTest(e.Location);
            if (id == "od")
            {
                string odDir = Path.Combine(ConfigDir, "opendisplay", "od-sender-x86_64-pc-windows-msvc");
                if (e.Button == MouseButtons.Right)
                {
                    LaunchExe(Path.Combine(odDir, "OpenDisplay.exe"), "");
                    return;
                }
                try
                {
                    var procs = Process.GetProcessesByName("od-sender");
                    if (procs.Length > 0)
                    {
                        foreach (var p in procs) { try { p.Kill(); } catch { } }
                        OpenDisplayRunning = false;
                    }
                    else
                    {
                        LaunchExe(Path.Combine(odDir, "od-sender.exe"), "");
                        OpenDisplayRunning = true;
                    }
                    Invalidate();
                }
                catch { }
                return;
            }
            if (e.Button != MouseButtons.Left) return;
            if (id == "menu" || id == "ctrl")
            {
                string exe = Path.Combine(ConfigDir, "control.exe");
                LaunchExe(exe, "--toggle");
            }
            else if (id == "apps")
            {
                string exe = Path.Combine(ConfigDir, "expose.exe");
                LaunchExe(exe, "--toggle");
            }
            else if (id == "focus")
            {
                bool locked;
                lock (StateLock) locked = FocusLocked;
                string exe = Path.Combine(ConfigDir, "focus-lock.exe");
                LaunchExe(exe, locked ? "stop" : "prompt");
            }
            else if (id.StartsWith("ws:"))
            {
                string name = id.Substring(3);
                RunGlazeCommand("command focus --workspace " + name);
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

        private Color DimColor(Color c, double factor)
        {
            return Color.FromArgb(
                (int)Math.Round(Bg.R + (c.R - Bg.R) * factor),
                (int)Math.Round(Bg.G + (c.G - Bg.G) * factor),
                (int)Math.Round(Bg.B + (c.B - Bg.B) * factor));
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            g.TextRenderingHint = System.Drawing.Text.TextRenderingHint.ClearTypeGridFit;
            g.Clear(Bg);

            int h = ClientSize.Height;
            int w = ClientSize.Width;
            int padX = Px(8);

            // Left: Menu icon
            string menuTxt = "\u2630";
            Size menuSz = TextRenderer.MeasureText(g, menuTxt, IconFont);
            RectMenu = new Rectangle(padX, 0, menuSz.Width + Px(4), h);
            TextRenderer.DrawText(g, menuTxt, IconFont, RectMenu, HoverId == "menu" ? Cyan : Accent,
                TextFormatFlags.VerticalCenter | TextFormatFlags.HorizontalCenter);
            int lx = RectMenu.Right + Px(6);

            // Left: Workspaces
            List<WorkspaceInfo> wsCopy;
            string titleCopy;
            bool lockedCopy;
            lock (StateLock)
            {
                wsCopy = new List<WorkspaceInfo>(Workspaces);
                titleCopy = FocusedTitle;
                lockedCopy = FocusLocked;
            }

            foreach (var ws in wsCopy)
            {
                Size wsSz = TextRenderer.MeasureText(g, ws.Name, BarFont);
                var r = new Rectangle(lx, 0, wsSz.Width + Px(4), h);
                ws.HitRect = r;
                Color wsCol = GetWorkspaceColor(ws.Name);
                Color c = ws.HasFocus ? wsCol
                    : ws.IsDisplayed ? DimColor(wsCol, 0.85)
                    : (HoverId == "ws:" + ws.Name ? wsCol : DimColor(wsCol, 0.5));
                TextRenderer.DrawText(g, ws.Name, BarFont, r, c,
                    TextFormatFlags.VerticalCenter | TextFormatFlags.HorizontalCenter);
                if (ws.HasFocus)
                {
                    using (var pen = new Pen(wsCol, Px(2)))
                        g.DrawLine(pen, r.Left + Px(2), h - Px(1), r.Right - Px(2), h - Px(1));
                }
                lx = r.Right + Px(2);
            }

            // Center: Apps button
            string appsTxt = "Apps";
            Size appsSz = TextRenderer.MeasureText(g, appsTxt, BarFont);
            RectApps = new Rectangle((w - appsSz.Width) / 2 - Px(10), 0, appsSz.Width + Px(20), h);
            TextRenderer.DrawText(g, appsTxt, BarFont, RectApps, HoverId == "apps" ? Accent : Muted,
                TextFormatFlags.VerticalCenter | TextFormatFlags.HorizontalCenter);

            // Left: Active window title (clamped before Apps)
            if (!string.IsNullOrEmpty(titleCopy))
            {
                int maxW = Math.Max(0, RectApps.Left - lx - Px(16));
                if (maxW > Px(40))
                {
                    var tr = new Rectangle(lx + Px(8), 0, maxW, h);
                    TextRenderer.DrawText(g, titleCopy, BarFont, tr, TitleFg,
                        TextFormatFlags.VerticalCenter | TextFormatFlags.Left | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix);
                }
            }

            // Right side (drawn right-to-left)
            int rx = w - padX;
            int gap = Px(8);

            // Gear (control panel)
            string ctrlTxt = "\u2699";
            Size ctrlSz = TextRenderer.MeasureText(g, ctrlTxt, IconFont);
            RectCtrl = new Rectangle(rx - ctrlSz.Width - Px(2), 0, ctrlSz.Width + Px(4), h);
            TextRenderer.DrawText(g, ctrlTxt, IconFont, RectCtrl, HoverId == "ctrl" ? Cyan : Accent,
                TextFormatFlags.VerticalCenter | TextFormatFlags.HorizontalCenter);
            rx = RectCtrl.Left - gap;

            // OpenDisplay button (left-click toggles headless od-sender, right-click opens GUI)
            string odTxt = "OD";
            Size odSz = TextRenderer.MeasureText(g, odTxt, BarFont);
            RectOpenDisplay = new Rectangle(rx - odSz.Width - Px(2), 0, odSz.Width + Px(4), h);
            Color odColor = OpenDisplayRunning ? Color.FromArgb(158, 206, 106) : (HoverId == "od" ? Cyan : Muted);
            TextRenderer.DrawText(g, odTxt, BarFont, RectOpenDisplay, odColor,
                TextFormatFlags.VerticalCenter | TextFormatFlags.HorizontalCenter);
            rx = RectOpenDisplay.Left - gap;

            // Lock icon (focus lock)
            string lockTxt = lockedCopy ? "\uD83D\uDD12" : "\uD83D\uDD13";
            Size lockSz = TextRenderer.MeasureText(g, lockTxt, IconFont);
            RectFocus = new Rectangle(rx - lockSz.Width - Px(2), 0, lockSz.Width + Px(4), h);
            TextRenderer.DrawText(g, lockTxt, IconFont, RectFocus, lockedCopy ? Accent : (HoverId == "focus" ? Fg : Cyan),
                TextFormatFlags.VerticalCenter | TextFormatFlags.HorizontalCenter);
            rx = RectFocus.Left - gap;

            // Battery
            string batTxt = BatPct + "%";
            Size batSz = TextRenderer.MeasureText(g, batTxt, BarFont);
            var batR = new Rectangle(rx - batSz.Width, 0, batSz.Width, h);
            Color batC = (BatPct <= 15 && !BatCharging) ? Critical : Fg;
            TextRenderer.DrawText(g, batTxt, BarFont, batR, batC, TextFormatFlags.VerticalCenter | TextFormatFlags.Right);
            rx = batR.Left - gap;

            // Memory
            string memTxt = string.Format("{0:0.0}/{1:0.0}G", MemUsedG, MemTotalG);
            Size memSz = TextRenderer.MeasureText(g, memTxt, BarFont);
            var memR = new Rectangle(rx - memSz.Width, 0, memSz.Width, h);
            TextRenderer.DrawText(g, memTxt, BarFont, memR, Fg, TextFormatFlags.VerticalCenter | TextFormatFlags.Right);
            rx = memR.Left - gap;

            // CPU
            string cpuTxt = "CPU " + CpuPct + "%";
            Size cpuSz = TextRenderer.MeasureText(g, cpuTxt, BarFont);
            var cpuR = new Rectangle(rx - cpuSz.Width, 0, cpuSz.Width, h);
            TextRenderer.DrawText(g, cpuTxt, BarFont, cpuR, Fg, TextFormatFlags.VerticalCenter | TextFormatFlags.Right);
            rx = cpuR.Left - gap;

            // Clock
            Size clkSz = TextRenderer.MeasureText(g, ClockText, BarFont);
            var clkR = new Rectangle(rx - clkSz.Width, 0, clkSz.Width, h);
            TextRenderer.DrawText(g, ClockText, BarFont, clkR, Cyan, TextFormatFlags.VerticalCenter | TextFormatFlags.Right);
        }
    }

    class ScratchpadForm : Form
    {
        private readonly TextBox NoteBox;
        private readonly ListBox FileList;
        private readonly string SavePath;
        private readonly Color Bg;
        private readonly Color Card = Color.FromArgb(36, 40, 59);
        private readonly Color Fg;
        private readonly Color Muted;
        private readonly Color Accent;
        private readonly double DpiScale;

        private int Px(double v) { return (int)Math.Round(v * DpiScale); }

        public ScratchpadForm(Color bg, Color fg, Color muted, Color accent, Color cyan, string configDir, double dpiScale)
        {
            Bg = bg; Fg = fg; Muted = muted; Accent = accent; DpiScale = dpiScale;
            SavePath = Path.Combine(configDir, "scratchpad.txt");

            FormBorderStyle = FormBorderStyle.None;
            ShowInTaskbar = false;
            TopMost = true;
            StartPosition = FormStartPosition.Manual;
            BackColor = Bg;
            ForeColor = Fg;
            Size = new Size(Px(340), Px(270));
            AllowDrop = true;

            var header = new Label
            {
                Text = "SCRATCHPAD",
                Font = new Font("Consolas", 8.5f, FontStyle.Bold),
                ForeColor = Accent,
                BackColor = Bg,
                Location = new Point(Px(10), Px(7)),
                AutoSize = true
            };
            Controls.Add(header);

            var clearBtn = new Label
            {
                Text = "clear",
                Font = new Font("Consolas", 8.0f),
                ForeColor = Muted,
                BackColor = Bg,
                Cursor = Cursors.Hand,
                Location = new Point(Width - Px(62), Px(7)),
                AutoSize = true
            };
            clearBtn.MouseEnter += (s, e) => clearBtn.ForeColor = cyan;
            clearBtn.MouseLeave += (s, e) => clearBtn.ForeColor = Muted;
            clearBtn.Click += (s, e) =>
            {
                NoteBox.Clear();
                FileList.Items.Clear();
                try { if (File.Exists(SavePath)) File.Delete(SavePath); } catch { }
            };
            Controls.Add(clearBtn);

            var closeBtn = new Label
            {
                Text = "x",
                Font = new Font("Consolas", 8.5f, FontStyle.Bold),
                ForeColor = Muted,
                BackColor = Bg,
                Cursor = Cursors.Hand,
                Location = new Point(Width - Px(20), Px(6)),
                AutoSize = true
            };
            closeBtn.MouseEnter += (s, e) => closeBtn.ForeColor = fg;
            closeBtn.MouseLeave += (s, e) => closeBtn.ForeColor = Muted;
            closeBtn.Click += (s, e) => Hide();
            Controls.Add(closeBtn);

            NoteBox = new TextBox
            {
                Multiline = true,
                ScrollBars = ScrollBars.Vertical,
                Font = new Font("Consolas", 9.0f),
                BackColor = Card,
                ForeColor = Fg,
                BorderStyle = BorderStyle.FixedSingle,
                Location = new Point(Px(10), Px(28)),
                Size = new Size(Width - Px(20), Px(135)),
                AllowDrop = true
            };
            if (File.Exists(SavePath))
            {
                try { NoteBox.Text = File.ReadAllText(SavePath, Encoding.UTF8); } catch { }
            }
            NoteBox.TextChanged += (s, e) =>
            {
                try { File.WriteAllText(SavePath, NoteBox.Text, Encoding.UTF8); } catch { }
            };
            Controls.Add(NoteBox);

            var filesLabel = new Label
            {
                Text = "drop files here (double-click to open)",
                Font = new Font("Consolas", 7.8f),
                ForeColor = Muted,
                BackColor = Bg,
                Location = new Point(Px(10), Px(170)),
                AutoSize = true
            };
            Controls.Add(filesLabel);

            FileList = new ListBox
            {
                Font = new Font("Consolas", 8.5f),
                BackColor = Card,
                ForeColor = Fg,
                BorderStyle = BorderStyle.FixedSingle,
                Location = new Point(Px(10), Px(188)),
                Size = new Size(Width - Px(20), Px(72)),
                AllowDrop = true
            };
            FileList.DoubleClick += (s, e) =>
            {
                var path = FileList.SelectedItem as string;
                if (!string.IsNullOrEmpty(path) && (File.Exists(path) || Directory.Exists(path)))
                {
                    try { Process.Start(path); } catch { }
                }
            };
            Controls.Add(FileList);

            DragEventHandler onDragEnter = (s, e) =>
            {
                if (e.Data.GetDataPresent(DataFormats.FileDrop)) e.Effect = DragDropEffects.Copy;
            };
            DragEventHandler onDragDrop = (s, e) =>
            {
                var files = e.Data.GetData(DataFormats.FileDrop) as string[];
                if (files == null) return;
                foreach (var f in files)
                {
                    if (!FileList.Items.Contains(f)) FileList.Items.Add(f);
                }
            };
            DragEnter += onDragEnter; DragDrop += onDragDrop;
            NoteBox.DragEnter += onDragEnter; NoteBox.DragDrop += onDragDrop;
            FileList.DragEnter += onDragEnter; FileList.DragDrop += onDragDrop;

            Paint += (s, e) =>
            {
                using (var pen = new Pen(Accent, 1))
                    e.Graphics.DrawRectangle(pen, 0, 0, Width - 1, Height - 1);
            };
        }
    }

    static class Program
    {
        [STAThread]
        static void Main()
        {
            bool createdNew;
            using (var mutex = new Mutex(true, "Global\\OmarchyTopBar", out createdNew))
            {
                if (!createdNew) return;
                Win32.SetProcessDPIAware();
                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);
                Application.Run(new TopBarForm());
            }
        }
    }
}
