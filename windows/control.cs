using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Management;
using System.Runtime.InteropServices;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;

namespace T480sControl
{
    static class Win32
    {
        [StructLayout(LayoutKind.Sequential)]
        public struct POINT { public int X; public int Y; }

        [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
        [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT lpPoint);
        [DllImport("user32.dll")] public static extern bool LockWorkStation();
        [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr hIcon);
        [DllImport("kernel32.dll")] public static extern bool SetProcessWorkingSetSize(IntPtr hProcess, IntPtr minSize, IntPtr maxSize);
        public static void TrimMemory() { try { SetProcessWorkingSetSize(Process.GetCurrentProcess().Handle, new IntPtr(-1), new IntPtr(-1)); } catch { } }
    }

    class MenuItemDef
    {
        public string Key;
        public string Label;
        public string Hint;
        public string Sub;
        public Action Run;

        public MenuItemDef(string key, string label, string hint, string sub = null, Action run = null)
        {
            Key = key;
            Label = label;
            Hint = hint;
            Sub = sub;
            Run = run;
        }
    }

    class MenuPage
    {
        public string Title;
        public List<MenuItemDef> Items;
        public MenuPage(string title, List<MenuItemDef> items)
        {
            Title = title;
            Items = items;
        }
    }

    class MenuRow : Control
    {
        public MenuItemDef Item;
        public bool Selected;
        public Color CardColor;
        public Color HoverColor;
        public Color FgColor;
        public Color MutedColor;
        public Color KeyColor;
        public Font RowFont;
        public Font HintFont;
        public Func<double, int> Px;

        public MenuRow()
        {
            SetStyle(ControlStyles.AllPaintingInWmPaint |
                     ControlStyles.OptimizedDoubleBuffer |
                     ControlStyles.UserPaint |
                     ControlStyles.ResizeRedraw, true);
            Cursor = Cursors.Hand;
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            g.Clear(Selected ? HoverColor : CardColor);

            int padL = Px(12);
            int keyW = Px(20);
            int padR = Px(12);
            var flags = TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.NoPrefix;

            TextRenderer.DrawText(
                g,
                Item.Key,
                RowFont,
                new Rectangle(padL, 0, keyW, Height),
                KeyColor,
                flags | TextFormatFlags.Left);

            int hintW = Px(78);
            int labelX = padL + keyW + Px(6);
            int labelW = Math.Max(40, Width - labelX - hintW - padR);

            TextRenderer.DrawText(
                g,
                Item.Label,
                RowFont,
                new Rectangle(labelX, 0, labelW, Height),
                FgColor,
                flags | TextFormatFlags.Left | TextFormatFlags.EndEllipsis);

            TextRenderer.DrawText(
                g,
                Item.Hint,
                HintFont,
                new Rectangle(Width - hintW - padR, 0, hintW, Height),
                MutedColor,
                flags | TextFormatFlags.Right);
        }
    }

    class ControlForm : Form
    {
        private readonly Color BgColor = Color.FromArgb(26, 27, 38);
        private readonly Color CardColor = Color.FromArgb(36, 40, 59);
        private readonly Color HoverColor = Color.FromArgb(52, 59, 88);
        private readonly Color BorderColor = Color.FromArgb(65, 72, 104);
        private readonly Color FgColor = Color.FromArgb(192, 202, 245);
        private readonly Color MutedColor = Color.FromArgb(86, 95, 137);
        private readonly Color AccentColor = Color.FromArgb(122, 162, 247);
        private readonly Color CyanColor = Color.FromArgb(125, 207, 255);

        private readonly Font FontHead = new Font("Segoe UI", 10f, FontStyle.Bold);
        private readonly Font FontRow = new Font("Segoe UI", 9.5f);
        private readonly Font FontSub = new Font("Segoe UI", 8f);

        private readonly double DpiScale = 1.0;
        private readonly string ConfigDir;
        private readonly Dictionary<string, MenuPage> Menus = new Dictionary<string, MenuPage>();
        private readonly Label Header;
        private readonly Panel ContainerPanel;
        private readonly Label Footer;
        private readonly List<MenuRow> Rows = new List<MenuRow>();
        private readonly NotifyIcon Tray;
        private readonly Icon TrayIcon;
        private readonly System.Windows.Forms.Timer HotbarTimer;
        private readonly ContextMenuStrip TrayMenu;

