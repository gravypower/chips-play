using System.Runtime.InteropServices;
using System.Runtime.Versioning;
using Microsoft.Win32.SafeHandles;

namespace Chips;

/// <summary>
/// The calls to Linux that .NET has no exact form of. .NET waits when it opens a pipe, it changes a name
/// that is not UTF-8, and it hides that the reader of the output is gone.
/// </summary>
[SupportedOSPlatform("linux")]
internal static unsafe partial class Native
{
    private const int ReadOnlyNonBlockCloseOnExec = 0x800 | 0x80000;
    private const int AtEmptyPath = 0x1000;
    private const uint StatxType = 1;
    private const int StatxModeOffset = 28;
    private const int TypeMask = 0xF000;
    private const int RegularFile = 0x8000;
    private const int Interrupted = 4;

    /// <summary>Opens a file and does not wait. It gives null and a reason when that is not possible.</summary>
    public static SafeFileHandle? OpenRegular(byte[] name, out string reason)
    {
        byte[] path = [.. name, 0];
        int descriptor;
        do
        {
            fixed (byte* p = path) descriptor = Open(p, ReadOnlyNonBlockCloseOnExec);
        }
        while (descriptor < 0 && Marshal.GetLastPInvokeError() == Interrupted);
        reason = Marshal.GetLastPInvokeErrorMessage();
        if (descriptor < 0) return null;

        // This asks the open file, so nobody can put another file there in between.
        var handle = new SafeFileHandle(descriptor, ownsHandle: true);
        var stat = stackalloc byte[256];
        byte empty = 0;
        if (Statx(descriptor, &empty, AtEmptyPath, StatxType, stat) != 0)
        {
            reason = Marshal.GetLastPInvokeErrorMessage();
        }
        else if ((*(ushort*)(stat + StatxModeOffset) & TypeMask) != RegularFile)
        {
            reason = "it is not a regular file";
        }
        else
        {
            return handle;
        }
        handle.Dispose();
        return null;
    }

    /// <summary>Writes all the bytes to standard output (1) or standard error (2).</summary>
    public static void WriteAll(int descriptor, ReadOnlySpan<byte> bytes)
    {
        while (!bytes.IsEmpty)
        {
            nint count;
            fixed (byte* p = bytes) count = Write(descriptor, p, (nuint)bytes.Length);
            if (count >= 0) bytes = bytes[(int)count..];
            else if (Marshal.GetLastPInvokeError() != Interrupted) throw new IOException(Marshal.GetLastPInvokeErrorMessage());
        }
    }

    [LibraryImport("libc", EntryPoint = "open", SetLastError = true)]
    private static partial int Open(byte* path, int flags);

    [LibraryImport("libc", EntryPoint = "statx", SetLastError = true)]
    private static partial int Statx(int directory, byte* path, int flags, uint mask, byte* result);

    [LibraryImport("libc", EntryPoint = "write", SetLastError = true)]
    private static partial nint Write(int descriptor, byte* bytes, nuint count);
}
