' CHIPS.BAS - the command line of chips, for days 0 to 8
'
' Each command ends the program in one of two places: Yes writes the answer and ends with 0, and
' Quit ends with 1, 2 or 3 and says why on standard error.

DEFINT A-Z

'$INCLUDE: 'LINUX.BI'

DECLARE SUB Yes (text$)
DECLARE SUB Quit (code, text$)
DECLARE SUB NoAnswer (text$)
DECLARE SUB Refuse (file$, lineno&, reason$)
DECLARE FUNCTION OpenFile& (file$)
DECLARE FUNCTION ReadPart& (file$, fd&, BYVAL place AS ANY __PTR, most&)
DECLARE FUNCTION ReadSmall$ (file$, limit&)
DECLARE FUNCTION ErrorText$ ()

DECLARE FUNCTION IsUtf8 (text$)
DECLARE FUNCTION NextLine (text$, at&, one$)
DECLARE FUNCTION IsRequirementId (id$)
DECLARE FUNCTION IsFingerprint (text$)
DECLARE FUNCTION PlainFault$ (text$)
DECLARE SUB CheckText (file$, text$)

DECLARE FUNCTION HexLong& (a$)
DECLARE SUB HashStart (big)
DECLARE SUB HashBlocks (count&)
DECLARE SUB MixShort (from&)
DECLARE SUB MixLong (from&)
DECLARE SUB AddPair (hi&, lo&, hi2&, lo2&)
DECLARE FUNCTION Funnel& (a&, b&, p&, q&)
DECLARE FUNCTION Turn& (x&)
DECLARE FUNCTION HashEnd$ (total#, count&)
DECLARE FUNCTION HashFile$ (file$, big)
DECLARE FUNCTION HashText$ (text$, big)
DECLARE FUNCTION Hex$ (digest$)
DECLARE FUNCTION Fingerprint$ (file$)

DECLARE SUB Carry (d)
DECLARE SUB Copy (d, a)
DECLARE SUB Plus (d, a, b)
DECLARE SUB Minus (d, a, b)
DECLARE SUB Times (d, a, b)
DECLARE SUB Unpack (d, text$)
DECLARE FUNCTION Pack$ (a)
DECLARE SUB Power (d, a, bits, hole1, hole2)
DECLARE SUB AddPoints (d, p, q)
DECLARE FUNCTION Opposite (p, pub$)
DECLARE FUNCTION IsBelowOrder (n&())
DECLARE SUB ModOrder (n&(), text$)
DECLARE FUNCTION IsGood (pub$, sig$, message$)

DECLARE FUNCTION Undo64$ (text$)
DECLARE FUNCTION SshText$ (text$)
DECLARE FUNCTION TakeText$ (text$, at&)
DECLARE FUNCTION TwoTexts$ (text$, length)
DECLARE SUB ReadSignature (file$)
DECLARE SUB ReadSigners (file$)
DECLARE FUNCTION NextWord$ (text$, at&)
DECLARE FUNCTION WhoSigned$ (digest$, purpose$)

DECLARE SUB ReadRequirement (file$, id$, title$, sha$)
DECLARE SUB ReadEvidence (file$, isreceipt)
DECLARE FUNCTION IsLetter (c)

DECLARE FUNCTION Arg$ (BYVAL n AS LONG)
DECLARE SUB Need (count, usage$)
DECLARE SUB HashList ()
DECLARE SUB Verify ()
DECLARE SUB WriteEvidence ()
DECLARE SUB Receipt ()
DECLARE SUB VerifyReceipt ()
DECLARE SUB Check ()

CONST SMALL = 1048576           ' the most bytes of each file but a build
CONST RECEIPTLINE = "receipt: 1"

' What the last reader found
DIM SHARED Bad$                 ' why a text of SSH or a signature is not good
DIM SHARED SigKey$, SigPurpose$, SigHash$, SigBytes$
DIM SHARED EvId$, EvReq$, EvBuild$, EvVerdict$, EvBytes$

' The most signers that fit in a list of 1 MiB
DIM SHARED SignerKey$(1 TO 12700), SignerName$(1 TO 12700), Signers

' The hash: a buffer of 64 KiB with room for the padding, the state, and the constants
DIM SHARED Buf&(0 TO 16447), State&(0 TO 15), BigHash
DIM SHARED KHi&(0 TO 79), KLo&(0 TO 79)

' Numbers modulo 2^255 - 19: one in each row, in 16 parts of 16 bits
DIM SHARED R#(0 TO 47, 0 TO 15)
DIM SHARED Order&(0 TO 15)

CALL CSignal(13, 1)             ' a closed pipe is an error to report, and not the end

IF ArgCount& < 1 THEN Quit 2, "chips: no command. See 'chips --help'."

SELECT CASE Arg$(1)
CASE "--help"
  a$ = "Usage: chips <command> [arguments]" + LF$ + LF$ + "Commands of this build:" + LF$
  RESTORE Commands
  FOR i = 1 TO 8
    READ word$, summary$
    a$ = a$ + "  " + LEFT$(word$ + SPACE$(16), 16) + summary$ + LF$
  NEXT i
  Yes a$

CASE "--version"
  Yes "chips 0.0.0" + LF$

CASE "hash"
  Need 1, "hash <file>"
  Yes Fingerprint$(Arg$(2)) + LF$

CASE "hash-list"
  HashList

CASE "verify"
  Verify

CASE "read"
  Need 1, "read <file>"
  ReadRequirement Arg$(2), id$, title$, sha$
  Yes id$ + "  " + title$ + LF$

CASE "evidence"
  WriteEvidence

CASE "receipt"
  Receipt

CASE "verify-receipt"
  VerifyReceipt

CASE "check"
  Check
END SELECT

Quit 2, "chips: this build has no command '" + Arg$(1) + "'. See 'chips --help'."

Commands:
DATA "hash", "Print the fingerprint of a file"
DATA "hash-list", "Print one fingerprint for many files"
DATA "verify", "Say who signed a file"
DATA "read", "Print the id and the title of a requirement"
DATA "evidence", "Write an item of evidence"
DATA "receipt", "Write a receipt when all three agree"
DATA "verify-receipt", "Say who signed a receipt"
DATA "check", "Say if a receipt is still true"

'$INCLUDE: 'LINUX.BAS'
'$INCLUDE: 'TEXT.BAS'
'$INCLUDE: 'HASH.BAS'
'$INCLUDE: 'CURVE.BAS'
'$INCLUDE: 'SIGN.BAS'
'$INCLUDE: 'EVIDENCE.BAS'

FUNCTION Arg$ (BYVAL n AS LONG)
  Arg$ = COMMAND$(n)
END FUNCTION

' Checks the number of words after the command. When it is wrong, only the usage is shown.
SUB Need (count, usage$)
  IF ArgCount& = 2 AND Arg$(2) = "--help" THEN Yes "Usage: chips " + usage$ + LF$
  IF ArgCount& - 1 <> count THEN Quit 2, "Usage: chips " + usage$
END SUB

SUB HashList
  usage$ = "Usage: chips hash-list <file>..."
  n& = ArgCount& - 1
  IF n& = 1 AND Arg$(2) = "--help" THEN Yes usage$ + LF$
  IF n& < 1 THEN Quit 2, usage$

  DIM names$(1 TO n&)
  FOR i& = 1 TO n&
    one$ = Arg$(i& + 1)
    wrong = (one$ = "") OR INSTR(one$, LF$) OR INSTR(one$, CHR$(13)) OR INSTR(one$, "\")
    IF wrong THEN Quit 2, "chips: a name is empty or has a line end or a '\' in it" + LF$ + usage$
    IF NOT IsUtf8(one$) THEN Quit 2, "chips: a name is not UTF-8" + LF$ + usage$
    names$(i&) = one$
  NEXT i&

  ' The sort of Donald Shell, in the order of the bytes
  gap& = n& \ 2
  DO WHILE gap& > 0
    FOR i& = gap& + 1 TO n&
      one$ = names$(i&)
      j& = i&
      DO WHILE j& > gap&
        IF names$(j& - gap&) <= one$ THEN EXIT DO
        names$(j&) = names$(j& - gap&)
        j& = j& - gap&
      LOOP
      names$(j&) = one$
    NEXT i&
    gap& = gap& \ 2
  LOOP

  FOR i& = 2 TO n&
    IF names$(i&) = names$(i& - 1) THEN
      Quit 2, "chips: a name is there two times" + LF$ + usage$
    END IF
  NEXT i&

  FOR i& = 1 TO n&
    list$ = list$ + Fingerprint$(names$(i&)) + "  " + names$(i&) + LF$
  NEXT i&
  Yes Hex$(HashText$(list$, 0)) + LF$
END SUB

SUB Verify
  usage$ = "verify <file> <signature> <signers> <purpose>"
  Need 4, usage$
  IF Arg$(5) = "" THEN Quit 2, "Usage: chips " + usage$
  ReadSignature Arg$(3)
  ReadSigners Arg$(4)
  who$ = WhoSigned$(HashFile$(Arg$(2), SigHash$ = "sha512"), Arg$(5))
  IF who$ = "" THEN Quit 1, "chips: " + Bad$
  Yes who$ + LF$
END SUB

SUB WriteEvidence
  Need 5, "evidence <requirement> <build> <verdict> <tool> <tool-version>"
  verdict$ = Arg$(4)
  IF verdict$ <> "pass" AND verdict$ <> "fail" THEN Quit 2, "verdict: it is not 'pass' or 'fail'"
  FOR i = 5 TO 6
    IF i = 5 THEN a$ = "tool: " ELSE a$ = "tool-version: "
    IF NOT IsUtf8(Arg$(i)) THEN Quit 2, a$ + "it is not UTF-8"
    fault$ = PlainFault$(Arg$(i))
    IF fault$ <> "" THEN Quit 2, a$ + fault$
  NEXT i

  ReadRequirement Arg$(2), id$, title$, sha$
  a$ = "requirement: " + id$ + LF$
  a$ = a$ + "requirement-sha256: " + sha$ + LF$
  a$ = a$ + "build-sha256: " + Fingerprint$(Arg$(3)) + LF$
  a$ = a$ + "verdict: " + verdict$ + LF$
  a$ = a$ + "tool: " + Arg$(5) + LF$
  a$ = a$ + "tool-version: " + Arg$(6) + LF$
  Yes a$
END SUB

SUB Receipt
  Need 3, "receipt <requirement> <build> <evidence>"
  ReadRequirement Arg$(2), id$, title$, sha$
  ReadEvidence Arg$(4), 0
  build$ = Fingerprint$(Arg$(3))
  IF id$ <> EvId$ OR sha$ <> EvReq$ THEN
    no$ = no$ + "requirement: the evidence is for another requirement" + LF$
  END IF
  IF build$ <> EvBuild$ THEN no$ = no$ + "build: the evidence is for another build" + LF$
  IF EvVerdict$ <> "pass" THEN no$ = no$ + "verdict: the evidence says 'fail'" + LF$
  IF no$ <> "" THEN Quit 1, LEFT$(no$, LEN(no$) - 1)
  Yes RECEIPTLINE + LF$ + EvBytes$
END SUB

SUB VerifyReceipt
  Need 3, "verify-receipt <receipt> <signature> <signers>"
  ReadEvidence Arg$(2), -1
  ReadSignature Arg$(3)
  ReadSigners Arg$(4)
  who$ = WhoSigned$(HashText$(EvBytes$, SigHash$ = "sha512"), "chips-receipt")
  IF who$ = "" THEN Quit 1, "chips: " + Bad$
  Yes "signer: " + who$ + LF$ + EvBytes$
END SUB

SUB Check
  Need 5, "check <requirement> <build> <receipt> <signature> <signers>"
  ReadRequirement Arg$(2), id$, title$, sha$
  ReadEvidence Arg$(4), -1
  ReadSignature Arg$(5)
  ReadSigners Arg$(6)
  build$ = Fingerprint$(Arg$(3))

  ' All five files are read, so from here on the answer is yes or no.
  who$ = WhoSigned$(HashText$(EvBytes$, SigHash$ = "sha512"), "chips-receipt")
  IF id$ <> EvId$ OR sha$ <> EvReq$ THEN
    no$ = no$ + "requirement: this is not the requirement of the receipt" + LF$
  END IF
  IF build$ <> EvBuild$ THEN no$ = no$ + "build: this is not the build of the receipt" + LF$
  IF who$ = "" THEN no$ = no$ + "signature: " + Bad$ + LF$
  IF no$ <> "" THEN Quit 1, LEFT$(no$, LEN(no$) - 1)
  Yes "signer: " + who$ + LF$ + EvBytes$
END SUB