        private string CurrentMenu = "root";
        private int SelectedIndex = 0;

        // Top-center hotzone state (replaces hotbar.ps1 with zero extra process)
        private DateTime DwellStart = DateTime.MinValue;
        private DateTime LastHotbarTrigger = DateTime.MinValue;
        private const int HotbarDwellMs = 180;
        private const int HotbarCooldownMs = 1200;
        private const int HotbarTopPx = 8;

        public ControlForm(string configDir)
        {
            ConfigDir = configDir;
            using (var bmp = new Bitmap(1, 1))
            using (var g = Graphics.FromImage(bmp))
            {
                DpiScale = Math.Max(1.0, g.DpiX / 96.0);
            }

            SetStyle(ControlStyles.AllPaintingInWmPaint |
                     ControlStyles.OptimizedDoubleBuffer |
                     ControlStyles.UserPaint, true);

            Text = "T480s Control";
            FormBorderStyle = FormBorderStyle.None;
            TopMost = true;
            ShowInTaskbar = false;
            BackColor = BgColor;
            ForeColor = FgColor;
            KeyPreview = true;
            StartPosition = FormStartPosition.Manual;
            Size = new Size(Px(340), Px(340));

            Header = new Label
            {
                Font = FontHead,
                ForeColor = AccentColor,
                BackColor = BgColor,
                Location = new Point(Px(14), Px(10)),
                Size = new Size(Px(312), Px(22))
            };
            Controls.Add(Header);

            ContainerPanel = new Panel
            {
                Location = new Point(Px(10), Px(36)),
                Size = new Size(Px(320), Px(260)),
                BackColor = BgColor
            };
            Controls.Add(ContainerPanel);

            Footer = new Label
            {
                Font = FontSub,
                ForeColor = MutedColor,
                BackColor = BgColor,
                Size = new Size(Px(312), Px(18))
            };
            Controls.Add(Footer);

            BuildMenus();

            KeyDown += OnFormKeyDown;
            Deactivate += (s, e) => HidePopup();

            // Build crisp Tokyo Night tray icon in memory
            TrayIcon = CreateTrayIcon();
            TrayMenu = new ContextMenuStrip();
            var miOpen = TrayMenu.Items.Add("Open Control (Win+Shift+O)");
            miOpen.Click += (s, e) => ShowPopup();
            var miExit = TrayMenu.Items.Add("Quit T480s Control");
            miExit.Click += (s, e) => QuitApp();

            Tray = new NotifyIcon
            {
                Icon = TrayIcon,
                Text = "T480s Control (click or Win+Shift+O)",
                Visible = true,
                ContextMenuStrip = TrayMenu
            };
            Tray.Click += (s, e) =>
            {
                var me = e as MouseEventArgs;
                if (me != null && me.Button == MouseButtons.Left)
                    TogglePopup();
            };

            // Lightweight hotzone check replacing hotbar.ps1
            HotbarTimer = new System.Windows.Forms.Timer { Interval = 150 };
            HotbarTimer.Tick += OnHotbarTick;
            HotbarTimer.Start();

            RenderMenu("root");
        }

        private int Px(double val)
        {
            return (int)Math.Round(val * DpiScale);
        }

        private Icon CreateTrayIcon()
        {
            using (var bmp = new Bitmap(16, 16))
            using (var g = Graphics.FromImage(bmp))
            {
                g.SmoothingMode = SmoothingMode.AntiAlias;
                g.Clear(Color.Transparent);
                using (var brBg = new SolidBrush(BgColor))
                using (var penAcc = new Pen(AccentColor, 2f))
                using (var brCy = new SolidBrush(CyanColor))
                {
                    g.FillEllipse(brBg, 1, 1, 14, 14);
                    g.DrawEllipse(penAcc, 1, 1, 14, 14);
                    g.FillEllipse(brCy, 6, 6, 4, 4);
                }
                IntPtr hIcon = bmp.GetHicon();
                try
                {
                    using (var tmp = Icon.FromHandle(hIcon))
                        return (Icon)tmp.Clone();
                }
                finally
                {
                    Win32.DestroyIcon(hIcon);
                }
            }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            base.OnPaint(e);
            using (var pen = new Pen(BorderColor, 1f))
            {
                e.Graphics.DrawRectangle(pen, 0, 0, Width - 1, Height - 1);
            }
        }

