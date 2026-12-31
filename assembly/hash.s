# SHA-256 and SHA-512 (FIPS 180-4). One hash runs at a time.
#
# The two are the same work with words of 32 or 64 bits, and other turns. The numbers of SHA-256 are the
# first halves of those of SHA-512, so there is one table.
.include "macros.inc"

.section .rodata
.p2align 6
constants:                      # the cube roots of the first 80 primes
    .quad   0x428a2f98d728ae22, 0x7137449123ef65cd, 0xb5c0fbcfec4d3b2f, 0xe9b5dba58189dbbc
    .quad   0x3956c25bf348b538, 0x59f111f1b605d019, 0x923f82a4af194f9b, 0xab1c5ed5da6d8118
    .quad   0xd807aa98a3030242, 0x12835b0145706fbe, 0x243185be4ee4b28c, 0x550c7dc3d5ffb4e2
    .quad   0x72be5d74f27b896f, 0x80deb1fe3b1696b1, 0x9bdc06a725c71235, 0xc19bf174cf692694
    .quad   0xe49b69c19ef14ad2, 0xefbe4786384f25e3, 0x0fc19dc68b8cd5b5, 0x240ca1cc77ac9c65
    .quad   0x2de92c6f592b0275, 0x4a7484aa6ea6e483, 0x5cb0a9dcbd41fbd4, 0x76f988da831153b5
    .quad   0x983e5152ee66dfab, 0xa831c66d2db43210, 0xb00327c898fb213f, 0xbf597fc7beef0ee4
    .quad   0xc6e00bf33da88fc2, 0xd5a79147930aa725, 0x06ca6351e003826f, 0x142929670a0e6e70
    .quad   0x27b70a8546d22ffc, 0x2e1b21385c26c926, 0x4d2c6dfc5ac42aed, 0x53380d139d95b3df
    .quad   0x650a73548baf63de, 0x766a0abb3c77b2a8, 0x81c2c92e47edaee6, 0x92722c851482353b
    .quad   0xa2bfe8a14cf10364, 0xa81a664bbc423001, 0xc24b8b70d0f89791, 0xc76c51a30654be30
    .quad   0xd192e819d6ef5218, 0xd69906245565a910, 0xf40e35855771202a, 0x106aa07032bbd1b8
    .quad   0x19a4c116b8d2d0c8, 0x1e376c085141ab53, 0x2748774cdf8eeb99, 0x34b0bcb5e19b48a8
    .quad   0x391c0cb3c5c95a63, 0x4ed8aa4ae3418acb, 0x5b9cca4f7763e373, 0x682e6ff3d6b2b8a3
    .quad   0x748f82ee5defb2fc, 0x78a5636f43172f60, 0x84c87814a1f0ab72, 0x8cc702081a6439ec
    .quad   0x90befffa23631e28, 0xa4506cebde82bde9, 0xbef9a3f7b2c67915, 0xc67178f2e372532b
    .quad   0xca273eceea26619c, 0xd186b8c721c0c207, 0xeada7dd6cde0eb1e, 0xf57d4f7fee6ed178
    .quad   0x06f067aa72176fba, 0x0a637dc5a2c898a6, 0x113f9804bef90dae, 0x1b710b35131c471b
    .quad   0x28db77f523047d84, 0x32caab7b40c72493, 0x3c9ebe0a15c9bebc, 0x431d67c49c100d4c
    .quad   0x4cc5d4becb3e42b6, 0x597f299cfc657e2a, 0x5fcb6fab3ad6faec, 0x6c44198c4a475817
start_state:                    # the square roots of the first 8 primes
    .quad   0x6a09e667f3bcc908, 0xbb67ae8584caa73b, 0x3c6ef372fe94f82b, 0xa54ff53a5f1d36f1
    .quad   0x510e527fade682d1, 0x9b05688c2b3e6c1f, 0x1f83d9abfb41bd6b, 0x5be0cd19137e2179

.bss
.p2align 6
.globl v_digest, v_hash, v_other_hash
v_digest:   .skip 64
v_hash:                         # all that a hash needs, so that a copy of it can wait
state:      .skip 64            # eight words. SHA-256 uses the low half of each.
block:      .skip 128
filled:     .skip 8             # the bytes in the block
total:      .skip 8             # the bytes of the message
block_size: .skip 8             # 64 or 128
.set HASH_SIZE, . - v_hash
v_other_hash: .skip HASH_SIZE

