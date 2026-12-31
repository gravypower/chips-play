# The signature file of OpenSSH, the list of signers, and the one answer about a signature.
.include "macros.inc"

.set SIGNER, 48                 # one signer: the name, its length and the 32 bytes of the key
.set SIGNER_KEY, 16

.bss
.p2align 6
.globl v_sig_hash
text_at:        .skip 8         # the last text of the SSH format, and where its container ends
text_size:      .skip 8
text_end:       .skip 8
key_at:         .skip 8
sig_at:         .skip 8
purpose_at:     .skip 8
purpose_size:   .skip 8
v_sig_hash:     .skip 8         # 1 for SHA-512, 0 for SHA-256
signer_count:   .skip 8
signed_digest:  .skip 64
length_bytes:   .skip 8
sig_file:       .skip MIB + 64
sig_bytes:      .skip MIB + 64
signers_file:   .skip MIB + 64
key_bytes:      .skip MIB + 64
signers:        .skip MIB       # a line with a key has more than 80 bytes, so this is enough

.text
# from_base64(rdi = text, rsi = length, rdx = to) gives the number of bytes, or 0 when it is wrong. It
# needs its `=`, has no other character, and its unused bits are 0.
from_base64:
    push    rbx
    mov     rbx, rdx
    test    rsi, rsi
    jz      .Lbad64
    test    esi, 3
    jnz     .Lbad64
    add     rsi, rdi
    cmp     byte ptr [rsi - 1], '='
    jne     1f
    dec     rsi
    cmp     byte ptr [rsi - 1], '='
    jne     1f
    dec     rsi
1:  xor     r8d, r8d                    # bits that are not in a byte yet
    xor     ecx, ecx                    # how many
.Lchar64:
    cmp     rdi, rsi
    jae     .Lend64
    movzx   eax, byte ptr [rdi]
    inc     rdi
    lea     r9d, [rax - 'A']
    cmp     r9d, 26
    jb      2f
    lea     r9d, [rax - 'a' + 26]
    lea     r10d, [rax - 'a']
    cmp     r10d, 26
    jb      2f
    lea     r9d, [rax - '0' + 52]
    lea     r10d, [rax - '0']
    cmp     r10d, 10
    jb      2f
    mov     r9d, 62
    cmp     al, '+'
    je      2f
    mov     r9d, 63
    cmp     al, '/'
    jne     .Lbad64
2:  shl     r8d, 6
    or      r8d, r9d
    add     ecx, 6
    cmp     ecx, 8
    jb      .Lchar64
    sub     ecx, 8
    mov     eax, r8d
    shr     eax, cl
    mov     [rdx], al
    inc     rdx
    shl     eax, cl                     # keep only the bits that are left
    xor     r8d, eax
    jmp     .Lchar64
.Lend64:
    test    r8d, r8d
    jnz     .Lbad64
    mov     rax, rdx
    sub     rax, rbx
    pop     rbx
    ret
.Lbad64:
    xor     eax, eax
    pop     rbx
    ret

wrong_signature:
    refuse  "this is not one clear signature or key of the type ssh-ed25519"

# Takes the next text of the SSH format: its length in four bytes, the largest first, and its bytes.
# It gives the text in rdi and rsi.
take_text:
    mov     rdi, [text_at]
    add     rdi, [text_size]
    mov     rdx, [text_end]
    sub     rdx, rdi
    sub     rdx, 4
    jb      wrong_signature
    mov     esi, [rdi]
    bswap   esi
    add     rdi, 4
    cmp     rsi, rdx
    ja      wrong_signature
    mov     [text_at], rdi
    mov     [text_size], rsi
    ret

# take_pair(edx = n): two texts, `ssh-ed25519` and n bytes, that fill all of the last text. It gives the
# n bytes in rdi. After it, the last text is the full one again.
take_pair:
    save    rbx, r12, r13, r14
    mov     ebx, edx
    mov     r12, [text_at]
    mov     r13, [text_size]
    mov     r14, [text_end]
    lea     rax, [r12 + r13]
    mov     [text_end], rax
    mov     qword ptr [text_size], 0
    call    take_text
    is      "ssh-ed25519"
    jz      wrong_signature
    call    take_text
    cmp     rsi, rbx
    jne     wrong_signature
    add     rsi, rdi
    cmp     rsi, [text_end]
    jne     wrong_signature
    mov     [text_at], r12
    mov     [text_size], r13
    mov     [text_end], r14
    restore r14, r13, r12, rbx
    ret

