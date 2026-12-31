using System.Buffers;

namespace Chips.Core;

/// <summary>One key of the list of signers, and the name of its person.</summary>
public sealed record Signer(string Name, ReadOnlyMemory<byte> Key)
{
    private static readonly SearchValues<char> NameCharacters =
        SearchValues.Create("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-+@");

    /// <summary>Reads the list. One wrong line, or one key two times, is wrong for the full list.</summary>
    /// <exception cref="RefusedException">The list does not have the form of a list of signers.</exception>
    public static IReadOnlyList<Signer> ReadList(ReadOnlySpan<byte> file)
    {
        var lines = new LineReader(Text.DecodeDocument(file, Text.Small));
        var signers = new List<Signer>();
        var keys = new HashSet<string>();
        while (!lines.AtEnd)
        {
            var line = lines.Next().Trim(" \t");
            if (line.IsEmpty || line[0] == '#') continue;
            var name = TakeWord(ref line);
            if (name.AsSpan().ContainsAnyExcept(NameCharacters))
                throw new RefusedException(lines.Number, "the name has a character that a name cannot have");
            if (TakeWord(ref line) != "ssh-ed25519")
                throw new RefusedException(lines.Number, "the word after the name is not ssh-ed25519");
            byte[] key;
            try
            {
                key = SshSignature.ReadKey(SshSignature.UndoBase64(TakeWord(ref line)));
            }
            catch (RefusedException e)
            {
                throw new RefusedException(lines.Number, e.Message);
            }
            if (!keys.Add(Convert.ToHexString(key))) throw new RefusedException(lines.Number, "this key is there two times");
            signers.Add(new Signer(name, key));
        }
        return signers;
    }

    /// <summary>Takes the first word, and the spaces and tabs after it.</summary>
    private static string TakeWord(ref ReadOnlySpan<char> line)
    {
        var stop = line.IndexOfAny(' ', '\t');
        if (stop < 0) stop = line.Length;
        var word = line[..stop].ToString();
        line = line[stop..].TrimStart(" \t");
        return word;
    }
}
