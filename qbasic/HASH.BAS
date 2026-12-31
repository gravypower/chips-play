' HASH.BAS - SHA-256 and SHA-512, as FIPS 180-4 has them
'
' QBasic has no shift. To move a LONG to the right by n bits, divide it by 2^n, and to the left,
' multiply it. A LONG has a sign, so Funnel& takes care of the highest bit. It has no 64-bit numbers
' either, so SHA-512 has two LONGs for each. FreeBASIC lets a LONG that is too large start again, and
' this code needs that.

' The constants of SHA-512. Those of SHA-256 are the first halves of the first 64.
Rounds:
DATA "428A2F98D728AE22", "7137449123EF65CD", "B5C0FBCFEC4D3B2F", "E9B5DBA58189DBBC"
DATA "3956C25BF348B538", "59F111F1B605D019", "923F82A4AF194F9B", "AB1C5ED5DA6D8118"
DATA "D807AA98A3030242", "12835B0145706FBE", "243185BE4EE4B28C", "550C7DC3D5FFB4E2"
DATA "72BE5D74F27B896F", "80DEB1FE3B1696B1", "9BDC06A725C71235", "C19BF174CF692694"
DATA "E49B69C19EF14AD2", "EFBE4786384F25E3", "0FC19DC68B8CD5B5", "240CA1CC77AC9C65"
DATA "2DE92C6F592B0275", "4A7484AA6EA6E483", "5CB0A9DCBD41FBD4", "76F988DA831153B5"
DATA "983E5152EE66DFAB", "A831C66D2DB43210", "B00327C898FB213F", "BF597FC7BEEF0EE4"
DATA "C6E00BF33DA88FC2", "D5A79147930AA725", "06CA6351E003826F", "142929670A0E6E70"
DATA "27B70A8546D22FFC", "2E1B21385C26C926", "4D2C6DFC5AC42AED", "53380D139D95B3DF"
DATA "650A73548BAF63DE", "766A0ABB3C77B2A8", "81C2C92E47EDAEE6", "92722C851482353B"
DATA "A2BFE8A14CF10364", "A81A664BBC423001", "C24B8B70D0F89791", "C76C51A30654BE30"
DATA "D192E819D6EF5218", "D69906245565A910", "F40E35855771202A", "106AA07032BBD1B8"
DATA "19A4C116B8D2D0C8", "1E376C085141AB53", "2748774CDF8EEB99", "34B0BCB5E19B48A8"
DATA "391C0CB3C5C95A63", "4ED8AA4AE3418ACB", "5B9CCA4F7763E373", "682E6FF3D6B2B8A3"
DATA "748F82EE5DEFB2FC", "78A5636F43172F60", "84C87814A1F0AB72", "8CC702081A6439EC"
DATA "90BEFFFA23631E28", "A4506CEBDE82BDE9", "BEF9A3F7B2C67915", "C67178F2E372532B"
DATA "CA273ECEEA26619C", "D186B8C721C0C207", "EADA7DD6CDE0EB1E", "F57D4F7FEE6ED178"
DATA "06F067AA72176FBA", "0A637DC5A2C898A6", "113F9804BEF90DAE", "1B710B35131C471B"
DATA "28DB77F523047D84", "32CAAB7B40C72493", "3C9EBE0A15C9BEBC", "431D67C49C100D4C"
DATA "4CC5D4BECB3E42B6", "597F299CFC657E2A", "5FCB6FAB3AD6FAEC", "6C44198C4A475817"

' The start of the state
Starts:
DATA "6A09E667F3BCC908", "BB67AE8584CAA73B", "3C6EF372FE94F82B", "A54FF53A5F1D36F1"
DATA "510E527FADE682D1", "9B05688C2B3E6C1F", "1F83D9ABFB41BD6B", "5BE0CD19137E2179"

