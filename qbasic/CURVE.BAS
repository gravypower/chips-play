' CURVE.BAS - the check of an Ed25519 signature, as RFC 8032 has it
'
' QBasic cannot give a part of an array to a SUB. So all the numbers are in one array, R#, and a SUB
' takes the numbers of the rows, as a processor takes registers. A DOUBLE has 53 bits, which is
' enough for the sum of 16 products of two parts.
'
' Rows 0 to 9 are for the work of the SUBs below. A point has four rows: X, Y, Z and T, where x is
' X / Z, y is Y / Z and x times y is T / Z.

CONST NIL = 10, UNIT = 11, CURVED = 12, TWICED = 13, ROOT = 14
CONST BASEPT = 16, KEYPT = 20, BOTHPT = 24, SUMPT = 28, WORKPT = 32
CONST SX = 36, SY = 37, SU = 38, SV = 39, S3 = 40, S7 = 41, SQ = 42

' Each number here has its smallest byte first: d, 2d, the root of -1, and x and y of the base point.
Numbers:
DATA "A3785913CA4DEB75ABD841414D0A700098E879777940C78C73FE6F2BEE6C0352"
DATA "59F1B226949BD6EB56B183829A14E00030D1F3EEF2808E19E7FCDF56DCD90624"
DATA "B0A00E4A271BEEC478E42FAD0618432FA7D7FB3D99004D2B0BDFC14F8024832B"
DATA "1AD5258F602D56C9B2A7259560C72C695CDCD6FD31E2A4C0FE536ECDD3366921"
DATA "5866666666666666666666666666666666666666666666666666666666666666"

' The order of the base point
OrderOfBase:
DATA "EDD3F55C1A631258D69CF7A2DEF9DE1400000000000000000000000000000010"

' Gives each part 0 to 65535 again. What is above the last part comes back 38 times, since 2^256 is 38.
SUB Carry (d)
  c# = 0
  FOR i = 0 TO 15
    v# = R#(d, i) + c#
    c# = INT(v# / 65536)
    R#(d, i) = v# - c# * 65536
  NEXT i
  R#(d, 0) = R#(d, 0) + 38 * c#
END SUB

SUB Copy (d, a)
  FOR i = 0 TO 15: R#(d, i) = R#(a, i): NEXT i
END SUB

SUB Plus (d, a, b)
  FOR i = 0 TO 15: R#(d, i) = R#(a, i) + R#(b, i): NEXT i
END SUB

SUB Minus (d, a, b)
  FOR i = 0 TO 15: R#(d, i) = R#(a, i) - R#(b, i): NEXT i
END SUB

SUB Times (d, a, b)
  DIM t#(0 TO 31)
  FOR i = 0 TO 15
    FOR j = 0 TO 15
      t#(i + j) = t#(i + j) + R#(a, i) * R#(b, j)
    NEXT j
  NEXT i
  FOR i = 0 TO 15: R#(d, i) = t#(i) + 38 * t#(i + 16): NEXT i
  Carry d
  Carry d
END SUB

' The number in 32 bytes, without the highest bit
SUB Unpack (d, text$)
  FOR i = 0 TO 15
    R#(d, i) = ASC(text$, 2 * i + 1) + 256& * ASC(text$, 2 * i + 2)
  NEXT i
  IF R#(d, 15) >= 32768 THEN R#(d, 15) = R#(d, 15) - 32768
END SUB

' The 32 bytes of the one form of a number, less than 2^255 - 19. It uses rows 8 and 9.
FUNCTION Pack$ (a)
  Copy 9, a
  Carry 9: Carry 9: Carry 9: Carry 9
  FOR j = 1 TO 2
    c# = 0
    FOR i = 0 TO 15
      SELECT CASE i
      CASE 0: v# = R#(9, i) - 65517
      CASE 15: v# = R#(9, i) - 32767 + c#
      CASE ELSE: v# = R#(9, i) - 65535 + c#
      END SELECT
      c# = (v# < 0)
      R#(8, i) = v# - c# * 65536
    NEXT i
    IF c# = 0 THEN Copy 9, 8
  NEXT j
  FOR i = 0 TO 15
    v& = R#(9, i)
    a$ = a$ + CHR$(v& AND 255) + CHR$(v& \ 256)
  NEXT i
  Pack$ = a$
