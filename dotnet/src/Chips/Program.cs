using System.Text;

namespace Chips;

/// <summary>The command line of chips, and the list of commands that are in this build.</summary>
internal static class Program
{
    private sealed record Command(string Name, string Words, string Summary, Func<byte[][], byte[]> Run)
    {
        public string Usage => $"chips {Name} {Words}";

        /// <summary>True when the number of words is right. Only a word with "..." can be there more times.</summary>
        public bool Takes(byte[][] words) =>
            Words.EndsWith("...", StringComparison.Ordinal) ? words.Length > 0 : words.Length == Words.Split(' ').Length;
    }

    private static readonly Command[] All =
    [
        new("hash", "<file>", "Print the fingerprint of a file", Commands.Hash),
        new("hash-list", "<file>...", "Print one fingerprint for many files", Commands.HashList),
        new("verify", "<file> <signature> <signers> <purpose>", "Say who signed a file", Commands.Verify),
        new("read", "<file>", "Print the id and the title of a requirement", Commands.Read),
        new("evidence", "<requirement> <build> <verdict> <tool> <tool-version>", "Write an item of evidence", Commands.WriteEvidence),
        new("receipt", "<requirement> <build> <evidence>", "Write a receipt when all three agree", Commands.Receipt),
        new("verify-receipt", "<receipt> <signature> <signers>", "Say who signed a receipt", Commands.VerifyReceipt),
        new("check", "<requirement> <build> <receipt> <signature> <signers>", "Say if a receipt is still true", Commands.Check),
    ];

    private static int Main(string[] args)
    {
        try
        {
            // An answer that did not reach the reader is not an answer.
            Write(1, Run(RawWords(args)));
            return (int)Exit.Pass;
        }
        catch (StopException stop)
        {
            WriteError(stop.Output);
            return (int)stop.Exit;
        }
        catch (IOException e)
        {
            WriteError(Encoding.UTF8.GetBytes($"chips: {e.Message}\n"));
            return (int)Exit.Error;
        }
    }

    private static byte[] Run(byte[][] args)
    {
        if (args.Length == 0) throw new StopException(Exit.Usage, "chips: no command. See 'chips --help'.");
        var name = Encoding.UTF8.GetString(args[0]);
        if (name == "--help") return Encoding.UTF8.GetBytes(Help());
        if (name == "--version") return Encoding.UTF8.GetBytes($"chips {typeof(Program).Assembly.GetName().Version!.ToString(3)}\n");

        var command = Array.Find(All, c => c.Name == name)
            ?? throw new StopException(Exit.Usage, $"chips: this build has no command '{name}'. See 'chips --help'.");
        var words = args[1..];
        if (words.Length == 1 && words[0].AsSpan().SequenceEqual("--help"u8))
            return Encoding.UTF8.GetBytes($"Usage: {command.Usage}\n\n{command.Summary}.\n");
        var emptyPurpose = command.Name == "verify" && words.Length == 4 && words[3].Length == 0;
        if (!command.Takes(words) || emptyPurpose) throw new StopException(Exit.Usage, $"Usage: {command.Usage}");
        return command.Run(words);
    }

    private static string Help()
    {
        var text = new StringBuilder("Usage: chips <command> [arguments]\n\nCommands of this build:\n");
        foreach (var command in All) text.Append($"  {command.Usage}\n      {command.Summary}\n");
        return text.ToString();
    }

    /// <summary>
    /// The words as bytes. .NET puts U+FFFD in the place of each byte that is not UTF-8. When that
    /// character is there, Linux still has the words as the person typed them.
    /// </summary>
    private static byte[][] RawWords(string[] args)
    {
        if (!OperatingSystem.IsLinux() || !args.Any(a => a.Contains('\uFFFD')))
            return Array.ConvertAll(args, Encoding.UTF8.GetBytes);
        var line = File.ReadAllBytes("/proc/self/cmdline");
        var all = new List<byte[]>();
        for (var at = 0; at < line.Length;)
        {
            var stop = Array.IndexOf(line, (byte)0, at);
            if (stop < 0) stop = line.Length;
            all.Add(line[at..stop]);
            at = stop + 1;
        }
        // The program itself comes first, and also `dotnet` when somebody starts chips with it.
        return [.. all[^args.Length..]];
    }

    private static void Write(int descriptor, byte[] bytes)
    {
        if (OperatingSystem.IsLinux())
        {
            Native.WriteAll(descriptor, bytes);
            return;
        }
        using var stream = descriptor == 1 ? Console.OpenStandardOutput() : Console.OpenStandardError();
        stream.Write(bytes);
        stream.Flush();
    }

    private static void WriteError(byte[] bytes)
    {
        try
        {
            Write(2, bytes);
        }
        catch (IOException)
        {
            // When standard error is closed too, the exit code still says it.
        }
    }
}