' The LONG that eight characters name. VAL gives a DOUBLE, which is too large for the upper half of them.
FUNCTION HexLong& (a$)
  high& = VAL("&H" + LEFT$(a$, 4) + "&")
  low& = VAL("&H" + RIGHT$(a$, 4) + "&")
  HexLong& = high& * 65536 + low&
END FUNCTION

SUB HashStart (big)
  BigHash = big
  IF KHi&(0) = 0 THEN
    RESTORE Rounds
    FOR i = 0 TO 79
      READ a$
      KHi&(i) = HexLong&(LEFT$(a$, 8))
      KLo&(i) = HexLong&(RIGHT$(a$, 8))
    NEXT i
  END IF
  RESTORE Starts
  FOR i = 0 TO 7
    READ a$
    State&(i) = HexLong&(LEFT$(a$, 8))
    State&(i + 8) = HexLong&(RIGHT$(a$, 8))
  NEXT i
END SUB

' The 64 bits of a and b, moved to the right by some bits, and the last 32 of them. p is 2 to the power
' of that number, and q is 2^32 / p. With a and a, this turns a LONG around.
FUNCTION Funnel& (a&, b&, p&, q&)
  Funnel& = (((a& AND -p&) \ p&) AND (q& - 1)) OR (b& * q&)
END FUNCTION

' The four bytes of a LONG in the other order
FUNCTION Turn& (x&)
  a& = (x& * 16777216) OR ((x& AND &HFF00&) * 256)
  Turn& = a& OR ((x& AND &HFF0000) \ 256) OR (((x& AND &HFF000000&) \ 16777216) AND &HFF)
END FUNCTION

' Adds a number of 64 bits to another one. A comparison that is true gives -1, so it is the carry. With
' the highest bit changed in both, a comparison of LONGs is right for numbers without a sign. The two
' variables are necessary: FreeBASIC compares the expressions themselves without a sign.
SUB AddPair (hi&, lo&, hi2&, lo2&)
  lo& = lo& + lo2&
  a& = lo& XOR &H80000000&
  b& = lo2& XOR &H80000000&
  hi& = hi& + hi2& - (a& < b&)
END SUB

' Hashes the blocks at the start of the buffer. `count` is their size in bytes.
SUB HashBlocks (count&)
  IF BigHash THEN
    FOR from& = 0 TO count& \ 4 - 1 STEP 32
      MixLong from&
    NEXT from&
  ELSE
    FOR from& = 0 TO count& \ 4 - 1 STEP 16
      MixShort from&
    NEXT from&
  END IF
END SUB

SUB MixShort (from&)
  DIM w&(0 TO 63)
  FOR i = 0 TO 15
    w&(i) = Turn&(Buf&(from& + i))
  NEXT i
  FOR i = 16 TO 63
    x& = w&(i - 15): y& = w&(i - 2)
    s& = Funnel&(x&, x&, 128, 33554432)
    s& = s& XOR Funnel&(x&, x&, 262144, 16384) XOR Funnel&(x&, 0, 8, 536870912)
    t& = Funnel&(y&, y&, 131072, 32768)
    t& = t& XOR Funnel&(y&, y&, 524288, 8192) XOR Funnel&(y&, 0, 1024, 4194304)
    w&(i) = w&(i - 16) + s& + w&(i - 7) + t&
  NEXT i

  a& = State&(0): b& = State&(1): c& = State&(2): d& = State&(3)
  e& = State&(4): f& = State&(5): g& = State&(6): h& = State&(7)
  FOR i = 0 TO 63
    s& = Funnel&(e&, e&, 64, 67108864)
    s& = s& XOR Funnel&(e&, e&, 2048, 2097152) XOR Funnel&(e&, e&, 33554432, 128)
    s& = s& + h& + ((e& AND f&) XOR (NOT e& AND g&)) + KHi&(i) + w&(i)
    t& = Funnel&(a&, a&, 4, 1073741824)
    t& = t& XOR Funnel&(a&, a&, 8192, 524288) XOR Funnel&(a&, a&, 4194304, 1024)
    t& = t& + ((a& AND b&) XOR (a& AND c&) XOR (b& AND c&))
    h& = g&: g& = f&: f& = e&: e& = d& + s&
    d& = c&: c& = b&: b& = a&: a& = s& + t&
  NEXT i
  State&(0) = State&(0) + a&: State&(1) = State&(1) + b&
  State&(2) = State&(2) + c&: State&(3) = State&(3) + d&
  State&(4) = State&(4) + e&: State&(5) = State&(5) + f&
  State&(6) = State&(6) + g&: State&(7) = State&(7) + h&
