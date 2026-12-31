namespace Chips.Core;

/// <summary>The six values of an item of evidence. Each one has its limits already.</summary>
public sealed record Evidence(
    string Requirement, string RequirementSha256, string BuildSha256, bool Passed, string Tool, string ToolVersion)
{
    /// <summary>The first line of each receipt.</summary>
    public const string ReceiptLine = "receipt: 1\n";

    /// <summary>The six lines, with \n on each system.</summary>
    public string Write() =>
        $"requirement: {Requirement}\n"
        + $"requirement-sha256: {RequirementSha256}\n"
        + $"build-sha256: {BuildSha256}\n"
        + $"verdict: {(Passed ? "pass" : "fail")}\n"
        + $"tool: {Tool}\n"
        + $"tool-version: {ToolVersion}\n";

    /// <summary>Reads evidence, and accepts only the bytes that <see cref="Write"/> can write.</summary>
    /// <exception cref="RefusedException">The file is not evidence.</exception>
    public static Evidence Read(ReadOnlySpan<byte> bytes) =>
        ReadSixLines(Text.DecodeDocument(bytes, Text.Small), linesBefore: 0);

    /// <summary>Reads a receipt: the line "receipt: 1", and then evidence with the verdict pass.</summary>
    /// <exception cref="RefusedException">The file is not a receipt.</exception>
    public static Evidence ReadReceipt(ReadOnlySpan<byte> bytes)
    {
        var text = Text.DecodeDocument(bytes, Text.Small + ReceiptLine.Length);
        if (!text.StartsWith(ReceiptLine, StringComparison.Ordinal))
            throw new RefusedException(1, "this is not the line 'receipt: 1'");
        return ReadSixLines(text.AsSpan(ReceiptLine.Length), linesBefore: 1);
    }

    /// <summary>The one reader of the six lines.</summary>
    private static Evidence ReadSixLines(ReadOnlySpan<char> text, int linesBefore)
    {
        var number = linesBefore;
        var requirement = Take(ref text, ++number, "requirement");
        if (!Text.IsRequirementId(requirement)) throw new RefusedException(number, "this is not the id of a requirement");
        var requirementSha256 = TakeFingerprint(ref text, ++number, "requirement-sha256");
        var buildSha256 = TakeFingerprint(ref text, ++number, "build-sha256");
        var verdict = Take(ref text, ++number, "verdict");
        if (verdict is not ("pass" or "fail")) throw new RefusedException(number, "the verdict is not 'pass' or 'fail'");
        // A receipt with "fail" does not exist, so this line is wrong before chips looks at the next one.
        if (verdict is "fail" && linesBefore > 0) throw new RefusedException(number, "a receipt has only the verdict 'pass'");
        var tool = TakePlain(ref text, ++number, "tool");
        var toolVersion = TakePlain(ref text, ++number, "tool-version");
        if (!text.IsEmpty) throw new RefusedException(++number, "there is text after the last line");
        return new Evidence(requirement, requirementSha256, buildSha256, verdict is "pass", tool, toolVersion);
    }

    private static string Take(ref ReadOnlySpan<char> text, int number, string name)
    {
        if (text.IsEmpty) throw new RefusedException(number, $"the line '{name}' is missing");
        var stop = text.IndexOf('\n');
        var prefix = $"{name}: ";
        if (!text.StartsWith(prefix, StringComparison.Ordinal)) throw new RefusedException(number, $"this is not the line '{name}'");
        if (stop < 0) throw new RefusedException(number, "the line has no line end");
        var value = text[prefix.Length..stop].ToString();
        text = text[(stop + 1)..];
        return value;
    }

    private static string TakeFingerprint(ref ReadOnlySpan<char> text, int number, string name)
    {
        var value = Take(ref text, number, name);
        return Text.IsFingerprint(value) ? value : throw new RefusedException(number, "this is not a fingerprint");
    }

    private static string TakePlain(ref ReadOnlySpan<char> text, int number, string name)
    {
        var value = Take(ref text, number, name);
        return Text.PlainFault(value) is { } fault
            ? throw new RefusedException(number, $"the value is wrong: {fault}")
            : value;
    }
}
