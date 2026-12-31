# The command line, and one function for each command.
.include "macros.inc"

.set COMMAND_SIZE, 48           # name, its length, the words, their length, how many, and the code

.section .rodata
.macro command name, words, count, code
    .section .rodata.texts
1:  .ascii  "\name"
2:  .ascii  "\words"
3:
    .section .rodata
    .quad   1b, 2b - 1b, 2b, 3b - 2b, \count, \code
.endm
.p2align 3
commands:                       # hash-list takes one file or more, so it counts them itself
    command "hash", "<file>", 1, do_hash
    command "hash-list", "<file>...", 0, do_hash_list
    command "verify", "<file> <signature> <signers> <purpose>", 4, do_verify
    command "read", "<file>", 1, do_read
    command "evidence", "<requirement> <build> <verdict> <tool> <tool-version>", 5, do_evidence
    command "receipt", "<requirement> <build> <evidence>", 3, do_receipt
    command "verify-receipt", "<receipt> <signature> <signers>", 3, do_verify_receipt
    command "check", "<requirement> <build> <receipt> <signature> <signers>", 5, do_check
commands_end:

.bss
.p2align 3
build_hex:  .skip 64

# In each command, r15 is the place of its words, so [r15] is the first one, and r14 is how many.
.globl _start
.text
_start:
    mov     r14, [rsp]
    lea     r15, [rsp + 8]
    call    ignore_broken_pipes
    dec     r14                         # the first word is the program
    jle     .Lno_command
    add     r15, 8
    mov     rdi, [r15]
    call    length
    mov     rsi, rax
    is      "--help"
    jnz     .Lhelp
    is      "--version"
    jnz     .Lversion
    mov     ebx, offset commands
1:  mov     rdx, [rbx]
    mov     rcx, [rbx + 8]
    call    same
    jnz     2f
    add     rbx, COMMAND_SIZE
    cmp     rbx, offset commands_end
    jb      1b
    say     "chips: this build has no command '"
    call    out_name
    say     "'. See 'chips --help'.\n"
    jmp     .Lwrong
2:  add     r15, 8
    dec     r14
    cmp     r14, 1
    jne     3f
    mov     rdi, [r15]
    call    length
    mov     rsi, rax
    is      "--help"
    jz      3f
    call    use_stdout
    call    out_usage
    jmp     .Lyes
3:  mov     rax, [rbx + 32]
    test    rax, rax
    jz      4f
    cmp     rax, r14
    jne     .Lwrong_words
4:  jmp     [rbx + 40]

.Lno_command:
    say     "chips: no command. See 'chips --help'.\n"
.Lwrong:
    mov     edi, 2
    jmp     quit
.Lwrong_words:
    call    out_usage
    jmp     .Lwrong
.Lversion:
    call    use_stdout
    say     "chips 0.0.0\n"
    jmp     .Lyes
.Lhelp:
    call    use_stdout
    say     "Usage: chips <command> [arguments]\n\nCommands of this build:\n"
    mov     ebx, offset commands
1:  say     "  "
    call    out_command
    add     rbx, COMMAND_SIZE
    cmp     rbx, offset commands_end
    jb      1b
.Lyes:
    xor     edi, edi
    jmp     quit
.Lno:
    mov     edi, 1
    jmp     quit

out_usage:                              # rbx = the command
    say     "Usage: "
out_command:
    say     "chips "
    mov     rdx, [rbx]
    mov     rcx, [rbx + 8]
    call    out_text
    say     " "
    mov     rdx, [rbx + 16]
    mov     rcx, [rbx + 24]
    call    out_text
    say     "\n"
    ret

# Hashes the build at rdi to build_hex.
hash_build:
    xor     esi, esi
    call    hash_file
    mov     edi, offset build_hex
    jmp     hex_digest

out_build:
    mov     edx, offset build_hex
    mov     ecx, 64
    jmp     out_text

do_hash:
    mov     rdi, [r15]
    call    hash_build
    call    use_stdout
    call    out_build
    say     "\n"
    jmp     .Lyes

do_hash_list:
    test    r14, r14
    jz      .Lwrong_words
    # Check each name before chips opens a file.
    xor     r12d, r12d
