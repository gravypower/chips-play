# Texts, and the readers of a requirement, of evidence and of a receipt.
.include "macros.inc"

.bss
.p2align 6
.globl v_at, v_end, v_id, v_id_size, v_title, v_title_size, v_req_hex, v_req_size
.globl v_values, v_value_sizes, v_failed, v_doc, v_doc_size
v_at:           .skip 8         # the line reader is here
v_end:          .skip 8
v_id:           .skip 8
v_id_size:      .skip 8
v_title:        .skip 8
v_title_size:   .skip 8
v_req_size:     .skip 8
v_req_hex:      .skip 64
v_values:       .skip 48        # where the six values of evidence start
v_value_sizes:  .skip 48
v_failed:       .skip 8         # the verdict is `fail`
v_doc_size:     .skip 8
v_doc:          .skip MIB + 64  # evidence or a receipt
requirement:    .skip MIB + 64

.section .rodata
value_names:
    .quad name1, 11, name2, 18, name3, 12, name4, 7, name5, 4, name6, 12
name1:  .ascii "requirement"
name2:  .ascii "requirement-sha256"
name3:  .ascii "build-sha256"
name4:  .ascii "verdict"
name5:  .ascii "tool"
name6:  .ascii "tool-version"
yaml_starts:                    # and a 0 at the end
    .asciz "-?:,[]{}#&*!|>'\"%@`"

# same(rdi = text, rsi = length, rdx = other, rcx = length): are they the same bytes? Keeps all others.
fn same
    cmp     rsi, rcx
    je      starts
    xor     eax, eax
    ret

# starts(rdi = text, rsi = length, rdx = other, rcx = length): does it start with the other one?
fn starts
    save    rcx, rsi, rdi
    xor     eax, eax
    cmp     rsi, rcx
    jb      1f
    mov     rsi, rdx
    cmp     rcx, rcx                    # so that a length of 0 is the same
    repe cmpsb
    sete    al
1:  restore rdi, rsi, rcx
    test    eax, eax
    ret

# is_utf8(rdi = text, rsi = length)
fn is_utf8
    add     rsi, rdi
.Lnext_char:
    cmp     rdi, rsi
    jae     .Lutf8
    movzx   eax, byte ptr [rdi]
    inc     rdi
    test    al, al
    jns     .Lnext_char
    # edx is how many bytes must follow. The first of them is from r8b to r9b.
    mov     r8d, 0x80
    mov     r9d, 0xbf
    mov     edx, 1
    cmp     al, 0xc2
    jb      .Lnot_utf8
    cmp     al, 0xe0
    jb      .Lfollow
    mov     edx, 2
    mov     ecx, 0xa0
    cmp     al, 0xe0
    cmove   r8d, ecx
    mov     ecx, 0x9f
    cmp     al, 0xed
    cmove   r9d, ecx
    cmp     al, 0xf0
    jb      .Lfollow
    mov     edx, 3
    mov     ecx, 0x90
    cmp     al, 0xf0
    cmove   r8d, ecx
    mov     ecx, 0x8f
    cmp     al, 0xf4
    cmove   r9d, ecx
    ja      .Lnot_utf8
.Lfollow:
    cmp     rdi, rsi
    jae     .Lnot_utf8
    movzx   eax, byte ptr [rdi]
    inc     rdi
    cmp     al, r8b
    jb      .Lnot_utf8
    cmp     al, r9b
    ja      .Lnot_utf8
    mov     r8d, 0x80
    mov     r9d, 0xbf
    dec     edx
    jnz     .Lfollow
    jmp     .Lnext_char
.Lutf8:
    mov     eax, 1
    test    eax, eax
    ret
.Lnot_utf8:
    xor     eax, eax
    ret

# next_line gives the next line in rdi and rsi, without its line end. A no means that there is none.
fn next_line
    mov     rdi, [v_at]
    mov     rdx, [v_end]
    xor     esi, esi
    xor     eax, eax
    cmp     rdi, rdx
    jae     4f
    inc     qword ptr [v_line]
    mov     rax, rdi
1:  cmp     rax, rdx
    je      3f
    cmp     byte ptr [rax], '\n'
    je      2f
    inc     rax
    jmp     1b
2:  lea     rcx, [rax + 1]
    mov     [v_at], rcx
    mov     rsi, rax
    sub     rsi, rdi
    jz      5f
    # A return is a part of the line end only when the new line follows it.
    cmp     byte ptr [rax - 1], '\r'
    jne     5f
    dec     rsi
    jmp     5f
3:  mov     [v_at], rdx
    mov     rsi, rax
    sub     rsi, rdi
5:  mov     eax, 1
4:  test    eax, eax
    ret

# is_id(rdi = text, rsi = length): RQ- and words of a-z and 0-9 with one - between them. Keeps rdi, rsi.
is_id:
    starts_with "RQ-"
    jz      3f
    lea     rcx, [rdi + 3]
    lea     rdx, [rdi + rsi]
    mov     r8d, 1                      # the last character was a -
