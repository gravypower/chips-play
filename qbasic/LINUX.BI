' LINUX.BI - what stands in for DOS
'
' QBasic cannot write to standard error or see that a file is a pipe. So these functions of the C
' library are here, and only LINUX.BAS uses them. A word with __ before it is not from QBasic:
' FreeBASIC has it for this.

DECLARE FUNCTION COpen& CDECL ALIAS "open" (BYVAL file AS ANY __PTR, BYVAL flags AS LONG)
DECLARE FUNCTION CRead& CDECL ALIAS "read" (BYVAL fd AS LONG, BYVAL place AS ANY __PTR, BYVAL n AS __LONGINT)
DECLARE FUNCTION CWrite& CDECL ALIAS "write" (BYVAL fd AS LONG, BYVAL place AS ANY __PTR, BYVAL n AS __LONGINT)
DECLARE FUNCTION CClose& CDECL ALIAS "close" (BYVAL fd AS LONG)
DECLARE FUNCTION CStat& CDECL ALIAS "fstat" (BYVAL fd AS LONG, BYVAL place AS ANY __PTR)
DECLARE FUNCTION CErrno CDECL ALIAS "__errno_location" () AS LONG __PTR
DECLARE SUB CSignal CDECL ALIAS "signal" (BYVAL number AS LONG, BYVAL what AS __LONGINT)

DECLARE FUNCTION WriteAll (fd&, text$)

DIM SHARED LF$, ArgCount&
LF$ = CHR$(10)
ArgCount& = __FB_ARGC__ - 1