1:  mov     rdi, [r15 + r12 * 8]
    mov     r13, rdi
    call    length
    test    rax, rax
    jz      .Lunclear
    mov     rsi, rax
    call    is_utf8
    jz      .Lnot_utf8_name
2:  movzx   eax, byte ptr [r13]
    inc     r13
    cmp     al, '\n'
    je      .Lunclear
    cmp     al, '\r'
    je      .Lunclear
    cmp     al, '\\'
    je      .Lunclear
    test    al, al
    jnz     2b
    # Move it down to its place in the order of the bytes.
    mov     rdx, r12
3:  test    rdx, rdx
    jz      6f
    mov     rdi, [r15 + rdx * 8]
    mov     rsi, [r15 + rdx * 8 - 8]
    xor     ecx, ecx
4:  movzx   eax, byte ptr [rdi + rcx]
    cmp     al, [rsi + rcx]
    jne     5f
    inc     rcx
    test    al, al
    jnz     4b
    say     "chips: a name is there two times\n"
    jmp     .Lwrong_words
5:  ja      6f
    mov     [r15 + rdx * 8 - 8], rdi
    mov     [r15 + rdx * 8], rsi
    dec     rdx
    jmp     3b
6:  inc     r12
    cmp     r12, r14
    jb      1b
    # The hash of the list waits while chips hashes a file.
    xor     edi, edi
    call    hash_start
    xor     r12d, r12d
7:  call    swap_hashes
    mov     rdi, [r15 + r12 * 8]
    call    hash_build
    call    swap_hashes
    mov     edi, offset build_hex
    mov     esi, 64
    call    hash_bytes
    text_of "  "
    mov     edi, edx
    mov     esi, ecx
    call    hash_bytes
    mov     rdi, [r15 + r12 * 8]
    call    length
    mov     rsi, rax
    call    hash_bytes
    text_of "\n"
    mov     edi, edx
    mov     esi, ecx
    call    hash_bytes
    inc     r12
    cmp     r12, r14
    jb      7b
    call    hash_end
    mov     edi, offset build_hex
    call    hex_digest
    call    use_stdout
    call    out_build
    say     "\n"
    jmp     .Lyes
.Lunclear:
    say     "chips: a name is empty, or has a line end or a '\\' in it\n"
    jmp     .Lwrong_words
.Lnot_utf8_name:
    say     "chips: a name is not UTF-8\n"
    jmp     .Lwrong_words

do_verify:
    mov     rdi, [r15 + 24]
    call    length
    test    rax, rax
    jz      .Lwrong_words
    mov     rdi, [r15 + 8]
    call    read_signature
    mov     rdi, [r15 + 16]
    call    read_signers
    mov     rdi, [r15]
    mov     esi, [v_sig_hash]
    call    hash_file
    mov     rdi, [r15 + 24]
    call    length
    mov     rsi, rax
    call    who_signed
    test    rax, rax
    jz      .Lnot_signed
    call    use_stdout
    call    out_signer
    jmp     .Lyes
.Lnot_signed:
    say     "chips: "
    call    out_no
    jmp     .Lno

out_signer:                             # rax and rdx, from who_signed
    mov     rcx, rdx
    mov     rdx, rax
    call    out_text
    say     "\n"
    ret

out_title:
    mov     rdx, [v_title]
    mov     rcx, [v_title_size]
    jmp     out_text
out_id:
    mov     rdx, [v_id]
    mov     rcx, [v_id_size]
    jmp     out_text

do_read:
    mov     rdi, [r15]
    call    read_requirement
    call    use_stdout
    call    out_id
    say     "  "
    call    out_title
    say     "\n"
    jmp     .Lyes

do_evidence:
    mov     rdi, [r15 + 16]
    call    length
    mov     rsi, rax
    is      "pass"
    jnz     1f
    is      "fail"
    jnz     1f
    say     "verdict: it is not 'pass' or 'fail'\n"
    jmp     .Lwrong
1:  mov     rdi, [r15 + 24]
    call    word_fault
    jz      2f
    say     "tool: "
    call    out_fault
    jmp     .Lwrong
