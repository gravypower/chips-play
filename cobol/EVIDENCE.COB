      *> EVIDENCE.COB - the readers of a requirement, of evidence and of
      *> a receipt

      *> Reads a requirement. It stops at the first line that is wrong.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. READ-REQUIREMENT.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  LIMIT-SIZE                  USAGE BINARY-LONG VALUE 1048576.
       77  FILE-SIZE                   USAGE BINARY-LONG.
       77  AT-BYTE                     USAGE BINARY-LONG.
       77  LINE-AT                     USAGE BINARY-LONG.
       77  LINE-SIZE                   USAGE BINARY-LONG.
       77  FOUND                       PIC X.
       77  GOOD                        PIC X.
       77  LINE-NO                     USAGE BINARY-LONG.
       77  I                           USAGE BINARY-LONG SYNC.
      *> The start of a line, with spaces after a short one
       01  LINE-START                  PIC X(8).
       77  HASH-KIND                   PIC X(6) VALUE "sha256".
       77  DIGEST                      PIC X(64).
       77  DIGEST-SIZE                 USAGE BINARY-LONG.
       COPY "HASHST.CPY".
       COPY "SHARED.CPY".
       01  FILE-TEXT                   PIC X(1048600).

       LINKAGE SECTION.
       01  FILE-ARG                    USAGE BINARY-LONG.
       COPY "REQUIRE.CPY".

       PROCEDURE DIVISION USING FILE-ARG REQUIREMENT.
       MAIN-PARA.
           CALL "READ-SMALL" USING
               FILE-ARG LIMIT-SIZE FILE-TEXT FILE-SIZE.
           MOVE 0 TO LINE-NO RQ-ID-SIZE RQ-TITLE-SIZE.
           CALL "IS-UTF8" USING FILE-TEXT FILE-SIZE GOOD.
           IF GOOD = "N"
               MOVE "it is not UTF-8" TO WHY
               CALL "REFUSE" USING FILE-ARG LINE-NO
           END-IF.

           MOVE 1 TO AT-BYTE.
           PERFORM TAKE-LINE.
           IF LINE-SIZE NOT = 3 OR LINE-START NOT = "---"
               MOVE "the first line is not '---'" TO WHY
               CALL "REFUSE" USING FILE-ARG LINE-NO
           END-IF.
           PERFORM TAKE-LINE.
           PERFORM UNTIL LINE-SIZE = 3 AND LINE-START = "---"
               IF FOUND = "N"
                   MOVE 0 TO LINE-NO
                   MOVE "the header has no last line '---'" TO WHY
                   CALL "REFUSE" USING FILE-ARG LINE-NO
               END-IF
               EVALUATE TRUE
                   WHEN LINE-SIZE >= 4 AND LINE-START(1:4) = "id: "
                       PERFORM TAKE-ID
                   WHEN LINE-SIZE >= 7 AND LINE-START(1:7) = "title: "
                       PERFORM TAKE-TITLE
                   WHEN OTHER
                       MOVE "this is not 'id: <id>', 'title: <title>' "
                           & "or '---'" TO WHY
                       CALL "REFUSE" USING FILE-ARG LINE-NO
               END-EVALUATE
               PERFORM TAKE-LINE
           END-PERFORM.

           MOVE 0 TO LINE-NO.
           IF RQ-ID-SIZE = 0
               MOVE "the header has no id" TO WHY
               CALL "REFUSE" USING FILE-ARG LINE-NO
           END-IF.
           IF RQ-TITLE-SIZE = 0
               MOVE "the header has no title" TO WHY
               CALL "REFUSE" USING FILE-ARG LINE-NO
           END-IF.
           PERFORM VARYING I FROM AT-BYTE BY 1 UNTIL I > FILE-SIZE
               IF FILE-TEXT(I:1) NOT = SPACE AND NOT = X"09"
                   AND NOT = X"0A" AND NOT = X"0D"
                   PERFORM MAKE-FINGERPRINT
                   GOBACK
               END-IF
           END-PERFORM.
           MOVE "there is no text after the header" TO WHY.
           CALL "REFUSE" USING FILE-ARG LINE-NO.

       TAKE-LINE.
           ADD 1 TO LINE-NO.
           CALL "NEXT-LINE" USING FILE-TEXT FILE-SIZE AT-BYTE
               LINE-AT LINE-SIZE FOUND.
           MOVE SPACES TO LINE-START.
           IF LINE-SIZE > 0
               MOVE FILE-TEXT(LINE-AT:LINE-SIZE) TO LINE-START
           END-IF.

       TAKE-ID.
           IF RQ-ID-SIZE > 0
               MOVE "this is a second id" TO WHY
               CALL "REFUSE" USING FILE-ARG LINE-NO
           END-IF.
           ADD 4 TO LINE-AT.
           SUBTRACT 4 FROM LINE-SIZE.
           CALL "IS-REQUIREMENT-ID" USING
               FILE-TEXT(LINE-AT:1) LINE-SIZE GOOD.
           IF GOOD = "N"
               MOVE "the id is not 'RQ-' and words of a-z and 0-9 with "
                   & "one '-' between them" TO WHY
               CALL "REFUSE" USING FILE-ARG LINE-NO
           END-IF.
           MOVE LINE-SIZE TO RQ-ID-SIZE.
           MOVE FILE-TEXT(LINE-AT:LINE-SIZE) TO RQ-ID.

       TAKE-TITLE.
           IF RQ-TITLE-SIZE > 0
               MOVE "this is a second title" TO WHY
               CALL "REFUSE" USING FILE-ARG LINE-NO
           END-IF.
           ADD 7 TO LINE-AT.
           SUBTRACT 7 FROM LINE-SIZE.
           CALL "CHECK-PLAIN" USING FILE-TEXT(LINE-AT:1) LINE-SIZE.
           IF WHY NOT = SPACES
               CALL "REFUSE" USING FILE-ARG LINE-NO
           END-IF.
           MOVE LINE-SIZE TO RQ-TITLE-SIZE.
           MOVE FILE-TEXT(LINE-AT:LINE-SIZE) TO RQ-TITLE.

       MAKE-FINGERPRINT.
           CALL "HASH-START" USING HASH-KIND HASH-STATE.
           CALL "HASH-ADD" USING HASH-STATE FILE-TEXT FILE-SIZE.
           CALL "HASH-END" USING HASH-STATE DIGEST DIGEST-SIZE.
           CALL "TO-HEX" USING DIGEST RQ-SHA.
       END PROGRAM READ-REQUIREMENT.

      *> Reads evidence, or a receipt. That is a line more, and then
      *> evidence with the verdict pass.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. READ-EVIDENCE.

       ENVIRONMENT DIVISION.
       CONFIGURATION SECTION.
       SPECIAL-NAMES.
           CLASS HASH-CHARACTERS IS "0" THRU "9" "a" THRU "f".

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  LIMIT-SIZE                  USAGE BINARY-LONG.
       77  RECEIPT-LINE                PIC X(11)
                                       VALUE "receipt: 1" & X"0A".
       77  AT-BYTE                     USAGE BINARY-LONG.
       77  LINE-NO                     USAGE BINARY-LONG.
       77  I                           USAGE BINARY-LONG SYNC.
       77  J                           USAGE BINARY-LONG SYNC.
       77  GOOD                        PIC X.
       01  NAME-DATA.
           05  FILLER PIC X(22) VALUE "13requirement: ".
           05  FILLER PIC X(22) VALUE "20requirement-sha256: ".
           05  FILLER PIC X(22) VALUE "14build-sha256: ".
           05  FILLER PIC X(22) VALUE "09verdict: ".
           05  FILLER PIC X(22) VALUE "06tool: ".
           05  FILLER PIC X(22) VALUE "14tool-version: ".
       01  NAMES REDEFINES NAME-DATA.
           05  FILLER OCCURS 6.
               10  NAME-SIZE           PIC 99.
               10  NAME-TEXT           PIC X(20).
       77  NEED-SIZE                   USAGE BINARY-LONG.
       COPY "SHARED.CPY".

       LINKAGE SECTION.
       01  FILE-ARG                    USAGE BINARY-LONG.
       01  IS-RECEIPT                  PIC X.
       COPY "EVIDENCE.CPY".

       PROCEDURE DIVISION USING FILE-ARG IS-RECEIPT EVIDENCE.
       MAIN-PARA.
           MOVE 1048576 TO LIMIT-SIZE.
           IF IS-RECEIPT = "Y"
               ADD 11 TO LIMIT-SIZE
           END-IF.
           CALL "READ-SMALL" USING
               FILE-ARG LIMIT-SIZE EV-TEXT EV-SIZE.
           MOVE 0 TO LINE-NO.
           CALL "IS-UTF8" USING EV-TEXT EV-SIZE GOOD.
           IF GOOD = "N"
               MOVE "it is not UTF-8" TO WHY
               CALL "REFUSE" USING FILE-ARG LINE-NO
           END-IF.

           MOVE 1 TO AT-BYTE.
           IF IS-RECEIPT = "Y"
               ADD 1 TO LINE-NO
               IF EV-SIZE < 11 OR EV-TEXT(1:11) NOT = RECEIPT-LINE
                   MOVE "this is not the line 'receipt: 1'" TO WHY
                   CALL "REFUSE" USING FILE-ARG LINE-NO
               END-IF
               ADD 11 TO AT-BYTE
           END-IF.
           PERFORM VARYING I FROM 1 BY 1 UNTIL I > 6
               ADD 1 TO LINE-NO
               PERFORM TAKE-VALUE
               PERFORM CHECK-VALUE
               IF WHY NOT = SPACES
                   CALL "REFUSE" USING FILE-ARG LINE-NO
               END-IF
           END-PERFORM.
           IF AT-BYTE <= EV-SIZE
               ADD 1 TO LINE-NO
               MOVE "there is text after the last line" TO WHY
               CALL "REFUSE" USING FILE-ARG LINE-NO
           END-IF.
           GOBACK.

      *> The names have their size in front, because their last space is
      *> a part of them. Only LF ends a line here.
       TAKE-VALUE.
           MOVE NAME-SIZE(I) TO NEED-SIZE.
           MOVE "N" TO GOOD.
           IF AT-BYTE + NEED-SIZE <= EV-SIZE
               IF EV-TEXT(AT-BYTE:NEED-SIZE)
                   = NAME-TEXT(I)(1:NEED-SIZE)
                   MOVE "Y" TO GOOD
               END-IF
           END-IF.
           IF GOOD = "Y"
               ADD NEED-SIZE TO AT-BYTE
               MOVE AT-BYTE TO EV-AT(I)
               MOVE "N" TO GOOD
               PERFORM VARYING J FROM AT-BYTE BY 1
                       UNTIL J > EV-SIZE OR GOOD = "Y"
                   IF EV-TEXT(J:1) = X"0A"
                       MOVE "Y" TO GOOD
                   END-IF
               END-PERFORM
      *>       J is one after the line end now.
               MOVE J TO AT-BYTE
               COMPUTE EV-VALUE-SIZE(I) = J - 1 - EV-AT(I)
           END-IF.
           IF GOOD = "N"
               MOVE SPACES TO WHY
               STRING "this is not a good line '" DELIMITED BY SIZE
                   NAME-TEXT(I)(1:NEED-SIZE) DELIMITED BY SIZE
                   "<value>'" DELIMITED BY SIZE INTO WHY
               CALL "REFUSE" USING FILE-ARG LINE-NO
           END-IF.

       CHECK-VALUE.
           MOVE SPACES TO WHY.
           EVALUATE I
               WHEN 1
                   CALL "IS-REQUIREMENT-ID" USING
                       EV-TEXT(EV-AT(I):1) EV-VALUE-SIZE(I) GOOD
                   IF GOOD = "N"
                       MOVE "this is not the id of a requirement" TO WHY
                   END-IF
               WHEN 2
               WHEN 3
                   MOVE "this is not a fingerprint" TO WHY
                   IF EV-VALUE-SIZE(I) = 64
                       IF EV-TEXT(EV-AT(I):64) IS HASH-CHARACTERS
                           MOVE SPACES TO WHY
                       END-IF
                   END-IF
               WHEN 4
                   MOVE "the verdict is not 'pass' or 'fail'" TO WHY
                   IF EV-VALUE-SIZE(I) = 4
                       IF EV-TEXT(EV-AT(I):4) = "pass"
                           MOVE SPACES TO WHY
                       END-IF
                       IF EV-TEXT(EV-AT(I):4) = "fail"
                           MOVE SPACES TO WHY
                           IF IS-RECEIPT = "Y"
                               MOVE "a receipt has only the verdict "
                                   & "'pass'" TO WHY
                           END-IF
                       END-IF
                   END-IF
               WHEN OTHER
                   CALL "CHECK-PLAIN" USING
                       EV-TEXT(EV-AT(I):1) EV-VALUE-SIZE(I)
           END-EVALUATE.
       END PROGRAM READ-EVIDENCE.
