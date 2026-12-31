/** How a command ended. The number is the exit code of the process. */
export const Exit = {
  /** The command did its work, and the answer is yes. */
  pass: 0,
  /** The command did its work, and the answer is no. */
  fail: 1,
  /** The command line is wrong. Nothing was done. */
  usage: 2,
  /** chips could not do the work, so there is no answer. */
  error: 3,
} as const;

export type NoExit = Exclude<(typeof Exit)[keyof typeof Exit], 0>;

/**
 * A command stops with no yes. The message is bytes, because the name of a file can have bytes that are
 * not UTF-8.
 */
export class Stop extends Error {
  readonly exit: NoExit;
  readonly output: Buffer;

  constructor(exit: NoExit, message: string | Buffer) {
    super("chips stops");
    this.exit = exit;
    this.output = Buffer.concat([typeof message === "string" ? Buffer.from(message) : message, Buffer.from("\n")]);
  }
}

/** A file with no answer: `<file>: <reason>`, or `<file>:<line>: <reason>`. */
export function noAnswer(name: Buffer, line: number, reason: string): Stop {
  return new Stop(Exit.error, Buffer.concat([name, Buffer.from(line > 0 ? `:${line}: ${reason}` : `: ${reason}`)]));
}

/** What the system says about an error, without the code and the path that Node adds. */
export function reasonOf(error: unknown): string {
  const message = error instanceof Error ? error.message : String(error);
  return /^[A-Z0-9]+: ([^,]+), /.exec(message)?.[1] ?? message;
}
