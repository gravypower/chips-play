import { decodeDocument, isFingerprint, isRequirementId, plainFault, Refused, SMALL } from "./text.mjs";

/** The six values of an item of evidence. Each one has its limits already. */
export interface Evidence {
  readonly requirement: string;
  readonly requirementSha256: string;
  readonly buildSha256: string;
  readonly verdict: "pass" | "fail";
  readonly tool: string;
  readonly toolVersion: string;
}

/** The first line of each receipt. */
export const RECEIPT_LINE = "receipt: 1\n";

/** The most bytes of a receipt. */
export const RECEIPT_LIMIT = SMALL + RECEIPT_LINE.length;

/** The six lines, with `\n` on each system. */
export function writeEvidence(evidence: Evidence): string {
  return (
    `requirement: ${evidence.requirement}\n` +
    `requirement-sha256: ${evidence.requirementSha256}\n` +
    `build-sha256: ${evidence.buildSha256}\n` +
    `verdict: ${evidence.verdict}\n` +
    `tool: ${evidence.tool}\n` +
    `tool-version: ${evidence.toolVersion}\n`
  );
}

/** Reads evidence, and accepts only the bytes that `writeEvidence` can write. */
export function readEvidence(bytes: Buffer): Evidence {
  return readSixLines(decodeDocument(bytes, SMALL), 0);
}

/** Reads a receipt: the line `receipt: 1`, and then evidence with the verdict pass. */
export function readReceipt(bytes: Buffer): Evidence {
  const text = decodeDocument(bytes, RECEIPT_LIMIT);
  if (!text.startsWith(RECEIPT_LINE)) throw new Refused(1, "this is not the line 'receipt: 1'");
  return readSixLines(text.slice(RECEIPT_LINE.length), 1);
}

/** The one reader of the six lines. */
function readSixLines(text: string, linesBefore: number): Evidence {
  let rest = text;
  let number = linesBefore;

  const take = (name: string): string => {
    number++;
    if (rest === "") throw new Refused(number, `the line '${name}' is missing`);
    const start = `${name}: `;
    if (!rest.startsWith(start)) throw new Refused(number, `this is not the line '${name}'`);
    const stop = rest.indexOf("\n");
    if (stop < 0) throw new Refused(number, "the line has no line end");
    const value = rest.slice(start.length, stop);
    rest = rest.slice(stop + 1);
    return value;
  };
  const takeFingerprint = (name: string): string => {
    const value = take(name);
    if (!isFingerprint(value)) throw new Refused(number, "this is not a fingerprint");
    return value;
  };
  const takePlain = (name: string): string => {
    const value = take(name);
    const fault = plainFault(value);
    if (fault !== undefined) throw new Refused(number, `the value is wrong: ${fault}`);
    return value;
  };

  const requirement = take("requirement");
  if (!isRequirementId(requirement)) throw new Refused(number, "this is not the id of a requirement");
  const requirementSha256 = takeFingerprint("requirement-sha256");
  const buildSha256 = takeFingerprint("build-sha256");
  const verdict = take("verdict");
  if (verdict !== "pass" && verdict !== "fail") throw new Refused(number, "the verdict is not 'pass' or 'fail'");
  // A receipt with "fail" does not exist, so this line is wrong before chips looks at the next one.
  if (verdict === "fail" && linesBefore > 0) throw new Refused(number, "a receipt has only the verdict 'pass'");
  const tool = takePlain("tool");
  const toolVersion = takePlain("tool-version");
  if (rest !== "") throw new Refused(number + 1, "there is text after the last line");
  return { requirement, requirementSha256, buildSha256, verdict, tool, toolVersion };
}
