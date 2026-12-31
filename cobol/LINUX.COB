      *> LINUX.COB - the arguments, the files, the output and the exit
      *> code
      *>
      *> COBOL has files of its own, but it cannot see that one is a
      *> pipe, and it cannot say that the output is gone. So the CALLs
      *> with a name in small letters go to the C library.

      *> Finds the arguments. ACCEPT loses the spaces at the end of one,
      *> so this reads the list that Linux keeps.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. GET-ARGS.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  LIST-NAME                   PIC X(19)
                                       VALUE Z"/proc/self/cmdline".
       77  READ-ONLY                   USAGE BINARY-LONG VALUE 0.
       77  FILE-NO                     USAGE BINARY-LONG.
       77  ROOM                        USAGE BINARY-DOUBLE.
       77  GOT                         USAGE BINARY-LONG VALUE 1.
       77  TEXT-SIZE                   USAGE BINARY-LONG VALUE 0.
       77  AT-BYTE                     USAGE BINARY-LONG.
       77  START-AT                    USAGE BINARY-LONG.
       77  BROKEN-PIPE                 USAGE BINARY-LONG VALUE 13.
       77  IGNORE-IT                   USAGE BINARY-DOUBLE VALUE 1.
       COPY "SHARED.CPY".

       PROCEDURE DIVISION.
       MAIN-PARA.
      *> A closed pipe is an error to report, and not the end.
           CALL "signal" USING BY VALUE BROKEN-PIPE IGNORE-IT
               RETURNING OMITTED.
           MOVE 1 TO OUT-AT.
           MOVE SPACES TO WHY.

           CALL "open" USING BY REFERENCE LIST-NAME
               BY VALUE READ-ONLY RETURNING FILE-NO.
           PERFORM UNTIL GOT <= 0
               COMPUTE ROOM = LENGTH OF ARG-TEXT - TEXT-SIZE
               CALL "read" USING BY VALUE FILE-NO
                   BY REFERENCE ARG-TEXT(TEXT-SIZE + 1:1)
                   BY VALUE ROOM RETURNING GOT
               IF GOT > 0
                   ADD GOT TO TEXT-SIZE
               END-IF
               IF TEXT-SIZE = LENGTH OF ARG-TEXT
                   MOVE -1 TO GOT
               END-IF
           END-PERFORM.
           CALL "CLOSE-FILE" USING FILE-NO.
           IF GOT < 0
               STRING "chips: the arguments cannot be read"
                   DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT
               CALL "NO-ANSWER"
           END-IF.

      *> Each argument ends with a zero byte. The first is the name of
      *> the program.
           MOVE -1 TO ARG-COUNT.
           MOVE 1 TO START-AT.
           PERFORM VARYING AT-BYTE FROM 1 BY 1
                   UNTIL AT-BYTE > TEXT-SIZE
               IF ARG-TEXT(AT-BYTE:1) = LOW-VALUE
                   ADD 1 TO ARG-COUNT
                   IF ARG-COUNT > 0
                       MOVE START-AT TO ARG-AT(ARG-COUNT)
                       MOVE AT-BYTE TO ARG-SIZE(ARG-COUNT)
                       SUBTRACT START-AT FROM ARG-SIZE(ARG-COUNT)
                   END-IF
                   MOVE AT-BYTE TO START-AT
                   ADD 1 TO START-AT
               END-IF
           END-PERFORM.
           GOBACK.
       END PROGRAM GET-ARGS.

      *> Adds a text to the output. Its size can be 0.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. PUT-TEXT.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY "SHARED.CPY".

       LINKAGE SECTION.
       01  MORE-TEXT                   PIC X(8388608).
       01  MORE-SIZE                   USAGE BINARY-LONG.

       PROCEDURE DIVISION USING MORE-TEXT MORE-SIZE.
       MAIN-PARA.
           IF MORE-SIZE > 0
               STRING MORE-TEXT(1:MORE-SIZE)
                   DELIMITED BY SIZE INTO OUT-TEXT POINTER OUT-AT
           END-IF.
           GOBACK.
       END PROGRAM PUT-TEXT.

      *> Writes the output. DONE is "N" when that did not work.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. WRITE-OUT.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  AT-BYTE                     USAGE BINARY-LONG.
       77  REST                        USAGE BINARY-DOUBLE.
       77  GOT                         USAGE BINARY-LONG.
       77  ERROR-NO                    USAGE BINARY-LONG.
       COPY "SHARED.CPY".

       LINKAGE SECTION.
       01  FILE-NO                     USAGE BINARY-LONG.
       01  DONE                        PIC X.

       PROCEDURE DIVISION USING FILE-NO DONE.
       MAIN-PARA.
           MOVE "Y" TO DONE.
           MOVE 1 TO AT-BYTE.
           PERFORM UNTIL AT-BYTE >= OUT-AT OR DONE = "N"
               COMPUTE REST = OUT-AT - AT-BYTE
               CALL "write" USING BY VALUE FILE-NO
                   BY REFERENCE OUT-TEXT(AT-BYTE:1)
                   BY VALUE REST RETURNING GOT
               IF GOT > 0
                   ADD GOT TO AT-BYTE
               ELSE
                   CALL "LAST-ERROR" USING ERROR-NO
                   IF GOT = 0 OR ERROR-NO NOT = 4
                       MOVE "N" TO DONE
                   END-IF
               END-IF
           END-PERFORM.
           GOBACK.
       END PROGRAM WRITE-OUT.

      *> Finds the number of the last error, and puts its text in WHY.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. LAST-ERROR.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  ERROR-PLACE                 USAGE POINTER.
       77  ERROR-SHOWN                 PIC Z(9)9.
       COPY "SHARED.CPY".

       LINKAGE SECTION.
       01  ERROR-NO                    USAGE BINARY-LONG.
       01  ERROR-OF-C                  USAGE BINARY-LONG.

       PROCEDURE DIVISION USING ERROR-NO.
       MAIN-PARA.
           CALL "__errno_location" RETURNING ERROR-PLACE.
           SET ADDRESS OF ERROR-OF-C TO ERROR-PLACE.
           MOVE ERROR-OF-C TO ERROR-NO.
           EVALUATE ERROR-NO
               WHEN 2  MOVE "there is no such file" TO WHY
               WHEN 9  MOVE "it is closed" TO WHY
               WHEN 13 MOVE "you have no permission" TO WHY
               WHEN 28 MOVE "there is no space" TO WHY
               WHEN 32 MOVE "nobody reads it" TO WHY
               WHEN OTHER
                   MOVE ERROR-NO TO ERROR-SHOWN
                   MOVE SPACES TO WHY
                   STRING "Linux gives error " DELIMITED BY SIZE
                       FUNCTION TRIM(ERROR-SHOWN) DELIMITED BY SIZE
                       INTO WHY
           END-EVALUATE.
           GOBACK.
       END PROGRAM LAST-ERROR.

      *> The answer is yes, and the output is the answer. An answer that
      *> did not reach the reader is not an answer.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. SAY-YES.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  STANDARD-OUT                USAGE BINARY-LONG VALUE 1.
       77  DONE                        PIC X.
       COPY "SHARED.CPY".

       PROCEDURE DIVISION.
       MAIN-PARA.
           CALL "WRITE-OUT" USING STANDARD-OUT DONE.
           IF DONE = "N"
               MOVE 1 TO OUT-AT
               STRING "chips: standard output: " DELIMITED BY SIZE
                   FUNCTION TRIM(WHY) DELIMITED BY SIZE
                   INTO OUT-TEXT POINTER OUT-AT
               CALL "NO-ANSWER"
           END-IF.
           MOVE 0 TO RETURN-CODE.
           STOP RUN.
       END PROGRAM SAY-YES.

      *> There is no answer, and the output says why.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. NO-ANSWER.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  EXIT-CODE                   USAGE BINARY-LONG VALUE 3.

       PROCEDURE DIVISION.
       MAIN-PARA.
           CALL "QUIT" USING EXIT-CODE.
       END PROGRAM NO-ANSWER.

      *> Ends with a code that is not 0. The output says why, and goes
      *> to standard error. When that is closed, the code still says it.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. QUIT.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  STANDARD-ERROR              USAGE BINARY-LONG VALUE 2.
       77  DONE                        PIC X.
       COPY "SHARED.CPY".

       LINKAGE SECTION.
       01  EXIT-CODE                   USAGE BINARY-LONG.

       PROCEDURE DIVISION USING EXIT-CODE.
       MAIN-PARA.
           STRING X"0A" DELIMITED BY SIZE
               INTO OUT-TEXT POINTER OUT-AT.
           CALL "WRITE-OUT" USING STANDARD-ERROR DONE.
           MOVE EXIT-CODE TO RETURN-CODE.
           STOP RUN.
       END PROGRAM QUIT.

      *> Says that a file is not good, for the reason in WHY. A line of 0
      *> is about the full file.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. REFUSE.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  LINE-SHOWN                  PIC Z(9)9.
       COPY "SHARED.CPY".

       LINKAGE SECTION.
       01  FILE-ARG                    USAGE BINARY-LONG.
       01  LINE-NO                     USAGE BINARY-LONG.

       PROCEDURE DIVISION USING FILE-ARG LINE-NO.
       MAIN-PARA.
           MOVE 1 TO OUT-AT.
           STRING "chips: " DELIMITED BY SIZE
               INTO OUT-TEXT POINTER OUT-AT.
           CALL "PUT-TEXT" USING
               ARG-TEXT(ARG-AT(FILE-ARG):1) ARG-SIZE(FILE-ARG).
           IF LINE-NO > 0
               MOVE LINE-NO TO LINE-SHOWN
               STRING ":" DELIMITED BY SIZE
                   FUNCTION TRIM(LINE-SHOWN) DELIMITED BY SIZE
                   INTO OUT-TEXT POINTER OUT-AT
           END-IF.
           STRING ": " DELIMITED BY SIZE
               FUNCTION TRIM(WHY) DELIMITED BY SIZE
               INTO OUT-TEXT POINTER OUT-AT.
           CALL "NO-ANSWER".
       END PROGRAM REFUSE.

      *> Opens a regular file, or a link to one. It does not wait for the
      *> other end of a pipe.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. OPEN-FILE.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  DO-NOT-WAIT                 USAGE BINARY-LONG VALUE 2048.
       77  GOT                         USAGE BINARY-LONG.
       77  ERROR-NO                    USAGE BINARY-LONG.
       77  FULL-FILE                   USAGE BINARY-LONG VALUE 0.
       77  FILE-TYPE                   USAGE BINARY-LONG.
      *> What fstat gives on x86-64
       01  FILE-STATUS-DATA.
           05  FILLER                  PIC X(24).
           05  FILE-MODE               USAGE BINARY-LONG UNSIGNED.
           05  FILLER                  PIC X(228).
       COPY "SHARED.CPY".

       LINKAGE SECTION.
       01  FILE-ARG                    USAGE BINARY-LONG.
       01  FILE-NO                     USAGE BINARY-LONG.

       PROCEDURE DIVISION USING FILE-ARG FILE-NO.
       MAIN-PARA.
           CALL "open" USING
               BY REFERENCE ARG-TEXT(ARG-AT(FILE-ARG):1)
               BY VALUE DO-NOT-WAIT RETURNING FILE-NO.
           IF FILE-NO < 0
               CALL "LAST-ERROR" USING ERROR-NO
               CALL "REFUSE" USING FILE-ARG FULL-FILE
           END-IF.

      *> This asks the open file, so nobody can put another file there
      *> in between.
           CALL "fstat" USING BY VALUE FILE-NO
               BY REFERENCE FILE-STATUS-DATA RETURNING GOT.
           IF GOT NOT = 0
               CALL "LAST-ERROR" USING ERROR-NO
               CALL "REFUSE" USING FILE-ARG FULL-FILE
           END-IF.
           DIVIDE FILE-MODE BY 4096 GIVING FILE-TYPE.
           IF FILE-TYPE NOT = 8
               MOVE "it is not a regular file" TO WHY
               CALL "REFUSE" USING FILE-ARG FULL-FILE
           END-IF.
           GOBACK.
       END PROGRAM OPEN-FILE.

       IDENTIFICATION DIVISION.
       PROGRAM-ID. CLOSE-FILE.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  GOT                         USAGE BINARY-LONG.

       LINKAGE SECTION.
       01  FILE-NO                     USAGE BINARY-LONG.

       PROCEDURE DIVISION USING FILE-NO.
       MAIN-PARA.
           CALL "close" USING BY VALUE FILE-NO RETURNING GOT.
           GOBACK.
       END PROGRAM CLOSE-FILE.

      *> Reads PART-ROOM bytes, and fewer only at the end of the file.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. READ-PART.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  REST                        USAGE BINARY-DOUBLE.
       77  GOT                         USAGE BINARY-LONG.
       77  ERROR-NO                    USAGE BINARY-LONG.
       77  FULL-FILE                   USAGE BINARY-LONG VALUE 0.

       LINKAGE SECTION.
       01  FILE-ARG                    USAGE BINARY-LONG.
       01  FILE-NO                     USAGE BINARY-LONG.
       01  PART-DATA                   PIC X(8388608).
       01  PART-ROOM                   USAGE BINARY-LONG.
       01  PART-SIZE                   USAGE BINARY-LONG.

       PROCEDURE DIVISION USING
           FILE-ARG FILE-NO PART-DATA PART-ROOM PART-SIZE.
       MAIN-PARA.
           MOVE 0 TO PART-SIZE.
           MOVE 1 TO GOT.
           PERFORM UNTIL PART-SIZE = PART-ROOM OR GOT = 0
               COMPUTE REST = PART-ROOM - PART-SIZE
               CALL "read" USING BY VALUE FILE-NO
                   BY REFERENCE PART-DATA(PART-SIZE + 1:1)
                   BY VALUE REST RETURNING GOT
               IF GOT > 0
                   ADD GOT TO PART-SIZE
               END-IF
               IF GOT < 0
                   CALL "LAST-ERROR" USING ERROR-NO
                   IF ERROR-NO NOT = 4
                       CALL "REFUSE" USING FILE-ARG FULL-FILE
                   END-IF
               END-IF
           END-PERFORM.
           GOBACK.
       END PROGRAM READ-PART.

      *> Reads a small file. It stops one byte after the limit, so the
      *> caller has room for one more.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. READ-SMALL.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  FILE-NO                     USAGE BINARY-LONG.
       77  ROOM                        USAGE BINARY-LONG.
       77  FULL-FILE                   USAGE BINARY-LONG VALUE 0.
       COPY "SHARED.CPY".

       LINKAGE SECTION.
       01  FILE-ARG                    USAGE BINARY-LONG.
       01  LIMIT-SIZE                  USAGE BINARY-LONG.
       01  FILE-TEXT                   PIC X(8388608).
       01  FILE-SIZE                   USAGE BINARY-LONG.

       PROCEDURE DIVISION USING
           FILE-ARG LIMIT-SIZE FILE-TEXT FILE-SIZE.
       MAIN-PARA.
           CALL "OPEN-FILE" USING FILE-ARG FILE-NO.
           COMPUTE ROOM = LIMIT-SIZE + 1.
           CALL "READ-PART" USING
               FILE-ARG FILE-NO FILE-TEXT ROOM FILE-SIZE.
           IF FILE-SIZE > LIMIT-SIZE
               MOVE "it is too large" TO WHY
               CALL "REFUSE" USING FILE-ARG FULL-FILE
           END-IF.
           CALL "CLOSE-FILE" USING FILE-NO.
           GOBACK.
       END PROGRAM READ-SMALL.
