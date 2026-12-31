/** Tests of the small parts. The cases in `days/` test the full program from outside. */

import assert from "node:assert/strict";
import { test } from "node:test";
import { type Evidence, readEvidence, readReceipt, RECEIPT_LINE, writeEvidence } from "../src/evidence.mjs";
import { readRequirement } from "../src/requirement.mjs";
import { readSigners, signedBytes, undoBase64 } from "../src/signature.mjs";
import { isRequirementId, plainFault, Refused } from "../src/text.mjs";

const SHA = "064bc3ebfc25c5ed1a97015a61e28a4922851a8fac2470125c81a037a50921a3";
const SAMPLE: Evidence = {
  requirement: "RQ-one-door",
  requirementSha256: SHA,
  buildSha256: SHA,
  verdict: "pass",
  tool: "door-test",
  toolVersion: "2.1.0",
};

/** The line that a reader refuses. */
function refusedLine(read: (bytes: Buffer) => unknown, text: string | Buffer): number {
  try {
    read(Buffer.from(text as string));
  } catch (error) {
    if (error instanceof Refused) return error.line;
    throw error;
  }
  return assert.fail(`it accepts ${JSON.stringify(text)}`);
}

test("an id has one form", () => {
  for (const id of ["RQ-a", "RQ-one-door-2"]) assert.ok(isRequirementId(id), id);
  for (const id of ["", "RQ-", "RQ--a", "RQ-a-", "RQ-A", "rq-a", "RQ-é", "RQ-a\n"]) assert.ok(!isRequirementId(id), id);
});

test("a very long id does not use up the stack", () => {
  assert.ok(isRequirementId(`RQ${"-a".repeat(500_000)}`));
  assert.ok(isRequirementId(`RQ-${"a".repeat(1_000_000)}`));
  assert.ok(!isRequirementId(`RQ${"-a".repeat(500_000)}!`));
});

test("a title can have harmless marks", () => {
  for (const title of ["a:b", "a#b", "it's 'x'", "😀"]) assert.equal(plainFault(title), undefined, title);
});

test("a title that YAML reads in another way is wrong", () => {
  const starts = [..."-?:,[]{}#&*!|>'\"%@`"].map((mark) => `${mark}a`);
  const marks = [..."\t\n\r\0\x7f\u0085\u2028\u2029\uFEFF\uFFFE\uFFFF"].map((mark) => `a${mark}b`);
  for (const title of ["", " a", "a ", "a:", "a: b", "a #b", ...starts, ...marks]) {
    assert.notEqual(plainFault(title), undefined, JSON.stringify(title));
  }
});

test("a refusal names the first wrong line", () => {
  for (const [text, line] of [
    ["", 1],
    ["---\r", 1],
    ["\uFEFF---\nid: RQ-a\ntitle: T\n---\nx", 1],
    ["---\nid: RQ-a\nid: RQ-b\n---\nx", 3],
    ["---\nid: RQ-a\ntitle: T\n--- \nx", 4],
    ["---\nid: RQ-a\ntitle: T\n", 0],
    ["---\nid: RQ-a\n---\nx", 0],
    ["---\nid: RQ-a\ntitle: T\n---\n \t\r\n", 0],
  ] as const) {
    assert.equal(refusedLine(readRequirement, text), line, JSON.stringify(text));
  }
});

test("a requirement can have the line ends of Windows", () => {
  const text = "---\r\ntitle: T\r\nid: RQ-a\r\n---\r\nx";
  assert.deepEqual(readRequirement(Buffer.from(text)), { id: "RQ-a", title: "T" });
});

test("evidence reads back the same", () => {
  for (const verdict of ["pass", "fail"] as const) {
    const evidence = { ...SAMPLE, verdict };
    assert.deepEqual(readEvidence(Buffer.from(writeEvidence(evidence))), evidence);
  }
});

test("wrong evidence is wrong at the right line", () => {
  const text = writeEvidence(SAMPLE);
  assert.equal(refusedLine(readEvidence, ""), 1);
  assert.equal(refusedLine(readEvidence, text.replaceAll("\n", "\r\n")), 1);
  assert.equal(refusedLine(readEvidence, text.replace("pass", "Pass")), 4);
  assert.equal(refusedLine(readEvidence, text.slice(0, -1)), 6);
  assert.equal(refusedLine(readEvidence, `${text}\n`), 7);
  assert.equal(refusedLine(readEvidence, Buffer.from([0xff])), 0);
});

test("a receipt has seven lines and the verdict pass", () => {
  const good = RECEIPT_LINE + writeEvidence(SAMPLE);
  assert.deepEqual(readReceipt(Buffer.from(good)), SAMPLE);
  assert.equal(refusedLine(readReceipt, ""), 1);
  assert.equal(refusedLine(readReceipt, good.replace("pass", "fail")), 5);
  assert.equal(refusedLine(readReceipt, `${good}\n`), 8);
});

test("base64 has one form", () => {
  for (const [text, bytes] of [["QQ==", "A"], ["QUI=", "AB"], ["QUJD", "ABC"]] as const) {
    assert.equal(undoBase64(text).toString(), bytes);
  }
  for (const text of ["QQ", "QQ=", "QR==", "QUJ=", "Q===", "====", "Q Q==", "QQ==QQ==", "QQ_=", "__--"]) {
    assert.throws(() => undoBase64(text), Refused, text);
  }
});

test("the signed bytes have the form of OpenSSH", () => {
  const bytes = signedBytes(Buffer.from("g"), "sha256", Buffer.from("ab"));
  assert.equal(bytes.toString("latin1"), "SSHSIG\0\0\0\x01g\0\0\0\0\0\0\0\x06sha256\0\0\0\x02ab");
});

test("a list with only comments has no signer", () => {
  assert.deepEqual(readSigners(Buffer.from("\n  # nobody\r\n\t\n")), []);
});
