' EVIDENCE.BAS - the readers of a requirement, of evidence and of a receipt

' Reads a requirement and its fingerprint. It stops at the first line that is wrong.
SUB ReadRequirement (file$, id$, title$, sha$)
  text$ = ReadSmall$(file$, SMALL)
  CheckText file$, text$
  id$ = "": title$ = ""
  at& = 1
  n& = 1
  IF NOT NextLine(text$, at&, one$) THEN one$ = ""
  IF one$ <> "---" THEN Refuse file$, 1, "the first line is not '---'"

  DO
    n& = n& + 1
    IF NOT NextLine(text$, at&, one$) THEN Refuse file$, 0, "the header has no last line '---'"
    IF one$ = "---" THEN EXIT DO
    IF LEFT$(one$, 4) = "id: " THEN
      IF id$ <> "" THEN Refuse file$, n&, "this is a second id"
      id$ = MID$(one$, 5)
      IF NOT IsRequirementId(id$) THEN
        Refuse file$, n&, "the id is not 'RQ-' and words of a-z and 0-9 with one '-' between them"
      END IF
    ELSEIF LEFT$(one$, 7) = "title: " THEN
      IF title$ <> "" THEN Refuse file$, n&, "this is a second title"
      title$ = MID$(one$, 8)
      fault$ = PlainFault$(title$)
      IF fault$ <> "" THEN Refuse file$, n&, "the title is wrong: " + fault$
    ELSE
      Refuse file$, n&, "this is not 'id: <id>', 'title: <title>' or '---'"
    END IF
  LOOP

  IF id$ = "" THEN Refuse file$, 0, "the header has no id"
  IF title$ = "" THEN Refuse file$, 0, "the header has no title"
  FOR i& = at& TO LEN(text$)
    SELECT CASE ASC(text$, i&)
    CASE 9, 10, 13, 32
    CASE ELSE
      sha$ = Hex$(HashText$(text$, 0))
      EXIT SUB
    END SELECT
  NEXT i&
  Refuse file$, 0, "there is no text after the header"
END SUB

' Reads evidence, or a receipt. That is a line more, and then evidence with the verdict pass.
SUB ReadEvidence (file$, isreceipt)
  DIM value$(1 TO 6)
  first$ = RECEIPTLINE + LF$
  limit& = SMALL
  IF isreceipt THEN limit& = limit& + LEN(first$)
  EvBytes$ = ReadSmall$(file$, limit&)
  CheckText file$, EvBytes$
  at& = 1
  IF isreceipt THEN
    IF LEFT$(EvBytes$, LEN(first$)) <> first$ THEN
      Refuse file$, 1, "this is not the line '" + RECEIPTLINE + "'"
    END IF
    at& = at& + LEN(first$)
    n& = 1
  END IF

  RESTORE Names
  FOR i = 1 TO 6
    READ a$
    n& = n& + 1
    a$ = a$ + ": "
    e& = INSTR(at&, EvBytes$, LF$)
    IF e& = 0 OR MID$(EvBytes$, at&, LEN(a$)) <> a$ THEN
      Refuse file$, n&, "this is not a good line '" + a$ + "<value>'"
    END IF
    value$(i) = MID$(EvBytes$, at& + LEN(a$), e& - at& - LEN(a$))
    at& = e& + 1

    SELECT CASE i
    CASE 1
      IF NOT IsRequirementId(value$(i)) THEN Refuse file$, n&, "this is not the id of a requirement"
    CASE 2, 3
      IF NOT IsFingerprint(value$(i)) THEN Refuse file$, n&, "this is not a fingerprint"
    CASE 4
      IF value$(i) = "fail" AND isreceipt THEN
        Refuse file$, n&, "a receipt has only the verdict 'pass'"
      ELSEIF value$(i) <> "pass" AND value$(i) <> "fail" THEN
        Refuse file$, n&, "the verdict is not 'pass' or 'fail'"
      END IF
    CASE ELSE
      fault$ = PlainFault$(value$(i))
      IF fault$ <> "" THEN Refuse file$, n&, fault$
    END SELECT
  NEXT i
  IF at& <= LEN(EvBytes$) THEN Refuse file$, n& + 1, "there is text after the last line"

  EvId$ = value$(1): EvReq$ = value$(2): EvBuild$ = value$(3): EvVerdict$ = value$(4)
END SUB

Names:
DATA "requirement", "requirement-sha256", "build-sha256", "verdict", "tool", "tool-version"