END SUB

SUB MixLong (from&)
  DIM wh&(0 TO 79), wl&(0 TO 79), h&(0 TO 7), l&(0 TO 7)
  FOR i = 0 TO 15
    wh&(i) = Turn&(Buf&(from& + 2 * i))
    wl&(i) = Turn&(Buf&(from& + 2 * i + 1))
  NEXT i
  FOR i = 16 TO 79
    x& = wh&(i - 15): y& = wl&(i - 15)
    hi& = Funnel&(x&, y&, 2, &H80000000&)
    hi& = hi& XOR Funnel&(x&, y&, 256, 16777216) XOR Funnel&(x&, 0, 128, 33554432)
    lo& = Funnel&(y&, x&, 2, &H80000000&)
    lo& = lo& XOR Funnel&(y&, x&, 256, 16777216) XOR Funnel&(y&, x&, 128, 33554432)
    AddPair hi&, lo&, wh&(i - 16), wl&(i - 16)
    AddPair hi&, lo&, wh&(i - 7), wl&(i - 7)
    x& = wh&(i - 2): y& = wl&(i - 2)
    s& = Funnel&(x&, y&, 524288, 8192)
    s& = s& XOR Funnel&(y&, x&, 536870912, 8) XOR Funnel&(x&, 0, 64, 67108864)
    t& = Funnel&(y&, x&, 524288, 8192)
    t& = t& XOR Funnel&(x&, y&, 536870912, 8) XOR Funnel&(y&, x&, 64, 67108864)
    AddPair hi&, lo&, s&, t&
    wh&(i) = hi&: wl&(i) = lo&
  NEXT i

  FOR i = 0 TO 7
    h&(i) = State&(i): l&(i) = State&(i + 8)
  NEXT i
  FOR i = 0 TO 79
    x& = h&(4): y& = l&(4)
    hi& = Funnel&(x&, y&, 16384, 262144)
    hi& = hi& XOR Funnel&(x&, y&, 262144, 16384) XOR Funnel&(y&, x&, 512, 8388608)
    lo& = Funnel&(y&, x&, 16384, 262144)
    lo& = lo& XOR Funnel&(y&, x&, 262144, 16384) XOR Funnel&(x&, y&, 512, 8388608)
    AddPair hi&, lo&, h&(7), l&(7)
    AddPair hi&, lo&, (x& AND h&(5)) XOR (NOT x& AND h&(6)), (y& AND l&(5)) XOR (NOT y& AND l&(6))
    AddPair hi&, lo&, KHi&(i), KLo&(i)
    AddPair hi&, lo&, wh&(i), wl&(i)
    x& = h&(0): y& = l&(0)
    s& = Funnel&(x&, y&, 268435456, 16)
    s& = s& XOR Funnel&(y&, x&, 4, 1073741824) XOR Funnel&(y&, x&, 128, 33554432)
    t& = Funnel&(y&, x&, 268435456, 16)
    t& = t& XOR Funnel&(x&, y&, 4, 1073741824) XOR Funnel&(x&, y&, 128, 33554432)
    u& = (x& AND h&(1)) XOR (x& AND h&(2)) XOR (h&(1) AND h&(2))
    v& = (y& AND l&(1)) XOR (y& AND l&(2)) XOR (l&(1) AND l&(2))
    AddPair s&, t&, u&, v&
    FOR j = 7 TO 1 STEP -1
      h&(j) = h&(j - 1): l&(j) = l&(j - 1)
    NEXT j
    AddPair h&(4), l&(4), hi&, lo&
    AddPair s&, t&, hi&, lo&
    h&(0) = s&: l&(0) = t&
  NEXT i
  FOR i = 0 TO 7
    AddPair State&(i), State&(i + 8), h&(i), l&(i)
  NEXT i
