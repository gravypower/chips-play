namespace Chips.Core;

/// <summary>What chips takes from the header of a requirement.</summary>
public sealed record Requirement(string Id, string Title)
{
    /// <summary>Reads a requirement. It stops at the first line that is wrong.</summary>
    /// <exception cref="RefusedException">The document does not have the form of a requirement.</exception>
    public static Requirement Read(ReadOnlySpan<byte> bytes)
    {
        var lines = new LineReader(Text.DecodeDocument(bytes, Text.Small));
        if (lines.Next() is not "---") throw new RefusedException(1, "the first line is not '---'");

        string? id = null, title = null;
        while (true)
        {
            if (lines.AtEnd) throw new RefusedException(0, "the header has no last line '---'");
            var line = lines.Next();
            if (line is "---") break;
            if (line.StartsWith("id: ", StringComparison.Ordinal))
            {
                if (id is not null) throw new RefusedException(lines.Number, "this is a second id");
                id = line[4..].ToString();
                if (!Text.IsRequirementId(id))
                    throw new RefusedException(lines.Number, "the id is not 'RQ-' and words of a-z and 0-9 with one '-' between them");
            }
            else if (line.StartsWith("title: ", StringComparison.Ordinal))
            {
                if (title is not null) throw new RefusedException(lines.Number, "this is a second title");
                title = line[7..].ToString();
                if (Text.PlainFault(title) is { } fault)
                    throw new RefusedException(lines.Number, $"the title is wrong: {fault}");
            }
            else
            {
                throw new RefusedException(lines.Number, "this is not 'id: <id>', 'title: <title>' or '---'");
            }
        }

        if (id is null) throw new RefusedException(0, "the header has no id");
        if (title is null) throw new RefusedException(0, "the header has no title");
        if (!lines.Rest.ContainsAnyExcept(" \t\r\n")) throw new RefusedException(0, "there is no text after the header");
        return new Requirement(id, title);
    }
}