        private void BuildMenus()
        {
            Menus["root"] = new MenuPage("T480s Control", new List<MenuItemDef>
            {
                new MenuItemDef("1", "Power profile",   ">",      "power"),
                new MenuItemDef("2", "Display",         ">",      "display"),
                new MenuItemDef("3", "Transparency",    "toggle", null, () => RunPsHidden("transparency.ps1", "toggle")),
                new MenuItemDef("4", "Fans (T480s)",    ">",      "fans"),
                new MenuItemDef("5", "Focus Lock",      "25m",    null, () => RunHidden(Path.Combine(ConfigDir, "focus-lock.exe"), "prompt")),
                new MenuItemDef("6", "All Apps",        "expose", null, () => TriggerExpose()),
                new MenuItemDef("8", "Taskbar/Vantage", ">",      "system"),
                new MenuItemDef("9", "Session",         ">",      "session")
            });

            Menus["power"] = new MenuPage("Power profile", new List<MenuItemDef>
            {
                new MenuItemDef("1", "Power Saver",      "quiet",   null, () => RunHidden("powercfg.exe", "/setactive SCHEME_MAX")),
                new MenuItemDef("2", "Balanced",         "default", null, () => RunHidden("powercfg.exe", "/setactive SCHEME_BALANCED")),
                new MenuItemDef("3", "High Performance", "max",     null, () => RunHidden("powercfg.exe", "/setactive SCHEME_MIN"))
            });

            Menus["display"] = new MenuPage("Display & brightness", new List<MenuItemDef>
            {
                new MenuItemDef("1", "Brightness +10%", "WMI",      null, () => SetBrightnessDelta(10)),
                new MenuItemDef("2", "Brightness -10%", "WMI",      null, () => SetBrightnessDelta(-10)),
                new MenuItemDef("3", "Night Light",     "settings", null, () => ShellOpen("ms-settings:nightlight")),
                new MenuItemDef("4", "Monitor panel",   "slider",   null, () => RunPsHidden("monitor-panel.ps1"))
            });

            Menus["fans"] = new MenuPage("Fans · ThinkPad T480s", new List<MenuItemDef>
            {
                new MenuItemDef("1", "Quiet",             "lvl 1", null, () => SetFanMode("quiet")),
                new MenuItemDef("2", "Smart / Auto",      "EC",    null, () => SetFanMode("auto")),
                new MenuItemDef("3", "Cool",              "lvl 4", null, () => SetFanMode("cool")),
                new MenuItemDef("4", "Max",               "lvl 7", null, () => SetFanMode("max")),
                new MenuItemDef("5", "Open TPFanControl", "app",   null, () => OpenTPFanControl()),
                new MenuItemDef("6", "ThrottleStop",      "CPU",   null, () => OpenThrottleStop())
            });

            Menus["system"] = new MenuPage("Taskbar & Vantage", new List<MenuItemDef>
            {
                new MenuItemDef("1", "Toggle Taskbar",  "Win+B", null, () => RunPsHidden("taskbar-toggle.ps1", "toggle")),
                new MenuItemDef("2", "Disable Vantage", "Admin", null, () => SetVantageServices("Manual", false)),
                new MenuItemDef("3", "Restore Vantage", "Admin", null, () => SetVantageServices("Automatic", true))
            });

            Menus["session"] = new MenuPage("Session", new List<MenuItemDef>
            {
                new MenuItemDef("1", "Lock",      "Win+L", null, () => Win32.LockWorkStation()),
                new MenuItemDef("2", "Suspend",   "sleep", null, () => Application.SetSuspendState(PowerState.Suspend, false, false)),
                new MenuItemDef("3", "Restart",   "now",   null, () => RunHidden("shutdown.exe", "/r /t 0 /f")),
                new MenuItemDef("4", "Power off", "now",   null, () => RunHidden("shutdown.exe", "/s /t 0 /f"))
            });
        }

