using System.Security.Cryptography;
using System.Text;
using Microsoft.Win32.SafeHandles;

namespace Chips;

/// <summary>
/// The only code of chips that opens a file. Each function opens a name one time and reads it one time.
/// </summary>
internal static class Files
{
    /// <summary>The largest piece of a file that is in memory, when the file can have any size.</summary>
    private const int Piece = 128 * 1024;

    /// <summary>
    /// Reads a small file. It stops after the limit and one byte more, so a large file costs no memory.
    /// The reader of the document then refuses it.
    /// </summary>
    public static byte[] ReadSmall(byte[] name, int limit)
    {
        using var bytes = new MemoryStream();
        EachPiece(name, piece =>
        {
            bytes.Write(piece[..Math.Min(piece.Length, limit + 1 - (int)bytes.Length)]);
            return bytes.Length <= limit;
        });
        return bytes.ToArray();
    }

    /// <summary>Hashes a file of any size, piece by piece.</summary>
    public static byte[] Hash(byte[] name, HashAlgorithmName kind)
    {
        using var hash = IncrementalHash.CreateHash(kind);
        EachPiece(name, piece =>
        {
            hash.AppendData(piece);
            return true;
        });
        return hash.GetHashAndReset();
    }

    /// <summary>The fingerprint of a file.</summary>
    public static string Fingerprint(byte[] name) => Convert.ToHexStringLower(Hash(name, HashAlgorithmName.SHA256));

    private delegate bool PieceReader(ReadOnlySpan<byte> piece);

    /// <summary>Gives each piece of a file to the reader, until the end or until the reader says no.</summary>
    private static void EachPiece(byte[] name, PieceReader read)
    {
        using var handle = OpenRegular(name);
        var buffer = new byte[Piece];
        long at = 0;
        while (true)
        {
            int count;
            try
            {
                count = RandomAccess.Read(handle, buffer, at);
            }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException)
            {
                throw StopException.NoAnswer(name, 0, e.Message);
            }
            if (count == 0 || !read(buffer.AsSpan(0, count))) return;
            at += count;
        }
    }

    private static SafeFileHandle OpenRegular(byte[] name)
    {
        if (OperatingSystem.IsLinux())
            return Native.OpenRegular(name, out var reason) ?? throw StopException.NoAnswer(name, 0, reason);
        try
        {
            var path = Encoding.UTF8.GetString(name);
            if ((File.GetAttributes(path) & (FileAttributes.Directory | FileAttributes.Device)) != 0)
                throw StopException.NoAnswer(name, 0, "it is not a regular file");
            return File.OpenHandle(path);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException)
        {
            throw StopException.NoAnswer(name, 0, e.Message);
        }
    }
}
