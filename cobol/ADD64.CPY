      *> ADD64.CPY - adds a number of 64 bits to another one. When
      *> the sum of the low halves is less than one of them, there is a
      *> carry.
               ADD :X:-LO:S: TO :Y:-LO
               IF :Y:-LO < :X:-LO:S:
                   ADD 1 TO :Y:-HI
               END-IF
               ADD :X:-HI:S: TO :Y:-HI