# One round. The caller names the registers in another order each time, so no word moves.
.macro round a, b, c, d, e, f, g, h, n, t, u, half, e1, e2, e3, a1, a2, a3
    mov     \t, \e
    mov     \u, \e
    ror     \t, \e1
    ror     \u, \e2
    xor     \t, \u
    ror     \u, \e3 - \e2
    xor     \t, \u
    add     \h, \t
    mov     \t, \f                      # e picks f or g
    xor     \t, \g
    and     \t, \e
    xor     \t, \g
    add     \h, \t
    add     \h, [constants + rbp * 8 + \n * 8 + \half]
    add     \h, [rsp + rbp * 8 + \n * 8]
    add     \d, \h
    mov     \t, \a
    mov     \u, \a
    ror     \t, \a1
    ror     \u, \a2
    xor     \t, \u
    ror     \u, \a3 - \a2
    xor     \t, \u
    add     \h, \t
    mov     \t, \a                      # what most of a, b and c say
    mov     \u, \a
    and     \t, \b
    or      \u, \b
    and     \u, \c
    or      \t, \u
    add     \h, \t
.endm

# The message as words, and then as many more as there are rounds, on the stack.
.macro words t, u, w, x, rounds, r1, r2, s1, r3, r4, s2
1:  mov     \t, [rsp + rcx * 8 - 15 * 8]
    mov     \u, \t
    mov     \w, \t
    ror     \t, \r1
    ror     \u, \r2
    shr     \w, \s1
    xor     \t, \u
    xor     \t, \w
    add     \t, [rsp + rcx * 8 - 16 * 8]
    add     \t, [rsp + rcx * 8 - 7 * 8]
    mov     \x, [rsp + rcx * 8 - 2 * 8]
    mov     \u, \x
    mov     \w, \x
    ror     \x, \r3
    ror     \u, \r4
    shr     \w, \s2
    xor     \x, \u
    xor     \x, \w
    add     \t, \x
    mov     [rsp + rcx * 8], \t
    inc     ecx
    cmp     ecx, \rounds
    jb      1b
.endm

.macro all_rounds a, b, c, d, e, f, g, h, t, u, rounds, half, turns:vararg
    mov     \a, [state]
    mov     \b, [state + 8]
    mov     \c, [state + 16]
    mov     \d, [state + 24]
    mov     \e, [state + 32]
    mov     \f, [state + 40]
    mov     \g, [state + 48]
    mov     \h, [state + 56]
    xor     ebp, ebp
2:  round   \a, \b, \c, \d, \e, \f, \g, \h, 0, \t, \u, \half, \turns
    round   \h, \a, \b, \c, \d, \e, \f, \g, 1, \t, \u, \half, \turns
    round   \g, \h, \a, \b, \c, \d, \e, \f, 2, \t, \u, \half, \turns
    round   \f, \g, \h, \a, \b, \c, \d, \e, 3, \t, \u, \half, \turns
    round   \e, \f, \g, \h, \a, \b, \c, \d, 4, \t, \u, \half, \turns
    round   \d, \e, \f, \g, \h, \a, \b, \c, 5, \t, \u, \half, \turns
    round   \c, \d, \e, \f, \g, \h, \a, \b, 6, \t, \u, \half, \turns
    round   \b, \c, \d, \e, \f, \g, \h, \a, 7, \t, \u, \half, \turns
    add     ebp, 8
    cmp     ebp, \rounds
    jb      2b
    add     [state], \a
    add     [state + 8], \b
    add     [state + 16], \c
    add     [state + 24], \d
    add     [state + 32], \e
    add     [state + 40], \f
    add     [state + 48], \g
    add     [state + 56], \h
.endm

.text
# hash_block(rdi = one block of the message). Keeps rdi, rsi.
hash_block:
    save    rbx, rbp, r12, r13, rdi, rsi
    sub     rsp, 80 * 8
    xor     ecx, ecx
    cmp     dword ptr [block_size], 128
    je      .Lwide
1:  mov     eax, [rdi + rcx * 4]
    bswap   eax
    mov     [rsp + rcx * 8], rax
    inc     ecx
    cmp     ecx, 16
    jb      1b
    words   eax, edx, ebx, r8d, 64, 7, 18, 3, 17, 19, 10
    all_rounds eax, ebx, ecx, edx, r8d, r9d, r10d, r11d, r12d, r13d, 64, 4, 6, 11, 25, 2, 13, 22
    jmp     .Lblock_done
