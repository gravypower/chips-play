      *> HASH.COB - SHA-256 and SHA-512, as FIPS 180-4 has them
      *>
      *> COBOL has no shift and no exclusive or. CBL_XOR and CBL_AND do
      *> the second. For the first there are tables: each of the sigma
      *> functions of a word is the exclusive or of the same function
      *> of its parts, so a table for each part is enough.
      *>
      *> The two sigmas that a round needs stand side by side in a
      *> table, and so one CALL does both. The caller keeps the state,
      *> HASH-STATE, and so it can have two hashes at a time.

       IDENTIFICATION DIVISION.
       PROGRAM-ID. HASH-START.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  START-DATA.
           05  FILLER PIC X(16) VALUE
               X"6A09E667F3BCC908BB67AE8584CAA73B".
           05  FILLER PIC X(16) VALUE
               X"3C6EF372FE94F82BA54FF53A5F1D36F1".
           05  FILLER PIC X(16) VALUE
               X"510E527FADE682D19B05688C2B3E6C1F".
           05  FILLER PIC X(16) VALUE
               X"1F83D9ABFB41BD6B5BE0CD19137E2179".
       01  START-WORDS REDEFINES START-DATA.
           05  START-WORD OCCURS 8.
               10  START-HI            PIC 9(9) COMP.
               10  START-LO            PIC 9(9) COMP.
       77  I                           USAGE BINARY-LONG SYNC.

       LINKAGE SECTION.
       01  HASH-KIND                   PIC X(6).
       COPY "HASHST.CPY".

       PROCEDURE DIVISION USING HASH-KIND HASH-STATE.
       MAIN-PARA.
           MOVE HASH-KIND TO HS-KIND.
           MOVE 0 TO HS-TOTAL HS-USED.
           PERFORM VARYING I FROM 1 BY 1 UNTIL I > 8
               MOVE START-HI(I) TO HS-HI(I)
               MOVE START-LO(I) TO HS-LO(I)
           END-PERFORM.
           GOBACK.
       END PROGRAM HASH-START.

      *> Adds bytes to a hash. HASH-SIZE is their number, and can be 0.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. HASH-ADD.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  BLOCK-SIZE                  USAGE BINARY-LONG SYNC.
       77  AT-BYTE                     USAGE BINARY-LONG SYNC.
       77  LEFT-OVER                   USAGE BINARY-LONG SYNC.
       77  PART                        USAGE BINARY-LONG SYNC.

       LINKAGE SECTION.
       COPY "HASHST.CPY".
       01  HASH-DATA                   PIC X(8388608).
       01  HASH-SIZE                   USAGE BINARY-LONG.

       PROCEDURE DIVISION USING HASH-STATE HASH-DATA HASH-SIZE.
       MAIN-PARA.
           MOVE 64 TO BLOCK-SIZE.
           IF HS-KIND = "sha512"
               MOVE 128 TO BLOCK-SIZE
           END-IF.
           ADD HASH-SIZE TO HS-TOTAL.
           MOVE 1 TO AT-BYTE.
           MOVE HASH-SIZE TO LEFT-OVER.

           PERFORM UNTIL LEFT-OVER = 0
               MOVE BLOCK-SIZE TO PART
               SUBTRACT HS-USED FROM PART
               IF PART > LEFT-OVER
                   MOVE LEFT-OVER TO PART
               END-IF
               MOVE HASH-DATA(AT-BYTE:PART)
                 TO HS-BLOCK(HS-USED + 1:PART)
               ADD PART TO HS-USED
               ADD PART TO AT-BYTE
               SUBTRACT PART FROM LEFT-OVER
               IF HS-USED = BLOCK-SIZE
                   IF BLOCK-SIZE = 64
                       CALL "MIX-SHORT" USING HASH-STATE
                   ELSE
                       CALL "MIX-LONG" USING HASH-STATE
                   END-IF
                   MOVE 0 TO HS-USED
               END-IF
           END-PERFORM.
           GOBACK.
       END PROGRAM HASH-ADD.

      *> Ends a hash. DIGEST-SIZE becomes 32 or 64.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. HASH-END.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  PAD-DATA.
           05  FILLER                  PIC X VALUE X"80".
           05  FILLER                  PIC X(135) VALUE LOW-VALUES.
       77  BITS-HI                     PIC 9(9) COMP.
       77  BITS-LO                     PIC 9(9) COMP.
       77  ROOM                        USAGE BINARY-LONG SYNC.
       77  FOUR                        USAGE BINARY-LONG VALUE 4.
       77  I                           USAGE BINARY-LONG SYNC.
       77  AT-BYTE                     USAGE BINARY-LONG SYNC.
       77  WORD                        PIC 9(9) COMP.

       LINKAGE SECTION.
       COPY "HASHST.CPY".
       01  DIGEST                      PIC X(64).
       01  DIGEST-SIZE                 USAGE BINARY-LONG.

       PROCEDURE DIVISION USING HASH-STATE DIGEST DIGEST-SIZE.
       MAIN-PARA.
           DIVIDE HS-TOTAL BY 536870912
               GIVING BITS-HI REMAINDER BITS-LO.
           MULTIPLY 8 BY BITS-LO.

      *> After the last byte come X"80", zeros, and the length in bits,
      *> which ends a block.
           IF HS-KIND = "sha512"
               COMPUTE ROOM = 128 - FUNCTION MOD(HS-USED + 8, 128)
               IF ROOM < 9
                   ADD 128 TO ROOM
               END-IF
           ELSE
               COMPUTE ROOM = 64 - FUNCTION MOD(HS-USED + 8, 64)
           END-IF.
           CALL "HASH-ADD" USING HASH-STATE PAD-DATA ROOM.
           CALL "HASH-ADD" USING HASH-STATE BITS-HI FOUR.
           CALL "HASH-ADD" USING HASH-STATE BITS-LO FOUR.

           MOVE LOW-VALUES TO DIGEST.
           MOVE 1 TO AT-BYTE.
           PERFORM VARYING I FROM 1 BY 1 UNTIL I > 8
               MOVE HS-HI(I) TO WORD
               MOVE WORD(1:4) TO DIGEST(AT-BYTE:4)
               ADD 4 TO AT-BYTE
               IF HS-KIND = "sha512"
                   MOVE HS-LO(I) TO WORD
                   MOVE WORD(1:4) TO DIGEST(AT-BYTE:4)
                   ADD 4 TO AT-BYTE
               END-IF
           END-PERFORM.
           MOVE AT-BYTE TO DIGEST-SIZE.
           SUBTRACT 1 FROM DIGEST-SIZE.
           GOBACK.
       END PROGRAM HASH-END.

      *> One block of SHA-256
       IDENTIFICATION DIVISION.
       PROGRAM-ID. MIX-SHORT.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY "ROUNDS.CPY".

      *> A word has two halves, the low one first. For each half there
      *> is a table, and an entry has the values of two sigmas.
       01  TABLES.
           05  BIG-HALF OCCURS 2.
               10  BIG-SIGMAS OCCURS 65536.
                   15  BIG-1           USAGE BINARY-LONG UNSIGNED.
                   15  BIG-0           USAGE BINARY-LONG UNSIGNED.
           05  SMALL-HALF OCCURS 2.
               10  SMALL-SIGMAS OCCURS 65536.
                   15  SMALL-1         USAGE BINARY-LONG UNSIGNED.
                   15  SMALL-0         USAGE BINARY-LONG UNSIGNED.
       77  TABLES-READY                PIC X VALUE "N".
       77  POWER-OF-2                  USAGE BINARY-DOUBLE.
       01  POWERS.
           05  POWER                   USAGE BINARY-LONG UNSIGNED
                                       OCCURS 32.
       77  HALF                        USAGE BINARY-LONG SYNC.
       77  N                           USAGE BINARY-LONG SYNC.
       77  BIT-NO                      USAGE BINARY-LONG SYNC.
       77  V                           USAGE BINARY-LONG SYNC.
       77  UPTO                         USAGE BINARY-LONG SYNC.
       77  PLACE                       USAGE BINARY-LONG SYNC.

       01  SCHEDULE.
           05  W                       USAGE BINARY-LONG UNSIGNED
                                       OCCURS 64.
       01  SCHEDULE-HALVES REDEFINES SCHEDULE.
           05  FILLER OCCURS 64.
               10  W-1                 USAGE BINARY-SHORT UNSIGNED.
               10  W-2                 USAGE BINARY-SHORT UNSIGNED.
       77  I                           USAGE BINARY-LONG SYNC.

      *> The eight words of the state. A and E also have halves.
       01  A                           USAGE BINARY-LONG UNSIGNED SYNC.
       01  A-HALVES REDEFINES A.
           05  A-1                     USAGE BINARY-SHORT UNSIGNED.
           05  A-2                     USAGE BINARY-SHORT UNSIGNED.
       01  E                           USAGE BINARY-LONG UNSIGNED SYNC.
       01  E-HALVES REDEFINES E.
           05  E-1                     USAGE BINARY-SHORT UNSIGNED.
           05  E-2                     USAGE BINARY-SHORT UNSIGNED.
       77  D                           USAGE BINARY-LONG UNSIGNED SYNC.
       77  H                           USAGE BINARY-LONG UNSIGNED SYNC.
       01  FB.
           05  F                       USAGE BINARY-LONG UNSIGNED.
           05  B                       USAGE BINARY-LONG UNSIGNED.
       01  GC.
           05  G                       USAGE BINARY-LONG UNSIGNED.
           05  C                       USAGE BINARY-LONG UNSIGNED.
      *> G, but B: what the choice and the majority both end with
       01  GB.
           05  GB-G                    USAGE BINARY-LONG UNSIGNED.
           05  GB-B                    USAGE BINARY-LONG UNSIGNED.
       01  SIGMAS.
           05  SIGMA-1                 USAGE BINARY-LONG UNSIGNED.
           05  SIGMA-0                 USAGE BINARY-LONG UNSIGNED.
       01  SIGMAS-2.
           05  SIGMA-1-2               USAGE BINARY-LONG UNSIGNED.
           05  SIGMA-0-2               USAGE BINARY-LONG UNSIGNED.
       01  PICKS.
           05  CHOICE                  USAGE BINARY-LONG UNSIGNED.
           05  MAJORITY                USAGE BINARY-LONG UNSIGNED.
       01  MASKS.
           05  MASK-E                  USAGE BINARY-LONG UNSIGNED.
           05  MASK-AB                 USAGE BINARY-LONG UNSIGNED.

       LINKAGE SECTION.
       COPY "HASHST.CPY".

       PROCEDURE DIVISION USING HASH-STATE.
       MAIN-PARA.
           IF TABLES-READY = "N"
               PERFORM MAKE-TABLES
           END-IF.

           PERFORM VARYING I FROM 1 BY 1 UNTIL I > 16
               MOVE HS-WORD(I) TO W(I)
           END-PERFORM.
           PERFORM VARYING I FROM 17 BY 1 UNTIL I > 64
               MOVE SMALL-1(1, W-1(I - 2) + 1) TO SIGMA-1
               MOVE SMALL-0(1, W-1(I - 15) + 1) TO SIGMA-0
               MOVE SMALL-1(2, W-2(I - 2) + 1) TO SIGMA-1-2
               MOVE SMALL-0(2, W-2(I - 15) + 1) TO SIGMA-0-2
               CALL "CBL_XOR" USING SIGMAS-2 SIGMAS BY VALUE 8
               MOVE W(I - 16) TO W(I)
               ADD W(I - 7) TO W(I)
               ADD SIGMA-0 TO W(I)
               ADD SIGMA-1 TO W(I)
           END-PERFORM.

           MOVE HS-HI(1) TO A.
           MOVE HS-HI(2) TO B.
           MOVE HS-HI(3) TO C.
           MOVE HS-HI(4) TO D.
           MOVE HS-HI(5) TO E.
           MOVE HS-HI(6) TO F.
           MOVE HS-HI(7) TO G.
           MOVE HS-HI(8) TO H.

           PERFORM VARYING I FROM 1 BY 1 UNTIL I > 64
      *>       The choice is ((F xor G) and E) xor G, and the majority
      *>       is ((B xor C) and (A xor B)) xor B.
               MOVE FB TO PICKS
               CALL "CBL_XOR" USING GC PICKS BY VALUE 8
               MOVE E TO MASK-E
               MOVE A TO MASK-AB
               CALL "CBL_XOR" USING B MASK-AB BY VALUE 4
               CALL "CBL_AND" USING MASKS PICKS BY VALUE 8
               MOVE G TO GB-G
               MOVE B TO GB-B
               CALL "CBL_XOR" USING GB PICKS BY VALUE 8

               MOVE BIG-1(1, E-1 + 1) TO SIGMA-1
               MOVE BIG-0(1, A-1 + 1) TO SIGMA-0
               MOVE BIG-1(2, E-2 + 1) TO SIGMA-1-2
               MOVE BIG-0(2, A-2 + 1) TO SIGMA-0-2
               CALL "CBL_XOR" USING SIGMAS-2 SIGMAS BY VALUE 8

               ADD SIGMA-1 TO H
               ADD CHOICE TO H
               ADD ROUND-HI(I) TO H
               ADD W(I) TO H
               ADD MAJORITY TO SIGMA-0
               ADD H TO D
               ADD SIGMA-0 TO H
      *>       H is the new A now, and D is the new E.
               MOVE H TO SIGMA-0
               MOVE D TO SIGMA-1
               MOVE G TO H
               MOVE F TO G
               MOVE E TO F
               MOVE SIGMA-1 TO E
               MOVE C TO D
               MOVE B TO C
               MOVE A TO B
               MOVE SIGMA-0 TO A
           END-PERFORM.

           ADD A TO HS-HI(1).
           ADD B TO HS-HI(2).
           ADD C TO HS-HI(3).
           ADD D TO HS-HI(4).
           ADD E TO HS-HI(5).
           ADD F TO HS-HI(6).
           ADD G TO HS-HI(7).
           ADD H TO HS-HI(8).
           GOBACK.

      *> A number with one bit moves to three places, which are three
      *> powers of 2. All other numbers are made from those.
       MAKE-TABLES.
           MOVE 1 TO POWER-OF-2.
           PERFORM VARYING I FROM 1 BY 1 UNTIL I > 32
               MOVE POWER-OF-2 TO POWER(I)
               MULTIPLY 2 BY POWER-OF-2
           END-PERFORM.
           MOVE LOW-VALUES TO TABLES.
           PERFORM VARYING HALF FROM 1 BY 1 UNTIL HALF > 2
               MOVE 1 TO UPTO
               PERFORM VARYING N FROM 0 BY 1 UNTIL N > 15
                   COMPUTE BIT-NO = 16 * HALF - 16 + N
                   PERFORM ONE-BIT
      *>           UPTO is 2 to the power of N.
                   PERFORM VARYING V FROM 1 BY 1 UNTIL V >= UPTO
                       MOVE BIG-SIGMAS(HALF, UPTO + 1) TO SIGMAS
                       CALL "CBL_XOR" USING
                           BIG-SIGMAS(HALF, V + 1) SIGMAS
                           BY VALUE 8
                       MOVE SIGMAS
                         TO BIG-SIGMAS(HALF, UPTO + V + 1)
                       MOVE SMALL-SIGMAS(HALF, UPTO + 1) TO SIGMAS
                       CALL "CBL_XOR" USING
                           SMALL-SIGMAS(HALF, V + 1) SIGMAS
                           BY VALUE 8
                       MOVE SIGMAS
                         TO SMALL-SIGMAS(HALF, UPTO + V + 1)
                   END-PERFORM
                   ADD UPTO TO UPTO
               END-PERFORM
           END-PERFORM.
           PERFORM VARYING I FROM 1 BY 1 UNTIL I > 80
               MOVE ROUND-HI-BIG(I) TO ROUND-HI(I)
           END-PERFORM.
           MOVE "Y" TO TABLES-READY.

      *> A shift loses a bit that is too low. A rotation does not.
       ONE-BIT.
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 30, 32) + 1.
           ADD POWER(PLACE) TO BIG-0(HALF, UPTO + 1).
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 19, 32) + 1.
           ADD POWER(PLACE) TO BIG-0(HALF, UPTO + 1).
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 10, 32) + 1.
           ADD POWER(PLACE) TO BIG-0(HALF, UPTO + 1).
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 26, 32) + 1.
           ADD POWER(PLACE) TO BIG-1(HALF, UPTO + 1).
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 21, 32) + 1.
           ADD POWER(PLACE) TO BIG-1(HALF, UPTO + 1).
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 7, 32) + 1.
           ADD POWER(PLACE) TO BIG-1(HALF, UPTO + 1).
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 25, 32) + 1.
           ADD POWER(PLACE) TO SMALL-0(HALF, UPTO + 1).
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 14, 32) + 1.
           ADD POWER(PLACE) TO SMALL-0(HALF, UPTO + 1).
           IF BIT-NO >= 3
               COMPUTE PLACE = BIT-NO - 3 + 1
               ADD POWER(PLACE) TO SMALL-0(HALF, UPTO + 1)
           END-IF.
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 15, 32) + 1.
           ADD POWER(PLACE) TO SMALL-1(HALF, UPTO + 1).
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 13, 32) + 1.
           ADD POWER(PLACE) TO SMALL-1(HALF, UPTO + 1).
           IF BIT-NO >= 10
               COMPUTE PLACE = BIT-NO - 10 + 1
               ADD POWER(PLACE) TO SMALL-1(HALF, UPTO + 1)
           END-IF.
       END PROGRAM MIX-SHORT.

      *> One block of SHA-512. Its numbers have 64 bits, and there is no
      *> fast ADD for those. So each one is a low and a high LONG.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. MIX-LONG.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY "ROUNDS.CPY".

      *> There is a table for each of the 8 bytes, the lowest first.
       01  TABLES.
           05  BIG-BYTE OCCURS 8.
               10  BIG-SIGMAS OCCURS 256.
                   15  BIG-1           PIC X(8).
                   15  BIG-0           PIC X(8).
           05  SMALL-BYTE OCCURS 8.
               10  SMALL-SIGMAS OCCURS 256.
                   15  SMALL-1         PIC X(8).
                   15  SMALL-0         PIC X(8).
       77  TABLES-READY                PIC X VALUE "N".
       01  POWER-OF-2                  USAGE BINARY-LONG UNSIGNED.
       01  POWERS.
           05  POWER OCCURS 64.
               10  POWER-LO            USAGE BINARY-LONG UNSIGNED.
               10  POWER-HI            USAGE BINARY-LONG UNSIGNED.
       77  N                           USAGE BINARY-LONG SYNC.
       77  BIT-NO                      USAGE BINARY-LONG SYNC.
       77  V                           USAGE BINARY-LONG SYNC.
       77  UPTO                         USAGE BINARY-LONG SYNC.
       77  PLACE                       USAGE BINARY-LONG SYNC.
       77  BYTE-NO                     USAGE BINARY-LONG SYNC.

       01  SCHEDULE.
           05  W OCCURS 80.
               10  W-LO                USAGE BINARY-LONG UNSIGNED.
               10  W-HI                USAGE BINARY-LONG UNSIGNED.
       01  SCHEDULE-BYTES REDEFINES SCHEDULE.
           05  FILLER OCCURS 80.
               10  W-BYTE              USAGE BINARY-CHAR UNSIGNED
                                       OCCURS 8.
       77  I                           USAGE BINARY-LONG SYNC.

       01  A.
           05  A-LO                    USAGE BINARY-LONG UNSIGNED.
           05  A-HI                    USAGE BINARY-LONG UNSIGNED.
       01  A-BYTES REDEFINES A.
           05  A-BYTE                  USAGE BINARY-CHAR UNSIGNED
                                       OCCURS 8.
       01  E.
           05  E-LO                    USAGE BINARY-LONG UNSIGNED.
           05  E-HI                    USAGE BINARY-LONG UNSIGNED.
       01  E-BYTES REDEFINES E.
           05  E-BYTE                  USAGE BINARY-CHAR UNSIGNED
                                       OCCURS 8.
       01  D.
           05  D-LO                    USAGE BINARY-LONG UNSIGNED.
           05  D-HI                    USAGE BINARY-LONG UNSIGNED.
       01  H.
           05  H-LO                    USAGE BINARY-LONG UNSIGNED.
           05  H-HI                    USAGE BINARY-LONG UNSIGNED.
       01  FB.
           05  F.
               10  F-LO                USAGE BINARY-LONG UNSIGNED.
               10  F-HI                USAGE BINARY-LONG UNSIGNED.
           05  B.
               10  B-LO                USAGE BINARY-LONG UNSIGNED.
               10  B-HI                USAGE BINARY-LONG UNSIGNED.
       01  GC.
           05  G.
               10  G-LO                USAGE BINARY-LONG UNSIGNED.
               10  G-HI                USAGE BINARY-LONG UNSIGNED.
           05  C.
               10  C-LO                USAGE BINARY-LONG UNSIGNED.
               10  C-HI                USAGE BINARY-LONG UNSIGNED.
       01  GB.
           05  GB-G                    PIC X(8).
           05  GB-B                    PIC X(8).
       01  SIGMAS.
           05  SIGMA-1.
               10  SIGMA-1-LO          USAGE BINARY-LONG UNSIGNED.
               10  SIGMA-1-HI          USAGE BINARY-LONG UNSIGNED.
           05  SIGMA-0.
               10  SIGMA-0-LO          USAGE BINARY-LONG UNSIGNED.
               10  SIGMA-0-HI          USAGE BINARY-LONG UNSIGNED.
       01  PICKS.
           05  CHOICE.
               10  CHOICE-LO           USAGE BINARY-LONG UNSIGNED.
               10  CHOICE-HI           USAGE BINARY-LONG UNSIGNED.
           05  MAJORITY.
               10  MAJORITY-LO         USAGE BINARY-LONG UNSIGNED.
               10  MAJORITY-HI         USAGE BINARY-LONG UNSIGNED.
       01  MASKS.
           05  MASK-E                  PIC X(8).
           05  MASK-AB                 PIC X(8).
       01  R.
           05  R-LO                    USAGE BINARY-LONG UNSIGNED.
           05  R-HI                    USAGE BINARY-LONG UNSIGNED.

       LINKAGE SECTION.
       COPY "HASHST.CPY".

       PROCEDURE DIVISION USING HASH-STATE.
       MAIN-PARA.
           IF TABLES-READY = "N"
               PERFORM MAKE-TABLES
           END-IF.

           PERFORM VARYING I FROM 1 BY 1 UNTIL I > 16
               MOVE HS-WORD(2 * I - 1) TO W-HI(I)
               MOVE HS-WORD(2 * I) TO W-LO(I)
           END-PERFORM.
           PERFORM VARYING I FROM 17 BY 1 UNTIL I > 80
               MOVE SMALL-1(1, W-BYTE(I - 2, 1) + 1) TO SIGMA-1
               MOVE SMALL-0(1, W-BYTE(I - 15, 1) + 1) TO SIGMA-0
               PERFORM VARYING N FROM 2 BY 1 UNTIL N > 8
                   MOVE SMALL-1(N, W-BYTE(I - 2, N) + 1) TO MASK-E
                   MOVE SMALL-0(N, W-BYTE(I - 15, N) + 1) TO MASK-AB
                   CALL "CBL_XOR" USING MASKS SIGMAS BY VALUE 16
               END-PERFORM
               MOVE W(I - 16) TO R
               COPY "ADD64.CPY" REPLACING ==:X:== BY ==W==
                   ==:S:== BY ==(I - 7)== ==:Y:== BY ==R==.
               COPY "ADD64.CPY" REPLACING ==:X:== BY ==SIGMA-0==
                   ==:S:== BY ==== ==:Y:== BY ==R==.
               COPY "ADD64.CPY" REPLACING ==:X:== BY ==SIGMA-1==
                   ==:S:== BY ==== ==:Y:== BY ==R==.
               MOVE R TO W(I)
           END-PERFORM.

           MOVE HS-PAIR(1) TO A.
           MOVE HS-PAIR(2) TO B.
           MOVE HS-PAIR(3) TO C.
           MOVE HS-PAIR(4) TO D.
           MOVE HS-PAIR(5) TO E.
           MOVE HS-PAIR(6) TO F.
           MOVE HS-PAIR(7) TO G.
           MOVE HS-PAIR(8) TO H.

      *> The steps are those of MIX-SHORT.
           PERFORM VARYING I FROM 1 BY 1 UNTIL I > 80
               MOVE FB TO PICKS
               CALL "CBL_XOR" USING GC PICKS BY VALUE 16
               MOVE E TO MASK-E
               MOVE A TO MASK-AB
               CALL "CBL_XOR" USING B MASK-AB BY VALUE 8
               CALL "CBL_AND" USING MASKS PICKS BY VALUE 16
               MOVE G TO GB-G
               MOVE B TO GB-B
               CALL "CBL_XOR" USING GB PICKS BY VALUE 16

               MOVE BIG-1(1, E-BYTE(1) + 1) TO SIGMA-1
               MOVE BIG-0(1, A-BYTE(1) + 1) TO SIGMA-0
               PERFORM VARYING N FROM 2 BY 1 UNTIL N > 8
                   MOVE BIG-1(N, E-BYTE(N) + 1) TO MASK-E
                   MOVE BIG-0(N, A-BYTE(N) + 1) TO MASK-AB
                   CALL "CBL_XOR" USING MASKS SIGMAS BY VALUE 16
               END-PERFORM

               COPY "ADD64.CPY" REPLACING ==:X:== BY ==SIGMA-1==
                   ==:S:== BY ==== ==:Y:== BY ==H==.
               COPY "ADD64.CPY" REPLACING ==:X:== BY ==CHOICE==
                   ==:S:== BY ==== ==:Y:== BY ==H==.
               COPY "ADD64.CPY" REPLACING ==:X:== BY ==ROUND==
                   ==:S:== BY ==(I)== ==:Y:== BY ==H==.
               COPY "ADD64.CPY" REPLACING ==:X:== BY ==W==
                   ==:S:== BY ==(I)== ==:Y:== BY ==H==.
               COPY "ADD64.CPY" REPLACING ==:X:== BY ==H==
                   ==:S:== BY ==== ==:Y:== BY ==D==.
               COPY "ADD64.CPY" REPLACING ==:X:== BY ==SIGMA-0==
                   ==:S:== BY ==== ==:Y:== BY ==H==.
               COPY "ADD64.CPY" REPLACING ==:X:== BY ==MAJORITY==
                   ==:S:== BY ==== ==:Y:== BY ==H==.
               MOVE H TO SIGMA-0
               MOVE D TO SIGMA-1
               MOVE G TO H
               MOVE F TO G
               MOVE E TO F
               MOVE SIGMA-1 TO E
               MOVE C TO D
               MOVE B TO C
               MOVE A TO B
               MOVE SIGMA-0 TO A
           END-PERFORM.

           MOVE A TO W(1).
           MOVE B TO W(2).
           MOVE C TO W(3).
           MOVE D TO W(4).
           MOVE E TO W(5).
           MOVE F TO W(6).
           MOVE G TO W(7).
           MOVE H TO W(8).
           PERFORM VARYING I FROM 1 BY 1 UNTIL I > 8
               MOVE HS-PAIR(I) TO R
               COPY "ADD64.CPY" REPLACING ==:X:== BY ==W==
                   ==:S:== BY ==(I)== ==:Y:== BY ==R==.
               MOVE R TO HS-PAIR(I)
           END-PERFORM.
           GOBACK.

       MAKE-TABLES.
           MOVE LOW-VALUES TO POWERS TABLES.
           MOVE 1 TO POWER-OF-2.
           PERFORM VARYING I FROM 1 BY 1 UNTIL I > 32
               MOVE POWER-OF-2 TO POWER-LO(I) POWER-HI(I + 32)
               ADD POWER-OF-2 TO POWER-OF-2
           END-PERFORM.
           PERFORM VARYING BYTE-NO FROM 1 BY 1 UNTIL BYTE-NO > 8
               MOVE 1 TO UPTO
               PERFORM VARYING N FROM 0 BY 1 UNTIL N > 7
                   COMPUTE BIT-NO = 8 * BYTE-NO - 8 + N
                   PERFORM ONE-BIT
                   PERFORM VARYING V FROM 1 BY 1 UNTIL V >= UPTO
                       MOVE BIG-SIGMAS(BYTE-NO, UPTO + 1) TO SIGMAS
                       CALL "CBL_XOR" USING
                           BIG-SIGMAS(BYTE-NO, V + 1) SIGMAS
                           BY VALUE 16
                       MOVE SIGMAS
                         TO BIG-SIGMAS(BYTE-NO, UPTO + V + 1)
                       MOVE SMALL-SIGMAS(BYTE-NO, UPTO + 1) TO SIGMAS
                       CALL "CBL_XOR" USING
                           SMALL-SIGMAS(BYTE-NO, V + 1) SIGMAS
                           BY VALUE 16
                       MOVE SIGMAS
                         TO SMALL-SIGMAS(BYTE-NO, UPTO + V + 1)
                   END-PERFORM
                   ADD UPTO TO UPTO
               END-PERFORM
           END-PERFORM.
           PERFORM VARYING I FROM 1 BY 1 UNTIL I > 80
               MOVE ROUND-HI-BIG(I) TO ROUND-HI(I)
               MOVE ROUND-LO-BIG(I) TO ROUND-LO(I)
           END-PERFORM.
           MOVE "Y" TO TABLES-READY.

       ONE-BIT.
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 36, 64) + 1.
           CALL "CBL_XOR" USING POWER(PLACE)
               BIG-0(BYTE-NO, UPTO + 1) BY VALUE 8.
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 30, 64) + 1.
           CALL "CBL_XOR" USING POWER(PLACE)
               BIG-0(BYTE-NO, UPTO + 1) BY VALUE 8.
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 25, 64) + 1.
           CALL "CBL_XOR" USING POWER(PLACE)
               BIG-0(BYTE-NO, UPTO + 1) BY VALUE 8.
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 50, 64) + 1.
           CALL "CBL_XOR" USING POWER(PLACE)
               BIG-1(BYTE-NO, UPTO + 1) BY VALUE 8.
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 46, 64) + 1.
           CALL "CBL_XOR" USING POWER(PLACE)
               BIG-1(BYTE-NO, UPTO + 1) BY VALUE 8.
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 23, 64) + 1.
           CALL "CBL_XOR" USING POWER(PLACE)
               BIG-1(BYTE-NO, UPTO + 1) BY VALUE 8.
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 63, 64) + 1.
           CALL "CBL_XOR" USING POWER(PLACE)
               SMALL-0(BYTE-NO, UPTO + 1) BY VALUE 8.
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 56, 64) + 1.
           CALL "CBL_XOR" USING POWER(PLACE)
               SMALL-0(BYTE-NO, UPTO + 1) BY VALUE 8.
           IF BIT-NO >= 7
               COMPUTE PLACE = BIT-NO - 7 + 1
               CALL "CBL_XOR" USING POWER(PLACE)
                   SMALL-0(BYTE-NO, UPTO + 1) BY VALUE 8
           END-IF.
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 45, 64) + 1.
           CALL "CBL_XOR" USING POWER(PLACE)
               SMALL-1(BYTE-NO, UPTO + 1) BY VALUE 8.
           COMPUTE PLACE = FUNCTION MOD(BIT-NO + 3, 64) + 1.
           CALL "CBL_XOR" USING POWER(PLACE)
               SMALL-1(BYTE-NO, UPTO + 1) BY VALUE 8.
           IF BIT-NO >= 6
               COMPUTE PLACE = BIT-NO - 6 + 1
               CALL "CBL_XOR" USING POWER(PLACE)
                   SMALL-1(BYTE-NO, UPTO + 1) BY VALUE 8
           END-IF.
       END PROGRAM MIX-LONG.

      *> The hash of a full file, which can have any size
       IDENTIFICATION DIVISION.
       PROGRAM-ID. HASH-FILE.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY "HASHST.CPY".
       77  FILE-NO                     USAGE BINARY-LONG.
       77  CHUNK                       PIC X(65536).
       77  CHUNK-ROOM                  USAGE BINARY-LONG VALUE 65536.
       77  CHUNK-SIZE                  USAGE BINARY-LONG.

       LINKAGE SECTION.
       01  FILE-ARG                    USAGE BINARY-LONG.
       01  HASH-KIND                   PIC X(6).
       01  DIGEST                      PIC X(64).
       01  DIGEST-SIZE                 USAGE BINARY-LONG.

       PROCEDURE DIVISION USING FILE-ARG HASH-KIND DIGEST DIGEST-SIZE.
       MAIN-PARA.
           CALL "OPEN-FILE" USING FILE-ARG FILE-NO.
           CALL "HASH-START" USING HASH-KIND HASH-STATE.
           PERFORM WITH TEST AFTER UNTIL CHUNK-SIZE < CHUNK-ROOM
               CALL "READ-PART" USING
                   FILE-ARG FILE-NO CHUNK CHUNK-ROOM CHUNK-SIZE
               CALL "HASH-ADD" USING HASH-STATE CHUNK CHUNK-SIZE
           END-PERFORM.
           CALL "CLOSE-FILE" USING FILE-NO.
           CALL "HASH-END" USING HASH-STATE DIGEST DIGEST-SIZE.
           GOBACK.
       END PROGRAM HASH-FILE.

      *> The SHA-256 of a file, as 64 characters
       IDENTIFICATION DIVISION.
       PROGRAM-ID. FINGERPRINT.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  HASH-KIND                   PIC X(6) VALUE "sha256".
       77  DIGEST                      PIC X(64).
       77  DIGEST-SIZE                 USAGE BINARY-LONG.

       LINKAGE SECTION.
       01  FILE-ARG                    USAGE BINARY-LONG.
       01  HEX-TEXT                    PIC X(64).

       PROCEDURE DIVISION USING FILE-ARG HEX-TEXT.
       MAIN-PARA.
           CALL "HASH-FILE" USING
               FILE-ARG HASH-KIND DIGEST DIGEST-SIZE.
           CALL "TO-HEX" USING DIGEST HEX-TEXT.
           GOBACK.
       END PROGRAM FINGERPRINT.

      *> The 32 bytes of a SHA-256 as 64 characters
       IDENTIFICATION DIVISION.
       PROGRAM-ID. TO-HEX.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  DIGITS                      PIC X(16)
                                       VALUE "0123456789abcdef".
       77  I                           USAGE BINARY-LONG SYNC.
       77  HIGH-PART                   USAGE BINARY-LONG SYNC.
       77  LOW-PART                    USAGE BINARY-LONG SYNC.

       LINKAGE SECTION.
       01  DIGEST.
           05  DIGEST-BYTE             USAGE BINARY-CHAR UNSIGNED
                                       OCCURS 32.
       01  HEX-TEXT                    PIC X(64).

       PROCEDURE DIVISION USING DIGEST HEX-TEXT.
       MAIN-PARA.
           PERFORM VARYING I FROM 1 BY 1 UNTIL I > 32
               DIVIDE DIGEST-BYTE(I) BY 16
                   GIVING HIGH-PART REMAINDER LOW-PART
               MOVE DIGITS(HIGH-PART + 1:1) TO HEX-TEXT(2 * I - 1:1)
               MOVE DIGITS(LOW-PART + 1:1) TO HEX-TEXT(2 * I:1)
           END-PERFORM.
           GOBACK.
       END PROGRAM TO-HEX.
