#!/usr/bin/env node
/** The command line of chips. */

import { readFileSync, writeSync } from "node:fs";
import { type Command, COMMANDS } from "./commands.mjs";
import { Exit, reasonOf, Stop } from "./stop.mjs";

const VERSION = "0.0.0";

function usage(command: Command): string {
  return `chips ${command.name} ${command.words}`;
}

function run(words: Buffer[]): Buffer {
  const [first, ...rest] = words;
  if (first === undefined) throw new Stop(Exit.usage, "chips: no command. See 'chips --help'.");
  const name = first.toString("utf8");
  if (name === "--help") {
    const list = COMMANDS.map((command) => `  ${usage(command)}\n      ${command.summary}\n`);
    return Buffer.from(`Usage: chips <command> [arguments]\n\nCommands of this build:\n${list.join("")}`);
  }
  if (name === "--version") return Buffer.from(`chips ${VERSION}\n`);

  const command = COMMANDS.find((one) => one.name === name);
  if (command === undefined) {
    throw new Stop(Exit.usage, `chips: this build has no command '${name}'. See 'chips --help'.`);
  }
  if (rest.length === 1 && rest[0]?.toString("latin1") === "--help") {
    return Buffer.from(`Usage: ${usage(command)}\n\n${command.summary}.\n`);
  }
  const output = command.run(rest);
  if (output === undefined) throw new Stop(Exit.usage, `Usage: ${usage(command)}`);
  return output;
}

/**
 * The words as bytes. Node puts U+FFFD in the place of each byte that is not UTF-8. When that character
 * is there, Linux still has the words as the person typed them.
 */
function rawWords(): Buffer[] {
  const words = process.argv.slice(2);
  if (process.platform !== "linux" || !words.some((word) => word.includes("\uFFFD"))) {
    return words.map((word) => Buffer.from(word));
  }
  const line = readFileSync("/proc/self/cmdline");
  const all: Buffer[] = [];
  for (let at = 0; at < line.length; ) {
    const stop = line.indexOf(0, at);
    all.push(line.subarray(at, stop));
    at = stop + 1;
  }
  // Node and the program come first.
  return all.slice(-words.length);
}

/** Writes all the bytes to standard output (1) or standard error (2), and does not go on before that. */
function write(descriptor: 1 | 2, bytes: Buffer): void {
  for (let at = 0; at < bytes.length; ) at += writeSync(descriptor, bytes, at);
}

function main(): number {
  let output: Buffer;
  let exit: number;
  try {
    // An answer that did not reach the reader is not an answer.
    write(1, run(rawWords()));
    return Exit.pass;
  } catch (error) {
    [exit, output] =
      error instanceof Stop ? [error.exit, error.output] : [Exit.error, Buffer.from(`chips: ${reasonOf(error)}\n`)];
  }
  try {
    write(2, output);
  } catch {
    // When standard error is closed too, the exit code still says it.
  }
  return exit;
}

process.exitCode = main();