END FUNCTION

' A number to the power whose bits are all 1, but for two holes. It uses row 7.
SUB Power (d, a, bits, hole1, hole2)
  Copy 7, UNIT
  FOR i = bits - 1 TO 0 STEP -1
    Times 7, 7, 7
    IF i <> hole1 AND i <> hole2 THEN Times 7, 7, a
  NEXT i
  Copy d, 7
END SUB

' This is right for each two points of the curve, also for a point and itself.
SUB AddPoints (d, p, q)
  Minus 0, p + 1, p: Minus 1, q + 1, q: Times 0, 0, 1
  Plus 1, p + 1, p: Plus 2, q + 1, q: Times 1, 1, 2
  Times 2, p + 3, TWICED: Times 2, 2, q + 3
  Plus 3, p + 2, p + 2: Times 3, 3, q + 2
  Minus 4, 1, 0: Minus 5, 3, 2: Plus 6, 3, 2: Plus 1, 1, 0
  Times d, 4, 5: Times d + 1, 6, 1: Times d + 2, 5, 6: Times d + 3, 4, 1
END SUB

' Finds the opposite of the point that a key names. It is false when the key names no point, or not in
' the one form that a key has.
FUNCTION Opposite (p, pub$)
  Opposite = 0
  Unpack SY, pub$
  sign = ASC(pub$, 32) \ 128
  a$ = Pack$(SY)
  IF LEFT$(a$, 31) + CHR$(ASC(a$, 32) + 128 * sign) <> pub$ THEN EXIT FUNCTION

  ' x^2 is u / v. The root is u v^3 (u v^7)^(2^252 - 3), or that times the root of -1.
  Times SQ, SY, SY
  Minus SU, SQ, UNIT
  Times SV, SQ, CURVED: Plus SV, SV, UNIT
  Times S3, SV, SV: Times S3, S3, SV
  Times S7, S3, S3: Times S7, S7, SV
  Times S7, S7, SU
  Power S7, S7, 252, 1, 1
  Times SX, SU, S3: Times SX, SX, S7

  Times SQ, SX, SX: Times SQ, SQ, SV
  IF Pack$(SQ) <> Pack$(SU) THEN
    Minus SU, NIL, SU
    IF Pack$(SQ) <> Pack$(SU) THEN EXIT FUNCTION
    Times SX, SX, ROOT
  END IF
  a$ = Pack$(SX)
  IF a$ = STRING$(32, 0) AND sign = 1 THEN EXIT FUNCTION
  IF ASC(a$, 1) MOD 2 = sign THEN Minus SX, NIL, SX
  Copy p, SX: Copy p + 1, SY: Copy p + 2, UNIT: Times p + 3, SX, SY
  Opposite = -1
END FUNCTION

FUNCTION IsBelowOrder (n&())
  FOR i = 15 TO 0 STEP -1
    IF n&(i) <> Order&(i) THEN
      IsBelowOrder = n&(i) < Order&(i)
      EXIT FUNCTION
    END IF
  NEXT i
  IsBelowOrder = 0
END FUNCTION

' What is left of a number in 64 bytes when the order is taken away as often as possible. It takes the
' number bit by bit, so it is slow and simple.
SUB ModOrder (n&(), text$)
  FOR i = 0 TO 15: n&(i) = 0: NEXT i
  FOR j = 64 TO 1 STEP -1
    byte = ASC(text$, j)
    FOR k = 1 TO 8
      byte = byte * 2
      c& = byte \ 256
      byte = byte MOD 256
      FOR i = 0 TO 15
        v& = n&(i) * 2 + c&
        n&(i) = v& AND 65535&
        c& = v& \ 65536
      NEXT i
      IF NOT IsBelowOrder(n&()) THEN
        c& = 0
        FOR i = 0 TO 15
          v& = n&(i) - Order&(i) - c&
          IF v& < 0 THEN v& = v& + 65536: c& = 1 ELSE c& = 0
          n&(i) = v&
        NEXT i
      END IF
    NEXT k
  NEXT j