        private void RenderMenu(string menuId)
        {
            CurrentMenu = menuId;
            SelectedIndex = 0;
            var page = Menus[menuId];
            Header.Text = page.Title;

            ContainerPanel.SuspendLayout();
            foreach (var old in Rows) old.Dispose();
            ContainerPanel.Controls.Clear();
            Rows.Clear();

            int y = 0;
            int rowH = Px(30);
            int stepY = Px(32);
            int rowW = Px(320);

            for (int i = 0; i < page.Items.Count; i++)
            {
                int idx = i;
                var item = page.Items[i];
                var row = new MenuRow
                {
                    Item = item,
                    Selected = (idx == 0),
                    CardColor = CardColor,
                    HoverColor = HoverColor,
                    FgColor = FgColor,
                    MutedColor = MutedColor,
                    KeyColor = AccentColor,
                    RowFont = FontRow,
                    HintFont = FontSub,
                    Px = Px,
                    Location = new Point(0, y),
                    Size = new Size(rowW, rowH)
                };
                row.MouseEnter += (s, e) =>
                {
                    if (SelectedIndex != idx)
                    {
                        SelectedIndex = idx;
                        UpdateHighlight();
                    }
                };
                row.Click += (s, e) => ExecuteItem(item);
                ContainerPanel.Controls.Add(row);
                Rows.Add(row);
                y += stepY;
            }

            ContainerPanel.Height = y;
            ContainerPanel.ResumeLayout();

            Footer.Text = menuId == "root"
                ? "1-9 pick · ↑↓ Enter · Esc hide"
                : "1-9 pick · ↑↓ Enter · Esc back";
            Footer.Location = new Point(Px(14), y + Px(42));
            Height = y + Px(68);
            Invalidate();
        }

        private void UpdateHighlight()
        {
            for (int i = 0; i < Rows.Count; i++)
            {
                bool shouldSel = (i == SelectedIndex);
                if (Rows[i].Selected != shouldSel)
                {
                    Rows[i].Selected = shouldSel;
                    Rows[i].Invalidate();
                }
            }
        }

        private void ExecuteItem(MenuItemDef item)
        {
            if (item.Sub != null)
            {
                RenderMenu(item.Sub);
            }
            else if (item.Run != null)
            {
                HidePopup();
                try { item.Run(); } catch { }
            }
        }

        public void ShowPopup()
        {
            RenderMenu("root");
            var wa = Screen.PrimaryScreen.WorkingArea;
            Location = new Point(wa.Right - Width - Px(8), wa.Top + Px(6));
            Show();
            Win32.SetForegroundWindow(Handle);
            Activate();
        }

        public void HidePopup()
        {
            Hide();
            CurrentMenu = "root";
            Win32.TrimMemory();
        }

        public void TogglePopup()
        {
            if (Visible) HidePopup();
            else ShowPopup();
        }

        public void QuitApp()
        {
            HotbarTimer.Stop();
            Tray.Visible = false;
            Application.Exit();
        }

        private void OnFormKeyDown(object sender, KeyEventArgs e)
        {
            var page = Menus[CurrentMenu];
            if (e.KeyCode == Keys.Escape)
            {
                e.SuppressKeyPress = true;
                if (CurrentMenu != "root") RenderMenu("root");
                else HidePopup();
                return;
            }
            if (e.KeyCode == Keys.Down)
            {
                e.SuppressKeyPress = true;
                SelectedIndex = (SelectedIndex + 1) % page.Items.Count;
                UpdateHighlight();
                return;
            }
            if (e.KeyCode == Keys.Up)
            {
                e.SuppressKeyPress = true;
                SelectedIndex = (SelectedIndex - 1 + page.Items.Count) % page.Items.Count;
                UpdateHighlight();
                return;
            }
            if (e.KeyCode == Keys.Enter)
            {
                e.SuppressKeyPress = true;
                ExecuteItem(page.Items[SelectedIndex]);
                return;
            }

            string digit = null;
            if (e.KeyCode >= Keys.D1 && e.KeyCode <= Keys.D9)
                digit = ((int)e.KeyCode - (int)Keys.D0).ToString();
            else if (e.KeyCode >= Keys.NumPad1 && e.KeyCode <= Keys.NumPad9)
                digit = ((int)e.KeyCode - (int)Keys.NumPad0).ToString();

            if (digit != null)
            {
                foreach (var item in page.Items)
                {
                    if (item.Key == digit)
                    {
                        e.SuppressKeyPress = true;
                        ExecuteItem(item);
                        break;
                    }
                }
            }
        }