.Lwide:
1:  mov     rax, [rdi + rcx * 8]
    bswap   rax
    mov     [rsp + rcx * 8], rax
    inc     ecx
    cmp     ecx, 16
    jb      1b
    words   rax, rdx, rbx, r8, 80, 1, 8, 7, 19, 61, 6
    all_rounds rax, rbx, rcx, rdx, r8, r9, r10, r11, r12, r13, 80, 0, 14, 18, 41, 28, 34, 39
.Lblock_done:
    add     rsp, 80 * 8
    restore rsi, rdi, r13, r12, rbp, rbx
    ret

# hash_start(edi = 1 for SHA-512, 0 for SHA-256)
fn hash_start
    mov     qword ptr [filled], 0
    mov     qword ptr [total], 0
    lea     eax, [rdi + 1]
    shl     eax, 6
    mov     [block_size], rax
    xor     ecx, ecx
1:  mov     rax, [start_state + rcx * 8]
    test    edi, edi
    jnz     2f
    shr     rax, 32
2:  mov     [state + rcx * 8], rax
    inc     ecx
    cmp     ecx, 8
    jb      1b
    ret

# hash_bytes(rdi = bytes, rsi = length)
fn hash_bytes
    add     [total], rsi
.Lbytes:
    test    rsi, rsi
    jz      .Lbytes_done
    mov     rcx, [block_size]
    mov     rdx, [filled]
    test    rdx, rdx
    jnz     1f
    cmp     rsi, rcx
    jb      1f
    call    hash_block                  # a full block, from where it is
    mov     rcx, [block_size]
    add     rdi, rcx
    sub     rsi, rcx
    jmp     .Lbytes
1:  sub     rcx, rdx                    # what still fits in the block
    cmp     rcx, rsi
    cmova   rcx, rsi
    add     [filled], rcx
    sub     rsi, rcx
    push    rsi
    mov     rsi, rdi
    lea     rdi, [block + rdx]
    rep movsb
    mov     rdi, rsi
    pop     rsi
    mov     rdx, [filled]
    cmp     rdx, [block_size]
    jb      .Lbytes
    push    rdi
    mov     edi, offset block
    call    hash_block
    pop     rdi
    mov     qword ptr [filled], 0
    jmp     .Lbytes
.Lbytes_done:
    ret

# hash_end puts the hash in v_digest.
fn hash_end
    mov     rcx, [filled]
    mov     byte ptr [block + rcx], 0x80
    inc     rcx
    mov     rdx, [block_size]
    mov     eax, edx
    shr     eax, 3                      # the length takes 8 or 16 bytes
    neg     rax
    add     rax, rdx
    cmp     rcx, rax
    jbe     1f
    call    fill_block
    mov     edi, offset block
    call    hash_block
    xor     ecx, ecx
1:  call    fill_block
    mov     rdx, [block_size]
    mov     rax, [total]
    shl     rax, 3
    bswap   rax
    mov     [block + rdx - 8], rax
    mov     edi, offset block
    call    hash_block
    xor     ecx, ecx
2:  mov     rax, [state + rcx * 8]
    cmp     dword ptr [block_size], 128
    je      3f
    bswap   eax
    mov     [v_digest + rcx * 4], eax
    jmp     4f
3:  bswap   rax
    mov     [v_digest + rcx * 8], rax
4:  inc     ecx
    cmp     ecx, 8
    jb      2b
    ret

fill_block:                             # with 0, from rcx to its end
    mov     rdi, rcx
    mov     rcx, [block_size]
    sub     rcx, rdi
    add     rdi, offset block
    xor     eax, eax
    rep stosb
    ret

# The hash and a second one that waits change places.
fn swap_hashes
    xor     ecx, ecx
1:  mov     rax, [v_hash + rcx]
    mov     rdx, [v_other_hash + rcx]
    mov     [v_hash + rcx], rdx
    mov     [v_other_hash + rcx], rax
    add     ecx, 8
    cmp     ecx, HASH_SIZE
    jb      1b
    ret

# hex_digest(rdi = to): the first 32 bytes of the hash as 64 characters.
fn hex_digest
    xor     ecx, ecx
1:  movzx   eax, byte ptr [v_digest + rcx]
    mov     edx, eax
    shr     eax, 4
    and     edx, 15
    mov     al, [digits + rax]
    mov     ah, [digits + rdx]
    mov     [rdi + rcx * 2], ax
    inc     ecx
    cmp     ecx, 32
    jb      1b
    ret
.section .rodata
digits: .ascii "0123456789abcdef"

.section .note.GNU-stack, "", @progbits
