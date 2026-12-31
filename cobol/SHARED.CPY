      *> SHARED.CPY - what all the programs share
      *>
      *> A file always comes from the command line, so the programs name
      *> it with the number of its argument.
       01  SHARED-ARGS IS EXTERNAL.
           05  ARG-COUNT               USAGE BINARY-LONG.
           05  ARG-ENTRY OCCURS 700000.
               10  ARG-AT              USAGE BINARY-LONG.
               10  ARG-SIZE            USAGE BINARY-LONG.
           05  ARG-TEXT                PIC X(6291457).

      *> What the program is about to write. A STRING statement adds to
      *> it, and OUT-AT is the place of the next character.
       01  SHARED-OUT IS EXTERNAL.
           05  OUT-AT                  USAGE BINARY-LONG.
           05  OUT-TEXT                PIC X(3145728).

      *> Why something is not good, or spaces when it is good
       01  SHARED-WHY IS EXTERNAL.
           05  WHY                     PIC X(100).
