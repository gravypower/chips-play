# What each file uses.
#
# A function takes rdi, rsi, rdx, rcx and gives rax, and it keeps rbx, rbp and r12 to r15, as on each
# Linux. A function that says "keeps all" keeps the others too. When the answer is a yes or a no, the
# flags have it as well, so `jz` after the call is "when no".

.intel_syntax noprefix

.set MIB, 1048576

.macro fn name
    .text
    .p2align 4
    .globl \name
\name:
.endm

# Puts a text in the data, its address in rdx and its length in rcx.
.macro text_of text
    .section .rodata
.Ltext\@:
    .ascii "\text"
.Lend\@:
    .text
    mov     edx, offset .Ltext\@
    mov     ecx, offset .Lend\@
    sub     ecx, edx
.endm

# Writes a text. Keeps all.
.macro say text
    push    rdx
    push    rcx
    text_of "\text"
    call    out_text
    pop     rcx
    pop     rdx
.endm

# Is the text at rdi, with the length rsi, this one? Does it start with this one?
.macro is text
    text_of "\text"
    call    same
.endm
.macro starts_with text
    text_of "\text"
    call    starts
.endm

# Stops: `<file>: <reason>` or `<file>:<line>: <reason>`, and exit code 3.
.macro refuse reason
    call    out_file_name
    say     "\reason\n"
    mov     edi, 3
    jmp     quit
.endm

.macro save regs:vararg
    .irp r, \regs
    push    \r
    .endr
.endm
# In the opposite order of `save`.
.macro restore regs:vararg
    .irp r, \regs
    pop     \r
    .endr
.endm