# read_signature(rdi = name)
fn read_signature
    push    rbx
    mov     esi, offset sig_file
    mov     edx, MIB
    call    load
    call    next_line
    jz      .Lno_signature
    is      "-----BEGIN SSH SIGNATURE-----"
    jz      .Lno_signature
    mov     ebx, offset sig_file        # the base64 moves to here, with no line ends
1:  call    next_line
    jz      .Lno_signature
    test    rsi, rsi
    jz      .Lno_signature
    is      "-----END SSH SIGNATURE-----"
    jnz     2f
    mov     rcx, rsi
    mov     rsi, rdi
    mov     rdi, rbx
    rep movsb
    mov     rbx, rdi
    jmp     1b
2:  mov     qword ptr [v_line], 0
    mov     rax, [v_at]
    cmp     rax, [v_end]
    jne     wrong_signature
    mov     edi, offset sig_file
    mov     rsi, rbx
    sub     rsi, rdi
    mov     edx, offset sig_bytes
    call    from_base64
    mov     edi, offset sig_bytes
    mov     rsi, rax
    starts_with "SSHSIG\000\000\000\001"
    jz      wrong_signature
    add     rsi, rdi
    mov     [text_end], rsi
    add     rdi, 10
    mov     [text_at], rdi
    mov     qword ptr [text_size], 0

    call    take_text                   # the key
    mov     edx, 32
    call    take_pair
    mov     [key_at], rdi
    call    take_text                   # the purpose
    mov     [purpose_at], rdi
    mov     [purpose_size], rsi
    call    take_text                   # the reserved part
    test    rsi, rsi
    jnz     wrong_signature
    call    take_text                   # the name of the hash
    mov     qword ptr [v_sig_hash], 1
    is      "sha512"
    jnz     3f
    mov     qword ptr [v_sig_hash], 0
    is      "sha256"
    jz      wrong_signature
3:  call    take_text                   # the signature
    add     rsi, rdi
    cmp     rsi, [text_end]
    jne     wrong_signature
    mov     edx, 64
    call    take_pair
    mov     [sig_at], rdi
    pop     rbx
    ret
.Lno_signature:
    mov     qword ptr [v_line], 0
    jmp     wrong_signature

# next_word(rdi = text, rsi = its end) gives the next word in rdi and rdx, up to a space or a tab.
next_word:
1:  cmp     rdi, rsi
    jae     2f
    call    is_blank
    jne     2f
    inc     rdi
    jmp     1b
2:  mov     rdx, rdi
3:  cmp     rdi, rsi
    jae     4f
    call    is_blank
    je      4f
    inc     rdi
    jmp     3b
4:  xchg    rdi, rdx
    sub     rdx, rdi
    ret
is_blank:
    cmp     byte ptr [rdi], ' '
    je      1f
    cmp     byte ptr [rdi], '\t'
1:  ret

# read_signers(rdi = name)
fn read_signers
    save    rbx, rbp, r12, r13
    mov     esi, offset signers_file
    mov     edx, MIB
    call    load
    mov     ebx, offset signers
.Lsigner:
    call    next_line
    jz      .Lsigners_done
    lea     r12, [rdi + rsi]            # the end of the line
    mov     rsi, r12
    call    next_word
    test    rdx, rdx
    jz      .Lsigner
    cmp     byte ptr [rdi], '#'
    je      .Lsigner
    mov     [rbx], rdi
    mov     [rbx + 8], rdx
    # The name.
    add     rdx, rdi
1:  movzx   eax, byte ptr [rdi]
    lea     ecx, [rax - '0']
    cmp     ecx, 10
    jb      2f
    lea     ecx, [rax - '@']            # @ comes before A
    cmp     ecx, 27
    jb      2f
    lea     ecx, [rax - 'a']
    cmp     ecx, 26
    jb      2f
    cmp     al, '.'
    je      2f
    cmp     al, '_'
    je      2f
    cmp     al, '-'
    je      2f
    cmp     al, '+'
    jne     .Lbad_name