        private PowerLineStatus LastPowerLine = PowerLineStatus.Unknown;
        private DateTime LastPowerCheck = DateTime.MinValue;

        private void CheckAutoPowerPlan()
        {
            var now = DateTime.UtcNow;
            if ((now - LastPowerCheck).TotalMilliseconds < 2500) return;
            LastPowerCheck = now;
            try
            {
                var status = SystemInformation.PowerStatus.PowerLineStatus;
                if (status != LastPowerLine && status != PowerLineStatus.Unknown)
                {
                    LastPowerLine = status;
                    string scheme = status == PowerLineStatus.Online ? "SCHEME_MIN" : "SCHEME_BALANCED";
                    RunHidden("powercfg.exe", "/setactive " + scheme);
                }
            }
            catch { }
        }

        private void OnHotbarTick(object sender, EventArgs e)
        {
            CheckAutoPowerPlan();
            Win32.POINT pt;
            if (!Win32.GetCursorPos(out pt)) return;
            var bounds = Screen.FromPoint(new Point(pt.X, pt.Y)).Bounds;
            int midMin = bounds.Left + (int)(bounds.Width * 0.35);
            int midMax = bounds.Left + (int)(bounds.Width * 0.65);
            bool inZone = pt.Y <= (bounds.Top + HotbarTopPx) && pt.X >= midMin && pt.X <= midMax;

            if (inZone)
            {
                var now = DateTime.UtcNow;
                if (DwellStart == DateTime.MinValue)
                {
                    DwellStart = now;
                }
                else if ((now - DwellStart).TotalMilliseconds >= HotbarDwellMs &&
                         (now - LastHotbarTrigger).TotalMilliseconds >= HotbarCooldownMs)
                {
                    LastHotbarTrigger = now;
                    DwellStart = DateTime.MinValue;
                    TriggerExpose();
                }
            }
            else
            {
                DwellStart = DateTime.MinValue;
            }
        }

        private void TriggerExpose()
        {
            EventWaitHandle ev;
            if (EventWaitHandle.TryOpenExisting("Global\\OmarchyExposeToggle", out ev))
            {
                using (ev) { ev.Set(); }
                return;
            }
            string exe = Path.Combine(ConfigDir, "expose.exe");
            if (File.Exists(exe))
            {
                RunHidden(exe, "--toggle");
            }
        }

        private static void RunHidden(string fileName, string args)
        {
            try
            {
                Process.Start(new ProcessStartInfo
                {
                    FileName = fileName,
                    Arguments = args,
                    UseShellExecute = false,
                    CreateNoWindow = true,
                    WindowStyle = ProcessWindowStyle.Hidden
                });
            }
            catch { }
        }

        private static void ShellOpen(string target, string verb = null, string args = null)
        {
            try
            {
                var psi = new ProcessStartInfo
                {
                    FileName = target,
                    UseShellExecute = true
                };
                if (!string.IsNullOrEmpty(verb)) psi.Verb = verb;
                if (!string.IsNullOrEmpty(args)) psi.Arguments = args;
                Process.Start(psi);
            }
            catch { }
        }

        private void RunPsHidden(string scriptName, string extraArgs = "")
        {
            string path = Path.Combine(ConfigDir, scriptName);
            if (!File.Exists(path)) return;
            string argLine = "-NoProfile -ExecutionPolicy Bypass -File \"" + path + "\"" +
                             (string.IsNullOrEmpty(extraArgs) ? "" : " " + extraArgs);
            RunHidden("powershell.exe", argLine);
        }

        private void RunPsConsole(string scriptName)
        {
            string path = Path.Combine(ConfigDir, scriptName);
            if (!File.Exists(path)) return;
            ShellOpen("wt.exe", null, "powershell.exe -NoProfile -ExecutionPolicy Bypass -File \"" + path + "\"");
        }

