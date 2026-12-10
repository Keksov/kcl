using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

// L5-E probe helper: the console's state seen through an attached console (ConProbe.Attach first).
// Every call opens CONIN$ / CONOUT$ afresh (CONOUT$ = the active screen buffer at that moment) and
// closes them again. No input injection here but WriteConsoleInputW (ConProbe.Keys); no SendInput.
public static class ConState {
    [StructLayout(LayoutKind.Sequential)] struct COORD { public short X, Y; }
    [StructLayout(LayoutKind.Sequential)] struct SMALL_RECT { public short Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)]
    struct CSBI { public COORD dwSize, dwCursorPosition; public ushort wAttributes; public SMALL_RECT srWindow; public COORD dwMaximumWindowSize; }
    [StructLayout(LayoutKind.Explicit, Size = 20)]
    struct INPUT_RECORD {
        [FieldOffset(0)] public ushort EventType;
        [FieldOffset(4)] public int bKeyDown;
        [FieldOffset(8)] public ushort wRepeatCount;
        [FieldOffset(10)] public ushort wVirtualKeyCode;
        [FieldOffset(14)] public char UnicodeChar;
        [FieldOffset(16)] public uint dwControlKeyState;
    }

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern IntPtr CreateFileW(string name, uint access, uint share, IntPtr sa, uint disp, uint flags, IntPtr tmpl);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool GetConsoleMode(IntPtr h, out uint mode);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool SetConsoleMode(IntPtr h, uint mode);
    [DllImport("kernel32.dll", SetLastError = true)] static extern uint GetConsoleProcessList(uint[] pids, uint n);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool GetConsoleScreenBufferInfo(IntPtr h, out CSBI info);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool GetNumberOfConsoleInputEvents(IntPtr h, out uint n);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool PeekConsoleInputW(IntPtr h, [Out] INPUT_RECORD[] recs, uint n, out uint read);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool ReadConsoleOutputCharacterW(IntPtr h, StringBuilder buf, uint len, COORD at, out uint read);
    [DllImport("kernel32.dll", SetLastError = true)] static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool GetExitCodeProcess(IntPtr h, out uint code);
    [DllImport("kernel32.dll")] static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct STARTUPINFO {
        public int cb; public string lpReserved; public string lpDesktop; public string lpTitle;
        public int dwX, dwY, dwXSize, dwYSize, dwXCountChars, dwYCountChars, dwFillAttribute, dwFlags;
        public short wShowWindow, cbReserved2; public IntPtr lpReserved2, hStdInput, hStdOutput, hStdError;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct PROCESS_INFORMATION { public IntPtr hProcess, hThread; public int dwProcessId, dwThreadId; }
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool CreateProcessW(string app, StringBuilder cmd, IntPtr pa, IntPtr ta, bool inherit, uint flags, IntPtr env, string dir, ref STARTUPINFO si, out PROCESS_INFORMATION pi);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern IntPtr CreateDesktopW(string name, IntPtr dev, IntPtr dm, uint flags, uint access, IntPtr sa);
    [DllImport("user32.dll", SetLastError = true)] static extern bool CloseDesktop(IntPtr h);

    // ConProbe.Start's conhost, but on a desktop of its own (never switched to): its window can
    // never be the owner's foreground window nor get the owner's keys (ConProbe.Start(.., 7) was
    // seen as the foreground window, 2026-12-10). HDESK for CloseDesktop after the run.
    public static int StartOnDesktop(string cmdline, string dir, string desk, out IntPtr hdesk) {
        hdesk = CreateDesktopW(desk, IntPtr.Zero, IntPtr.Zero, 0, 0x10000000, IntPtr.Zero);
        if (hdesk == IntPtr.Zero) throw new Exception("CreateDesktop failed: " + Marshal.GetLastWin32Error());
        var si = new STARTUPINFO(); si.cb = Marshal.SizeOf(typeof(STARTUPINFO));
        si.lpDesktop = desk; si.dwFlags = 1; si.wShowWindow = 7;
        PROCESS_INFORMATION pi;
        if (!CreateProcessW(null, new StringBuilder(cmdline), IntPtr.Zero, IntPtr.Zero, false, 0x00000400, IntPtr.Zero, dir, ref si, out pi))
            throw new Exception("CreateProcess failed: " + Marshal.GetLastWin32Error());
        CloseHandle(pi.hThread); CloseHandle(pi.hProcess);
        return pi.dwProcessId;
    }
    public static void FreeDesktop(IntPtr h) { if (h != IntPtr.Zero) CloseDesktop(h); }

    // the guard: the probe's conhost window must never be the foreground one (the owner's typing
    // would land in it)
    public static IntPtr Window() { return GetConsoleWindow(); }
    public static bool IsForeground() { IntPtr w = GetConsoleWindow(); return w != IntPtr.Zero && GetForegroundWindow() == w; }

    static IntPtr Open(string n) { return CreateFileW(n, 0xC0000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero); }
    static bool Bad(IntPtr h) { return h == new IntPtr(-1) || h == IntPtr.Zero; }

    public static string DecodeIn(uint m) {
        var l = new List<string>();
        if ((m & 0x0001) != 0) l.Add("PROCESSED"); if ((m & 0x0002) != 0) l.Add("LINE"); if ((m & 0x0004) != 0) l.Add("ECHO");
        if ((m & 0x0008) != 0) l.Add("WINDOW"); if ((m & 0x0010) != 0) l.Add("MOUSE"); if ((m & 0x0020) != 0) l.Add("INSERT");
        if ((m & 0x0040) != 0) l.Add("QUICKEDIT"); if ((m & 0x0080) != 0) l.Add("EXTENDED"); if ((m & 0x0100) != 0) l.Add("AUTOPOS");
        if ((m & 0x0200) != 0) l.Add("VT_INPUT");
        return string.Format("0x{0:X4}[{1}]", m, string.Join(",", l));
    }
    public static string DecodeOut(uint m) {
        var l = new List<string>();
        if ((m & 0x1) != 0) l.Add("PROCESSED"); if ((m & 0x2) != 0) l.Add("WRAP_EOL"); if ((m & 0x4) != 0) l.Add("VT_PROC");
        if ((m & 0x8) != 0) l.Add("NO_AUTO_CR"); if ((m & 0x10) != 0) l.Add("LVB_GRID");
        return string.Format("0x{0:X2}[{1}]", m, string.Join(",", l));
    }

    // one line: in/out modes, buffer size, window, cursor, pending input, attached pids
    public static string Line(out string[] rows, out uint inMode, out uint outMode) {
        rows = new string[0]; inMode = 0xFFFFFFFF; outMode = 0xFFFFFFFF;
        var sb = new StringBuilder();
        IntPtr ci = Open("CONIN$"), co = Open("CONOUT$");
        try {
            if (Bad(ci)) sb.Append("CONIN$=ERR" + Marshal.GetLastWin32Error() + " ");
            else {
                uint m; if (GetConsoleMode(ci, out m)) { inMode = m; sb.Append("in=" + DecodeIn(m) + " "); } else sb.Append("in=ERR" + Marshal.GetLastWin32Error() + " ");
                uint n; GetNumberOfConsoleInputEvents(ci, out n); sb.Append("pend=" + n);
                if (n > 0) {
                    var r = new INPUT_RECORD[Math.Min(n, 64)]; uint got; PeekConsoleInputW(ci, r, (uint)r.Length, out got);
                    sb.Append("{");
                    for (int i = 0; i < got; i++) {
                        if (r[i].EventType == 1) sb.Append(string.Format("K{0}vk{1:X2}u{2:X4} ", r[i].bKeyDown != 0 ? "d" : "u", r[i].wVirtualKeyCode, (int)r[i].UnicodeChar));
                        else sb.Append("E" + r[i].EventType + " ");
                    }
                    sb.Append("}");
                }
                sb.Append(" ");
            }
            if (Bad(co)) sb.Append("CONOUT$=ERR" + Marshal.GetLastWin32Error() + " ");
            else {
                uint m; if (GetConsoleMode(co, out m)) { outMode = m; sb.Append("out=" + DecodeOut(m) + " "); } else sb.Append("out=ERR" + Marshal.GetLastWin32Error() + " ");
                CSBI b;
                if (GetConsoleScreenBufferInfo(co, out b)) {
                    sb.Append(string.Format("buf={0}x{1} win={2},{3}-{4},{5} cur={6},{7} ", b.dwSize.X, b.dwSize.Y, b.srWindow.Left, b.srWindow.Top, b.srWindow.Right, b.srWindow.Bottom, b.dwCursorPosition.X, b.dwCursorPosition.Y));
                    int w = b.srWindow.Right - b.srWindow.Left + 1, h = b.srWindow.Bottom - b.srWindow.Top + 1;
                    rows = new string[h];
                    for (int r = 0; r < h; r++) {
                        var t = new StringBuilder(w + 1); uint got;
                        var at = new COORD(); at.X = b.srWindow.Left; at.Y = (short)(b.srWindow.Top + r);
                        ReadConsoleOutputCharacterW(co, t, (uint)w, at, out got);
                        rows[r] = t.ToString(0, (int)Math.Min(got, (uint)t.Length)).TrimEnd();
                    }
                } else sb.Append("csbi=ERR" + Marshal.GetLastWin32Error() + " ");
            }
            var pids = new uint[64]; uint k = GetConsoleProcessList(pids, 64);
            sb.Append("pids=");
            for (int i = 0; i < k && i < 64; i++) sb.Append((i > 0 ? "," : "") + pids[i]);
        } finally { if (!Bad(ci)) CloseHandle(ci); if (!Bad(co)) CloseHandle(co); }
        return sb.ToString();
    }

    // handles opened once (right after the attach) and kept: do they stay valid? (cmd's own std
    // handles are such old handles)
    static IntPtr oldIn = IntPtr.Zero, oldOut = IntPtr.Zero;
    public static void HoldOld() { oldIn = Open("CONIN$"); oldOut = Open("CONOUT$"); }
    public static string Old() {
        uint m; string a, b;
        a = GetConsoleMode(oldIn, out m) ? string.Format("ok0x{0:X}", m) : "ERR" + Marshal.GetLastWin32Error();
        uint n; if (!GetNumberOfConsoleInputEvents(oldIn, out n)) a += "/nev-ERR" + Marshal.GetLastWin32Error();
        b = GetConsoleMode(oldOut, out m) ? string.Format("ok0x{0:X}", m) : "ERR" + Marshal.GetLastWin32Error();
        CSBI c; if (GetConsoleScreenBufferInfo(oldOut, out c)) b += string.Format("/buf{0}x{1}", c.dwSize.X, c.dwSize.Y); else b += "/csbi-ERR" + Marshal.GetLastWin32Error();
        return "oldIn=" + a + " oldOut=" + b;
    }
    public static void ReleaseOld() { if (!Bad(oldIn)) CloseHandle(oldIn); if (!Bad(oldOut)) CloseHandle(oldOut); oldIn = oldOut = IntPtr.Zero; }

    [DllImport("kernel32.dll", SetLastError = true)] static extern bool WriteConsoleInputW(IntPtr h, [In] INPUT_RECORD[] recs, uint n, out uint written);
    // keys through a CONIN$ opened afresh (ConProbe.Keys uses the handle of the attach)
    public static string KeysFresh(string text) {
        IntPtr ci = Open("CONIN$");
        if (Bad(ci)) return "open-ERR" + Marshal.GetLastWin32Error();
        try {
            foreach (char c in text) {
                ushort vk = c == '\r' ? (ushort)0x0D : c == '\x1b' ? (ushort)0x1B : (ushort)0;
                var r = new INPUT_RECORD[2];
                r[0].EventType = 1; r[0].wRepeatCount = 1; r[0].bKeyDown = 1; r[0].wVirtualKeyCode = vk; r[0].UnicodeChar = c;
                r[1].EventType = 1; r[1].wRepeatCount = 1; r[1].bKeyDown = 0; r[1].wVirtualKeyCode = vk; r[1].UnicodeChar = c;
                uint n; if (!WriteConsoleInputW(ci, r, 2, out n)) return "write-ERR" + Marshal.GetLastWin32Error();
            }
            return "ok";
        } finally { CloseHandle(ci); }
    }

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool WriteConsoleW(IntPtr h, string s, uint n, out uint written, IntPtr reserved);
    // text (a VT sequence) written to the active screen buffer through a CONOUT$ opened afresh
    public static string WriteOut(string s) {
        IntPtr co = Open("CONOUT$");
        if (Bad(co)) return "open-ERR" + Marshal.GetLastWin32Error();
        try { uint n; return WriteConsoleW(co, s, (uint)s.Length, out n, IntPtr.Zero) ? "ok" : "write-ERR" + Marshal.GetLastWin32Error(); }
        finally { CloseHandle(co); }
    }

    public static uint[] Pids() { var p = new uint[64]; uint k = GetConsoleProcessList(p, 64); var r = new uint[Math.Min(k, 64)]; Array.Copy(p, r, r.Length); return r; }

    public static bool SetModes(uint inMode, uint outMode) {
        IntPtr ci = Open("CONIN$"), co = Open("CONOUT$");
        try { return SetConsoleMode(ci, inMode) & SetConsoleMode(co, outMode); }
        finally { if (!Bad(ci)) CloseHandle(ci); if (!Bad(co)) CloseHandle(co); }
    }

    // a handle kept open from the start, so the exit code is readable after the process ends
    public static IntPtr Hold(int pid) { return OpenProcess(0x1000 | 0x00100000, false, pid); }     // QUERY_LIMITED | SYNCHRONIZE
    public static long ExitCode(IntPtr h) { uint c; if (!GetExitCodeProcess(h, out c)) return -1; return c; }   // 259 = STILL_ACTIVE
    public static void Release(IntPtr h) { if (h != IntPtr.Zero) CloseHandle(h); }
}
