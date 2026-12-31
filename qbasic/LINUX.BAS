' LINUX.BAS - the files, the output and the exit code

' Writes it all, and says if that worked.
FUNCTION WriteAll (fd&, text$)
  done& = 0
  DO WHILE done& < LEN(text$)
    n& = CWrite&(fd&, SADD(text$) + done&, LEN(text$) - done&)
    IF n& > 0 THEN
      done& = done& + n&
    ELSEIF n& = 0 OR *CErrno <> 4 THEN
      WriteAll = 0
      EXIT FUNCTION
    END IF
  LOOP
  WriteAll = -1
END FUNCTION

' The answer is yes. An answer that did not reach the reader is not an answer.
SUB Yes (text$)
  IF NOT WriteAll(1, text$) THEN NoAnswer "standard output: " + ErrorText$
  END 0
END SUB

SUB Quit (code, text$)
  ' When standard error is closed, the exit code still says it.
  ok = WriteAll(2, text$ + LF$)
  END code
END SUB

SUB NoAnswer (text$)
  Quit 3, "chips: " + text$
END SUB

' Says why a document is not good. A line of 0 is about the full document.
SUB Refuse (file$, lineno&, reason$)
  IF lineno& > 0 THEN where$ = LTRIM$(STR$(lineno&)) + ":"
  NoAnswer file$ + ":" + where$ + " " + reason$
END SUB

FUNCTION ErrorText$
  SELECT CASE *CErrno
  CASE 2: ErrorText$ = "there is no such file"
  CASE 9: ErrorText$ = "it is closed"
  CASE 13: ErrorText$ = "you have no permission"
  CASE 28: ErrorText$ = "there is no space"
  CASE 32: ErrorText$ = "nobody reads it"
  CASE ELSE: ErrorText$ = "Linux gives error" + STR$(*CErrno)
  END SELECT
END FUNCTION

' Opens a regular file, or a link to one. It does not wait for the other end of a pipe.
FUNCTION OpenFile& (file$)
  DIM status&(0 TO 63)
  IF file$ = "" THEN Refuse file$, 0, "there is no such file"
  zero$ = file$ + CHR$(0)
  fd& = COpen&(SADD(zero$), &H800)
  IF fd& < 0 THEN Refuse file$, 0, ErrorText$

  ' This asks the open file, so nobody can put another file there in between.
  IF CStat&(fd&, VARPTR(status&(0))) <> 0 THEN Refuse file$, 0, ErrorText$
  IF (status&(6) AND &HF000&) <> &H8000& THEN Refuse file$, 0, "it is not a regular file"
  OpenFile& = fd&
END FUNCTION

' Reads up to `most` bytes, and fewer only at the end of the file.
FUNCTION ReadPart& (file$, fd&, BYVAL place AS ANY __PTR, most&)
  got& = 0
  DO WHILE got& < most&
    n& = CRead&(fd&, place + got&, most& - got&)
    IF n& = 0 THEN EXIT DO
    IF n& > 0 THEN
      got& = got& + n&
    ELSEIF *CErrno <> 4 THEN
      Refuse file$, 0, ErrorText$
    END IF
  LOOP
  ReadPart& = got&
END FUNCTION

' Reads a small file. It stops one byte after the limit, so a large file costs no memory.
FUNCTION ReadSmall$ (file$, limit&)
  fd& = OpenFile&(file$)
  text$ = SPACE$(limit& + 1)
  n& = ReadPart&(file$, fd&, SADD(text$), limit& + 1)
  IF n& > limit& THEN Refuse file$, 0, "it is too large"
  ok& = CClose&(fd&)
  ReadSmall$ = LEFT$(text$, n&)
END FUNCTION
