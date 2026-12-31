      *> CURVE.COB - the check of an Ed25519 signature, as RFC 8032 has
      *> it
      *>
      *> COBOL counts in decimal, and so does this file. The numbers are
      *> those modulo 2^255 - 19. Each has three parts, the lowest first,
      *> and a part is worth 2^85 times the one before it. A part has 26
      *> digits, and a COMP-3 has room for 38. A product of two parts is
      *> longer, but it stays inside one COMPUTE, which has no limit.
      *>
      *> No part is ever less than 0. A part of a product is less than
      *> 2^85, or a little more, and a part of a sum or a difference is
      *> less than 32 times that.

      *> D = A * B. Above the third part, 2^255 is the same as 19.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. FE-TIMES.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  PART                        PIC S9(38) COMP-3 VALUE
           38685626227668133590597632.
       77  CARRY                       PIC S9(38) COMP-3.
       77  CARRY-2                     PIC S9(38) COMP-3.
       77  T0                          PIC S9(38) COMP-3.
       77  T1                          PIC S9(38) COMP-3.
       77  T2                          PIC S9(38) COMP-3.

       LINKAGE SECTION.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==D==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==A==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==B==.

       PROCEDURE DIVISION USING D A B.
       MAIN-PARA.
           COMPUTE CARRY =
               (A0 * B0 + 19 * (A1 * B2 + A2 * B1)) / PART.
           COMPUTE T0 =
               A0 * B0 + 19 * (A1 * B2 + A2 * B1) - CARRY * PART.
           COMPUTE CARRY-2 =
               (A0 * B1 + A1 * B0 + 19 * A2 * B2 + CARRY) / PART.
           COMPUTE T1 =
               A0 * B1 + A1 * B0 + 19 * A2 * B2 + CARRY
               - CARRY-2 * PART.
           COMPUTE CARRY =
               (A0 * B2 + A1 * B1 + A2 * B0 + CARRY-2) / PART.
           COMPUTE T2 =
               A0 * B2 + A1 * B1 + A2 * B0 + CARRY-2 - CARRY * PART.
           COMPUTE T0 = T0 + 19 * CARRY.
           COMPUTE CARRY = T0 / PART.
           COMPUTE D0 = T0 - CARRY * PART.
           COMPUTE D1 = T1 + CARRY.
           MOVE T2 TO D2.
           GOBACK.
       END PROGRAM FE-TIMES.

      *> D = A + B
       IDENTIFICATION DIVISION.
       PROGRAM-ID. FE-PLUS.

       DATA DIVISION.
       LINKAGE SECTION.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==D==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==A==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==B==.

       PROCEDURE DIVISION USING D A B.
       MAIN-PARA.
           ADD A0 B0 GIVING D0.
           ADD A1 B1 GIVING D1.
           ADD A2 B2 GIVING D2.
           GOBACK.
       END PROGRAM FE-PLUS.

      *> D = A - B. It adds 8 times 2^255 - 19, which changes nothing, so
      *> that no part is less than 0.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. FE-MINUS.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  EIGHT-LOW                   PIC S9(38) COMP-3 VALUE
           309485009821345068724780904.
       77  EIGHT-HIGH                  PIC S9(38) COMP-3 VALUE
           309485009821345068724781048.

       LINKAGE SECTION.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==D==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==A==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==B==.

       PROCEDURE DIVISION USING D A B.
       MAIN-PARA.
           COMPUTE D0 = A0 + EIGHT-LOW - B0.
           COMPUTE D1 = A1 + EIGHT-HIGH - B1.
           COMPUTE D2 = A2 + EIGHT-HIGH - B2.
           GOBACK.
       END PROGRAM FE-MINUS.

      *> Gives a number its one form, which is less than 2^255 - 19. Only
      *> then can = compare two of them.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. FE-REDUCE.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  PART                        PIC S9(38) COMP-3 VALUE
           38685626227668133590597632.
       77  CARRY                       PIC S9(38) COMP-3.

       LINKAGE SECTION.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==A==.

       PROCEDURE DIVISION USING A.
       MAIN-PARA.
           PERFORM 3 TIMES
               COMPUTE CARRY = A0 / PART
               COMPUTE A0 = A0 - CARRY * PART
               COMPUTE A1 = A1 + CARRY
               COMPUTE CARRY = A1 / PART
               COMPUTE A1 = A1 - CARRY * PART
               COMPUTE A2 = A2 + CARRY
               COMPUTE CARRY = A2 / PART
               COMPUTE A2 = A2 - CARRY * PART
               COMPUTE A0 = A0 + 19 * CARRY
           END-PERFORM.
           IF A2 = PART - 1 AND A1 = PART - 1 AND A0 >= PART - 19
               COMPUTE A0 = A0 - (PART - 19)
               MOVE 0 TO A1 A2
           END-IF.
           GOBACK.
       END PROGRAM FE-REDUCE.

      *> D = A to the power whose BIT-COUNT bits are all 1, but for two
      *> holes
       IDENTIFICATION DIVISION.
       PROGRAM-ID. FE-POWER.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  I                           USAGE BINARY-LONG SYNC.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==P==.

       LINKAGE SECTION.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==D==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==A==.
       01  BIT-COUNT                   USAGE BINARY-LONG.
       01  HOLE-1                      USAGE BINARY-LONG.
       01  HOLE-2                      USAGE BINARY-LONG.

       PROCEDURE DIVISION USING D A BIT-COUNT HOLE-1 HOLE-2.
       MAIN-PARA.
           MOVE 1 TO P0.
           MOVE 0 TO P1 P2.
           MOVE BIT-COUNT TO I.
           PERFORM UNTIL I = 0
               SUBTRACT 1 FROM I
               CALL "FE-TIMES" USING P P P
               IF I NOT = HOLE-1 AND I NOT = HOLE-2
                   CALL "FE-TIMES" USING P P A
               END-IF
           END-PERFORM.
           MOVE P TO D.
           GOBACK.
       END PROGRAM FE-POWER.

      *> The number in 32 bytes, the smallest first, without the highest
      *> bit. That bit goes to TOP-BIT.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. FE-UNPACK.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  PART                        PIC S9(38) COMP-3 VALUE
           38685626227668133590597632.
       77  TWO-64                      PIC S9(38) COMP-3 VALUE
           18446744073709551616.
       01  BYTES-COPY.
           05  W                       USAGE BINARY-DOUBLE UNSIGNED
                                       OCCURS 4.
       01  FILLER REDEFINES BYTES-COPY.
           05  FILLER                  PIC X(31).
           05  LAST-BYTE               USAGE BINARY-CHAR UNSIGNED.

       LINKAGE SECTION.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==D==.
       01  THE-BYTES                   PIC X(32).
       01  TOP-BIT                     USAGE BINARY-LONG.

       PROCEDURE DIVISION USING D THE-BYTES TOP-BIT.
       MAIN-PARA.
           MOVE THE-BYTES TO BYTES-COPY.
           MOVE 0 TO TOP-BIT.
           IF LAST-BYTE > 127
               MOVE 1 TO TOP-BIT
               SUBTRACT 128 FROM LAST-BYTE
           END-IF.
           COMPUTE D2 = (((W(4) * TWO-64 + W(3)) * TWO-64 + W(2))
               * TWO-64 + W(1)) / (PART * PART).
           COMPUTE D1 = (((W(4) * TWO-64 + W(3)) * TWO-64 + W(2))
               * TWO-64 + W(1) - D2 * PART * PART) / PART.
           COMPUTE D0 = ((W(4) * TWO-64 + W(3)) * TWO-64 + W(2))
               * TWO-64 + W(1) - (D2 * PART + D1) * PART.
           GOBACK.
       END PROGRAM FE-UNPACK.

      *> D = P + Q for points. A point has four numbers: X, Y, Z and T,
      *> where x is X / Z, y is Y / Z and x times y is T / Z. This is
      *> right for each two points, also for a point and itself.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. ADD-POINTS.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
      *> Two times the number d of the curve
       01  TWICE-D.
           05  FILLER PIC S9(38) COMP-3 VALUE
               4464239740243458284253529.
           05  FILLER PIC S9(38) COMP-3 VALUE
               9177764662563189452755988.
           05  FILLER PIC S9(38) COMP-3 VALUE
               10888420631402919194157984.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==A==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==B==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==CC==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==D==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==E==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==F==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==G==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==H==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==W==.

       LINKAGE SECTION.
       COPY "POINT.CPY" REPLACING ==:P:== BY ==R==.
       COPY "POINT.CPY" REPLACING ==:P:== BY ==P==.
       COPY "POINT.CPY" REPLACING ==:P:== BY ==Q==.

       PROCEDURE DIVISION USING R P Q.
       MAIN-PARA.
           CALL "FE-MINUS" USING A P-Y P-X.
           CALL "FE-MINUS" USING W Q-Y Q-X.
           CALL "FE-TIMES" USING A A W.
           CALL "FE-PLUS" USING B P-Y P-X.
           CALL "FE-PLUS" USING W Q-Y Q-X.
           CALL "FE-TIMES" USING B B W.
           CALL "FE-TIMES" USING CC P-T TWICE-D.
           CALL "FE-TIMES" USING CC CC Q-T.
           CALL "FE-PLUS" USING D P-Z P-Z.
           CALL "FE-TIMES" USING D D Q-Z.
           CALL "FE-MINUS" USING E B A.
           CALL "FE-MINUS" USING F D CC.
           CALL "FE-PLUS" USING G D CC.
           CALL "FE-PLUS" USING H B A.
           CALL "FE-TIMES" USING R-X E F.
           CALL "FE-TIMES" USING R-Y G H.
           CALL "FE-TIMES" USING R-Z F G.
           CALL "FE-TIMES" USING R-T E H.
           GOBACK.
       END PROGRAM ADD-POINTS.

      *> Finds the opposite of the point that a key names. GOOD is "N"
      *> when the key names no point, or not in the one form that a key
      *> has.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. FIND-OPPOSITE.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  CURVE-D.
           05  FILLER PIC S9(38) COMP-3 VALUE
               2232119870121729142126755.
           05  FILLER PIC S9(38) COMP-3 VALUE
               4588882331281594726377994.
           05  FILLER PIC S9(38) COMP-3 VALUE
               24787023429535526392377808.
      *> A root of -1
       01  ROOT-OF-MINUS-1.
           05  FILLER PIC S9(38) COMP-3 VALUE
               19212814651911893326667952.
           05  FILLER PIC S9(38) COMP-3 VALUE
               5789323763396775551972713.
           05  FILLER PIC S9(38) COMP-3 VALUE
               13150778395323338825847616.
       01  ONE-NUMBER.
           05  FILLER                  PIC S9(38) COMP-3 VALUE 1.
           05  FILLER                  PIC S9(38) COMP-3 VALUE 0.
           05  FILLER                  PIC S9(38) COMP-3 VALUE 0.
       01  NO-NUMBER.
           05  FILLER                  PIC S9(38) COMP-3 VALUE 0.
           05  FILLER                  PIC S9(38) COMP-3 VALUE 0.
           05  FILLER                  PIC S9(38) COMP-3 VALUE 0.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==X==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==Y==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==U==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==V==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==V3==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==V7==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==S==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==W==.
       77  TOP-BIT                     USAGE BINARY-LONG.
       77  BIT-COUNT                   USAGE BINARY-LONG VALUE 252.
       77  HOLE                        USAGE BINARY-LONG VALUE 1.
       77  HALF                        PIC S9(38) COMP-3.
       77  ODD-BIT                     PIC S9(38) COMP-3.

       LINKAGE SECTION.
       COPY "POINT.CPY" REPLACING ==:P:== BY ==P==.
       01  THE-KEY                     PIC X(32).
       01  GOOD                        PIC X.

       PROCEDURE DIVISION USING P THE-KEY GOOD.
       MAIN-PARA.
           MOVE "N" TO GOOD.
           CALL "FE-UNPACK" USING Y THE-KEY TOP-BIT.
           MOVE Y TO W.
           CALL "FE-REDUCE" USING W.
           IF W0 NOT = Y0 OR W1 NOT = Y1 OR W2 NOT = Y2
               GOBACK
           END-IF.

      *> x^2 is u / v. The root is u v^3 (u v^7)^(2^252 - 3), or that
      *> times the root of -1.
           CALL "FE-TIMES" USING S Y Y.
           CALL "FE-MINUS" USING U S ONE-NUMBER.
           CALL "FE-TIMES" USING V S CURVE-D.
           CALL "FE-PLUS" USING V V ONE-NUMBER.
           CALL "FE-TIMES" USING V3 V V.
           CALL "FE-TIMES" USING V3 V3 V.
           CALL "FE-TIMES" USING V7 V3 V3.
           CALL "FE-TIMES" USING V7 V7 V.
           CALL "FE-TIMES" USING V7 V7 U.
           CALL "FE-POWER" USING V7 V7 BIT-COUNT HOLE HOLE.
           CALL "FE-TIMES" USING X U V3.
           CALL "FE-TIMES" USING X X V7.

           CALL "FE-TIMES" USING S X X.
           CALL "FE-TIMES" USING S S V.
           CALL "FE-MINUS" USING W U S.
           CALL "FE-REDUCE" USING W.
           IF W0 NOT = 0 OR W1 NOT = 0 OR W2 NOT = 0
               CALL "FE-PLUS" USING W U S
               CALL "FE-REDUCE" USING W
               IF W0 NOT = 0 OR W1 NOT = 0 OR W2 NOT = 0
                   GOBACK
               END-IF
               CALL "FE-TIMES" USING X X ROOT-OF-MINUS-1
           END-IF.

           CALL "FE-REDUCE" USING X.
           IF X0 = 0 AND X1 = 0 AND X2 = 0 AND TOP-BIT = 1
               GOBACK
           END-IF.
           DIVIDE X0 BY 2 GIVING HALF REMAINDER ODD-BIT.
           IF ODD-BIT = TOP-BIT
               CALL "FE-MINUS" USING X NO-NUMBER X
               CALL "FE-REDUCE" USING X
           END-IF.
           MOVE X TO P-X.
           MOVE Y TO P-Y.
           MOVE ONE-NUMBER TO P-Z.
           CALL "FE-TIMES" USING P-T X Y.
           MOVE "Y" TO GOOD.
           GOBACK.
       END PROGRAM FIND-OPPOSITE.

      *> The 255 bits of a number, the lowest first
       IDENTIFICATION DIVISION.
       PROGRAM-ID. FIND-BITS.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  I                           USAGE BINARY-LONG SYNC.
       77  J                           USAGE BINARY-LONG SYNC.
       77  N                           USAGE BINARY-LONG SYNC.
       77  REST                        PIC S9(38) COMP-3.

       LINKAGE SECTION.
       01  A.
           05  A-PART                  PIC S9(38) COMP-3 OCCURS 3.
       01  BIT-TABLE.
           05  A-BIT                   PIC 9 OCCURS 255.

       PROCEDURE DIVISION USING A BIT-TABLE.
       MAIN-PARA.
           MOVE 0 TO N.
           PERFORM VARYING I FROM 1 BY 1 UNTIL I > 3
               MOVE A-PART(I) TO REST
               PERFORM VARYING J FROM 1 BY 1 UNTIL J > 85
                   ADD 1 TO N
                   DIVIDE REST BY 2 GIVING REST REMAINDER A-BIT(N)
               END-PERFORM
           END-PERFORM.
           GOBACK.
       END PROGRAM FIND-BITS.

      *> Whether the person with this key made this signature. THE-HASH is
      *> the SHA-512 of the first half of the signature, the key, and
      *> what was signed. This is as strict as ssh-keygen or stricter: it
      *> refuses a number that has a second form, and a key that is one
      *> of the eight points of a small order.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. IS-GOOD.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  PART                        PIC S9(38) COMP-3 VALUE
           38685626227668133590597632.
       77  TWO-64                      PIC S9(38) COMP-3 VALUE
           18446744073709551616.
      *> The order of the base point is the square of ORDER-ROOT, and
      *> ORDER-REST.
       77  ORDER-ROOT                  PIC S9(38) COMP-3 VALUE
           85070591730234615865843651857942052864.
       77  ORDER-REST                  PIC S9(38) COMP-3 VALUE
           27742317777372353535851937790883648493.
      *> The base point
       01  BASE-POINT.
           05  BASE-X.
               10  FILLER              PIC S9(38) COMP-3 VALUE
                   6836562328990639286768922.
               10  FILLER              PIC S9(38) COMP-3 VALUE
                   21231440843933962135602345.
               10  FILLER              PIC S9(38) COMP-3 VALUE
                   10097852978535018773096760.
           05  BASE-Y.
               10  FILLER              PIC S9(38) COMP-3 VALUE
                   7737125245533626718119512.
               10  FILLER              PIC S9(38) COMP-3 VALUE
                   23211375736600880154358579.
               10  FILLER              PIC S9(38) COMP-3 VALUE
                   30948500982134506872478105.
           05  BASE-Z.
               10  FILLER              PIC S9(38) COMP-3 VALUE 1.
               10  FILLER              PIC S9(38) COMP-3 VALUE 0.
               10  FILLER              PIC S9(38) COMP-3 VALUE 0.
           05  BASE-T                  PIC X(60).
       COPY "POINT.CPY" REPLACING ==:P:== BY ==KEY-POINT==.
       COPY "POINT.CPY" REPLACING ==:P:== BY ==BOTH-POINT==.
       COPY "POINT.CPY" REPLACING ==:P:== BY ==SUM-POINT==.
       COPY "POINT.CPY" REPLACING ==:P:== BY ==WORK-POINT==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==S==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==H==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==N==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==X==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==Y==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==Z==.
       COPY "NUMBER.CPY" REPLACING ==:N:== BY ==R==.
       77  TOP-BIT                     USAGE BINARY-LONG.
       77  QUOTIENT                    PIC S9(38) COMP-3.
       77  HALF                        PIC S9(38) COMP-3.
       77  ODD-BIT                     PIC S9(38) COMP-3.
       77  I                           USAGE BINARY-LONG SYNC.
       01  S-BITS.
           05  S-BIT                   PIC 9 OCCURS 255.
       01  H-BITS.
           05  H-BIT                   PIC 9 OCCURS 255.
       01  HASH-COPY.
           05  W                       USAGE BINARY-DOUBLE UNSIGNED
                                       OCCURS 8.
       77  BIT-COUNT                   USAGE BINARY-LONG VALUE 255.
       77  HOLE-1                      USAGE BINARY-LONG VALUE 4.
       77  HOLE-2                      USAGE BINARY-LONG VALUE 2.

       LINKAGE SECTION.
       01  THE-KEY                     PIC X(32).
       01  SIGNATURE-BYTES.
           05  R-BYTES                 PIC X(32).
           05  S-BYTES                 PIC X(32).
       01  THE-HASH                    PIC X(64).
       01  GOOD                        PIC X.

       PROCEDURE DIVISION USING THE-KEY SIGNATURE-BYTES THE-HASH GOOD.
       MAIN-PARA.
           CALL "FIND-OPPOSITE" USING KEY-POINT THE-KEY GOOD.
           IF GOOD = "N"
               GOBACK
           END-IF.
           MOVE "N" TO GOOD.

           CALL "FE-UNPACK" USING S S-BYTES TOP-BIT.
           IF TOP-BIT = 1 OR (S2 * PART + S1) * PART + S0
                   >= ORDER-ROOT * ORDER-ROOT + ORDER-REST
               GOBACK
           END-IF.

      *> Eight times a point of a small order is nothing.
           MOVE KEY-POINT TO WORK-POINT.
           PERFORM 3 TIMES
               CALL "ADD-POINTS" USING WORK-POINT WORK-POINT WORK-POINT
           END-PERFORM.
           MOVE WORK-POINT-X TO X.
           CALL "FE-REDUCE" USING X.
           CALL "FE-MINUS" USING Y WORK-POINT-Y WORK-POINT-Z.
           CALL "FE-REDUCE" USING Y.
           IF X0 = 0 AND X1 = 0 AND X2 = 0
               AND Y0 = 0 AND Y1 = 0 AND Y2 = 0
               GOBACK
           END-IF.

      *> The signature is good when its first half is s times the base
      *> point minus h times the key.
           PERFORM DIVIDE-HASH.
           CALL "FIND-BITS" USING S S-BITS.
           CALL "FIND-BITS" USING H H-BITS.
           CALL "FE-TIMES" USING BASE-T BASE-X BASE-Y.
           CALL "ADD-POINTS" USING BOTH-POINT BASE-POINT KEY-POINT.
           MOVE BASE-Z TO SUM-POINT-Y SUM-POINT-Z.
           MOVE 0 TO X0 X1 X2.
           MOVE X TO SUM-POINT-X SUM-POINT-T.
           PERFORM VARYING I FROM 255 BY -1 UNTIL I = 0
               CALL "ADD-POINTS" USING SUM-POINT SUM-POINT SUM-POINT
               EVALUATE S-BIT(I) ALSO H-BIT(I)
                   WHEN 1 ALSO 1
                       CALL "ADD-POINTS" USING
                           SUM-POINT SUM-POINT BOTH-POINT
                   WHEN 1 ALSO 0
                       CALL "ADD-POINTS" USING
                           SUM-POINT SUM-POINT BASE-POINT
                   WHEN 0 ALSO 1
                       CALL "ADD-POINTS" USING
                           SUM-POINT SUM-POINT KEY-POINT
               END-EVALUATE
           END-PERFORM.

      *> To divide by Z, multiply by Z to the power 2^255 - 21.
           CALL "FE-POWER" USING
               Z SUM-POINT-Z BIT-COUNT HOLE-1 HOLE-2.
           CALL "FE-TIMES" USING X SUM-POINT-X Z.
           CALL "FE-TIMES" USING Y SUM-POINT-Y Z.
           CALL "FE-REDUCE" USING X.
           CALL "FE-REDUCE" USING Y.
           DIVIDE X0 BY 2 GIVING HALF REMAINDER ODD-BIT.
           CALL "FE-UNPACK" USING R R-BYTES TOP-BIT.
           IF R0 = Y0 AND R1 = Y1 AND R2 = Y2 AND TOP-BIT = ODD-BIT
               MOVE "Y" TO GOOD
           END-IF.
           GOBACK.

      *> H is what is left of the hash after a division by the order. The
      *> hash is a number with 155 digits, so this takes 64 bits at a
      *> time, the highest first, as a person does on paper.
       DIVIDE-HASH.
           MOVE THE-HASH TO HASH-COPY.
           MOVE 0 TO H0 H1 H2.
           PERFORM VARYING I FROM 8 BY -1 UNTIL I = 0
               COMPUTE QUOTIENT =
                   (((H2 * PART + H1) * PART + H0) * TWO-64 + W(I))
                   / (ORDER-ROOT * ORDER-ROOT + ORDER-REST)
               COMPUTE N2 =
                   (((H2 * PART + H1) * PART + H0) * TWO-64 + W(I)
                   - QUOTIENT * (ORDER-ROOT * ORDER-ROOT + ORDER-REST))
                   / (PART * PART)
               COMPUTE N1 =
                   (((H2 * PART + H1) * PART + H0) * TWO-64 + W(I)
                   - QUOTIENT * (ORDER-ROOT * ORDER-ROOT + ORDER-REST)
                   - N2 * PART * PART) / PART
               COMPUTE N0 =
                   ((H2 * PART + H1) * PART + H0) * TWO-64 + W(I)
                   - QUOTIENT * (ORDER-ROOT * ORDER-ROOT + ORDER-REST)
                   - (N2 * PART + N1) * PART
               MOVE N TO H
           END-PERFORM.
       END PROGRAM IS-GOOD.
