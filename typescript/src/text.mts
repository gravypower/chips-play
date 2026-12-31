/** The limits that several documents share. Nothing here opens a file or prints. */

import { isUtf8 } from "node:buffer";

/** The most bytes of a requirement, of evidence, of a signature file and of a list of signers. */
export const SMALL = 1024 * 1024;

/** chips refuses a document. Line 0 means that the reason is about the full file. */
export class Refused extends Error {
  readonly line: number;

  constructor(line: number, reason: string) {
    super(reason);
    this.line = line;
  }
}

/** True for 64 characters from 0 to 9 and a to f. */
export function isFingerprint(text: string): boolean {
  return /^[0-9a-f]{64}$/.test(text);
}

/** True for `RQ-` and then one or more words of a to z and 0 to 9, with one `-` between them. */
export function isRequirementId(text: string): boolean {
  // One regular expression for the full id can use too much stack when the id is very long.
  return text.startsWith("RQ-") && text.slice(3).split("-").every((word) => /^[a-z0-9]+$/.test(word));
}

/**
 * What is wrong with a title, a tool or a version, or nothing. These limits make sure that a YAML reader
 * finds the same text, and that the text stays on its own line.
 */
export function plainFault(text: string): string | undefined {
  if (text === "") return "it is empty";
  if (text.startsWith(" ") || text.endsWith(" ")) return "it starts or ends with a space";
  if (text.endsWith(":")) return "it ends with ':'";
  if (/^[-?:,[\]{}#&*!|>'"%@`]/.test(text)) return "it starts with a character that has a meaning in YAML";
  if (/[\p{Cc}\u2028\u2029\uFEFF\uFFFE\uFFFF]/u.test(text)) return "it has a control character or a line end in it";
  if (text.includes(": ")) return "it has a ':' with a space after it";
  if (text.includes(" #")) return "it has a '#' with a space before it";
  return undefined;
}

/** The bytes as text, or nothing when they are not UTF-8. It changes no character. */
export function decode(bytes: Buffer): string | undefined {
  return isUtf8(bytes) ? bytes.toString("utf8") : undefined;
}

/** A full document as text. The size and the UTF-8 come before chips reads a line. */
export function decodeDocument(bytes: Buffer, limit: number): string {
  if (bytes.length > limit) throw new Refused(0, "it is too large");
  const text = decode(bytes);
  if (text === undefined) throw new Refused(0, "it is not UTF-8");
  return text;
}

/** Takes one line after the other from a text, with the line ends of Unix or of Windows. */
export class LineReader {
  readonly #text: string;
  #at = 0;
  #number = 0;

  constructor(text: string) {
    this.#text = text;
  }

  /** The number of the line that `next` gave last. The first one is 1. */
  get number(): number {
    return this.#number;
  }

  get atEnd(): boolean {
    return this.#at === this.#text.length;
  }

  get rest(): string {
    return this.#text.slice(this.#at);
  }

  /**
   * The next line, without its line end. A return with no new line after it is not a line end, so it
   * stays in the line.
   */
  next(): string {
    this.#number++;
    const stop = this.#text.indexOf("\n", this.#at);
    const line = this.#text.slice(this.#at, stop < 0 ? undefined : stop);
    this.#at = stop < 0 ? this.#text.length : stop + 1;
    return stop >= 0 && line.endsWith("\r") ? line.slice(0, -1) : line;
  }
}