1:  cmp     rcx, rdx
    je      2f
    movzx   eax, byte ptr [rcx]
    inc     rcx
    cmp     al, '-'
    jne     4f
    test    r8d, r8d
    jnz     5f
    mov     r8d, 1
    jmp     1b
4:  xor     r8d, r8d
    lea     r9d, [rax - '0']
    cmp     r9d, 10
    jb      1b
    lea     r9d, [rax - 'a']
    cmp     r9d, 26
    jb      1b
5:  xor     eax, eax
3:  ret
2:  mov     eax, r8d
    xor     eax, 1
    ret

# is_fingerprint(rdi = text, rsi = length). Keeps rdi, rsi.
is_fingerprint:
    xor     eax, eax
    cmp     rsi, 64
    jne     3f
    xor     ecx, ecx
1:  movzx   edx, byte ptr [rdi + rcx]
    lea     r8d, [rdx - '0']
    cmp     r8d, 10
    jb      2f
    lea     r8d, [rdx - 'a']
    cmp     r8d, 6
    jae     3f
2:  inc     ecx
    cmp     ecx, 64
    jb      1b
    mov     eax, 1
3:  test    eax, eax
    ret

# plain_fault(rdi = text, rsi = length): why it cannot be a title, a tool or a version, as a number for
# out_fault. 0 when it can. It must be UTF-8. Keeps rdi, rsi.
fn plain_fault
    mov     eax, 1
    test    rsi, rsi
    jz      .Lfault
    mov     eax, 2
    movzx   ecx, byte ptr [rdi]
    movzx   edx, byte ptr [rdi + rsi - 1]
    cmp     cl, ' '
    je      .Lfault
    cmp     dl, ' '
    je      .Lfault
    cmp     dl, ':'
    je      .Lfault
    mov     eax, 3
    mov     r8d, offset yaml_starts
1:  movzx   edx, byte ptr [r8]
    test    dl, dl
    jz      2f
    cmp     cl, dl
    je      .Lfault
    inc     r8
    jmp     1b
2:  mov     r8, rdi
    lea     r9, [rdi + rsi]
    xor     edx, edx                    # the character before
.Lplain:
    movzx   ecx, byte ptr [r8]
    mov     eax, 4
    cmp     cl, ' '
    jb      .Lfault
    cmp     cl, 0x7f
    je      .Lfault
    # The text is UTF-8, so the other bytes of a character are there.
    cmp     cl, 0xc2                    # C1: U+0080 to U+009F
    jne     3f
    cmp     byte ptr [r8 + 1], 0xa0
    jb      .Lfault
3:  cmp     cl, 0xe2                    # U+2028 and U+2029
    jne     4f
    cmp     byte ptr [r8 + 1], 0x80
    jne     4f
    movzx   r10d, byte ptr [r8 + 2]
    and     r10d, 0xfe
    cmp     r10d, 0xa8
    je      .Lfault
4:  cmp     cl, 0xef
    jne     5f
    movzx   r10d, byte ptr [r8 + 2]
    cmp     byte ptr [r8 + 1], 0xbb     # U+FEFF
    jne     6f
    cmp     r10d, 0xbf
    je      .Lfault
6:  cmp     byte ptr [r8 + 1], 0xbf     # U+FFFE and U+FFFF
    jne     5f
    cmp     r10d, 0xbe
    jae     .Lfault
5:  mov     eax, 5
    cmp     edx, ':'
    jne     7f
    cmp     cl, ' '
    je      .Lfault
7:  cmp     edx, ' '
    jne     8f
    cmp     cl, '#'
    je      .Lfault
8:  mov     edx, ecx
    inc     r8
    cmp     r8, r9
    jb      .Lplain
    xor     eax, eax
.Lfault:
    test    eax, eax
    ret

# out_fault(eax = the number)
fn out_fault
    cmp     eax, 1
    jne     1f
    say     "it is empty\n"
    ret
1:  cmp     eax, 2
    jne     1f
    say     "it starts with a space, or ends with a space or a ':'\n"
    ret
1:  cmp     eax, 3
    jne     1f
    say     "it starts with a character that has a meaning in YAML\n"
    ret
1:  cmp     eax, 4
    jne     1f
    say     "it has a control character or a line end in it\n"
    ret
1:  say     "it has a ':' before a space or a '#' after one\n"
    ret

# read_requirement(rdi = name): the id, the title and the fingerprint, all from the same bytes.
fn read_requirement
    mov     esi, offset requirement
    mov     edx, MIB
    call    load
    mov     [v_req_size], rax
    call    next_line
    jz      .Lno_first
    is      "---"
    jz      .Lno_first
.Lheader:
    call    next_line
    jz      .Lno_last
    is      "---"
    jnz     .Lheader_end
    starts_with "id: "
    jz      .Lis_title
    cmp     qword ptr [v_id_size], 0
    jne     .Ltwo_ids
    add     rdi, 4
    sub     rsi, 4
    mov     [v_id], rdi
    mov     [v_id_size], rsi
    call    is_id
    test    eax, eax
    jnz     .Lheader
    refuse  "the id is not 'RQ-' and words of a-z and 0-9 with one '-' between them"
