/**
 * The commands of days 1 to 8. Each one gives its full output at the end, or stops. So standard output
 * stays empty when there is no yes.
 */

import { createHash } from "node:crypto";
import { type Evidence, readEvidence, readReceipt, RECEIPT_LIMIT, RECEIPT_LINE, writeEvidence } from "./evidence.mjs";
import { fingerprintFile, hashFile, readSmall } from "./files.mjs";
import { readRequirement } from "./requirement.mjs";
import { type Answer, readSignature, readSigners, type Signature, type Signer, whoSigned } from "./signature.mjs";
import { Exit, noAnswer, Stop } from "./stop.mjs";
import { decode, plainFault, Refused, SMALL } from "./text.mjs";

/** So many words, and the same number in the type. */
type Words<N extends number, All extends Buffer[] = []> = All["length"] extends N ? All : Words<N, [...All, Buffer]>;

export interface Command {
  readonly name: string;
  readonly words: string;
  readonly summary: string;
  /** Runs the command. It gives nothing when the number of words is wrong. */
  readonly run: (words: Buffer[]) => Buffer | undefined;
}

function command<N extends number>(
  name: string,
  words: string,
  summary: string,
  count: N,
  run: (words: Words<N>) => Buffer,
): Command {
  const fits = (all: Buffer[]): all is Buffer[] & Words<N> => all.length === count;
  return { name, words, summary, run: (all) => (fits(all) ? run(all) : undefined) };
}

export const COMMANDS: readonly Command[] = [
  command("hash", "<file>", "Print the fingerprint of a file", 1, ([file]) => line(fingerprintFile(file))),
  {
    name: "hash-list",
    words: "<file>...",
    summary: "Print one fingerprint for many files",
    run: (names) => (names.length === 0 ? undefined : hashList(names)),
  },
  command("verify", "<file> <signature> <signers> <purpose>", "Say who signed a file", 4, verify),
  command("read", "<file>", "Print the id and the title of a requirement", 1, ([file]) => {
    const { id, title } = load(file, SMALL, readRequirement).document;
    return line(`${id}  ${title}`);
  }),
  command("evidence", "<requirement> <build> <verdict> <tool> <tool-version>", "Write an item of evidence", 5, evidence),
  command("receipt", "<requirement> <build> <evidence>", "Write a receipt when all three agree", 3, receipt),
  command("verify-receipt", "<receipt> <signature> <signers>", "Say who signed a receipt", 3, verifyReceipt),
  command("check", "<requirement> <build> <receipt> <signature> <signers>", "Say if a receipt is still true", 5, check),
];

function hashList(words: readonly Buffer[]): Buffer {
  const usage = "Usage: chips hash-list <file>...";
  for (const name of words) {
    const fault = nameFault(name);
    if (fault !== undefined) throw new Stop(Exit.usage, `chips: ${fault}. ${usage}`);
  }
  const names = words.toSorted(Buffer.compare);
  if (names.some((name, i) => names[i - 1]?.equals(name))) {
    throw new Stop(Exit.usage, `chips: a name is there two times. ${usage}`);
  }
  const list = createHash("sha256");
  for (const name of names) list.update(`${fingerprintFile(name)}  `).update(name).update("\n");
  return line(list.digest("hex"));
}

function nameFault(name: Buffer): string | undefined {
  const text = decode(name);
  if (text === undefined) return "a name is not UTF-8";
  if (text === "") return "a name is empty";
  return /[\n\r\\]/.test(text) ? "a name has a line end or a '\\' in it" : undefined;
}

function verify([file, signatureFile, signersFile, purpose]: Words<4>): Buffer {
  if (purpose.length === 0) throw new Stop(Exit.usage, "Usage: chips verify <file> <signature> <signers> <purpose>");
  const signature = load(signatureFile, SMALL, readSignature).document;
  const signers = load(signersFile, SMALL, readSigners).document;
  return line(yes(whoSigned(signature, hashFile(file, signature.hash), signers, purpose)));
}

function evidence([requirementFile, buildFile, verdictWord, toolWord, versionWord]: Words<5>): Buffer {
  const verdict = verdictWord.toString("latin1");
  if (verdict !== "pass" && verdict !== "fail") throw new Stop(Exit.usage, "verdict: it is not 'pass' or 'fail'");
  const tool = plainWord(toolWord, "tool");
  const toolVersion = plainWord(versionWord, "tool-version");
  const requirement = load(requirementFile, SMALL, readRequirement);
  return Buffer.from(
    writeEvidence({
      requirement: requirement.document.id,
      requirementSha256: fingerprint(requirement.bytes),
      buildSha256: fingerprintFile(buildFile),
      verdict,
      tool,
      toolVersion,
    }),
  );
}

