' TEXT.BAS - the small readers of text

' Whether the text is UTF-8: no short forms, no surrogates and nothing after U+10FFFF
FUNCTION IsUtf8 (text$)
  IsUtf8 = 0
  size& = LEN(text$)
  i& = 1
  DO WHILE i& <= size&
    c = ASC(text$, i&)
    i& = i& + 1
    low = &H80: high = &HBF
    SELECT CASE c
    CASE 0 TO &H7F: more = 0
    CASE &HC2 TO &HDF: more = 1
    CASE &HE0: more = 2: low = &HA0
    CASE &HED: more = 2: high = &H9F
    CASE &HE1 TO &HEF: more = 2
    CASE &HF0: more = 3: low = &H90
    CASE &HF4: more = 3: high = &H8F
    CASE &HF1 TO &HF3: more = 3
    CASE ELSE: EXIT FUNCTION
    END SELECT
    IF i& + more - 1 > size& THEN EXIT FUNCTION
    DO WHILE more > 0
      c = ASC(text$, i&)
      IF c < low OR c > high THEN EXIT FUNCTION
      low = &H80: high = &HBF
      i& = i& + 1
      more = more - 1
    LOOP
  LOOP
  IsUtf8 = -1
END FUNCTION

SUB CheckText (file$, text$)
  IF NOT IsUtf8(text$) THEN Refuse file$, 0, "it is not UTF-8"
END SUB

' Takes the line at `at` without its line end, and moves `at` to the next one. It is false when there
' is no text left. A line ends with LF or CR LF, and the last line can have no line end.
FUNCTION NextLine (text$, at&, one$)
  IF at& > LEN(text$) THEN
    NextLine = 0
    EXIT FUNCTION
  END IF
  e& = INSTR(at&, text$, LF$)
  IF e& = 0 THEN
    one$ = MID$(text$, at&)
    at& = LEN(text$) + 1
  ELSE
    one$ = MID$(text$, at&, e& - at&)
    IF RIGHT$(one$, 1) = CHR$(13) THEN one$ = LEFT$(one$, LEN(one$) - 1)
    at& = e& + 1
  END IF
  NextLine = -1
END FUNCTION

' Whether this is one of a to z or 0 to 9
FUNCTION IsLetter (c)
  IsLetter = (c >= 97 AND c <= 122) OR (c >= 48 AND c <= 57)
END FUNCTION

' Whether this is RQ- and one or more words, with one - between them
FUNCTION IsRequirementId (id$)
  IsRequirementId = 0
  IF LEFT$(id$, 3) <> "RQ-" THEN EXIT FUNCTION
  hyphen = -1
  FOR i& = 4 TO LEN(id$)
    c = ASC(id$, i&)
    IF c = 45 THEN
      IF hyphen THEN EXIT FUNCTION
      hyphen = -1
    ELSEIF IsLetter(c) THEN
      hyphen = 0
    ELSE
      EXIT FUNCTION
    END IF
  NEXT i&
  IsRequirementId = NOT hyphen
END FUNCTION

FUNCTION IsFingerprint (text$)
  IsFingerprint = 0
  IF LEN(text$) <> 64 THEN EXIT FUNCTION
  FOR i = 1 TO 64
    c = ASC(text$, i)
    IF NOT IsLetter(c) OR c > 102 THEN EXIT FUNCTION
  NEXT i
  IsFingerprint = -1
END FUNCTION

' Why a text cannot be a title, a tool or a version, or nothing when it can. These limits make sure
' that a YAML reader finds the same text. RQ-yaml-reads-the-same-header has the list.
FUNCTION PlainFault$ (text$)
  IF text$ = "" THEN
    PlainFault$ = "it is empty"
  ELSEIF LEFT$(text$, 1) = " " OR RIGHT$(text$, 1) = " " THEN
    PlainFault$ = "it starts or ends with a space"
  ELSEIF RIGHT$(text$, 1) = ":" THEN
    PlainFault$ = "it ends with ':'"
  ELSEIF INSTR("-?:,[]{}#&*!|>'%@`" + CHR$(34), LEFT$(text$, 1)) > 0 THEN
    PlainFault$ = "it starts with a character that has a meaning in YAML"
  ELSEIF INSTR(text$, ": ") > 0 THEN
    PlainFault$ = "it has a ':' with a space after it"
  ELSEIF INSTR(text$, " #") > 0 THEN
    PlainFault$ = "it has a '#' with a space before it"
  ELSE
    ' The control characters, and U+2028, U+2029, U+FEFF, U+FFFE and U+FFFF
    e2$ = CHR$(&HE2) + CHR$(&H80)
    ef$ = CHR$(&HEF) + CHR$(&HBF)
    bad& = INSTR(text$, e2$ + CHR$(&HA8)) + INSTR(text$, e2$ + CHR$(&HA9))
    bad& = bad& + INSTR(text$, CHR$(&HEF) + CHR$(&HBB) + CHR$(&HBF))
    bad& = bad& + INSTR(text$, ef$ + CHR$(&HBE)) + INSTR(text$, ef$ + CHR$(&HBF))
    before = 0
    FOR i& = 1 TO LEN(text$)
      c = ASC(text$, i&)
      IF c < 32 OR c = 127 OR (before = &HC2 AND c < &HA0) THEN bad& = 1
      before = c
    NEXT i&
    IF bad& > 0 THEN PlainFault$ = "it has a control character or a line end in it"
  END IF
END FUNCTION