.Lis_title:
    starts_with "title: "
    jz      .Lno_header
    cmp     qword ptr [v_title_size], 0
    jne     .Ltwo_titles
    add     rdi, 7
    sub     rsi, 7
    mov     [v_title], rdi
    mov     [v_title_size], rsi
    call    plain_fault
    jz      .Lheader
    call    out_file_name
    say     "the title is wrong: "
    call    out_fault
    mov     edi, 3
    jmp     quit
.Lno_first:
    mov     qword ptr [v_line], 1       # also when the file is empty
    refuse  "the first line is not '---'"
.Lno_last:
    mov     qword ptr [v_line], 0
    refuse  "the header has no last line '---'"
.Ltwo_ids:
    refuse  "this is a second id"
.Ltwo_titles:
    refuse  "this is a second title"
.Lno_header:
    refuse  "this is not 'id: <id>', 'title: <title>' or '---'"

.Lheader_end:
    mov     qword ptr [v_line], 0
    cmp     qword ptr [v_id_size], 0
    je      .Lno_id
    cmp     qword ptr [v_title_size], 0
    je      .Lno_title
    mov     rdi, [v_at]
1:  cmp     rdi, [v_end]
    jae     .Lno_text
    movzx   eax, byte ptr [rdi]
    inc     rdi
    cmp     al, ' '
    je      1b
    cmp     al, '\t'
    je      1b
    cmp     al, '\r'
    je      1b
    cmp     al, '\n'
    je      1b
    xor     edi, edi
    call    hash_start
    mov     edi, offset requirement
    mov     rsi, [v_req_size]
    call    hash_bytes
    call    hash_end
    mov     edi, offset v_req_hex
    jmp     hex_digest
.Lno_id:
    refuse  "the header has no id"
.Lno_title:
    refuse  "the header has no title"
.Lno_text:
    refuse  "there is no text after the header"

# read_evidence(rdi = name)
fn read_evidence
    mov     esi, offset v_doc
    mov     edx, MIB
    call    load
    mov     [v_doc_size], rax
    xor     edi, edi
    jmp     read_values

# read_receipt(rdi = name): the line `receipt: 1`, and then evidence with the verdict `pass`.
fn read_receipt
    mov     esi, offset v_doc
    mov     edx, MIB + 11
    call    load
    mov     [v_doc_size], rax
    mov     qword ptr [v_line], 1
    mov     edi, offset v_doc
    mov     rsi, rax
    starts_with "receipt: 1\n"
    jz      1f
    add     qword ptr [v_at], 11
    mov     edi, 1
    jmp     read_values
1:  refuse  "this is not the line 'receipt: 1'"

# read_values(edi = 1 in a receipt): the six lines, and nothing after them.
read_values:
    save    rbx, rbp, r12, r13, r14
    mov     ebp, edi
    xor     ebx, ebx                    # the number of the value, from 0
.Lvalue:
    inc     qword ptr [v_line]
    # The name, a colon and a space.
    mov     eax, ebx
    shl     eax, 4
    mov     rdx, [value_names + rax]
    mov     rcx, [value_names + rax + 8]
    mov     r12, [v_at]
    mov     r13, [v_end]
    mov     rdi, r12
    mov     rsi, r13
    sub     rsi, rdi
    call    starts
    jz      .Lbad_value
    add     rdi, rcx
    sub     rsi, rcx
    starts_with ": "
    jz      .Lbad_value
    add     rdi, 2
    # The value, to the end of the line.
    mov     rax, rdi
1:  cmp     rax, r13
    je      .Lbad_value
    cmp     byte ptr [rax], '\n'
    je      2f
    inc     rax
    jmp     1b
2:  mov     rsi, rax
    sub     rsi, rdi
    inc     rax
    mov     [v_at], rax
    mov     [v_values + rbx * 8], rdi
    mov     [v_value_sizes + rbx * 8], rsi

    cmp     ebx, 3
    je      .Lverdict
    ja      .Lplain_value
    test    ebx, ebx
    jnz     3f
    call    is_id
    jmp     4f
3:  call    is_fingerprint
4:  test    eax, eax
    jz      .Lbad_value
    jmp     .Lgood_value
.Lverdict:
    is      "pass"
    jnz     .Lgood_value
    is      "fail"
    jz      .Lbad_value
    mov     qword ptr [v_failed], 1
    test    ebp, ebp                    # a receipt has only `pass`
    jnz     .Lbad_value
    jmp     .Lgood_value
.Lplain_value:
    call    plain_fault
    jnz     .Lbad_value
.Lgood_value:
    inc     ebx
    cmp     ebx, 6
    jb      .Lvalue
    mov     rax, [v_at]
    cmp     rax, [v_end]
    jne     1f
    restore r14, r13, r12, rbp, rbx
    ret
1:  inc     qword ptr [v_line]
    refuse  "there is text after the last line"
.Lbad_value:
    call    out_file_name
    say     "this is not a good line '"
    shl     ebx, 4
    mov     rdx, [value_names + rbx]
    mov     rcx, [value_names + rbx + 8]
    call    out_text
    say     ": <value>'\n"
    mov     edi, 3
    jmp     quit

.section .note.GNU-stack, "", @progbits