END SUB

' Whether the person with this key signed exactly these bytes. It is as strict as ssh-keygen or
' stricter: it refuses a number that has a second form, and a key that is one of the eight points of a
' small order.
FUNCTION IsGood (pub$, sig$, message$)
  DIM s&(0 TO 15), h&(0 TO 15)
  IsGood = 0

  RESTORE Numbers
  FOR i = 1 TO 6
    READ a$
    b$ = ""
    FOR j = 1 TO 63 STEP 2
      b$ = b$ + CHR$(VAL("&H" + MID$(a$, j, 2)))
    NEXT j
    SELECT CASE i
    CASE 1: Unpack CURVED, b$
    CASE 2: Unpack TWICED, b$
    CASE 3: Unpack ROOT, b$
    CASE 4: Unpack BASEPT, b$
    CASE 5: Unpack BASEPT + 1, b$
    CASE 6
      FOR j = 0 TO 15
        Order&(j) = ASC(b$, 2 * j + 1) + 256& * ASC(b$, 2 * j + 2)
      NEXT j
    END SELECT
  NEXT i
  FOR i = 0 TO 15: R#(NIL, i) = 0: R#(UNIT, i) = 0: NEXT i
  R#(UNIT, 0) = 1
  Copy BASEPT + 2, UNIT
  Times BASEPT + 3, BASEPT, BASEPT + 1

  FOR i = 0 TO 15
    s&(i) = ASC(sig$, 33 + 2 * i) + 256& * ASC(sig$, 34 + 2 * i)
  NEXT i
  IF NOT IsBelowOrder(s&()) THEN EXIT FUNCTION
  IF NOT Opposite(KEYPT, pub$) THEN EXIT FUNCTION

  ' Eight times a point of a small order is nothing.
  AddPoints WORKPT, KEYPT, KEYPT
  AddPoints WORKPT, WORKPT, WORKPT
  AddPoints WORKPT, WORKPT, WORKPT
  IF Pack$(WORKPT) = STRING$(32, 0) AND Pack$(WORKPT + 1) = Pack$(WORKPT + 2) THEN EXIT FUNCTION

  ' The signature is good when its first half is s times the base point minus h times the key.
  ModOrder h&(), HashText$(LEFT$(sig$, 32) + pub$ + message$, -1)
  AddPoints BOTHPT, BASEPT, KEYPT
  Copy SUMPT, NIL: Copy SUMPT + 1, UNIT: Copy SUMPT + 2, UNIT: Copy SUMPT + 3, NIL
  FOR i = 15 TO 0 STEP -1
    bit& = 32768
    DO WHILE bit& > 0
      AddPoints SUMPT, SUMPT, SUMPT
      ins = (s&(i) AND bit&) <> 0
      inh = (h&(i) AND bit&) <> 0
      IF ins AND inh THEN
        AddPoints SUMPT, SUMPT, BOTHPT
      ELSEIF ins THEN
        AddPoints SUMPT, SUMPT, BASEPT
      ELSEIF inh THEN
        AddPoints SUMPT, SUMPT, KEYPT
      END IF
      bit& = bit& \ 2
    LOOP
  NEXT i

  ' To divide by Z, multiply by Z to the power 2^255 - 21.
  Power SQ, SUMPT + 2, 255, 4, 2
  Times SX, SUMPT, SQ
  Times SY, SUMPT + 1, SQ
  a$ = Pack$(SX)
  b$ = Pack$(SY)
  MID$(b$, 32, 1) = CHR$(ASC(b$, 32) + 128 * (ASC(a$, 1) MOD 2))
  IsGood = b$ = LEFT$(sig$, 32)
END FUNCTION