2:  mov     rdi, [r15 + 32]
    call    word_fault
    jz      3f
    say     "tool-version: "
    call    out_fault
    jmp     .Lwrong
3:  mov     rdi, [r15]
    call    read_requirement
    mov     rdi, [r15 + 8]
    call    hash_build
    call    use_stdout
    say     "requirement: "
    call    out_id
    say     "\nrequirement-sha256: "
    mov     edx, offset v_req_hex
    mov     ecx, 64
    call    out_text
    say     "\nbuild-sha256: "
    call    out_build
    say     "\nverdict: "
    mov     rdi, [r15 + 16]
    call    out_name
    say     "\ntool: "
    mov     rdi, [r15 + 24]
    call    out_name
    say     "\ntool-version: "
    mov     rdi, [r15 + 32]
    call    out_name
    say     "\n"
    jmp     .Lyes

# word_fault(rdi = a word of the command line): plain_fault for it. A word that is not UTF-8 has no
# clear characters, so that is fault 4.
word_fault:
    call    length
    save    rdi, rax
    mov     rsi, rax
    call    is_utf8
    restore rsi, rdi
    jnz     plain_fault
    mov     eax, 4
    test    eax, eax
    ret

# Says each point where the evidence or the receipt does not agree with the files. ebx counts them.
disagreements:
    xor     ebx, ebx
    mov     rdi, [v_values]
    mov     rsi, [v_value_sizes]
    mov     rdx, [v_id]
    mov     rcx, [v_id_size]
    call    same
    jz      1f
    mov     rdi, [v_values + 8]
    mov     esi, 64
    mov     edx, offset v_req_hex
    mov     ecx, 64
    call    same
    jnz     2f
1:  say     "requirement: this is another requirement\n"
    inc     ebx
2:  mov     rdi, [v_values + 16]
    mov     esi, 64
    mov     edx, offset build_hex
    mov     ecx, 64
    call    same
    jnz     3f
    say     "build: this is another build\n"
    inc     ebx
3:  ret

out_document:
    mov     edx, offset v_doc
    mov     rcx, [v_doc_size]
    jmp     out_text

do_receipt:
    mov     rdi, [r15]
    call    read_requirement
    mov     rdi, [r15 + 16]
    call    read_evidence
    mov     rdi, [r15 + 8]
    call    hash_build
    call    disagreements
    cmp     qword ptr [v_failed], 0
    je      1f
    say     "verdict: the evidence says 'fail'\n"
    inc     ebx
1:  test    ebx, ebx
    jnz     .Lno
    call    use_stdout
    say     "receipt: 1\n"
    call    out_document
    jmp     .Lyes

# Who signed the receipt in v_doc, as a receipt? As who_signed.
who_signed_receipt:
    mov     edi, [v_sig_hash]
    call    hash_start
    mov     edi, offset v_doc
    mov     rsi, [v_doc_size]
    call    hash_bytes
    call    hash_end
    text_of "chips-receipt"
    mov     edi, edx
    mov     esi, ecx
    jmp     who_signed

do_verify_receipt:
    mov     rdi, [r15]
    call    read_receipt
    mov     rdi, [r15 + 8]
    call    read_signature
    mov     rdi, [r15 + 16]
    call    read_signers
    call    who_signed_receipt
    test    rax, rax
    jz      .Lnot_signed
out_signed_receipt:
    call    use_stdout
    say     "signer: "
    call    out_signer
    call    out_document
    jmp     .Lyes

do_check:
    mov     rdi, [r15]
    call    read_requirement
    mov     rdi, [r15 + 16]
    call    read_receipt
    mov     rdi, [r15 + 24]
    call    read_signature
    mov     rdi, [r15 + 32]
    call    read_signers
    mov     rdi, [r15 + 8]
    call    hash_build
    # All five files are read, so from here on the answer is yes or no.
    call    disagreements
    call    who_signed_receipt
    test    rax, rax
    jnz     1f
    say     "signature: "
    call    out_no
    jmp     .Lno
1:  test    ebx, ebx
    jnz     .Lno
    jmp     out_signed_receipt

.section .note.GNU-stack, "", @progbits
