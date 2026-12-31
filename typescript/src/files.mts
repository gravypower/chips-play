/** The only code of chips that opens a file. Each function opens a name one time and reads it one time. */

import { createHash } from "node:crypto";
import { closeSync, constants, fstatSync, openSync, readSync } from "node:fs";
import type { HashName } from "./signature.mjs";
import { noAnswer, reasonOf } from "./stop.mjs";

/** The largest piece of a file that is in memory, when the file can have any size. */
const PIECE = 128 * 1024;

/**
 * Reads a small file. It stops soon after the limit, so a large file costs no memory. The reader of the
 * document then refuses it.
 */
export function readSmall(name: Buffer, limit: number): Buffer {
  const pieces: Buffer[] = [];
  let size = 0;
  eachPiece(name, (piece) => {
    pieces.push(Buffer.from(piece));
    size += piece.length;
    return size <= limit;
  });
  return Buffer.concat(pieces);
}

/** Hashes a file of any size, piece by piece. */
export function hashFile(name: Buffer, kind: HashName): Buffer {
  const hash = createHash(kind);
  eachPiece(name, (piece) => {
    hash.update(piece);
    return true;
  });
  return hash.digest();
}

/** The fingerprint of a file. */
export function fingerprintFile(name: Buffer): string {
  return hashFile(name, "sha256").toString("hex");
}

/** Gives each piece of a file to `read`, until the end or until `read` says no. The next piece takes its place. */
function eachPiece(name: Buffer, read: (piece: Buffer) => boolean): void {
  const system = <T,>(call: () => T): T => {
    try {
      return call();
    } catch (error) {
      throw noAnswer(name, 0, reasonOf(error));
    }
  };

  // Without O_NONBLOCK, to open a pipe waits for its other end. Windows does not have it.
  const file = system(() => openSync(name, constants.O_RDONLY | (constants.O_NONBLOCK ?? 0)));
  try {
    // This asks the open file, so nobody can put another file there in between.
    if (!system(() => fstatSync(file)).isFile()) throw noAnswer(name, 0, "it is not a regular file");
    const buffer = Buffer.alloc(PIECE);
    while (true) {
      const count = system(() => readSync(file, buffer));
      if (count === 0 || !read(buffer.subarray(0, count))) return;
    }
  } finally {
    closeSync(file);
  }
}