        private static void SetBrightnessDelta(int delta)
        {
            try
            {
                int current = -1;
                using (var s = new ManagementObjectSearcher("root\\WMI", "SELECT CurrentBrightness FROM WmiMonitorBrightness"))
                {
                    foreach (ManagementObject m in s.Get())
                    {
                        current = Convert.ToInt32(m["CurrentBrightness"]);
                        break;
                    }
                }
                if (current < 0) return;
                byte next = (byte)Math.Min(100, Math.Max(5, current + delta));
                using (var s = new ManagementObjectSearcher("root\\WMI", "SELECT * FROM WmiMonitorBrightnessMethods"))
                {
                    foreach (ManagementObject m in s.Get())
                    {
                        m.InvokeMethod("WmiSetBrightness", new object[] { (uint)1, next });
                        break;
                    }
                }
            }
            catch { }
        }

        private static string FindTPFanControl()
        {
            string userProfile = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
            string[] candidates = new[]
            {
                Path.Combine(userProfile, ".local\\bin\\TPFanControl.exe"),
                @"C:\Program Files (x86)\TPFanControl\TPFanControl.exe",
                @"C:\Program Files\TPFanCtrl2\TPFanControl.exe",
                @"C:\Tools\TPFanCtrl2\TPFanControl.exe"
            };
            foreach (var c in candidates)
            {
                if (File.Exists(c)) return c;
            }
            return null;
        }

        private static void SetFanMode(string mode)
        {
            string exe = FindTPFanControl();
            if (exe == null)
            {
                ShellOpen("https://github.com/Shuzhengz/TPFanCtrl2/releases");
                return;
            }
            string ini = Path.Combine(Path.GetDirectoryName(exe), "TPFanControl.ini");
            if (File.Exists(ini))
            {
                try
                {
                    string txt = File.ReadAllText(ini);
                    if (mode == "auto")
                    {
                        txt = Regex.Replace(txt, "(?m)^Active=\\d+", "Active=2");
                    }
                    else
                    {
                        string lvl = mode == "quiet" ? "1" : (mode == "cool" ? "4" : "7");
                        txt = Regex.Replace(txt, "(?m)^Active=\\d+", "Active=1");
                        txt = Regex.Replace(txt, "(?m)^ManFanSpeed=\\d+", "ManFanSpeed=" + lvl);
                    }
                    File.WriteAllText(ini, txt);
                }
                catch { }
            }
            ShellOpen(exe, "runas");
        }

        private static void OpenTPFanControl()
        {
            string exe = FindTPFanControl();
            if (exe != null) ShellOpen(exe, "runas");
            else ShellOpen("https://github.com/Shuzhengz/TPFanCtrl2/releases");
        }

        private void OpenThrottleStop()
        {
            string pathEnv = Environment.GetEnvironmentVariable("PATH") ?? "";
            foreach (var dir in pathEnv.Split(';'))
            {
                if (string.IsNullOrEmpty(dir)) continue;
                try
                {
                    string candidate = Path.Combine(dir.Trim(), "ThrottleStop.exe");
                    if (File.Exists(candidate))
                    {
                        ShellOpen(candidate, "runas");
                        return;
                    }
                }
                catch { }
            }
            RunPsConsole("wpkg.ps1");
        }

        private static void SetVantageServices(string startupType, bool startNow)
        {
            string op = startNow
                ? "Set-Service -Name $n -StartupType " + startupType + " -ErrorAction SilentlyContinue; Start-Service -Name $n -ErrorAction SilentlyContinue"
                : "Stop-Service -Name $n -Force -ErrorAction SilentlyContinue; Set-Service -Name $n -StartupType " + startupType + " -ErrorAction SilentlyContinue";
            string cmd = "foreach ($n in 'LenovoVantageService','ImControllerService') { if (Get-Service -Name $n -ErrorAction SilentlyContinue) { " + op + " } }";
            ShellOpen("powershell.exe", "runas", "-NoProfile -Command \"" + cmd + "\"");
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing)
            {
                HotbarTimer.Dispose();
                Tray.Visible = false;
                Tray.Dispose();
                TrayMenu.Dispose();
                TrayIcon.Dispose();
                FontHead.Dispose();
                FontRow.Dispose();
                FontSub.Dispose();
            }
            base.Dispose(disposing);
        }
    }

