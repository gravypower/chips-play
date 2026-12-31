using System.Text;

namespace Chips;

/// <summary>How a command ended. The number is the exit code of the process.</summary>
internal enum Exit
{
    /// <summary>The command did its work, and the answer is yes.</summary>
    Pass = 0,

    /// <summary>The command did its work, and the answer is no.</summary>
    Fail = 1,

    /// <summary>The command line is wrong. Nothing was done.</summary>
    Usage = 2,

    /// <summary>chips could not do the work, so there is no answer.</summary>
    Error = 3,
}

/// <summary>
/// A command stops with no yes. The message is bytes, because the name of a file can have bytes that are
/// not UTF-8.
/// </summary>
internal sealed class StopException(Exit exit, byte[] output) : Exception
{
    public Exit Exit { get; } = exit;

    public byte[] Output { get; } = output;

    public StopException(Exit exit, string message)
        : this(exit, Encoding.UTF8.GetBytes(message + "\n"))
    {
    }

    /// <summary>A file with no answer: "file: reason", or "file:line: reason".</summary>
    public static StopException NoAnswer(byte[] name, int line, string reason) =>
        new(Exit.Error, [.. name, .. Encoding.UTF8.GetBytes(line > 0 ? $":{line}: {reason}\n" : $": {reason}\n")]);
}