function plainWord(word: Buffer, name: string): string {
  const text = decode(word);
  if (text === undefined) throw new Stop(Exit.usage, `${name}: it is not UTF-8`);
  const fault = plainFault(text);
  if (fault !== undefined) throw new Stop(Exit.usage, `${name}: ${fault}`);
  return text;
}

function receipt([requirementFile, buildFile, evidenceFile]: Words<3>): Buffer {
  const requirement = load(requirementFile, SMALL, readRequirement);
  const { document, bytes } = load(evidenceFile, SMALL, readEvidence);
  const build = fingerprintFile(buildFile);
  const no = disagreements(document, requirement.document.id, fingerprint(requirement.bytes), build, "evidence");
  if (document.verdict !== "pass") no.push("verdict: the evidence says 'fail'");
  stopWhenNo(no);
  return Buffer.concat([Buffer.from(RECEIPT_LINE), bytes]);
}

function verifyReceipt([receiptFile, signatureFile, signersFile]: Words<3>): Buffer {
  const { bytes } = load(receiptFile, RECEIPT_LIMIT, readReceipt);
  const signature = load(signatureFile, SMALL, readSignature).document;
  const signers = load(signersFile, SMALL, readSigners).document;
  return signedOutput(yes(whoSignedReceipt(bytes, signature, signers)), bytes);
}

function check([requirementFile, buildFile, receiptFile, signatureFile, signersFile]: Words<5>): Buffer {
  const requirement = load(requirementFile, SMALL, readRequirement);
  const { document, bytes } = load(receiptFile, RECEIPT_LIMIT, readReceipt);
  const signature = load(signatureFile, SMALL, readSignature).document;
  const signers = load(signersFile, SMALL, readSigners).document;
  const build = fingerprintFile(buildFile);
  // All five files are read, so from here on the answer is yes or no.
  const no = disagreements(document, requirement.document.id, fingerprint(requirement.bytes), build, "receipt");
  const answer = whoSignedReceipt(bytes, signature, signers);
  if ("no" in answer) no.push(`signature: ${answer.no}`);
  stopWhenNo(no);
  return signedOutput(yes(answer), bytes);
}

/** A document, and the exact bytes that it comes from. chips never reads the file again. */
function load<T>(name: Buffer, limit: number, read: (bytes: Buffer) => T): { document: T; bytes: Buffer } {
  const bytes = readSmall(name, limit);
  try {
    return { document: read(bytes), bytes };
  } catch (error) {
    throw error instanceof Refused ? noAnswer(name, error.line, error.message) : error;
  }
}

/** The points that do not agree, one text for each. */
function disagreements(evidence: Evidence, id: string, sha256: string, build: string, source: string): string[] {
  const no: string[] = [];
  if (evidence.requirement !== id) no.push(`requirement: the ${source} is for another id`);
  else if (evidence.requirementSha256 !== sha256) {
    no.push(`requirement: the ${source} is for another text of this requirement`);
  }
  if (evidence.buildSha256 !== build) no.push(`build: the ${source} is for another build`);
  return no;
}

function stopWhenNo(no: readonly string[]): void {
  if (no.length > 0) throw new Stop(Exit.fail, no.join("\n"));
}

/** Who signed these bytes, for the purpose of a receipt. */
function whoSignedReceipt(receipt: Buffer, signature: Signature, signers: readonly Signer[]): Answer {
  const digest = createHash(signature.hash).update(receipt).digest();
  return whoSigned(signature, digest, signers, Buffer.from("chips-receipt"));
}

/** The name of the signer. It stops when the answer is no. */
function yes(answer: Answer): string {
  if ("no" in answer) throw new Stop(Exit.fail, `chips: ${answer.no}`);
  return answer.signer;
}

function signedOutput(name: string, receipt: Buffer): Buffer {
  return Buffer.concat([line(`signer: ${name}`), receipt]);
}

function fingerprint(bytes: Buffer): string {
  return createHash("sha256").update(bytes).digest("hex");
}

function line(text: string): Buffer {
  return Buffer.from(`${text}\n`);
}
