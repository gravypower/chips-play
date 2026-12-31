      *> HASHST.CPY - a hash that is not at its end yet
       01  HASH-STATE.
           05  HS-TOTAL                USAGE BINARY-DOUBLE.
           05  HS-PAIRS.
               10  HS-PAIR OCCURS 8.
                   15  HS-LO           USAGE BINARY-LONG UNSIGNED.
                   15  HS-HI           USAGE BINARY-LONG UNSIGNED.
           05  HS-USED                 USAGE BINARY-LONG.
           05  HS-KIND                 PIC X(6).
           05  FILLER                  PIC X(6).
           05  HS-BLOCK                PIC X(128).
           05  HS-WORDS REDEFINES HS-BLOCK.
               10  HS-WORD             PIC 9(9) COMP OCCURS 32.