    static class Program
    {
        private const string MutexName = "Global\\OmarchyControlDaemon";
        private const string ToggleEventName = "Global\\OmarchyControlToggle";
        private const string StopEventName = "Global\\OmarchyControlStop";

        private static bool SignalEvent(string name)
        {
            EventWaitHandle ev;
            if (EventWaitHandle.TryOpenExisting(name, out ev))
            {
                using (ev) { ev.Set(); }
                return true;
            }
            return false;
        }

        [STAThread]
        static void Main(string[] args)
        {
            string configDir = Path.GetDirectoryName(Application.ExecutablePath);

            bool isToggle = false;
            bool isStop = false;
            bool isStatus = false;
            bool isRunHidden = false;
            int runHiddenIdx = -1;

            for (int i = 0; i < args.Length; i++)
            {
                string a = args[i];
                if (a.Equals("--toggle", StringComparison.OrdinalIgnoreCase)) isToggle = true;
                else if (a.Equals("--stop", StringComparison.OrdinalIgnoreCase)) isStop = true;
                else if (a.Equals("--status", StringComparison.OrdinalIgnoreCase)) isStatus = true;
                else if (a.Equals("--run-hidden", StringComparison.OrdinalIgnoreCase))
                {
                    isRunHidden = true;
                    runHiddenIdx = i + 1;
                    break;
                }
            }

            // GUI-subsystem zero-flash launcher for .ps1 scripts (e.g. focus-lock from Zebar)
            if (isRunHidden && runHiddenIdx < args.Length)
            {
                string scriptName = args[runHiddenIdx];
                string scriptPath = Path.IsPathRooted(scriptName)
                    ? scriptName
                    : Path.Combine(configDir, scriptName);
                if (!File.Exists(scriptPath)) return;
                string extra = "";
                for (int i = runHiddenIdx + 1; i < args.Length; i++)
                    extra += " \"" + args[i].Replace("\"", "\\\"") + "\"";
                try
                {
                    Process.Start(new ProcessStartInfo
                    {
                        FileName = "powershell.exe",
                        Arguments = "-NoProfile -ExecutionPolicy Bypass -File \"" + scriptPath + "\"" + extra,
                        UseShellExecute = false,
                        CreateNoWindow = true,
                        WindowStyle = ProcessWindowStyle.Hidden
                    });
                }
                catch { }
                return;
            }

            if (isStatus)
            {
                EventWaitHandle ev;
                bool running = EventWaitHandle.TryOpenExisting(ToggleEventName, out ev);
                if (running && ev != null) ev.Dispose();
                Environment.ExitCode = running ? 0 : 1;
                return;
            }

            if (isStop)
            {
                SignalEvent(StopEventName);
                return;
            }

            if (isToggle)
            {
                if (SignalEvent(ToggleEventName))
                    return;
            }

            bool createdNew;
            using (var mutex = new Mutex(true, MutexName, out createdNew))
            {
                if (!createdNew)
                {
                    SignalEvent(ToggleEventName);
                    return;
                }

                Win32.SetProcessDPIAware();
                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);

                using (var toggleEv = new EventWaitHandle(false, EventResetMode.AutoReset, ToggleEventName))
                using (var stopEv = new EventWaitHandle(false, EventResetMode.AutoReset, StopEventName))
                using (var form = new ControlForm(configDir))
                {
                    // Ensure handle is created so BeginInvoke works immediately
                    var unusedHandle = form.Handle;

                    var waitThread = new Thread(() =>
                    {
                        WaitHandle[] handles = new WaitHandle[] { toggleEv, stopEv };
                        while (true)
                        {
                            int idx = WaitHandle.WaitAny(handles);
                            try
                            {
                                if (form.IsDisposed) break;
                                if (idx == 0)
                                    form.BeginInvoke((Action)(() => form.TogglePopup()));
                                else if (idx == 1)
                                {
                                    form.BeginInvoke((Action)(() => form.QuitApp()));
                                    break;
                                }
                            }
                            catch { break; }
                        }
                    }) { IsBackground = true };
                    waitThread.Start();

                    if (isToggle)
                    {
                        form.ShowPopup();
                    }

                    Application.Run();
                }
            }
        }
    }
}
