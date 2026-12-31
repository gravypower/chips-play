' SIGN.BAS - SSH signatures, the list of signers, and the one place that says yes to a signature
'
' The functions here do not end the program. They leave a reason in Bad$, or make it empty.

' Undoes base64. It needs its =, has no other character, and its unused bits are 0.
FUNCTION Undo64$ (text$)
  Bad$ = "the base64 is wrong"
  size& = LEN(text$)
  IF size& = 0 OR size& MOD 4 <> 0 THEN EXIT FUNCTION
  IF RIGHT$(text$, 1) = "=" THEN size& = size& - 1
  IF RIGHT$(text$, 2) = "==" THEN size& = size& - 1

  out$ = SPACE$((LEN(text$) \ 4) * 3)
  n& = 0: bits& = 0: count = 0
  FOR i& = 1 TO size&
    c = ASC(text$, i&)
    SELECT CASE c
    CASE 65 TO 90: v = c - 65
    CASE 97 TO 122: v = c - 71
    CASE 48 TO 57: v = c + 4
    CASE 43: v = 62
    CASE 47: v = 63
    CASE ELSE: EXIT FUNCTION
    END SELECT
    bits& = bits& * 64 + v
    count = count + 6
    IF count >= 8 THEN
      count = count - 8
      SELECT CASE count
      CASE 0: p& = 1
      CASE 2: p& = 4
      CASE 4: p& = 16
      END SELECT
      n& = n& + 1
      MID$(out$, n&, 1) = CHR$(bits& \ p&)
      bits& = bits& MOD p&
    END IF
  NEXT i&
  IF bits& <> 0 THEN EXIT FUNCTION
  Bad$ = ""
  Undo64$ = LEFT$(out$, n&)
END FUNCTION

' A text as SSH writes it: its length in four bytes, the largest first, and its bytes
FUNCTION SshText$ (text$)
  SshText$ = MKL$(Turn&(LEN(text$))) + text$
END FUNCTION

' Takes one such text, and moves `at` after it.
FUNCTION TakeText$ (text$, at&)
  IF Bad$ <> "" THEN EXIT FUNCTION
  Bad$ = "a part is cut off"
  IF LEN(text$) - at& + 1 < 4 THEN EXIT FUNCTION
  size& = Turn&(CVL(MID$(text$, at&, 4)))
  at& = at& + 4
  IF size& < 0 OR size& > LEN(text$) - at& + 1 THEN EXIT FUNCTION
  TakeText$ = MID$(text$, at&, size&)
  at& = at& + size&
  Bad$ = ""
END FUNCTION

' Takes the second of two texts. The first is ssh-ed25519, and nothing comes after the second.
FUNCTION TwoTexts$ (text$, length)
  at& = 1
  kind$ = TakeText$(text$, at&)
  value$ = TakeText$(text$, at&)
  IF Bad$ <> "" THEN EXIT FUNCTION
  IF kind$ <> "ssh-ed25519" THEN
    Bad$ = "the type is not ssh-ed25519"
  ELSEIF at& <= LEN(text$) THEN
    Bad$ = "there are bytes after the key or the signature"
  ELSEIF LEN(value$) <> length THEN
    Bad$ = "the key or the signature has a wrong length"
  ELSE
    TwoTexts$ = value$
  END IF
END FUNCTION

