using System.Security.Cryptography;
using System.Text;
using Chips.Core;

namespace Chips;

/// <summary>
/// The commands of days 1 to 8. Each one gives its full output at the end, or stops. So standard output
/// stays empty when there is no yes. The words are those after the name of the command, and
/// <see cref="Program"/> checked their number.
/// </summary>
internal static class Commands
{
    private const string HashListUsage = "Usage: chips hash-list <file>...";

    /// <summary>chips hash &lt;file&gt;</summary>
    public static byte[] Hash(byte[][] words) => Line(Files.Fingerprint(words[0]));

    /// <summary>chips hash-list &lt;file&gt;...</summary>
    public static byte[] HashList(byte[][] words)
    {
        foreach (var name in words)
        {
            if (NameFault(name) is { } fault) throw new StopException(Exit.Usage, $"chips: {fault}. {HashListUsage}");
        }
        byte[][] names = [.. words];
        Array.Sort(names, (a, b) => a.AsSpan().SequenceCompareTo(b));
        for (var i = 1; i < names.Length; i++)
        {
            if (names[i].AsSpan().SequenceEqual(names[i - 1]))
                throw new StopException(Exit.Usage, $"chips: a name is there two times. {HashListUsage}");
        }
        using var list = IncrementalHash.CreateHash(HashAlgorithmName.SHA256);
        foreach (var name in names)
        {
            list.AppendData(Encoding.UTF8.GetBytes(Files.Fingerprint(name) + "  "));
            list.AppendData(name);
            list.AppendData("\n"u8);
        }
        return Line(Convert.ToHexStringLower(list.GetHashAndReset()));
    }

    private static string? NameFault(byte[] name) =>
        name.Length == 0 ? "a name is empty"
        : Text.Decode(name) is null ? "a name is not UTF-8"
        : name.AsSpan().ContainsAny("\n\r\\"u8) ? "a name has a line end or a '\\' in it"
        : null;

    /// <summary>chips verify &lt;file&gt; &lt;signature&gt; &lt;signers&gt; &lt;purpose&gt;</summary>
    public static byte[] Verify(byte[][] words)
    {
        var signature = Load(words[1], Text.Small, SshSignature.Read).Document;
        var signers = Load(words[2], Text.Small, Signer.ReadList).Document;
        var digest = Files.Hash(words[0], signature.Hash);
        return Line(signature.WhoSigned(digest, signers, words[3], out var reason)
            ?? throw new StopException(Exit.Fail, $"chips: {reason}"));
    }

    /// <summary>chips read &lt;file&gt;</summary>
    public static byte[] Read(byte[][] words)
    {
        var requirement = Load(words[0], Text.Small, Requirement.Read).Document;
        return Line($"{requirement.Id}  {requirement.Title}");
    }

    /// <summary>chips evidence &lt;requirement&gt; &lt;build&gt; &lt;verdict&gt; &lt;tool&gt; &lt;tool-version&gt;</summary>
    public static byte[] WriteEvidence(byte[][] words)
    {
        var passed = words[2].AsSpan().SequenceEqual("pass"u8);
        if (!passed && !words[2].AsSpan().SequenceEqual("fail"u8))
            throw new StopException(Exit.Usage, "verdict: it is not 'pass' or 'fail'");
        var tool = PlainWord(words[3], "tool");
        var toolVersion = PlainWord(words[4], "tool-version");
        var (requirement, bytes) = Load(words[0], Text.Small, Requirement.Read);
        var build = Files.Fingerprint(words[1]);
        return Encoding.UTF8.GetBytes(
            new Evidence(requirement.Id, Fingerprint(bytes), build, passed, tool, toolVersion).Write());
    }

    private static string PlainWord(byte[] word, string name)
    {
        var text = Text.Decode(word) ?? throw new StopException(Exit.Usage, $"{name}: it is not UTF-8");
        return Text.PlainFault(text) is { } fault ? throw new StopException(Exit.Usage, $"{name}: {fault}") : text;
    }

