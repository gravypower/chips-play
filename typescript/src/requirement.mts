import { decodeDocument, isRequirementId, LineReader, plainFault, Refused, SMALL } from "./text.mjs";

/** What chips takes from the header of a requirement. */
export interface Requirement {
  readonly id: string;
  readonly title: string;
}

/** Reads a requirement. It stops at the first line that is wrong. */
export function readRequirement(bytes: Buffer): Requirement {
  const lines = new LineReader(decodeDocument(bytes, SMALL));
  if (lines.next() !== "---") throw new Refused(1, "the first line is not '---'");

  let id: string | undefined;
  let title: string | undefined;
  while (true) {
    if (lines.atEnd) throw new Refused(0, "the header has no last line '---'");
    const line = lines.next();
    if (line === "---") break;
    if (line.startsWith("id: ")) {
      if (id !== undefined) throw new Refused(lines.number, "this is a second id");
      id = line.slice(4);
      if (!isRequirementId(id)) {
        throw new Refused(lines.number, "the id is not 'RQ-' and words of a-z and 0-9 with one '-' between them");
      }
    } else if (line.startsWith("title: ")) {
      if (title !== undefined) throw new Refused(lines.number, "this is a second title");
      title = line.slice(7);
      const fault = plainFault(title);
      if (fault !== undefined) throw new Refused(lines.number, `the title is wrong: ${fault}`);
    } else {
      throw new Refused(lines.number, "this is not 'id: <id>', 'title: <title>' or '---'");
    }
  }

  if (id === undefined) throw new Refused(0, "the header has no id");
  if (title === undefined) throw new Refused(0, "the header has no title");
  if (!/[^ \t\r\n]/.test(lines.rest)) throw new Refused(0, "there is no text after the header");
  return { id, title };
}