2:  inc     rdi
    cmp     rdi, rdx
    jb      1b
    # The type of the key.
    mov     rsi, r12
    call    next_word
    lea     r13, [rdi + rdx]
    mov     rsi, rdx
    is      "ssh-ed25519"
    jz      .Lbad_type
    # The key.
    mov     rdi, r13
    mov     rsi, r12
    call    next_word
    mov     rsi, rdx
    mov     edx, offset key_bytes
    call    from_base64
    mov     qword ptr [text_at], offset key_bytes
    mov     [text_size], rax
    mov     edx, 32
    call    take_pair
    movdqu  xmm0, [rdi]
    movdqu  xmm1, [rdi + 16]
    movdqu  [rbx + SIGNER_KEY], xmm0
    movdqu  [rbx + SIGNER_KEY + 16], xmm1
    call    find_signer
    jnz     .Ltwo_times
    add     rbx, SIGNER
    inc     qword ptr [signer_count]
    jmp     .Lsigner
.Lsigners_done:
    restore r13, r12, rbp, rbx
    ret
.Lbad_name:
    refuse  "the name has a character that a name cannot have"
.Lbad_type:
    refuse  "the word after the name is not ssh-ed25519"
.Ltwo_times:
    refuse  "this key is there two times"

# find_signer(rdi = key) gives the signer with this key, or 0.
find_signer:
    mov     eax, offset signers
    mov     rcx, [signer_count]
    mov     rdx, [rdi]
1:  test    rcx, rcx
    jz      3f
    cmp     rdx, [rax + SIGNER_KEY]
    jne     2f
    mov     r8, [rdi + 8]
    cmp     r8, [rax + SIGNER_KEY + 8]
    jne     2f
    mov     r8, [rdi + 16]
    cmp     r8, [rax + SIGNER_KEY + 16]
    jne     2f
    mov     r8, [rdi + 24]
    cmp     r8, [rax + SIGNER_KEY + 24]
    je      4f
2:  add     rax, SIGNER
    dec     rcx
    jmp     1b
3:  xor     eax, eax
4:  test    rax, rax
    ret

# hash_text(rdi = bytes, rsi = length): a text of the SSH format.
hash_text:
    save    rdi, rsi
    mov     eax, esi
    bswap   eax
    mov     [length_bytes], eax
    mov     edi, offset length_bytes
    mov     esi, 4
    call    hash_bytes
    restore rsi, rdi
    jmp     hash_bytes

# who_signed(rdi = purpose, rsi = length): the one place that says yes to a signature. The hash of the
# file is in v_digest. It gives the name in rax and rdx. A 0 is a no, and then rdx is the reason, for
# out_no.
fn who_signed
    push    rbx
    mov     rdx, [purpose_at]
    mov     rcx, [purpose_size]
    call    same
    mov     edx, 1
    jz      .Lno
    mov     rdi, [key_at]
    call    find_signer
    mov     edx, 2
    jz      .Lno
    mov     rbx, rax
    mov     ecx, 8
    mov     esi, offset v_digest
    mov     edi, offset signed_digest
    rep movsq
    # SHA-512 of the first half of the signature, the key and the bytes that the person signed.
    mov     edi, 1
    call    hash_start
    mov     rdi, [sig_at]
    mov     esi, 32
    call    hash_bytes
    mov     rdi, [key_at]
    mov     esi, 32
    call    hash_bytes
    text_of "SSHSIG"
    mov     edi, edx
    mov     esi, ecx
    call    hash_bytes
    mov     rdi, [purpose_at]
    mov     rsi, [purpose_size]
    call    hash_text
    xor     esi, esi
    call    hash_text
    text_of "sha256"
    cmp     qword ptr [v_sig_hash], 0
    je      1f
    text_of "sha512"
1:  mov     edi, edx
    mov     esi, ecx
    call    hash_text
    mov     edi, offset signed_digest
    mov     esi, [v_sig_hash]
    inc     esi
    shl     esi, 5
    call    hash_text
    call    hash_end
    mov     rdi, [sig_at]
    mov     rsi, [key_at]
    call    ed25519_is_good
    mov     edx, 3
    jz      .Lno
    mov     rax, [rbx]
    mov     rdx, [rbx + 8]
    pop     rbx
    ret
.Lno:
    xor     eax, eax
    pop     rbx
    ret

# out_no(rdx = the reason)
fn out_no
    cmp     edx, 2
    je      1f
    ja      2f
    say     "the signature is for another purpose\n"
    ret
1:  say     "the key of the signature is not in the list of signers\n"
    ret
2:  say     "the signature is not good for these bytes\n"
    ret

.section .note.GNU-stack, "", @progbits