' Reads a signature file. This checks the form, and not the signature.
SUB ReadSignature (file$)
  text$ = ReadSmall$(file$, SMALL)
  at& = 1
  IF NOT NextLine(text$, at&, one$) THEN one$ = ""
  IF one$ <> "-----BEGIN SSH SIGNATURE-----" THEN
    Refuse file$, 0, "the first line is not that of a signature"
  END IF
  all$ = SPACE$(LEN(text$))
  size& = 0
  DO
    IF NOT NextLine(text$, at&, one$) THEN
      Refuse file$, 0, "the last line of a signature is missing"
    END IF
    IF one$ = "-----END SSH SIGNATURE-----" THEN EXIT DO
    IF one$ = "" THEN Refuse file$, 0, "it has an empty line"
    MID$(all$, size& + 1, LEN(one$)) = one$
    size& = size& + LEN(one$)
  LOOP
  IF at& <= LEN(text$) THEN Refuse file$, 0, "there is text after the signature"

  bytes$ = Undo64$(LEFT$(all$, size&))
  start$ = "SSHSIG" + MKL$(&H1000000)
  IF Bad$ = "" AND LEFT$(bytes$, 10) <> start$ THEN Bad$ = "it is not an SSH signature of version 1"
  at& = 11
  pub$ = TakeText$(bytes$, at&)
  SigPurpose$ = TakeText$(bytes$, at&)
  reserved$ = TakeText$(bytes$, at&)
  SigHash$ = TakeText$(bytes$, at&)
  sig$ = TakeText$(bytes$, at&)
  IF Bad$ = "" AND at& <= LEN(bytes$) THEN Bad$ = "there are bytes after the last part"
  IF Bad$ = "" AND reserved$ <> "" THEN Bad$ = "the reserved part is not empty"
  IF Bad$ = "" AND SigHash$ <> "sha256" AND SigHash$ <> "sha512" THEN
    Bad$ = "the hash is not sha256 or sha512"
  END IF
  SigKey$ = TwoTexts$(pub$, 32)
  SigBytes$ = TwoTexts$(sig$, 64)
  IF Bad$ <> "" THEN Refuse file$, 0, Bad$
END SUB

' The word at `at` or after it. Spaces and tabs are between words.
FUNCTION NextWord$ (text$, at&)
  DO WHILE at& <= LEN(text$)
    c = ASC(text$, at&)
    IF c <> 32 AND c <> 9 THEN EXIT DO
    at& = at& + 1
  LOOP
  start& = at&
  DO WHILE at& <= LEN(text$)
    c = ASC(text$, at&)
    IF c = 32 OR c = 9 THEN EXIT DO
    at& = at& + 1
  LOOP
  NextWord$ = MID$(text$, start&, at& - start&)
END FUNCTION

' Reads the list. One wrong line, or one key two times, is wrong for the full list.
SUB ReadSigners (file$)
  text$ = ReadSmall$(file$, SMALL)
  CheckText file$, text$
  at& = 1
  DO WHILE NextLine(text$, at&, one$)
    n& = n& + 1
    col& = 1
    who$ = NextWord$(one$, col&)
    IF who$ <> "" AND LEFT$(who$, 1) <> "#" THEN
      FOR i& = 1 TO LEN(who$)
        c = ASC(who$, i&)
        IF NOT (IsLetter(c) OR (c >= 65 AND c <= 90) OR INSTR("._-+@", CHR$(c)) > 0) THEN
          Refuse file$, n&, "the name has a character that a name cannot have"
        END IF
      NEXT i&
      IF NextWord$(one$, col&) <> "ssh-ed25519" THEN
        Refuse file$, n&, "the word after the name is not ssh-ed25519"
      END IF
      ' What comes after the key is a comment.
      pub$ = Undo64$(NextWord$(one$, col&))
      pub$ = TwoTexts$(pub$, 32)
      IF Bad$ <> "" THEN Refuse file$, n&, Bad$
      FOR i& = 1 TO Signers
        IF SignerKey$(i&) = pub$ THEN Refuse file$, n&, "this key is there two times"
      NEXT i&
      Signers = Signers + 1
      SignerKey$(Signers) = pub$
      SignerName$(Signers) = who$
    END IF
  LOOP
END SUB

' The name of the person who signed, or nothing and a reason in Bad$. This is the one place that says
' yes to a signature. `digest$` is the hash of the file, of the kind that the signature names.
FUNCTION WhoSigned$ (digest$, purpose$)
  IF SigPurpose$ <> purpose$ THEN
    Bad$ = "the signature is for another purpose"
    EXIT FUNCTION
  END IF
  who = 0
  FOR i = 1 TO Signers
    IF SignerKey$(i) = SigKey$ THEN who = i
  NEXT i
  IF who = 0 THEN
    Bad$ = "the key of the signature is not in the list of signers"
    EXIT FUNCTION
  END IF
  message$ = "SSHSIG" + SshText$(purpose$) + SshText$("") + SshText$(SigHash$) + SshText$(digest$)
  IF NOT IsGood(SigKey$, SigBytes$, message$) THEN
    Bad$ = "the signature is not good for these bytes"
    EXIT FUNCTION
  END IF
  WhoSigned$ = SignerName$(who)
END FUNCTION
