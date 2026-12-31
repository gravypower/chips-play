      *> SIGN.COB - SSH signatures, the list of signers, and the one
      *> place that says yes to a signature

      *> Undoes base64. It needs its =, has no other character, and its
      *> unused bits are 0. When it is wrong, WHY says so.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. UNDO-64.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  LETTERS                     PIC X(64) VALUE
           "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
           & "0123456789+/".
       01  DIGIT-DATA.
           05  DIGIT                   USAGE BINARY-LONG OCCURS 256.
       77  DIGITS-READY                PIC X VALUE "N".
       01  ONE-BYTE                    PIC X.
       01  ONE-NUMBER REDEFINES ONE-BYTE
                                       USAGE BINARY-CHAR UNSIGNED.
       77  PAD-COUNT                   USAGE BINARY-LONG.
       77  EXTRA                       USAGE BINARY-LONG.
       77  I                           USAGE BINARY-LONG SYNC.
       77  J                           USAGE BINARY-LONG SYNC.
       01  FOUR-DIGITS.
           05  D                       USAGE BINARY-LONG OCCURS 4.
      *> Four digits are three bytes. COMP has its largest byte first.
       01  THREE-BYTES                 PIC 9(9) COMP.
       01  FILLER REDEFINES THREE-BYTES.
           05  FILLER                  PIC X.
           05  THE-BYTES               PIC X(3).
       COPY "SHARED.CPY".

       LINKAGE SECTION.
       01  SOME-TEXT.
           05  TEXT-BYTE               USAGE BINARY-CHAR UNSIGNED
                                       OCCURS 8388608.
       01  TEXT-SIZE                   USAGE BINARY-LONG.
       01  PLAIN-DATA                  PIC X(8388608).
       01  PLAIN-SIZE                  USAGE BINARY-LONG.

       PROCEDURE DIVISION USING
           SOME-TEXT TEXT-SIZE PLAIN-DATA PLAIN-SIZE.
       MAIN-PARA.
           IF DIGITS-READY = "N"
               PERFORM MAKE-DIGITS
           END-IF.
           MOVE 0 TO PLAIN-SIZE.
           MOVE "the base64 is wrong" TO WHY.
           DIVIDE TEXT-SIZE BY 4 GIVING I REMAINDER EXTRA.
           IF TEXT-SIZE = 0 OR EXTRA NOT = 0
               GOBACK
           END-IF.
           MOVE 0 TO PAD-COUNT.
           IF TEXT-BYTE(TEXT-SIZE) = 61
               ADD 1 TO PAD-COUNT
               IF TEXT-BYTE(TEXT-SIZE - 1) = 61
                   ADD 1 TO PAD-COUNT
               END-IF
           END-IF.

           PERFORM VARYING I FROM 0 BY 4 UNTIL I = TEXT-SIZE
               PERFORM VARYING J FROM 1 BY 1 UNTIL J > 4
                   MOVE DIGIT(TEXT-BYTE(I + J) + 1) TO D(J)
                   IF I + J > TEXT-SIZE - PAD-COUNT
                       MOVE 0 TO D(J)
                   END-IF
                   IF D(J) < 0
                       GOBACK
                   END-IF
               END-PERFORM
               COMPUTE THREE-BYTES =
                   ((D(1) * 64 + D(2)) * 64 + D(3)) * 64 + D(4)
               MOVE THE-BYTES TO PLAIN-DATA(PLAIN-SIZE + 1:3)
               ADD 3 TO PLAIN-SIZE
           END-PERFORM.

      *> The bytes that the = takes away hold the unused bits.
           SUBTRACT PAD-COUNT FROM PLAIN-SIZE.
           IF PAD-COUNT > 0
               IF THE-BYTES(4 - PAD-COUNT:PAD-COUNT) NOT = LOW-VALUES
                   GOBACK
               END-IF
           END-IF.
           MOVE SPACES TO WHY.
           GOBACK.

       MAKE-DIGITS.
           PERFORM VARYING I FROM 1 BY 1 UNTIL I > 256
               MOVE -1 TO DIGIT(I)
           END-PERFORM.
           PERFORM VARYING I FROM 1 BY 1 UNTIL I > 64
               MOVE LETTERS(I:1) TO ONE-BYTE
               MOVE I TO DIGIT(ONE-NUMBER + 1)
               SUBTRACT 1 FROM DIGIT(ONE-NUMBER + 1)
           END-PERFORM.
           MOVE "Y" TO DIGITS-READY.
       END PROGRAM UNDO-64.

      *> Finds a text as SSH writes it: its size in four bytes, the
      *> largest first, and its bytes. AT-BYTE moves after it. When WHY
      *> already has a reason, nothing happens.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. TAKE-SSH-TEXT.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  SIZE-WORD                   PIC 9(9) COMP.
       77  REST                        USAGE BINARY-DOUBLE.
       COPY "SHARED.CPY".

       LINKAGE SECTION.
       01  SOME-DATA                   PIC X(8388608).
       01  DATA-SIZE                   USAGE BINARY-LONG.
       01  AT-BYTE                     USAGE BINARY-LONG.
       01  PART-AT                     USAGE BINARY-LONG.
       01  PART-SIZE                   USAGE BINARY-LONG.

       PROCEDURE DIVISION USING
           SOME-DATA DATA-SIZE AT-BYTE PART-AT PART-SIZE.
       MAIN-PARA.
           MOVE 1 TO PART-AT.
           MOVE 0 TO PART-SIZE.
           IF WHY NOT = SPACES
               GOBACK
           END-IF.
           MOVE "a part is cut off" TO WHY.
           COMPUTE REST = DATA-SIZE - AT-BYTE + 1 - 4.
           IF REST < 0
               GOBACK
           END-IF.
           MOVE SOME-DATA(AT-BYTE:4) TO SIZE-WORD(1:4).
           IF SIZE-WORD > REST
               GOBACK
           END-IF.
           COMPUTE PART-AT = AT-BYTE + 4.
           MOVE SIZE-WORD TO PART-SIZE.
           COMPUTE AT-BYTE = PART-AT + PART-SIZE.
           MOVE SPACES TO WHY.
           GOBACK.
       END PROGRAM TAKE-SSH-TEXT.

      *> Takes the second of two texts, which has to have WANT-SIZE
      *> bytes. The first is ssh-ed25519, and nothing comes after the
      *> second.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. TAKE-TWO-TEXTS.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  AT-BYTE                     USAGE BINARY-LONG.
       77  KIND-AT                     USAGE BINARY-LONG.
       77  KIND-SIZE                   USAGE BINARY-LONG.
       77  VALUE-AT                    USAGE BINARY-LONG.
       77  VALUE-SIZE                  USAGE BINARY-LONG.
       COPY "SHARED.CPY".

       LINKAGE SECTION.
       01  SOME-DATA                   PIC X(8388608).
       01  DATA-SIZE                   USAGE BINARY-LONG.
       01  WANT-DATA                   PIC X(64).
       01  WANT-SIZE                   USAGE BINARY-LONG.

       PROCEDURE DIVISION USING
           SOME-DATA DATA-SIZE WANT-DATA WANT-SIZE.
       MAIN-PARA.
           MOVE 1 TO AT-BYTE.
           CALL "TAKE-SSH-TEXT" USING
               SOME-DATA DATA-SIZE AT-BYTE KIND-AT KIND-SIZE.
           CALL "TAKE-SSH-TEXT" USING
               SOME-DATA DATA-SIZE AT-BYTE VALUE-AT VALUE-SIZE.
           IF WHY NOT = SPACES
               GOBACK
           END-IF.
           IF KIND-SIZE NOT = 11
               MOVE "the type is not ssh-ed25519" TO WHY
               GOBACK
           END-IF.
           IF SOME-DATA(KIND-AT:11) NOT = "ssh-ed25519"
               MOVE "the type is not ssh-ed25519" TO WHY
               GOBACK
           END-IF.
           IF AT-BYTE <= DATA-SIZE
               MOVE "there are bytes after the key or the signature"
                   TO WHY
               GOBACK
           END-IF.
           IF VALUE-SIZE NOT = WANT-SIZE
               MOVE "the key or the signature has a wrong length" TO WHY
               GOBACK
           END-IF.
           MOVE SOME-DATA(VALUE-AT:WANT-SIZE) TO WANT-DATA(1:WANT-SIZE).
           GOBACK.
       END PROGRAM TAKE-TWO-TEXTS.

      *> Reads a signature file. This checks the form, and not the
      *> signature.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. READ-SIGNATURE.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  LIMIT-SIZE                  USAGE BINARY-LONG VALUE 1048576.
       77  FILE-SIZE                   USAGE BINARY-LONG.
       77  AT-BYTE                     USAGE BINARY-LONG.
       77  LINE-AT                     USAGE BINARY-LONG.
       77  LINE-SIZE                   USAGE BINARY-LONG.
       77  FOUND                       PIC X.
       77  FULL-FILE                   USAGE BINARY-LONG VALUE 0.
       77  CODED-SIZE                  USAGE BINARY-LONG.
       77  PLAIN-SIZE                  USAGE BINARY-LONG.
       77  FIRST-LINE                  PIC X(29) VALUE
           "-----BEGIN SSH SIGNATURE-----".
       77  FIRST-SIZE                  USAGE BINARY-LONG VALUE 29.
       77  LAST-LINE                   PIC X(27) VALUE
           "-----END SSH SIGNATURE-----".
       77  LAST-SIZE                   USAGE BINARY-LONG VALUE 27.
       77  MATCHES                     PIC X.
       77  KEY-AT                      USAGE BINARY-LONG.
       77  KEY-SIZE                    USAGE BINARY-LONG.
       77  PURPOSE-AT                  USAGE BINARY-LONG.
       77  RESERVED-AT                 USAGE BINARY-LONG.
       77  RESERVED-SIZE               USAGE BINARY-LONG.
       77  KIND-AT                     USAGE BINARY-LONG.
       77  KIND-SIZE                   USAGE BINARY-LONG.
       77  BYTES-AT                    USAGE BINARY-LONG.
       77  BYTES-SIZE                  USAGE BINARY-LONG.
       77  WANT-KEY                    USAGE BINARY-LONG VALUE 32.
       77  WANT-BYTES                  USAGE BINARY-LONG VALUE 64.
       COPY "SHARED.CPY".
       01  FILE-TEXT                   PIC X(1048600).
       01  CODED-TEXT                  PIC X(1048600).
       01  PLAIN-DATA                  PIC X(1048600).

       LINKAGE SECTION.
       01  FILE-ARG                    USAGE BINARY-LONG.
       COPY "SIGNED.CPY".

       PROCEDURE DIVISION USING FILE-ARG SIGNATURE-PARTS.
       MAIN-PARA.
           CALL "READ-SMALL" USING
               FILE-ARG LIMIT-SIZE FILE-TEXT FILE-SIZE.
           MOVE 1 TO AT-BYTE.
           PERFORM TAKE-LINE.
           CALL "IS-SAME" USING FILE-TEXT(LINE-AT:1) LINE-SIZE
               FIRST-LINE FIRST-SIZE MATCHES.
           IF MATCHES = "N"
               MOVE "the first line is not that of a signature" TO WHY
               CALL "REFUSE" USING FILE-ARG FULL-FILE
           END-IF.

           MOVE 0 TO CODED-SIZE.
           MOVE "N" TO MATCHES.
           PERFORM UNTIL MATCHES = "Y"
               PERFORM TAKE-LINE
               IF FOUND = "N"
                   MOVE "the last line of a signature is missing" TO WHY
                   CALL "REFUSE" USING FILE-ARG FULL-FILE
               END-IF
               IF LINE-SIZE = 0
                   MOVE "it has an empty line" TO WHY
                   CALL "REFUSE" USING FILE-ARG FULL-FILE
               END-IF
               CALL "IS-SAME" USING FILE-TEXT(LINE-AT:1) LINE-SIZE
                   LAST-LINE LAST-SIZE MATCHES
               IF MATCHES = "N"
                   MOVE FILE-TEXT(LINE-AT:LINE-SIZE)
                     TO CODED-TEXT(CODED-SIZE + 1:LINE-SIZE)
                   ADD LINE-SIZE TO CODED-SIZE
               END-IF
           END-PERFORM.
           IF AT-BYTE <= FILE-SIZE
               MOVE "there is text after the signature" TO WHY
               CALL "REFUSE" USING FILE-ARG FULL-FILE
           END-IF.

           CALL "UNDO-64" USING
               CODED-TEXT CODED-SIZE PLAIN-DATA PLAIN-SIZE.
           IF WHY = SPACES
               IF PLAIN-SIZE < 10
                   OR PLAIN-DATA(1:10) NOT = "SSHSIG" & X"00000001"
                   MOVE "it is not an SSH signature of version 1" TO WHY
               END-IF
           END-IF.
           MOVE 11 TO AT-BYTE.
           CALL "TAKE-SSH-TEXT" USING PLAIN-DATA PLAIN-SIZE AT-BYTE
               KEY-AT KEY-SIZE.
           CALL "TAKE-SSH-TEXT" USING PLAIN-DATA PLAIN-SIZE AT-BYTE
               PURPOSE-AT SG-PURPOSE-SIZE.
           CALL "TAKE-SSH-TEXT" USING PLAIN-DATA PLAIN-SIZE AT-BYTE
               RESERVED-AT RESERVED-SIZE.
           CALL "TAKE-SSH-TEXT" USING PLAIN-DATA PLAIN-SIZE AT-BYTE
               KIND-AT KIND-SIZE.
           CALL "TAKE-SSH-TEXT" USING PLAIN-DATA PLAIN-SIZE AT-BYTE
               BYTES-AT BYTES-SIZE.
           IF WHY = SPACES AND AT-BYTE <= PLAIN-SIZE
               MOVE "there are bytes after the last part" TO WHY
           END-IF.
           IF WHY = SPACES AND RESERVED-SIZE NOT = 0
               MOVE "the reserved part is not empty" TO WHY
           END-IF.
           IF WHY = SPACES
               MOVE "the hash is not sha256 or sha512" TO WHY
               IF KIND-SIZE = 6
                   MOVE PLAIN-DATA(KIND-AT:6) TO SG-KIND
                   IF SG-KIND = "sha256" OR SG-KIND = "sha512"
                       MOVE SPACES TO WHY
                   END-IF
               END-IF
           END-IF.
           IF WHY = SPACES
               CALL "TAKE-TWO-TEXTS" USING
                   PLAIN-DATA(KEY-AT:1) KEY-SIZE SG-KEY WANT-KEY
           END-IF.
           IF WHY = SPACES
               CALL "TAKE-TWO-TEXTS" USING
                   PLAIN-DATA(BYTES-AT:1) BYTES-SIZE
                   SG-BYTES WANT-BYTES
           END-IF.
           IF WHY NOT = SPACES
               CALL "REFUSE" USING FILE-ARG FULL-FILE
           END-IF.
           IF SG-PURPOSE-SIZE > 0
               MOVE PLAIN-DATA(PURPOSE-AT:SG-PURPOSE-SIZE) TO SG-PURPOSE
           END-IF.
           GOBACK.

       TAKE-LINE.
           CALL "NEXT-LINE" USING FILE-TEXT FILE-SIZE AT-BYTE
               LINE-AT LINE-SIZE FOUND.
       END PROGRAM READ-SIGNATURE.

      *> Reads the list. One wrong line, or one key two times, is wrong
      *> for the full list.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. READ-SIGNERS.

       ENVIRONMENT DIVISION.
       CONFIGURATION SECTION.
       SPECIAL-NAMES.
           CLASS NAME-CHARACTERS IS "a" THRU "z" "A" THRU "Z"
               "0" THRU "9" "." "_" "-" "+" "@".

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  LIMIT-SIZE                  USAGE BINARY-LONG VALUE 1048576.
       77  FILE-SIZE                   USAGE BINARY-LONG.
       77  AT-BYTE                     USAGE BINARY-LONG.
       77  LINE-AT                     USAGE BINARY-LONG.
       77  LINE-SIZE                   USAGE BINARY-LONG.
       77  LINE-END                    USAGE BINARY-LONG.
       77  FOUND                       PIC X.
       77  GOOD                        PIC X.
       77  LINE-NO                     USAGE BINARY-LONG.
       77  AT-WORD                     USAGE BINARY-LONG.
       77  WORD-SIZE                   USAGE BINARY-LONG.
       77  NAME-AT                     USAGE BINARY-LONG.
       77  NAME-SIZE                   USAGE BINARY-LONG.
       77  PLAIN-SIZE                  USAGE BINARY-LONG.
       77  WANT-KEY                    USAGE BINARY-LONG VALUE 32.
       01  NEW-KEY                     PIC X(32).
       01  NEW-KEY-PARTS REDEFINES NEW-KEY.
           05  FIRST-PART              USAGE BINARY-SHORT UNSIGNED.
           05  FILLER                  PIC X(30).
      *> For each start of a key, the last signer whose key has it. So a
      *> new key is compared with only a few others.
       01  NEWEST-KEYS.
           05  NEWEST                  USAGE BINARY-LONG OCCURS 65536.
       77  K                           USAGE BINARY-LONG.
       COPY "SHARED.CPY".
       01  PLAIN-DATA                  PIC X(1048600).

       LINKAGE SECTION.
       01  FILE-ARG                    USAGE BINARY-LONG.
       COPY "SIGNED.CPY".

       PROCEDURE DIVISION USING FILE-ARG SIGNER-LIST.
       MAIN-PARA.
           CALL "READ-SMALL" USING
               FILE-ARG LIMIT-SIZE SIGNER-TEXT FILE-SIZE.
           MOVE 0 TO LINE-NO SIGNER-COUNT.
           CALL "IS-UTF8" USING SIGNER-TEXT FILE-SIZE GOOD.
           IF GOOD = "N"
               MOVE "it is not UTF-8" TO WHY
               CALL "REFUSE" USING FILE-ARG LINE-NO
           END-IF.
           MOVE LOW-VALUES TO NEWEST-KEYS.

           MOVE 1 TO AT-BYTE.
           PERFORM TAKE-LINE.
           PERFORM UNTIL FOUND = "N"
               MOVE LINE-AT TO AT-WORD
               PERFORM TAKE-WORD
               IF WORD-SIZE > 0
                   IF SIGNER-TEXT(AT-WORD:1) NOT = "#"
                       PERFORM TAKE-SIGNER
                       IF WHY NOT = SPACES
                           CALL "REFUSE" USING FILE-ARG LINE-NO
                       END-IF
                   END-IF
               END-IF
               PERFORM TAKE-LINE
           END-PERFORM.
           GOBACK.

       TAKE-LINE.
           ADD 1 TO LINE-NO.
           CALL "NEXT-LINE" USING SIGNER-TEXT FILE-SIZE AT-BYTE
               LINE-AT LINE-SIZE FOUND.
           MOVE LINE-AT TO LINE-END.
           ADD LINE-SIZE TO LINE-END.

      *> Finds the word at AT-WORD or after it. Spaces and tabs are
      *> between words.
       TAKE-WORD.
           PERFORM UNTIL AT-WORD >= LINE-END
                   OR (SIGNER-TEXT(AT-WORD:1) NOT = " "
                   AND SIGNER-TEXT(AT-WORD:1) NOT = X"09")
               ADD 1 TO AT-WORD
           END-PERFORM.
           MOVE AT-WORD TO K.
           PERFORM UNTIL K >= LINE-END
                   OR SIGNER-TEXT(K:1) = " " OR = X"09"
               ADD 1 TO K
           END-PERFORM.
           MOVE K TO WORD-SIZE.
           SUBTRACT AT-WORD FROM WORD-SIZE.

      *> What comes after the key is a comment.
       TAKE-SIGNER.
           MOVE AT-WORD TO NAME-AT.
           MOVE WORD-SIZE TO NAME-SIZE.
           MOVE SPACES TO WHY.
           IF SIGNER-TEXT(NAME-AT:NAME-SIZE) IS NOT NAME-CHARACTERS
               MOVE "the name has a character that a name cannot have"
                   TO WHY
           END-IF.
           IF WHY = SPACES
               ADD WORD-SIZE TO AT-WORD
               PERFORM TAKE-WORD
               MOVE "the word after the name is not ssh-ed25519" TO WHY
               IF WORD-SIZE = 11
                   IF SIGNER-TEXT(AT-WORD:11) = "ssh-ed25519"
                       MOVE SPACES TO WHY
                   END-IF
               END-IF
           END-IF.
           IF WHY = SPACES
               ADD WORD-SIZE TO AT-WORD
               PERFORM TAKE-WORD
               CALL "UNDO-64" USING SIGNER-TEXT(AT-WORD:1) WORD-SIZE
                   PLAIN-DATA PLAIN-SIZE
           END-IF.
           IF WHY = SPACES
               CALL "TAKE-TWO-TEXTS" USING
                   PLAIN-DATA PLAIN-SIZE NEW-KEY WANT-KEY
           END-IF.
           IF WHY = SPACES
               PERFORM ADD-SIGNER
           END-IF.

       ADD-SIGNER.
           MOVE NEWEST(FIRST-PART + 1) TO K.
           PERFORM UNTIL K = 0
               IF SIGNER-KEY(K) = NEW-KEY
                   MOVE "this key is there two times" TO WHY
               END-IF
               MOVE SIGNER-NEXT(K) TO K
           END-PERFORM.
           ADD 1 TO SIGNER-COUNT.
           MOVE NEW-KEY TO SIGNER-KEY(SIGNER-COUNT).
           MOVE NAME-AT TO SIGNER-AT(SIGNER-COUNT).
           MOVE NAME-SIZE TO SIGNER-SIZE(SIGNER-COUNT).
           MOVE NEWEST(FIRST-PART + 1) TO SIGNER-NEXT(SIGNER-COUNT).
           MOVE SIGNER-COUNT TO NEWEST(FIRST-PART + 1).
       END PROGRAM READ-SIGNERS.

      *> The number of the signer, or 0 and a reason in WHY. This is the
      *> one place that says yes to a signature. DIGEST is the hash of
      *> the file, of the kind that the signature names.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. WHO-SIGNED.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  I                           USAGE BINARY-LONG SYNC.
       77  FOUND-SIGNER                USAGE BINARY-LONG.
       77  MATCHES                     PIC X.
       77  GOOD                        PIC X.
       77  HASH-KIND                   PIC X(6) VALUE "sha512".
       77  CHECK-HASH                  PIC X(64).
       77  CHECK-SIZE                  USAGE BINARY-LONG.
       77  FORM-NAME                   PIC X(6) VALUE "SSHSIG".
       77  SIZE-WORD                   PIC 9(9) COMP.
       77  FOUR                        USAGE BINARY-LONG VALUE 4.
       77  SIX                         USAGE BINARY-LONG VALUE 6.
       77  THIRTY-TWO                  USAGE BINARY-LONG VALUE 32.
       COPY "HASHST.CPY".
       COPY "SHARED.CPY".

       LINKAGE SECTION.
       COPY "SIGNED.CPY".
       01  DIGEST                      PIC X(64).
       01  DIGEST-SIZE                 USAGE BINARY-LONG.
       01  PURPOSE                     PIC X(8388608).
       01  PURPOSE-SIZE                USAGE BINARY-LONG.
       01  WHO                         USAGE BINARY-LONG.

       PROCEDURE DIVISION USING SIGNATURE-PARTS SIGNER-LIST
           DIGEST DIGEST-SIZE PURPOSE PURPOSE-SIZE WHO.
       MAIN-PARA.
           MOVE 0 TO WHO FOUND-SIGNER.
           CALL "IS-SAME" USING SG-PURPOSE SG-PURPOSE-SIZE
               PURPOSE PURPOSE-SIZE MATCHES.
           IF MATCHES = "N"
               MOVE "the signature is for another purpose" TO WHY
               GOBACK
           END-IF.
           PERFORM VARYING I FROM 1 BY 1 UNTIL I > SIGNER-COUNT
               IF SIGNER-KEY(I) = SG-KEY
                   MOVE I TO FOUND-SIGNER
               END-IF
           END-PERFORM.
           IF FOUND-SIGNER = 0
               MOVE "the key of the signature is not in the list of sig"
                   & "ners" TO WHY
               GOBACK
           END-IF.

      *> Ed25519 hashes the first half of the signature, the key, and
      *> what was signed. For SSH, that is not the file, but its hash
      *> with the purpose and the kind of hash in front.
           CALL "HASH-START" USING HASH-KIND HASH-STATE.
           CALL "HASH-ADD" USING HASH-STATE SG-BYTES THIRTY-TWO.
           CALL "HASH-ADD" USING HASH-STATE SG-KEY THIRTY-TWO.
           CALL "HASH-ADD" USING HASH-STATE FORM-NAME SIX.
           MOVE PURPOSE-SIZE TO SIZE-WORD.
           CALL "HASH-ADD" USING HASH-STATE SIZE-WORD FOUR.
           CALL "HASH-ADD" USING HASH-STATE PURPOSE PURPOSE-SIZE.
           MOVE 0 TO SIZE-WORD.
           CALL "HASH-ADD" USING HASH-STATE SIZE-WORD FOUR.
           MOVE 6 TO SIZE-WORD.
           CALL "HASH-ADD" USING HASH-STATE SIZE-WORD FOUR.
           CALL "HASH-ADD" USING HASH-STATE SG-KIND SIX.
           MOVE DIGEST-SIZE TO SIZE-WORD.
           CALL "HASH-ADD" USING HASH-STATE SIZE-WORD FOUR.
           CALL "HASH-ADD" USING HASH-STATE DIGEST DIGEST-SIZE.
           CALL "HASH-END" USING HASH-STATE CHECK-HASH CHECK-SIZE.

           CALL "IS-GOOD" USING SG-KEY SG-BYTES CHECK-HASH GOOD.
           IF GOOD = "Y"
               MOVE FOUND-SIGNER TO WHO
               MOVE SPACES TO WHY
           ELSE
               MOVE "the signature is not good for these bytes" TO WHY
           END-IF.
           GOBACK.
       END PROGRAM WHO-SIGNED.
