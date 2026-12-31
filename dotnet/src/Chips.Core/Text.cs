using System.Buffers;
using System.Text;
using System.Text.Unicode;

namespace Chips.Core;

/// <summary>chips refuses a document. Line 0 means that the reason is about the full file.</summary>
public sealed class RefusedException(int line, string reason) : Exception(reason)
{
    public int Line { get; } = line;
}

/// <summary>The limits that several forms share.</summary>
public static class Text
{
    /// <summary>The most bytes of a requirement, of evidence, of a signature file and of a list.</summary>
    public const int Small = 1024 * 1024;

    private static readonly SearchValues<char> HexDigits = SearchValues.Create("0123456789abcdef");
    private static readonly SearchValues<char> IdCharacters = SearchValues.Create("abcdefghijklmnopqrstuvwxyz0123456789");
    private const string YamlStarts = "-?:,[]{}#&*!|>'\"%@`";

    /// <summary>True for 64 characters from 0 to 9 and a to f.</summary>
    public static bool IsFingerprint(string text) =>
        text.Length == 64 && !text.AsSpan().ContainsAnyExcept(HexDigits);

    /// <summary>True for RQ- and then one or more words of a to z and 0 to 9, with one - between them.</summary>
    public static bool IsRequirementId(string text) =>
        text.StartsWith("RQ-", StringComparison.Ordinal)
        && text[3..].Split('-').All(word => word.Length > 0 && !word.AsSpan().ContainsAnyExcept(IdCharacters));

    /// <summary>
    /// What is wrong with a title, a tool or a version, or null. These limits make sure that a YAML
    /// reader finds the same text, and that the text stays on its own line.
    /// </summary>
    public static string? PlainFault(string text)
    {
        if (text.Length == 0) return "it is empty";
        if (text[0] == ' ' || text[^1] == ' ') return "it starts or ends with a space";
        if (text[^1] == ':') return "it ends with ':'";
        if (YamlStarts.Contains(text[0])) return "it starts with a character that has a meaning in YAML";
        if (text.Any(c => char.IsControl(c) || c is '\u2028' or '\u2029' or '\uFEFF' or '\uFFFE' or '\uFFFF'))
            return "it has a control character or a line end in it";
        if (text.Contains(": ", StringComparison.Ordinal)) return "it has a ':' with a space after it";
        if (text.Contains(" #", StringComparison.Ordinal)) return "it has a '#' with a space before it";
        return null;
    }

    /// <summary>The bytes as text, or null when they are not UTF-8. It changes no character.</summary>
    public static string? Decode(ReadOnlySpan<byte> bytes) =>
        Utf8.IsValid(bytes) ? Encoding.UTF8.GetString(bytes) : null;

    /// <summary>A full document as text. The size and the UTF-8 come before chips reads a line.</summary>
    internal static string DecodeDocument(ReadOnlySpan<byte> bytes, int limit)
    {
        if (bytes.Length > limit) throw new RefusedException(0, "it is too large");
        return Decode(bytes) ?? throw new RefusedException(0, "it is not UTF-8");
    }
}

/// <summary>Takes one line after the other from a text, with the line ends of Unix or of Windows.</summary>
internal ref struct LineReader(ReadOnlySpan<char> text)
{
    private ReadOnlySpan<char> _rest = text;

    /// <summary>The number of the line that <see cref="Next"/> gave last. The first one is 1.</summary>
    public int Number { get; private set; }

    public readonly bool AtEnd => _rest.IsEmpty;

    public readonly ReadOnlySpan<char> Rest => _rest;

    /// <summary>
    /// The next line, without its line end. A return with no new line after it is not a line end, so it
    /// stays in the line.
    /// </summary>
    public ReadOnlySpan<char> Next()
    {
        Number++;
        var stop = _rest.IndexOf('\n');
        if (stop < 0)
        {
            var last = _rest;
            _rest = default;
            return last;
        }
        var line = _rest[..stop];
        _rest = _rest[(stop + 1)..];
        return line.EndsWith("\r", StringComparison.Ordinal) ? line[..^1] : line;
    }
}