END SUB

' Ends the hash. The buffer has the last `count` bytes, which is less than 64 KiB, of `total` bytes.
FUNCTION HashEnd$ (total#, count&)
  ' After the last byte comes &H80, and then zeros up to the length in bits.
  w& = count& \ 4
  SELECT CASE count& MOD 4
  CASE 0: Buf&(w&) = &H80
  CASE 1: Buf&(w&) = (Buf&(w&) AND &HFF&) OR &H8000&
  CASE 2: Buf&(w&) = (Buf&(w&) AND &HFFFF&) OR &H800000
  CASE 3: Buf&(w&) = (Buf&(w&) AND &HFFFFFF) OR &H80000000&
  END SELECT
  IF BigHash THEN block& = 128: room& = 17 ELSE block& = 64: room& = 9
  size& = ((count& + room& + block& - 1) \ block&) * block&
  FOR i& = w& + 1 TO size& \ 4 - 1
    Buf&(i&) = 0
  NEXT i&

  ' A file has less than 2^53 bytes, so a DOUBLE has the exact number.
  hi# = INT(total# / 536870912)
  lo# = (total# - hi# * 536870912) * 8
  IF lo# >= 2147483648# THEN lo# = lo# - 4294967296#
  hi& = hi#: lo& = lo#
  Buf&(size& \ 4 - 2) = Turn&(hi&)
  Buf&(size& \ 4 - 1) = Turn&(lo&)
  HashBlocks size&

  FOR i = 0 TO 7
    a$ = a$ + MKL$(Turn&(State&(i)))
    IF BigHash THEN a$ = a$ + MKL$(Turn&(State&(i + 8)))
  NEXT i
  HashEnd$ = a$
END FUNCTION

' The hash of a file of any size: SHA-512 when `big` is true, or else SHA-256
FUNCTION HashFile$ (file$, big)
  fd& = OpenFile&(file$)
  HashStart big
  DO
    n& = ReadPart&(file$, fd&, VARPTR(Buf&(0)), 65536)
    total# = total# + n&
    IF n& < 65536 THEN EXIT DO
    HashBlocks n&
  LOOP
  ok& = CClose&(fd&)
  HashFile$ = HashEnd$(total#, n&)
END FUNCTION

FUNCTION HashText$ (text$, big)
  HashStart big
  at& = 1
  DO
    n& = LEN(text$) - at& + 1
    IF n& > 65536 THEN n& = 65536
    FOR i& = 0 TO n& \ 4 - 1
      Buf&(i&) = CVL(MID$(text$, at& + 4 * i&, 4))
    NEXT i&
    IF n& < 65536 THEN EXIT DO
    HashBlocks n&
    at& = at& + n&
  LOOP
  Buf&(n& \ 4) = CVL(MID$(text$, at& + (n& \ 4) * 4, 4) + STRING$(4, 0))
  HashText$ = HashEnd$(LEN(text$), n&)
END FUNCTION

FUNCTION Hex$ (digest$)
  FOR i = 1 TO LEN(digest$)
    c = ASC(digest$, i)
    a$ = a$ + MID$("0123456789abcdef", c \ 16 + 1, 1) + MID$("0123456789abcdef", c MOD 16 + 1, 1)
  NEXT i
  Hex$ = a$
END FUNCTION

FUNCTION Fingerprint$ (file$)
  Fingerprint$ = Hex$(HashFile$(file$, 0))
END FUNCTION
