using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

namespace FocusLock
{
    static class Win32
    {
        [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
        [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
        [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
        public const int SW_MINIMIZE = 6;
        public const int SW_RESTORE = 9;
    }

    class WinTarget
    {
        public IntPtr Hwnd;
        public int Pid;
        public string Title;
        public string Proc;
        public override string ToString() { return Proc + " — " + Title; }
    }

    class FocusPromptForm : Form
    {
        private readonly Color Bg = Color.FromArgb(26, 27, 38);
        private readonly Color Card = Color.FromArgb(36, 40, 59);
        private readonly Color Fg = Color.FromArgb(192, 202, 245);
        private readonly Color Muted = Color.FromArgb(115, 125, 165);
        private readonly Color Accent = Color.FromArgb(122, 162, 247);
        private readonly double DpiScale = 1.0;

        private readonly ComboBox WinBox;
        private readonly NumericUpDown MinBox;
        public WinTarget SelectedTarget;
        public int SelectedSeconds = 1500;

        private int Px(double v) { return (int)Math.Round(v * DpiScale); }

        public FocusPromptForm(List<WinTarget> wins)
        {
            using (var bmp = new Bitmap(1, 1))
            using (var g = Graphics.FromImage(bmp))
                DpiScale = Math.Max(1.0, g.DpiX / 96.0);

            Text = "Focus Lock";
            FormBorderStyle = FormBorderStyle.None;
            StartPosition = FormStartPosition.CenterScreen;
            TopMost = true;
            BackColor = Bg;
            ForeColor = Fg;
            KeyPreview = true;
            ClientSize = new Size(Px(380), Px(190));

            Paint += (s, e) =>
            {
                using (var pen = new Pen(Color.FromArgb(65, 72, 104), 1))
                    e.Graphics.DrawRectangle(pen, 0, 0, ClientSize.Width - 1, ClientSize.Height - 1);
            };

            var head = new Label
            {
                Text = "Focus Lock",
                Font = new Font("Segoe UI", 10.5f, FontStyle.Bold),
                ForeColor = Accent,
                Location = new Point(Px(16), Px(12)),
                AutoSize = true
            };
            Controls.Add(head);

            var lblWin = new Label
            {
                Text = "Window",
                Font = new Font("Segoe UI", 8.5f),
                ForeColor = Muted,
                Location = new Point(Px(16), Px(42)),
                AutoSize = true
            };
            Controls.Add(lblWin);

            WinBox = new ComboBox
            {
                DropDownStyle = ComboBoxStyle.DropDownList,
                Font = new Font("Segoe UI", 9.5f),
                BackColor = Card,
                ForeColor = Fg,
                FlatStyle = FlatStyle.Flat,
                Location = new Point(Px(16), Px(60)),
                Width = Px(348)
            };
            foreach (var w in wins) WinBox.Items.Add(w);
            if (WinBox.Items.Count > 0) WinBox.SelectedIndex = 0;
            Controls.Add(WinBox);

            var lblMin = new Label
            {
                Text = "Minutes",
                Font = new Font("Segoe UI", 8.5f),
                ForeColor = Muted,
                Location = new Point(Px(16), Px(96)),
                AutoSize = true
            };
            Controls.Add(lblMin);

            MinBox = new NumericUpDown
            {
                Minimum = 1,
                Maximum = 240,
                Value = 25,
                Font = new Font("Segoe UI", 9.5f),
                BackColor = Card,
                ForeColor = Fg,
                BorderStyle = BorderStyle.FixedSingle,
                Location = new Point(Px(16), Px(114)),
                Width = Px(84)
            };
            Controls.Add(MinBox);

            int qx = Px(112);
            foreach (int preset in new[] { 15, 25, 45, 60 })
            {
                var qb = new Button
                {
                    Text = preset + "m",
                    Font = new Font("Segoe UI", 8.5f),
                    BackColor = Card,
                    ForeColor = Fg,
                    FlatStyle = FlatStyle.Flat,
                    Location = new Point(qx, Px(114)),
                    Size = new Size(Px(52), Px(25))
                };
                qb.FlatAppearance.BorderSize = 0;
                int pVal = preset;
                qb.Click += (s, e) => MinBox.Value = pVal;
                Controls.Add(qb);
                qx += Px(58);
            }

            var btnStart = new Button
            {
                Text = "Start",
                Font = new Font("Segoe UI", 9.5f, FontStyle.Bold),
                BackColor = Accent,
                ForeColor = Bg,
                FlatStyle = FlatStyle.Flat,
                Location = new Point(Px(220), Px(148)),
                Size = new Size(Px(144), Px(28))
            };
            btnStart.FlatAppearance.BorderSize = 0;
            btnStart.Click += (s, e) => ConfirmStart();
            Controls.Add(btnStart);

            var btnCancel = new Button
            {
                Text = "Cancel",
                Font = new Font("Segoe UI", 9f),
                BackColor = Card,
                ForeColor = Muted,
                FlatStyle = FlatStyle.Flat,
                Location = new Point(Px(16), Px(148)),
                Size = new Size(Px(90), Px(28))
            };
            btnCancel.FlatAppearance.BorderSize = 0;
            btnCancel.Click += (s, e) => { DialogResult = DialogResult.Cancel; Close(); };
            Controls.Add(btnCancel);

            KeyDown += (s, e) =>
            {
                if (e.KeyCode == Keys.Escape) { DialogResult = DialogResult.Cancel; Close(); }
                else if (e.KeyCode == Keys.Enter) ConfirmStart();
            };
        }

        private void ConfirmStart()
        {
            SelectedTarget = WinBox.SelectedItem as WinTarget;
            SelectedSeconds = (int)MinBox.Value * 60;
            if (SelectedTarget == null) { DialogResult = DialogResult.Cancel; Close(); return; }
            DialogResult = DialogResult.OK;
            Close();
        }
    }

    static class Program
    {
        private static readonly string GlazeCli = @"C:\Program Files\glzr.io\GlazeWM\cli\glazewm.exe";
        private static readonly string StopEventName = "Global\\OmarchyFocusLockStop";
        private static readonly string LockMutexName = "Global\\OmarchyFocusLockActive";

        private static void SetGlazeMode(bool enable)
        {
            if (!File.Exists(GlazeCli)) return;
            try
            {
                var psi = new ProcessStartInfo
                {
                    FileName = GlazeCli,
                    Arguments = enable
                        ? "command wm-enable-binding-mode --name focus-lock"
                        : "command wm-disable-binding-mode --name focus-lock",
                    UseShellExecute = false,
                    CreateNoWindow = true
                };
                using (var p = Process.Start(psi)) { p.WaitForExit(1000); }
            }
            catch { }
        }

        private static List<WinTarget> GetOpenWindows()
        {
            var list = new List<WinTarget>();
            foreach (var p in Process.GetProcesses())
            {
                try
                {
                    if (p.MainWindowHandle == IntPtr.Zero || string.IsNullOrWhiteSpace(p.MainWindowTitle)) continue;
                    string n = p.ProcessName;
                    if (n.Equals("zebar", StringComparison.OrdinalIgnoreCase) ||
                        n.Equals("topbar", StringComparison.OrdinalIgnoreCase) ||
                        n.Equals("control", StringComparison.OrdinalIgnoreCase) ||
                        n.Equals("expose", StringComparison.OrdinalIgnoreCase) ||
                        n.Equals("focus-lock", StringComparison.OrdinalIgnoreCase) ||
                        n.Equals("glazewm", StringComparison.OrdinalIgnoreCase) ||
                        n.Equals("TextInputHost", StringComparison.OrdinalIgnoreCase)) continue;
                    list.Add(new WinTarget { Hwnd = p.MainWindowHandle, Pid = p.Id, Proc = n, Title = p.MainWindowTitle });
                }
                catch { }
            }
            list.Sort((a, b) => string.Compare(a.Title, b.Title, StringComparison.OrdinalIgnoreCase));
            return list;
        }

        private static void StopActive()
        {
            EventWaitHandle ev;
            if (EventWaitHandle.TryOpenExisting(StopEventName, out ev))
            {
                ev.Set();
                ev.Dispose();
            }
            SetGlazeMode(false);
        }

        [STAThread]
        static void Main(string[] args)
        {
            string action = args.Length > 0 ? args[0].ToLowerInvariant() : "prompt";
            if (action == "stop" || action == "--stop")
            {
                StopActive();
                return;
            }

            Win32.SetProcessDPIAware();
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);

            var wins = GetOpenWindows();
            if (wins.Count == 0) return;

            WinTarget target;
            int seconds;
            using (var dlg = new FocusPromptForm(wins))
            {
                if (dlg.ShowDialog() != DialogResult.OK || dlg.SelectedTarget == null) return;
                target = dlg.SelectedTarget;
                seconds = dlg.SelectedSeconds;
            }

            bool created;
            using (var mutex = new Mutex(true, LockMutexName, out created))
            {
                if (!created) StopActive();
                var stopEv = new EventWaitHandle(false, EventResetMode.AutoReset, StopEventName);
                var minimized = new List<IntPtr>();
                foreach (var w in wins)
                {
                    if (w.Hwnd != target.Hwnd && !Win32.IsIconic(w.Hwnd))
                    {
                        Win32.ShowWindow(w.Hwnd, Win32.SW_MINIMIZE);
                        minimized.Add(w.Hwnd);
                    }
                }
                if (Win32.IsIconic(target.Hwnd)) Win32.ShowWindow(target.Hwnd, Win32.SW_RESTORE);
                Win32.SetForegroundWindow(target.Hwnd);
                SetGlazeMode(true);

                var end = DateTime.UtcNow.AddSeconds(seconds);
                while (DateTime.UtcNow < end)
                {
                    if (stopEv.WaitOne(500)) break;
                    if (Win32.GetForegroundWindow() != target.Hwnd)
                    {
                        if (Win32.IsIconic(target.Hwnd)) Win32.ShowWindow(target.Hwnd, Win32.SW_RESTORE);
                        Win32.SetForegroundWindow(target.Hwnd);
                    }
                }

                SetGlazeMode(false);
                foreach (var hw in minimized)
                    Win32.ShowWindow(hw, Win32.SW_RESTORE);
                stopEv.Dispose();
            }
        }
    }
}
