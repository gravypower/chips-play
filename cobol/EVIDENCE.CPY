      *> EVIDENCE.CPY - evidence, or a receipt. The value of each line is
      *> a part of the text.
       01  EVIDENCE.
           05  EV-SIZE                 USAGE BINARY-LONG.
           05  EV-VALUE OCCURS 6.
               10  EV-AT               USAGE BINARY-LONG.
               10  EV-VALUE-SIZE       USAGE BINARY-LONG.
           05  EV-TEXT                 PIC X(1048600).