    /// <summary>chips receipt &lt;requirement&gt; &lt;build&gt; &lt;evidence&gt;</summary>
    public static byte[] Receipt(byte[][] words)
    {
        var (requirement, requirementBytes) = Load(words[0], Text.Small, Requirement.Read);
        var (evidence, evidenceBytes) = Load(words[2], Text.Small, Evidence.Read);
        var build = Files.Fingerprint(words[1]);
        var no = Disagreements(evidence, requirement.Id, Fingerprint(requirementBytes), build, "evidence");
        if (!evidence.Passed) no.Add("verdict: the evidence says 'fail'");
        StopWhenNo(no);
        return [.. Encoding.UTF8.GetBytes(Evidence.ReceiptLine), .. evidenceBytes];
    }

    /// <summary>chips verify-receipt &lt;receipt&gt; &lt;signature&gt; &lt;signers&gt;</summary>
    public static byte[] VerifyReceipt(byte[][] words)
    {
        var receipt = LoadReceipt(words[0]).Bytes;
        var signature = Load(words[1], Text.Small, SshSignature.Read).Document;
        var signers = Load(words[2], Text.Small, Signer.ReadList).Document;
        var name = WhoSignedReceipt(receipt, signature, signers, out var reason)
            ?? throw new StopException(Exit.Fail, $"chips: {reason}");
        return SignedOutput(name, receipt);
    }

    /// <summary>chips check &lt;requirement&gt; &lt;build&gt; &lt;receipt&gt; &lt;signature&gt; &lt;signers&gt;</summary>
    public static byte[] Check(byte[][] words)
    {
        var (requirement, requirementBytes) = Load(words[0], Text.Small, Requirement.Read);
        var (evidence, receipt) = LoadReceipt(words[2]);
        var signature = Load(words[3], Text.Small, SshSignature.Read).Document;
        var signers = Load(words[4], Text.Small, Signer.ReadList).Document;
        var build = Files.Fingerprint(words[1]);
        // All five files are read, so from here on the answer is yes or no.
        var no = Disagreements(evidence, requirement.Id, Fingerprint(requirementBytes), build, "receipt");
        var name = WhoSignedReceipt(receipt, signature, signers, out var reason);
        if (name is null) no.Add($"signature: {reason}");
        StopWhenNo(no);
        return SignedOutput(name!, receipt);
    }

    private delegate T Reader<T>(ReadOnlySpan<byte> bytes);

    /// <summary>A document, and the exact bytes that it comes from. chips never reads the file again.</summary>
    private static (T Document, byte[] Bytes) Load<T>(byte[] name, int limit, Reader<T> read)
    {
        var bytes = Files.ReadSmall(name, limit);
        try
        {
            return (read(bytes), bytes);
        }
        catch (RefusedException e)
        {
            throw StopException.NoAnswer(name, e.Line, e.Message);
        }
    }

    private static (Evidence Document, byte[] Bytes) LoadReceipt(byte[] name) =>
        Load(name, Text.Small + Evidence.ReceiptLine.Length, Evidence.ReadReceipt);

    /// <summary>The points that do not agree, one text for each.</summary>
    private static List<string> Disagreements(Evidence evidence, string id, string sha256, string build, string source)
    {
        var no = new List<string>();
        if (evidence.Requirement != id) no.Add($"requirement: the {source} is for another id");
        else if (evidence.RequirementSha256 != sha256) no.Add($"requirement: the {source} is for another text of this requirement");
        if (evidence.BuildSha256 != build) no.Add($"build: the {source} is for another build");
        return no;
    }

    private static void StopWhenNo(List<string> no)
    {
        if (no.Count > 0) throw new StopException(Exit.Fail, string.Join('\n', no));
    }

    /// <summary>Who signed these bytes, for the purpose of a receipt.</summary>
    private static string? WhoSignedReceipt(byte[] receipt, SshSignature signature, IReadOnlyList<Signer> signers, out string reason) =>
        signature.WhoSigned(CryptographicOperations.HashData(signature.Hash, receipt), signers, "chips-receipt"u8, out reason);

    private static byte[] SignedOutput(string name, byte[] receipt) => [.. Line($"signer: {name}"), .. receipt];

    private static string Fingerprint(byte[] bytes) => Convert.ToHexStringLower(SHA256.HashData(bytes));

    private static byte[] Line(string text) => Encoding.UTF8.GetBytes(text + "\n");
}
