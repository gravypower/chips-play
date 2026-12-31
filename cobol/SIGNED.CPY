      *> SIGNED.CPY - an SSH signature, and the list of signers
       01  SIGNATURE-PARTS.
           05  SG-KEY                  PIC X(32).
           05  SG-BYTES                PIC X(64).
           05  SG-KIND                 PIC X(6).
           05  SG-PURPOSE-SIZE         USAGE BINARY-LONG.
           05  SG-PURPOSE              PIC X(1048576).

      *> No more signers than this fit in a file of 1 MiB.
       01  SIGNER-LIST.
           05  SIGNER-COUNT            USAGE BINARY-LONG.
           05  SIGNER OCCURS 12700.
               10  SIGNER-KEY          PIC X(32).
               10  SIGNER-AT           USAGE BINARY-LONG.
               10  SIGNER-SIZE         USAGE BINARY-LONG.
               10  SIGNER-NEXT         USAGE BINARY-LONG.
           05  SIGNER-TEXT             PIC X(1048600).
