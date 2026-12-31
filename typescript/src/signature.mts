/**
 * A signature file, as `ssh-keygen -Y sign` makes it, and the list of signers. The code that reads the
 * formats is here. The mathematics is that of OpenSSL, which is a part of Node.
 */

import { createPublicKey, verify } from "node:crypto";
import { decodeDocument, LineReader, Refused, SMALL } from "./text.mjs";

/** The two hashes that an SSH signature can name. */
export type HashName = "sha256" | "sha512";

/** One SSH signature. It is only read, and not checked. */
export interface Signature {
  readonly key: Buffer;
  readonly purpose: Buffer;
  /** The hash of the signed file that the signature needs. */
  readonly hash: HashName;
  readonly value: Buffer;
}

/** One key of the list of signers, and the name of its person. */
export interface Signer {
  readonly name: string;
  readonly key: Buffer;
}

/** The name of the signer as the list has it, or the reason for a no. */
export type Answer = { readonly signer: string } | { readonly no: string };

/** Reads a signature file. It must have exactly one clear signature. */
export function readSignature(file: Buffer): Signature {
  const lines = new LineReader(decodeDocument(file, SMALL));
  if (lines.next() !== "-----BEGIN SSH SIGNATURE-----") {
    throw new Refused(0, "the first line is not that of a signature");
  }
  const base64: string[] = [];
  while (true) {
    if (lines.atEnd) throw new Refused(0, "the last line of a signature is missing");
    const line = lines.next();
    if (line === "-----END SSH SIGNATURE-----") break;
    if (line === "") throw new Refused(0, "it has an empty line");
    base64.push(line);
  }
  if (!lines.atEnd) throw new Refused(0, "there is text after the signature");
  if (base64.length === 0) throw new Refused(0, "there is nothing between the first and the last line");

  const bytes = undoBase64(base64.join(""));
  const start = Buffer.from("SSHSIG\0\0\0\x01", "latin1");
  if (!bytes.subarray(0, start.length).equals(start)) {
    throw new Refused(0, "it is not an SSH signature of version 1");
  }
  const parts = new PartReader(bytes.subarray(start.length));
  const key = readPair(parts.next(), 32);
  const purpose = parts.next();
  if (parts.next().length !== 0) throw new Refused(0, "the reserved part is not empty");
  const hash = parts.next().toString("latin1");
  if (hash !== "sha256" && hash !== "sha512") throw new Refused(0, "the hash is not sha256 or sha512");
  const value = readPair(parts.next(), 64);
  if (!parts.atEnd) throw new Refused(0, "there are bytes after the last part");
  return { key, purpose, hash, value };
}

/** Reads the list. One wrong line, or one key two times, is wrong for the full list. */
export function readSigners(file: Buffer): Signer[] {
  const lines = new LineReader(decodeDocument(file, SMALL));
  const signers = new Map<string, Signer>();
  while (!lines.atEnd) {
    const [name, type, base64] = lines.next().split(/[ \t]+/).filter((word) => word !== "");
    if (name === undefined || name.startsWith("#")) continue;
    if (!/^[A-Za-z0-9._\-+@]+$/.test(name)) {
      throw new Refused(lines.number, "the name has a character that a name cannot have");
    }
    if (type !== "ssh-ed25519") throw new Refused(lines.number, "the word after the name is not ssh-ed25519");
    let key: Buffer;
    try {
      key = readPair(undoBase64(base64 ?? ""), 32);
    } catch (error) {
      throw error instanceof Refused ? new Refused(lines.number, error.message) : error;
    }
    const hex = key.toString("hex");
    if (signers.has(hex)) throw new Refused(lines.number, "this key is there two times");
    signers.set(hex, { name, key });
  }
  return [...signers.values()];
}

/**
 * The one place that says yes to a signature. `digest` is the hash of the signed file, of the kind that
 * the signature names.
 */
export function whoSigned(signature: Signature, digest: Buffer, signers: readonly Signer[], purpose: Buffer): Answer {
  if (!signature.purpose.equals(purpose)) return { no: "the signature is for another purpose" };
  const signer = signers.find((one) => one.key.equals(signature.key));
  if (signer === undefined) return { no: "the key of the signature is not in the list of signers" };

  // Node takes a key only in a container. These bytes say that 32 bytes of Ed25519 come next (RFC 8410).
  const container = Buffer.concat([Buffer.from("302a300506032b6570032100", "hex"), signature.key]);
  const key = createPublicKey({ key: container, format: "der", type: "spki" });
  // Only the boolean true is a yes.
  return verify(null, signedBytes(purpose, signature.hash, digest), key, signature.value) === true
    ? { signer: signer.name }
    : { no: "the signature is not good for these bytes" };
}

/** The bytes that the person signed for a file with this hash. */
export function signedBytes(purpose: Buffer, hash: HashName, digest: Buffer): Buffer {
  const parts = [purpose, Buffer.alloc(0), Buffer.from(hash), digest].flatMap((part) => {
    const length = Buffer.alloc(4);
    length.writeUInt32BE(part.length);
    return [length, part];
  });
  return Buffer.concat([Buffer.from("SSHSIG"), ...parts]);
}

/**
 * Undoes base64. The decoder of Node skips what it does not know. So chips writes the bytes as base64
 * again, and the two texts must be the same.
 */
export function undoBase64(text: string): Buffer {
  const bytes = Buffer.from(text, "base64");
  if (bytes.toString("base64") !== text) throw new Refused(0, "the base64 is wrong");
  return bytes;
}

/** Two parts, `ssh-ed25519` and so many bytes, with nothing after them. */
function readPair(bytes: Buffer, size: number): Buffer {
  const parts = new PartReader(bytes);
  if (parts.next().toString("latin1") !== "ssh-ed25519") throw new Refused(0, "the type is not ssh-ed25519");
  const value = parts.next();
  if (value.length !== size) throw new Refused(0, "the key or the signature has a wrong length");
  if (!parts.atEnd) throw new Refused(0, "there are bytes after the key or the signature");
  return value;
}

/** Takes one part of the SSH format after the other: its length in four bytes, the largest first, and its bytes. */
class PartReader {
  #rest: Buffer;

  constructor(bytes: Buffer) {
    this.#rest = bytes;
  }

  get atEnd(): boolean {
    return this.#rest.length === 0;
  }

  next(): Buffer {
    if (this.#rest.length < 4) throw new Refused(0, "a part is cut off");
    const stop = 4 + this.#rest.readUInt32BE();
    if (stop > this.#rest.length) throw new Refused(0, "a part is cut off");
    const part = this.#rest.subarray(4, stop);
    this.#rest = this.#rest.subarray(stop);
    return part;
  }
}
