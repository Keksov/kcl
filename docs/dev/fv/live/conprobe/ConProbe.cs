using System;
using System.Runtime.InteropServices;
using System.Text;

// conhost probe: start a conhost minimized without activation, attach to its console, read the
// screen and write input records (WriteConsoleInputW: no SendInput, no focus)
public static class ConProbe {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct STARTUPINFO {
        public int cb; public string lpReserved; public string lpDesktop; public string lpTitle;
        public int dwX, dwY, dwXSize, dwYSize, dwXCountChars, dwYCountChars, dwFillAttribute, dwFlags;
        public short wShowWindow, cbReserved2; public IntPtr lpReserved2, hStdInput, hStdOutput, hStdError;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct PROCESS_INFORMATION { public IntPtr hProcess, hThread; public int dwProcessId, dwThreadId; }
    [StructLayout(LayoutKind.Explicit, Size = 20)]
    public struct INPUT_RECORD {
        [FieldOffset(0)] public ushort EventType;
        // KEY_EVENT_RECORD
        [FieldOffset(4)] public int bKeyDown;
        [FieldOffset(8)] public ushort wRepeatCount;
        [FieldOffset(10)] public ushort wVirtualKeyCode;
        [FieldOffset(12)] public ushort wVirtualScanCode;
        [FieldOffset(14)] public char UnicodeChar;
        [FieldOffset(16)] public uint dwControlKeyState;
        // MOUSE_EVENT_RECORD
        [FieldOffset(4)] public short X;
        [FieldOffset(6)] public short Y;
        [FieldOffset(8)] public uint dwButtonState;
        [FieldOffset(12)] public uint mControlKeyState;
        [FieldOffset(16)] public uint dwEventFlags;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct COORD { public short X, Y; }
    [StructLayout(LayoutKind.Sequential)]
    struct SMALL_RECT { public short Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)]
    struct CSBI { public COORD dwSize, dwCursorPosition; public ushort wAttributes; public SMALL_RECT srWindow; public COORD dwMaximumWindowSize; }

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool CreateProcessW(string app, StringBuilder cmd, IntPtr pa, IntPtr ta, bool inherit, uint flags, IntPtr env, string dir, ref STARTUPINFO si, out PROCESS_INFORMATION pi);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32.dll")] static extern bool FreeConsole();
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool AttachConsole(int pid);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern IntPtr CreateFileW(string name, uint access, uint share, IntPtr sa, uint disp, uint flags, IntPtr tmpl);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool GetConsoleMode(IntPtr h, out uint mode);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool WriteConsoleInputW(IntPtr h, INPUT_RECORD[] recs, uint n, out uint written);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool GetNumberOfConsoleInputEvents(IntPtr h, out uint n);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool GetConsoleScreenBufferInfo(IntPtr h, out CSBI info);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool ReadConsoleOutputCharacterW(IntPtr h, StringBuilder buf, uint len, COORD at, out uint read);

    static IntPtr conin = IntPtr.Zero, conout = IntPtr.Zero;

    // conhost.exe CMDLINE, minimized and not activated (SW_SHOWMINNOACTIVE); the environment is ours
    public static int Start(string cmdline, string dir) { return Start(cmdline, dir, 7); }
    public static int Start(string cmdline, string dir, short show) {
        var si = new STARTUPINFO(); si.cb = Marshal.SizeOf(typeof(STARTUPINFO));
        si.dwFlags = 1; si.wShowWindow = show;
        PROCESS_INFORMATION pi;
        if (!CreateProcessW(null, new StringBuilder(cmdline), IntPtr.Zero, IntPtr.Zero, false, 0x00000400, IntPtr.Zero, dir, ref si, out pi))
            throw new Exception("CreateProcess failed: " + Marshal.GetLastWin32Error());
        CloseHandle(pi.hThread); CloseHandle(pi.hProcess);
        return pi.dwProcessId;
    }

    public static void Attach(int pid) {
        FreeConsole();
        if (!AttachConsole(pid)) throw new Exception("AttachConsole(" + pid + ") failed: " + Marshal.GetLastWin32Error());
        conin = CreateFileW("CONIN$", 0xC0000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
        conout = CreateFileW("CONOUT$", 0xC0000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
        if (conin == new IntPtr(-1) || conout == new IntPtr(-1)) throw new Exception("CONIN$/CONOUT$: " + Marshal.GetLastWin32Error());
    }
    public static void Detach() { if (conin != IntPtr.Zero) { CloseHandle(conin); CloseHandle(conout); conin = conout = IntPtr.Zero; } FreeConsole(); }

    public static uint InputMode() { uint m; GetConsoleMode(conin, out m); return m; }
    public static uint Pending() { uint n; GetNumberOfConsoleInputEvents(conin, out n); return n; }

    // the visible window's rows, top first (window-relative row 0 = srWindow.Top)
    public static string[] Screen(out int top) {
        CSBI b; GetConsoleScreenBufferInfo(conout, out b);
        top = b.srWindow.Top;
        int w = b.srWindow.Right - b.srWindow.Left + 1, h = b.srWindow.Bottom - b.srWindow.Top + 1;
        var rows = new string[h];
        for (int r = 0; r < h; r++) {
            var sb = new StringBuilder(w + 1); uint got;
            var at = new COORD(); at.X = b.srWindow.Left; at.Y = (short)(b.srWindow.Top + r);
            ReadConsoleOutputCharacterW(conout, sb, (uint)w, at, out got);
            rows[r] = sb.ToString(0, (int)Math.Min(got, (uint)sb.Length));
        }
        return rows;
    }

    static void Write(INPUT_RECORD[] r) { uint n; if (!WriteConsoleInputW(conin, r, (uint)r.Length, out n)) throw new Exception("WriteConsoleInput: " + Marshal.GetLastWin32Error()); }

    public static INPUT_RECORD Key(char c, ushort vk, bool down) {
        var r = new INPUT_RECORD(); r.EventType = 1; r.bKeyDown = down ? 1 : 0; r.wRepeatCount = 1; r.wVirtualKeyCode = vk; r.UnicodeChar = c; return r;
    }
    public static void Keys(string text) {
        foreach (char c in text) {
            ushort vk = c == '\r' ? (ushort)0x0D : c == '\x1b' ? (ushort)0x1B : (ushort)0;
            Write(new[] { Key(c, vk, true), Key(c, vk, false) });
        }
    }
    // a VT sequence as conhost's own mouse translation delivers it: one key-down per character,
    // all in one write
    public static void KeysOneWrite(string text) {
        var l = new INPUT_RECORD[text.Length];
        for (int i = 0; i < text.Length; i++) l[i] = Key(text[i], 0, true);
        Write(l);
    }
    public static INPUT_RECORD Mouse(short x, short y, uint buttons, uint flags) {
        var r = new INPUT_RECORD(); r.EventType = 2; r.X = x; r.Y = y; r.dwButtonState = buttons; r.dwEventFlags = flags; return r;
    }
    // a click as the window delivers it: a move to the cell, the press, the release (separate writes,
    // gapMs apart)
    public static void Click(short x, short y, int gapMs) {
        Write(new[] { Mouse(x, y, 0, 1) });
        System.Threading.Thread.Sleep(gapMs);
        Write(new[] { Mouse(x, y, 1, 0) });
        System.Threading.Thread.Sleep(gapMs);
        Write(new[] { Mouse(x, y, 0, 0) });
    }
}
