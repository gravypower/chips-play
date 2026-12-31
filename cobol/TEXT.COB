      *> TEXT.COB - the small readers of text
      *>
      *> COBOL has no text with a length of its own. So each text here
      *> comes with its size, and a size can be 0.

      *> Whether a text is UTF-8: no short forms, no surrogates and
      *> nothing after U+10FFFF
       IDENTIFICATION DIVISION.
       PROGRAM-ID. IS-UTF8.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  I                           USAGE BINARY-LONG SYNC.
       77  C                           USAGE BINARY-LONG SYNC.
       77  MORE                        USAGE BINARY-LONG SYNC.
       77  LOWEST                      USAGE BINARY-LONG SYNC.
       77  HIGHEST                     USAGE BINARY-LONG SYNC.

       LINKAGE SECTION.
       01  SOME-TEXT.
           05  TEXT-BYTE               USAGE BINARY-CHAR UNSIGNED
                                       OCCURS 8388608.
       01  TEXT-SIZE                   USAGE BINARY-LONG.
       01  GOOD                        PIC X.

       PROCEDURE DIVISION USING SOME-TEXT TEXT-SIZE GOOD.
       MAIN-PARA.
           MOVE "N" TO GOOD.
           MOVE 0 TO MORE.
           PERFORM VARYING I FROM 1 BY 1 UNTIL I > TEXT-SIZE
               MOVE TEXT-BYTE(I) TO C
               IF MORE > 0
                   IF C < LOWEST OR C > HIGHEST
                       GOBACK
                   END-IF
                   MOVE 128 TO LOWEST
                   MOVE 191 TO HIGHEST
                   SUBTRACT 1 FROM MORE
               ELSE
                   IF C > 127
                       PERFORM FIRST-OF-MORE
                   END-IF
               END-IF
           END-PERFORM.
           IF MORE = 0
               MOVE "Y" TO GOOD
           END-IF.
           GOBACK.

       FIRST-OF-MORE.
           MOVE 128 TO LOWEST.
           MOVE 191 TO HIGHEST.
           EVALUATE C
               WHEN 194 THRU 223 MOVE 1 TO MORE
               WHEN 224 THRU 239 MOVE 2 TO MORE
               WHEN 240 THRU 244 MOVE 3 TO MORE
               WHEN OTHER        GOBACK
           END-EVALUATE.
           EVALUATE C
               WHEN 224 MOVE 160 TO LOWEST
               WHEN 237 MOVE 159 TO HIGHEST
               WHEN 240 MOVE 144 TO LOWEST
               WHEN 244 MOVE 143 TO HIGHEST
           END-EVALUATE.
       END PROGRAM IS-UTF8.

      *> Finds the line at AT-BYTE without its line end, and moves AT-BYTE
      *> to the next one. FOUND is "N" when there is no text left. A line
      *> ends with LF or CR LF, and the last line can have no line end.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. NEXT-LINE.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  I                           USAGE BINARY-LONG SYNC.

       LINKAGE SECTION.
       01  SOME-TEXT.
           05  TEXT-BYTE               USAGE BINARY-CHAR UNSIGNED
                                       OCCURS 8388608.
       01  TEXT-SIZE                   USAGE BINARY-LONG.
       01  AT-BYTE                     USAGE BINARY-LONG.
       01  LINE-AT                     USAGE BINARY-LONG.
       01  LINE-SIZE                   USAGE BINARY-LONG.
       01  FOUND                       PIC X.

       PROCEDURE DIVISION USING SOME-TEXT TEXT-SIZE AT-BYTE
           LINE-AT LINE-SIZE FOUND.
       MAIN-PARA.
           MOVE AT-BYTE TO LINE-AT.
           MOVE 0 TO LINE-SIZE.
           MOVE "N" TO FOUND.
           IF AT-BYTE > TEXT-SIZE
               GOBACK
           END-IF.
           MOVE "Y" TO FOUND.
           MOVE AT-BYTE TO I.
           PERFORM UNTIL I > TEXT-SIZE
               IF TEXT-BYTE(I) = 10
                   MOVE I TO AT-BYTE
                   ADD 1 TO AT-BYTE
                   MOVE I TO LINE-SIZE
                   SUBTRACT LINE-AT FROM LINE-SIZE
                   IF LINE-SIZE > 0
                       IF TEXT-BYTE(I - 1) = 13
                           SUBTRACT 1 FROM LINE-SIZE
                       END-IF
                   END-IF
                   GOBACK
               END-IF
               ADD 1 TO I
           END-PERFORM.
           MOVE I TO AT-BYTE.
           MOVE I TO LINE-SIZE.
           SUBTRACT LINE-AT FROM LINE-SIZE.
           GOBACK.
       END PROGRAM NEXT-LINE.

      *> Whether two texts are the same. The = of COBOL is not enough: it
      *> adds spaces to the short one first.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. IS-SAME.

       DATA DIVISION.
       LINKAGE SECTION.
       01  ONE-TEXT                    PIC X(8388608).
       01  ONE-SIZE                    USAGE BINARY-LONG.
       01  OTHER-TEXT                  PIC X(8388608).
       01  OTHER-SIZE                  USAGE BINARY-LONG.
       01  MATCHES                     PIC X.

       PROCEDURE DIVISION USING ONE-TEXT ONE-SIZE
           OTHER-TEXT OTHER-SIZE MATCHES.
       MAIN-PARA.
           MOVE "N" TO MATCHES.
           IF ONE-SIZE = OTHER-SIZE
               IF ONE-SIZE = 0
                   MOVE "Y" TO MATCHES
               ELSE
                   IF ONE-TEXT(1:ONE-SIZE) = OTHER-TEXT(1:ONE-SIZE)
                       MOVE "Y" TO MATCHES
                   END-IF
               END-IF
           END-IF.
           GOBACK.
       END PROGRAM IS-SAME.

      *> Whether this is RQ- and one or more words of a-z and 0-9, with
      *> one - between them
       IDENTIFICATION DIVISION.
       PROGRAM-ID. IS-REQUIREMENT-ID.

       ENVIRONMENT DIVISION.
       CONFIGURATION SECTION.
       SPECIAL-NAMES.
           CLASS ID-CHARACTERS IS "a" THRU "z" "0" THRU "9" "-".

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  I                           USAGE BINARY-LONG SYNC.

       LINKAGE SECTION.
       01  SOME-TEXT                   PIC X(8388608).
       01  TEXT-SIZE                   USAGE BINARY-LONG.
       01  GOOD                        PIC X.

       PROCEDURE DIVISION USING SOME-TEXT TEXT-SIZE GOOD.
       MAIN-PARA.
           MOVE "N" TO GOOD.
           IF TEXT-SIZE < 4
               GOBACK
           END-IF.
           IF SOME-TEXT(1:3) NOT = "RQ-"
               OR SOME-TEXT(3:TEXT-SIZE - 2) IS NOT ID-CHARACTERS
               OR SOME-TEXT(TEXT-SIZE:1) = "-"
               GOBACK
           END-IF.
           PERFORM VARYING I FROM 3 BY 1 UNTIL I >= TEXT-SIZE
               IF SOME-TEXT(I:1) = "-" AND SOME-TEXT(I + 1:1) = "-"
                   GOBACK
               END-IF
           END-PERFORM.
           MOVE "Y" TO GOOD.
           GOBACK.
       END PROGRAM IS-REQUIREMENT-ID.

      *> Whether a text can be a title, a tool or a version. If not, WHY
      *> says why, and else it is spaces. These limits make sure that a
      *> YAML reader finds the same text. RQ-yaml-reads-the-same-header
      *> has the list.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. CHECK-PLAIN.

       ENVIRONMENT DIVISION.
       CONFIGURATION SECTION.
       SPECIAL-NAMES.
           CLASS YAML-CHARACTERS IS "-" "?" ":" "," "[" "]" "{" "}"
               "#" "&" "*" "!" "|" ">" "'" "%" "@" "`" '"'.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  I                           USAGE BINARY-LONG SYNC.
       77  TALLY-COUNT                 USAGE BINARY-LONG.
       77  C                           USAGE BINARY-LONG SYNC.
       77  C-BEFORE                    USAGE BINARY-LONG SYNC.
       77  C-FIRST                     USAGE BINARY-LONG SYNC.
       COPY "SHARED.CPY".

       LINKAGE SECTION.
       01  SOME-TEXT                   PIC X(8388608).
       01  TEXT-BYTES REDEFINES SOME-TEXT.
           05  TEXT-BYTE               USAGE BINARY-CHAR UNSIGNED
                                       OCCURS 8388608.
       01  TEXT-SIZE                   USAGE BINARY-LONG.

       PROCEDURE DIVISION USING SOME-TEXT TEXT-SIZE.
       MAIN-PARA.
           MOVE SPACES TO WHY.
           IF TEXT-SIZE = 0
               MOVE "it is empty" TO WHY
               GOBACK
           END-IF.
           IF SOME-TEXT(1:1) = SPACE OR SOME-TEXT(TEXT-SIZE:1) = SPACE
               MOVE "it starts or ends with a space" TO WHY
               GOBACK
           END-IF.
           IF SOME-TEXT(TEXT-SIZE:1) = ":"
               MOVE "it ends with ':'" TO WHY
               GOBACK
           END-IF.
           IF SOME-TEXT(1:1) IS YAML-CHARACTERS
               MOVE "it starts with a character that has a meaning in Y"
                   & "AML" TO WHY
               GOBACK
           END-IF.
           MOVE 0 TO TALLY-COUNT.
           INSPECT SOME-TEXT(1:TEXT-SIZE)
               TALLYING TALLY-COUNT FOR ALL ": ".
           IF TALLY-COUNT > 0
               MOVE "it has a ':' with a space after it" TO WHY
               GOBACK
           END-IF.
           INSPECT SOME-TEXT(1:TEXT-SIZE)
               TALLYING TALLY-COUNT FOR ALL " #".
           IF TALLY-COUNT > 0
               MOVE "it has a '#' with a space before it" TO WHY
               GOBACK
           END-IF.

      *> The control characters, and U+2028, U+2029, U+FEFF, U+FFFE and
      *> U+FFFF
           MOVE 0 TO C C-BEFORE.
           PERFORM VARYING I FROM 1 BY 1 UNTIL I > TEXT-SIZE
               MOVE C-BEFORE TO C-FIRST
               MOVE C TO C-BEFORE
               MOVE TEXT-BYTE(I) TO C
               IF C < 32 OR C = 127
                   OR (C-BEFORE = 194 AND C < 160)
                   OR (C-FIRST = 226 AND C-BEFORE = 128
                       AND (C = 168 OR C = 169))
                   OR (C-FIRST = 239 AND C-BEFORE = 187 AND C = 191)
                   OR (C-FIRST = 239 AND C-BEFORE = 191 AND C > 189)
                   MOVE "it has a control character or a line end in it"
                       TO WHY
                   GOBACK
               END-IF
           END-PERFORM.
           GOBACK.
       END PROGRAM CHECK-PLAIN.
