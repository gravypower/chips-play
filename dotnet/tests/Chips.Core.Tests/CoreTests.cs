using System.Security.Cryptography;
using System.Text;
using Xunit;

namespace Chips.Core.Tests;

/// <summary>Tests of the small parts. The cases in days/ test the full program from outside.</summary>
public class CoreTests
{
    private const string Sha = "064bc3ebfc25c5ed1a97015a61e28a4922851a8fac2470125c81a037a50921a3";

    private static byte[] Bytes(string text) => Encoding.UTF8.GetBytes(text);

    private static Evidence Sample(bool passed) => new("RQ-one-door", Sha, Sha, passed, "door-test", "2.1.0");

    private static int RefusedLine(Action read) => Assert.Throws<RefusedException>(read).Line;

    [Theory]
    [InlineData("RQ-a", true)]
    [InlineData("RQ-one-door-2", true)]
    [InlineData("", false)]
    [InlineData("RQ-", false)]
    [InlineData("RQ--a", false)]
    [InlineData("RQ-a-", false)]
    [InlineData("RQ-A", false)]
    [InlineData("rq-a", false)]
    [InlineData("RQ-é", false)]
    public void AnIdHasOneForm(string id, bool good) => Assert.Equal(good, Text.IsRequirementId(id));

    [Theory]
    [InlineData("a:b")]
    [InlineData("a#b")]
    [InlineData("it's 'x'")]
    [InlineData("😀")]
    public void ATitleCanHaveHarmlessMarks(string title) => Assert.Null(Text.PlainFault(title));

    [Theory]
    [InlineData("")]
    [InlineData(" a")]
    [InlineData("a ")]
    [InlineData("a:")]
    [InlineData("- a")]
    [InlineData("a: b")]
    [InlineData("a #b")]
    [InlineData("a\tb")]
    [InlineData("a\nb")]
    [InlineData("a\rb")]
    [InlineData("a\u0085b")]
    [InlineData("a\u2028b")]
    [InlineData("\uFEFFa")]
    public void ATitleThatYamlReadsInAnotherWayIsWrong(string title) => Assert.NotNull(Text.PlainFault(title));

    // xUnit cannot give these two to a test as data, because they are not characters.
    [Fact]
    public void ATitleHasNoNoncharacter()
    {
        Assert.NotNull(Text.PlainFault("a\uFFFE"));
        Assert.NotNull(Text.PlainFault("a\uFFFF"));
    }

    [Theory]
    [InlineData("", 1)]
    [InlineData("---\r", 1)]
    [InlineData("---\nid: RQ-a\nid: RQ-b\n---\nx", 3)]
    [InlineData("---\nid: RQ-a\ntitle: T\n--- \nx", 4)]
    [InlineData("---\nid: RQ-a\ntitle: T\n", 0)]
    [InlineData("---\nid: RQ-a\n---\nx", 0)]
    [InlineData("---\nid: RQ-a\ntitle: T\n---\n \t\r\n", 0)]
    public void ARefusalNamesTheFirstWrongLine(string text, int line) =>
        Assert.Equal(line, RefusedLine(() => Requirement.Read(Bytes(text))));

    [Fact]
    public void ARequirementCanHaveTheLineEndsOfWindows() =>
        Assert.Equal(new Requirement("RQ-a", "T"), Requirement.Read(Bytes("---\r\ntitle: T\r\nid: RQ-a\r\n---\r\nx")));

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void EvidenceReadsBackTheSame(bool passed) =>
        Assert.Equal(Sample(passed), Evidence.Read(Bytes(Sample(passed).Write())));

    [Fact]
    public void WrongEvidenceIsWrongAtTheRightLine()
    {
        var text = Sample(true).Write();
        Assert.Equal(1, RefusedLine(() => Evidence.Read([])));
        Assert.Equal(1, RefusedLine(() => Evidence.Read(Bytes(text.ReplaceLineEndings("\r\n")))));
        Assert.Equal(4, RefusedLine(() => Evidence.Read(Bytes(text.Replace("pass", "Pass", StringComparison.Ordinal)))));
        Assert.Equal(6, RefusedLine(() => Evidence.Read(Bytes(text[..^1]))));
        Assert.Equal(7, RefusedLine(() => Evidence.Read(Bytes(text + "\n"))));
        Assert.Equal(0, RefusedLine(() => Evidence.Read([0xff])));
    }

    [Fact]
    public void AReceiptHasSevenLinesAndTheVerdictPass()
    {
        var good = Evidence.ReceiptLine + Sample(true).Write();
        Assert.Equal(Sample(true), Evidence.ReadReceipt(Bytes(good)));
        Assert.Equal(1, RefusedLine(() => Evidence.ReadReceipt([])));
        Assert.Equal(5, RefusedLine(() => Evidence.ReadReceipt(Bytes(Evidence.ReceiptLine + Sample(false).Write()))));
        Assert.Equal(8, RefusedLine(() => Evidence.ReadReceipt(Bytes(good + "\n"))));
    }

    [Theory]
    [InlineData("QQ==", true)]
    [InlineData("QUI=", true)]
    [InlineData("QQ", false)]
    [InlineData("QR==", false)]
    [InlineData("Q Q==", false)]
    [InlineData("QQ==QQ==", false)]
    [InlineData("QQ_=", false)]
    public void Base64HasOneForm(string text, bool good)
    {
        if (good) Assert.NotEmpty(SshSignature.UndoBase64(text));
        else Assert.Throws<RefusedException>(() => SshSignature.UndoBase64(text));
    }

    [Fact]
    public void TheSignedBytesHaveTheFormOfOpenSsh() =>
        Assert.Equal(
            "SSHSIG\0\0\0\u0001g\0\0\0\0\0\0\0\u0006sha256\0\0\0\u0002ab",
            Encoding.ASCII.GetString(SshSignature.SignedBytes("g"u8, HashAlgorithmName.SHA256, "ab"u8)));

    [Fact]
    public void AListWithOnlyCommentsHasNoSigner() => Assert.Empty(Signer.ReadList(Bytes("\n  # nobody\r\n\t\n")));
}
