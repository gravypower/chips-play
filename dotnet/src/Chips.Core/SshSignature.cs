using System.Buffers.Binary;
using System.Security.Cryptography;
using System.Text;
using NSec.Cryptography;

namespace Chips.Core;

/// <summary>
/// A signature file, as "ssh-keygen -Y sign" makes it. The code that reads the format is here. The
/// mathematics is that of libsodium.
/// </summary>
public sealed class SshSignature
{
    private const string FirstLine = "-----BEGIN SSH SIGNATURE-----";
    private const string LastLine = "-----END SSH SIGNATURE-----";

    private readonly byte[] _key;
    private readonly byte[] _purpose;
    private readonly byte[] _signature;

    /// <summary>The hash of the signed file that the signature names: SHA-256 or SHA-512.</summary>
    public HashAlgorithmName Hash { get; }

    private SshSignature(byte[] key, byte[] purpose, HashAlgorithmName hash, byte[] signature) =>
        (_key, _purpose, Hash, _signature) = (key, purpose, hash, signature);

    /// <summary>Reads a signature file.</summary>
    /// <exception cref="RefusedException">The file does not have exactly one clear signature.</exception>
    public static SshSignature Read(ReadOnlySpan<byte> file)
    {
        var lines = new LineReader(Text.DecodeDocument(file, Text.Small));
        if (lines.Next() is not FirstLine) throw Refuse("the first line is not that of a signature");
        var base64 = new StringBuilder();
        while (true)
        {
            if (lines.AtEnd) throw Refuse("the last line of a signature is missing");
            var line = lines.Next();
            if (line is LastLine) break;
            if (line.IsEmpty) throw Refuse("it has an empty line");
            base64.Append(line);
        }
        if (!lines.AtEnd) throw Refuse("there is text after the signature");
        if (base64.Length == 0) throw Refuse("there is nothing between the first and the last line");

        ReadOnlySpan<byte> rest = UndoBase64(base64.ToString());
        if (!rest.StartsWith("SSHSIG\0\0\0\u0001"u8)) throw Refuse("it is not an SSH signature of version 1");
        rest = rest[10..];
        var key = ReadKey(TakeText(ref rest));
        var purpose = TakeText(ref rest).ToArray();
        if (!TakeText(ref rest).IsEmpty) throw Refuse("the reserved part is not empty");
        var name = TakeText(ref rest);
        var hash = name.SequenceEqual("sha256"u8) ? HashAlgorithmName.SHA256
            : name.SequenceEqual("sha512"u8) ? HashAlgorithmName.SHA512
            : throw Refuse("the hash is not sha256 or sha512");
        var signature = ReadPair(TakeText(ref rest), 64);
        if (!rest.IsEmpty) throw Refuse("there are bytes after the last part");
        return new SshSignature(key, purpose, hash, signature);
    }

    /// <summary>The one place that says yes to a signature.</summary>
    /// <param name="digest">The hash of the signed file, of the kind that <see cref="Hash"/> names.</param>
    /// <param name="signers">The people that the reader trusts.</param>
    /// <param name="purpose">The purpose that the signature must have.</param>
    /// <param name="reason">The reason for a no.</param>
    /// <returns>The name of the signer as the list has it, or null for a no.</returns>
    public string? WhoSigned(ReadOnlySpan<byte> digest, IReadOnlyList<Signer> signers, ReadOnlySpan<byte> purpose, out string reason)
    {
        reason = "the signature is for another purpose";
        if (!purpose.SequenceEqual(_purpose)) return null;

        reason = "the key of the signature is not in the list of signers";
        var signer = signers.FirstOrDefault(s => s.Key.Span.SequenceEqual(_key));
        if (signer is null) return null;

        reason = "the signature is not good for these bytes";
        var algorithm = SignatureAlgorithm.Ed25519;
        return PublicKey.TryImport(algorithm, _key, KeyBlobFormat.RawPublicKey, out var key)
            && algorithm.Verify(key!, SignedBytes(purpose, Hash, digest), _signature)
            ? signer.Name
            : null;
    }

    /// <summary>The bytes that the person signed for a file with this hash.</summary>
    internal static byte[] SignedBytes(ReadOnlySpan<byte> purpose, HashAlgorithmName hash, ReadOnlySpan<byte> digest)
    {
        using var bytes = new MemoryStream();
        bytes.Write("SSHSIG"u8);
        PutText(bytes, purpose);
        PutText(bytes, default);
        PutText(bytes, hash == HashAlgorithmName.SHA256 ? "sha256"u8 : "sha512"u8);
        PutText(bytes, digest);
        return bytes.ToArray();
    }

    /// <summary>The 32 bytes of a key, from its two texts.</summary>
    internal static byte[] ReadKey(ReadOnlySpan<byte> bytes) => ReadPair(bytes, 32);

    /// <summary>
    /// Undoes base64. The decoder of .NET permits spaces and unused bits. So chips writes the bytes as
    /// base64 again, and the two texts must be the same.
    /// </summary>
    internal static byte[] UndoBase64(string text)
    {
        var bytes = new byte[text.Length];
        return Convert.TryFromBase64String(text, bytes, out var count) && Convert.ToBase64String(bytes, 0, count) == text
            ? bytes[..count]
            : throw Refuse("the base64 is wrong");
    }

    /// <summary>Two texts, "ssh-ed25519" and so many bytes, with nothing after them.</summary>
    private static byte[] ReadPair(ReadOnlySpan<byte> bytes, int size)
    {
        if (!TakeText(ref bytes).SequenceEqual("ssh-ed25519"u8)) throw Refuse("the type is not ssh-ed25519");
        var value = TakeText(ref bytes);
        if (value.Length != size) throw Refuse("the key or the signature has a wrong length");
        if (!bytes.IsEmpty) throw Refuse("there are bytes after the key or the signature");
        return value.ToArray();
    }

    /// <summary>One text of the SSH format: its length in four bytes, the largest first, and its bytes.</summary>
    private static ReadOnlySpan<byte> TakeText(ref ReadOnlySpan<byte> bytes)
    {
        if (!BinaryPrimitives.TryReadUInt32BigEndian(bytes, out var length) || length > bytes.Length - 4)
            throw Refuse("a part is cut off");
        var text = bytes.Slice(4, (int)length);
        bytes = bytes[(4 + (int)length)..];
        return text;
    }

    private static void PutText(MemoryStream bytes, ReadOnlySpan<byte> text)
    {
        Span<byte> length = stackalloc byte[4];
        BinaryPrimitives.WriteInt32BigEndian(length, text.Length);
        bytes.Write(length);
        bytes.Write(text);
    }

    private static RefusedException Refuse(string reason) => new(0, reason);
}
