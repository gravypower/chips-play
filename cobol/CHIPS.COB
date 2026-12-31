      *> CHIPS.COB - the command line of chips, for days 0 to 8
      *>
      *> Each command ends the program in one of two ways. SAY-YES writes
      *> the answer and ends with 0. QUIT ends with 1, 2 or 3, and says
      *> why on standard error.

       IDENTIFICATION DIVISION.
       PROGRAM-ID. CHIPS.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  COMMAND-DATA.
           05  FILLER PIC X(16) VALUE "hash".
           05  FILLER PIC X(44) VALUE
               "Print the fingerprint of a file".
           05  FILLER PIC X(16) VALUE "hash-list".
           05  FILLER PIC X(44) VALUE
               "Print one fingerprint for many files".
           05  FILLER PIC X(16) VALUE "verify".
           05  FILLER PIC X(44) VALUE "Say who signed a file".
           05  FILLER PIC X(16) VALUE "read".
           05  FILLER PIC X(44) VALUE
               "Print the id and the title of a requirement".
           05  FILLER PIC X(16) VALUE "evidence".
           05  FILLER PIC X(44) VALUE "Write an item of evidence".
           05  FILLER PIC X(16) VALUE "receipt".
           05  FILLER PIC X(44) VALUE
               "Write a receipt when all three agree".
           05  FILLER PIC X(16) VALUE "verify-receipt".
           05  FILLER PIC X(44) VALUE "Say who signed a receipt".
           05  FILLER PIC X(16) VALUE "check".
           05  FILLER PIC X(44) VALUE "Say if a receipt is still true".
       01  COMMANDS REDEFINES COMMAND-DATA.
           05  FILLER OCCURS 8.
               10  COMMAND-NAME        PIC X(16).
               10  COMMAND-SUMMARY     PIC X(44).

       77  LF                          PIC X VALUE X"0A".
       77  NOT-SO                      USAGE BINARY-LONG VALUE 1.
       77  WRONG-USE                   USAGE BINARY-LONG VALUE 2.
       77  ONE-BYTE                    USAGE BINARY-LONG VALUE 1.
       77  TWO-BYTES                   USAGE BINARY-LONG VALUE 2.
       77  HEX-SIZE                    USAGE BINARY-LONG VALUE 64.
       77  I                           USAGE BINARY-LONG SYNC.
       77  N                           USAGE BINARY-LONG.
       77  GOOD                        PIC X.
       77  MATCHES                     PIC X.

      *> A short argument, or "?" when it is empty, is long or ends with
      *> a space. So = can compare it.
       77  SHORT-ARG                   PIC X(20).
       77  USAGE-LINE                  PIC X(80).
       77  WANT-COUNT                  USAGE BINARY-LONG.

      *> The numbers of the arguments
       77  ARG-2                       USAGE BINARY-LONG VALUE 2.
       77  ARG-3                       USAGE BINARY-LONG VALUE 3.
       77  ARG-4                       USAGE BINARY-LONG VALUE 4.
       77  ARG-5                       USAGE BINARY-LONG VALUE 5.
       77  ARG-6                       USAGE BINARY-LONG VALUE 6.

       77  HASH-KIND                   PIC X(6) VALUE "sha256".
       77  DIGEST                      PIC X(64).
       77  DIGEST-SIZE                 USAGE BINARY-LONG.
       77  FILE-SHA                    PIC X(64).
       77  BUILD-SHA                   PIC X(64).
       77  WHO                         USAGE BINARY-LONG.
       77  RECEIPT-PURPOSE             PIC X(13) VALUE "chips-receipt".
       77  RECEIPT-PURPOSE-SIZE        USAGE BINARY-LONG VALUE 13.
       77  IS-RECEIPT                  PIC X.

      *> The sort of hash-list
       77  GAP                         USAGE BINARY-LONG SYNC.
       77  J                           USAGE BINARY-LONG SYNC.
       77  SHORT-SIZE                  USAGE BINARY-LONG SYNC.
       77  IN-ORDER                    PIC X.
       01  THIS-NAME.
           05  THIS-AT                 USAGE BINARY-LONG.
           05  THIS-SIZE               USAGE BINARY-LONG.
       01  THAT-NAME.
           05  THAT-AT                 USAGE BINARY-LONG.
           05  THAT-SIZE               USAGE BINARY-LONG.

       COPY "HASHST.CPY".
       COPY "SHARED.CPY".
       COPY "REQUIRE.CPY".
       COPY "EVIDENCE.CPY".
       COPY "SIGNED.CPY".

       PROCEDURE DIVISION.
       MAIN-PARA.
           CALL "GET-ARGS".
           IF ARG-COUNT < 1
               STRING "chips: no command. See 'chips --help'."
                   DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT
               CALL "QUIT" USING WRONG-USE
           END-IF.
           MOVE 1 TO N.
           PERFORM TAKE-SHORT-ARG.
           EVALUATE SHORT-ARG
               WHEN "--help"         PERFORM SHOW-HELP
               WHEN "--version"      PERFORM SHOW-VERSION
               WHEN "hash"           PERFORM HASH-COMMAND
               WHEN "hash-list"      PERFORM HASH-LIST-COMMAND
               WHEN "verify"         PERFORM VERIFY-COMMAND
               WHEN "read"           PERFORM READ-COMMAND
               WHEN "evidence"       PERFORM EVIDENCE-COMMAND
               WHEN "receipt"        PERFORM RECEIPT-COMMAND
               WHEN "verify-receipt" PERFORM VERIFY-RECEIPT-COMMAND
               WHEN "check"          PERFORM CHECK-COMMAND
           END-EVALUATE.
           STRING "chips: this build has no command '"
               DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT.
           PERFORM PUT-ARG.
           STRING "'. See 'chips --help'."
               DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT.
           CALL "QUIT" USING WRONG-USE.

       TAKE-SHORT-ARG.
           MOVE "?" TO SHORT-ARG.
           IF ARG-SIZE(N) > 0 AND <= 20
               IF ARG-TEXT(ARG-AT(N) + ARG-SIZE(N) - 1:1) NOT = SPACE
                   MOVE ARG-TEXT(ARG-AT(N):ARG-SIZE(N)) TO SHORT-ARG
               END-IF
           END-IF.

       PUT-ARG.
           CALL "PUT-TEXT" USING ARG-TEXT(ARG-AT(N):1) ARG-SIZE(N).

       SHOW-HELP.
           STRING "Usage: chips <command> [arguments]" LF LF
               "Commands of this build:" LF
               DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT.
           PERFORM VARYING I FROM 1 BY 1 UNTIL I > 8
               STRING "  " COMMAND-NAME(I)
                   FUNCTION TRIM(COMMAND-SUMMARY(I)) LF
                   DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT
           END-PERFORM.
           CALL "SAY-YES".

       SHOW-VERSION.
           STRING "chips 0.0.0" LF
               DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT.
           CALL "SAY-YES".

      *> Checks the number of words after the command.
       CHECK-USAGE.
           PERFORM CHECK-HELP.
           IF ARG-COUNT NOT = WANT-COUNT + 1
               PERFORM WRONG-USAGE
           END-IF.

       CHECK-HELP.
           IF ARG-COUNT = 2
               MOVE 2 TO N
               PERFORM TAKE-SHORT-ARG
               IF SHORT-ARG = "--help"
                   PERFORM PUT-USAGE
                   CALL "PUT-TEXT" USING LF ONE-BYTE
                   CALL "SAY-YES"
               END-IF
           END-IF.

       PUT-USAGE.
           STRING "Usage: chips " FUNCTION TRIM(USAGE-LINE)
               DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT.

       WRONG-USAGE.
           PERFORM PUT-USAGE.
           CALL "QUIT" USING WRONG-USE.

       HASH-COMMAND.
           MOVE "hash <file>" TO USAGE-LINE.
           MOVE 1 TO WANT-COUNT.
           PERFORM CHECK-USAGE.
           CALL "FINGERPRINT" USING ARG-2 FILE-SHA.
           STRING FILE-SHA LF
               DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT.
           CALL "SAY-YES".

       HASH-LIST-COMMAND.
           MOVE "hash-list <file>..." TO USAGE-LINE.
           PERFORM CHECK-HELP.
           IF ARG-COUNT < 2
               PERFORM WRONG-USAGE
           END-IF.
           PERFORM VARYING N FROM 2 BY 1 UNTIL N > ARG-COUNT
               PERFORM CHECK-NAME
           END-PERFORM.
           PERFORM SORT-NAMES.
           PERFORM VARYING N FROM 3 BY 1 UNTIL N > ARG-COUNT
               CALL "IS-SAME" USING
                   ARG-TEXT(ARG-AT(N - 1):1) ARG-SIZE(N - 1)
                   ARG-TEXT(ARG-AT(N):1) ARG-SIZE(N) MATCHES
               IF MATCHES = "Y"
                   MOVE "a name is there two times" TO WHY
                   PERFORM WRONG-NAME
               END-IF
           END-PERFORM.

           CALL "HASH-START" USING HASH-KIND HASH-STATE.
           PERFORM VARYING N FROM 2 BY 1 UNTIL N > ARG-COUNT
               CALL "FINGERPRINT" USING N FILE-SHA
               CALL "HASH-ADD" USING HASH-STATE FILE-SHA HEX-SIZE
               MOVE SPACES TO DIGEST
               CALL "HASH-ADD" USING HASH-STATE DIGEST TWO-BYTES
               CALL "HASH-ADD" USING
                   HASH-STATE ARG-TEXT(ARG-AT(N):1) ARG-SIZE(N)
               CALL "HASH-ADD" USING HASH-STATE LF ONE-BYTE
           END-PERFORM.
           CALL "HASH-END" USING HASH-STATE DIGEST DIGEST-SIZE.
           CALL "TO-HEX" USING DIGEST FILE-SHA.
           STRING FILE-SHA LF
               DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT.
           CALL "SAY-YES".

       CHECK-NAME.
           MOVE SPACES TO WHY.
           IF ARG-SIZE(N) = 0
               MOVE "a name is empty" TO WHY
               PERFORM WRONG-NAME
           END-IF.
           PERFORM VARYING I FROM ARG-AT(N) BY 1
                   UNTIL ARG-TEXT(I:1) = LOW-VALUE
               IF ARG-TEXT(I:1) = LF OR = X"0D" OR = "\"
                   MOVE "a name has a line end or a '\' in it" TO WHY
                   PERFORM WRONG-NAME
               END-IF
           END-PERFORM.
           CALL "IS-UTF8" USING
               ARG-TEXT(ARG-AT(N):1) ARG-SIZE(N) GOOD.
           IF GOOD = "N"
               MOVE "a name is not UTF-8" TO WHY
               PERFORM WRONG-NAME
           END-IF.

       WRONG-NAME.
           STRING "chips: " FUNCTION TRIM(WHY) LF
               DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT.
           PERFORM WRONG-USAGE.

      *> The sort of Donald Shell, in the order of the bytes. The SORT of
      *> COBOL needs names of one size.
       SORT-NAMES.
           DIVIDE ARG-COUNT BY 2 GIVING GAP.
           PERFORM UNTIL GAP = 0
               PERFORM VARYING I FROM GAP BY 1
                       UNTIL I + 2 > ARG-COUNT
                   MOVE ARG-ENTRY(I + 2) TO THIS-NAME
                   MOVE I TO J
                   MOVE "N" TO IN-ORDER
                   PERFORM UNTIL J < GAP OR IN-ORDER = "Y"
                       MOVE ARG-ENTRY(J - GAP + 2) TO THAT-NAME
                       PERFORM COMPARE-NAMES
                       IF IN-ORDER = "N"
                           MOVE THAT-NAME TO ARG-ENTRY(J + 2)
                           SUBTRACT GAP FROM J
                       END-IF
                   END-PERFORM
                   MOVE THIS-NAME TO ARG-ENTRY(J + 2)
               END-PERFORM
               DIVIDE 2 INTO GAP
           END-PERFORM.

      *> IN-ORDER is "Y" when that name can stand before this one.
       COMPARE-NAMES.
           MOVE THIS-SIZE TO SHORT-SIZE.
           IF THAT-SIZE < THIS-SIZE
               MOVE THAT-SIZE TO SHORT-SIZE
           END-IF.
           EVALUATE TRUE
               WHEN ARG-TEXT(THAT-AT:SHORT-SIZE)
                       < ARG-TEXT(THIS-AT:SHORT-SIZE)
                   MOVE "Y" TO IN-ORDER
               WHEN ARG-TEXT(THAT-AT:SHORT-SIZE)
                       > ARG-TEXT(THIS-AT:SHORT-SIZE)
                   MOVE "N" TO IN-ORDER
               WHEN THAT-SIZE <= THIS-SIZE
                   MOVE "Y" TO IN-ORDER
               WHEN OTHER
                   MOVE "N" TO IN-ORDER
           END-EVALUATE.

       VERIFY-COMMAND.
           MOVE "verify <file> <signature> <signers> <purpose>"
               TO USAGE-LINE.
           MOVE 4 TO WANT-COUNT.
           PERFORM CHECK-USAGE.
           IF ARG-SIZE(5) = 0
               PERFORM WRONG-USAGE
           END-IF.
           CALL "READ-SIGNATURE" USING ARG-3 SIGNATURE-PARTS.
           CALL "READ-SIGNERS" USING ARG-4 SIGNER-LIST.
           CALL "HASH-FILE" USING ARG-2 SG-KIND DIGEST DIGEST-SIZE.
           CALL "WHO-SIGNED" USING SIGNATURE-PARTS SIGNER-LIST
               DIGEST DIGEST-SIZE
               ARG-TEXT(ARG-AT(5):1) ARG-SIZE(5) WHO.
           IF WHO = 0
               PERFORM SAY-WHY-NOT
           END-IF.
           PERFORM PUT-SIGNER.
           CALL "SAY-YES".

       SAY-WHY-NOT.
           STRING "chips: " FUNCTION TRIM(WHY)
               DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT.
           CALL "QUIT" USING NOT-SO.

       PUT-SIGNER.
           CALL "PUT-TEXT" USING
               SIGNER-TEXT(SIGNER-AT(WHO):1) SIGNER-SIZE(WHO).
           CALL "PUT-TEXT" USING LF ONE-BYTE.

       READ-COMMAND.
           MOVE "read <file>" TO USAGE-LINE.
           MOVE 1 TO WANT-COUNT.
           PERFORM CHECK-USAGE.
           CALL "READ-REQUIREMENT" USING ARG-2 REQUIREMENT.
           STRING RQ-ID(1:RQ-ID-SIZE) "  " RQ-TITLE(1:RQ-TITLE-SIZE) LF
               DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT.
           CALL "SAY-YES".

       EVIDENCE-COMMAND.
           MOVE "evidence <requirement> <build> <verdict> <tool> <tool-v
      -    "ersion>" TO USAGE-LINE.
           MOVE 5 TO WANT-COUNT.
           PERFORM CHECK-USAGE.
           MOVE 4 TO N.
           PERFORM TAKE-SHORT-ARG.
           IF SHORT-ARG NOT = "pass" AND NOT = "fail"
               STRING "verdict: it is not 'pass' or 'fail'"
                   DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT
               CALL "QUIT" USING WRONG-USE
           END-IF.
           MOVE 5 TO N.
           PERFORM CHECK-TOOL.
           MOVE 6 TO N.
           PERFORM CHECK-TOOL.

           CALL "READ-REQUIREMENT" USING ARG-2 REQUIREMENT.
           CALL "FINGERPRINT" USING ARG-3 BUILD-SHA.
           STRING "requirement: " RQ-ID(1:RQ-ID-SIZE) LF
               "requirement-sha256: " RQ-SHA LF
               "build-sha256: " BUILD-SHA LF
               "verdict: " FUNCTION TRIM(SHORT-ARG) LF
               "tool: "
               DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT.
           MOVE 5 TO N.
           PERFORM PUT-ARG.
           STRING LF "tool-version: "
               DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT.
           MOVE 6 TO N.
           PERFORM PUT-ARG.
           CALL "PUT-TEXT" USING LF ONE-BYTE.
           CALL "SAY-YES".

       CHECK-TOOL.
           CALL "IS-UTF8" USING
               ARG-TEXT(ARG-AT(N):1) ARG-SIZE(N) GOOD.
           IF GOOD = "Y"
               CALL "CHECK-PLAIN" USING
                   ARG-TEXT(ARG-AT(N):1) ARG-SIZE(N)
           ELSE
               MOVE "it is not UTF-8" TO WHY
           END-IF.
           IF WHY NOT = SPACES
               IF N = 5
                   STRING "tool: " DELIMITED BY SIZE
                       INTO OUT-TEXT POINTER OUT-AT
               ELSE
                   STRING "tool-version: " DELIMITED BY SIZE
                       INTO OUT-TEXT POINTER OUT-AT
               END-IF
               STRING FUNCTION TRIM(WHY) DELIMITED BY SIZE
                   INTO OUT-TEXT POINTER OUT-AT
               CALL "QUIT" USING WRONG-USE
           END-IF.

       RECEIPT-COMMAND.
           MOVE "receipt <requirement> <build> <evidence>"
               TO USAGE-LINE.
           MOVE 3 TO WANT-COUNT.
           PERFORM CHECK-USAGE.
           CALL "READ-REQUIREMENT" USING ARG-2 REQUIREMENT.
           MOVE "N" TO IS-RECEIPT.
           CALL "READ-EVIDENCE" USING ARG-4 IS-RECEIPT EVIDENCE.
           CALL "FINGERPRINT" USING ARG-3 BUILD-SHA.
           PERFORM COMPARE-REQUIREMENT.
           IF MATCHES = "N"
               PERFORM NEW-LINE
               STRING "requirement: the evidence is for another "
                   "requirement"
                   DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT
           END-IF.
           IF BUILD-SHA NOT = EV-TEXT(EV-AT(3):64)
               PERFORM NEW-LINE
               STRING "build: the evidence is for another build"
                   DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT
           END-IF.
           IF EV-TEXT(EV-AT(4):4) NOT = "pass"
               PERFORM NEW-LINE
               STRING "verdict: the evidence says 'fail'"
                   DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT
           END-IF.
           IF OUT-AT > 1
               CALL "QUIT" USING NOT-SO
           END-IF.
           STRING "receipt: 1" LF
               DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT.
           CALL "PUT-TEXT" USING EV-TEXT EV-SIZE.
           CALL "SAY-YES".

      *> There is a line end between two reasons.
       NEW-LINE.
           IF OUT-AT > 1
               CALL "PUT-TEXT" USING LF ONE-BYTE
           END-IF.

       COMPARE-REQUIREMENT.
           CALL "IS-SAME" USING RQ-ID RQ-ID-SIZE
               EV-TEXT(EV-AT(1):1) EV-VALUE-SIZE(1) MATCHES.
           IF RQ-SHA NOT = EV-TEXT(EV-AT(2):64)
               MOVE "N" TO MATCHES
           END-IF.

       VERIFY-RECEIPT-COMMAND.
           MOVE "verify-receipt <receipt> <signature> <signers>"
               TO USAGE-LINE.
           MOVE 3 TO WANT-COUNT.
           PERFORM CHECK-USAGE.
           MOVE "Y" TO IS-RECEIPT.
           CALL "READ-EVIDENCE" USING ARG-2 IS-RECEIPT EVIDENCE.
           CALL "READ-SIGNATURE" USING ARG-3 SIGNATURE-PARTS.
           CALL "READ-SIGNERS" USING ARG-4 SIGNER-LIST.
           PERFORM WHO-SIGNED-RECEIPT.
           IF WHO = 0
               PERFORM SAY-WHY-NOT
           END-IF.
           PERFORM PUT-RECEIPT.

       WHO-SIGNED-RECEIPT.
           CALL "HASH-START" USING SG-KIND HASH-STATE.
           CALL "HASH-ADD" USING HASH-STATE EV-TEXT EV-SIZE.
           CALL "HASH-END" USING HASH-STATE DIGEST DIGEST-SIZE.
           CALL "WHO-SIGNED" USING SIGNATURE-PARTS SIGNER-LIST
               DIGEST DIGEST-SIZE
               RECEIPT-PURPOSE RECEIPT-PURPOSE-SIZE WHO.

       PUT-RECEIPT.
           STRING "signer: "
               DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT.
           PERFORM PUT-SIGNER.
           CALL "PUT-TEXT" USING EV-TEXT EV-SIZE.
           CALL "SAY-YES".

       CHECK-COMMAND.
           MOVE "check <requirement> <build> <receipt> <signature> <sign
      -    "ers>" TO USAGE-LINE.
           MOVE 5 TO WANT-COUNT.
           PERFORM CHECK-USAGE.
           CALL "READ-REQUIREMENT" USING ARG-2 REQUIREMENT.
           MOVE "Y" TO IS-RECEIPT.
           CALL "READ-EVIDENCE" USING ARG-4 IS-RECEIPT EVIDENCE.
           CALL "READ-SIGNATURE" USING ARG-5 SIGNATURE-PARTS.
           CALL "READ-SIGNERS" USING ARG-6 SIGNER-LIST.
           CALL "FINGERPRINT" USING ARG-3 BUILD-SHA.

      *> All five files are read, so from here on the answer is yes or
      *> no.
           PERFORM COMPARE-REQUIREMENT.
           IF MATCHES = "N"
               PERFORM NEW-LINE
               STRING "requirement: this is not the requirement of the "
                   "receipt"
                   DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT
           END-IF.
           IF BUILD-SHA NOT = EV-TEXT(EV-AT(3):64)
               PERFORM NEW-LINE
               STRING "build: this is not the build of the receipt"
                   DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT
           END-IF.
           PERFORM WHO-SIGNED-RECEIPT.
           IF WHO = 0
               PERFORM NEW-LINE
               STRING "signature: " FUNCTION TRIM(WHY)
                   DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT
           END-IF.
           IF OUT-AT > 1
               CALL "QUIT" USING NOT-SO
           END-IF.
           PERFORM PUT-RECEIPT.
       END PROGRAM CHIPS.
