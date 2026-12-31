# Ed25519 (RFC 8032): only the check of a signature. All its input is public, so the time that it takes
# can depend on the input.
#
# A number of the field has four parts of 64 bits, the smallest first. It is modulo p = 2^255 - 19, but
# it can be any number below 2^256 with the right rest. `settle` gives the one below p.
# A point has four numbers: x, y, z and t. The real place is x/z and y/z, and t is xy/z.
.include "macros.inc"

.section .rodata
.p2align 5
base:                           # the base point: x, y, z and t
    .quad   0xc9562d608f25d51a, 0x692cc7609525a7b2, 0xc0a4e231fdd6dc5c, 0x216936d3cd6e53fe
    .quad   0x6666666666666658, 0x6666666666666666, 0x6666666666666666, 0x6666666666666666
one:
    .quad   0x0000000000000001, 0x0000000000000000, 0x0000000000000000, 0x0000000000000000
    .quad   0x6dde8ab3a5b7dda3, 0x20f09f80775152f5, 0x66ea4e8e64abe37d, 0x67875f0fd78b7665
d:                              # -121665 / 121666
    .quad   0x75eb4dca135978a3, 0x00700a4d4141d8ab, 0x8cc740797779e898, 0x52036cee2b6ffe73
d2:                             # 2 d
    .quad   0xebd69b9426b2f159, 0x00e0149a8283b156, 0x198e80f2eef3d130, 0x2406d9dc56dffce7
root:                           # the square root of -1
    .quad   0xc4ee1b274a0ea0b0, 0x2f431806ad2fe478, 0x2b4d00993dfbd7a7, 0x2b8324804fc1df0b
order:                          # how many points the base point makes
    .quad   0x5812631a5cf5d3ed, 0x14def9dea2f79cd6, 0x0000000000000000, 0x1000000000000000
zero:
    .quad   0, 0, 0, 0

.bss
.p2align 5
sum:        .skip 128
key:        .skip 128
a:          .skip 32            # numbers that wait
b:          .skip 32
c:          .skip 32
e:          .skip 32
f:          .skip 32
g:          .skip 32
h:          .skip 32
power_of:   .skip 32
scalar:     .skip 32            # the hash, modulo the order

# to = x (operation) y
.macro field operation, to, x, y
    lea     rdi, [\to]
    lea     rsi, [\x]
    lea     rdx, [\y]
    call    \operation
.endm

.macro copy to, from
    movdqu  xmm0, [\from]
    movdqu  xmm1, [\from + 16]
    movdqu  [\to], xmm0
    movdqu  [\to + 16], xmm1
.endm

# One part of y times all of x, added to the parts l0 to l3. l4 is the new top part.
.macro row l0, l1, l2, l3, l4, part
    mov     rbx, [rcx + \part * 8]
    mov     rax, [rsi]
    mul     rbx
    add     \l0, rax
    adc     rdx, 0
    mov     rbp, rdx
    mov     rax, [rsi + 8]
    mul     rbx
    add     rax, rbp
    adc     rdx, 0
    add     \l1, rax
    adc     rdx, 0
    mov     rbp, rdx
    mov     rax, [rsi + 16]
    mul     rbx
    add     rax, rbp
    adc     rdx, 0
    add     \l2, rax
    adc     rdx, 0
    mov     rbp, rdx
    mov     rax, [rsi + 24]
    mul     rbx
    add     rax, rbp
    adc     rdx, 0
    add     \l3, rax
    adc     rdx, 0
    mov     \l4, rdx
.endm

.text
# times, plus and minus(rdi = to, rsi = x, rdx = y). They keep nothing but the usual registers, and `to`
# can be x or y.
times:
    save    rbx, rbp, r12, r13, r14, r15
    mov     rcx, rdx
    xor     r8d, r8d
    xor     r9d, r9d
    xor     r10d, r10d
    xor     r11d, r11d
    row     r8, r9, r10, r11, r12, 0
    row     r9, r10, r11, r12, r13, 1
    row     r10, r11, r12, r13, r14, 2
    row     r11, r12, r13, r14, r15, 3
    # 2^256 is 38 here, so the top half comes back 38 times.
    mov     ebx, 38
    mov     rax, r12
    mul     rbx
    add     r8, rax
    adc     rdx, 0
    mov     rbp, rdx
    mov     rax, r13
    mul     rbx
    add     rax, rbp
    adc     rdx, 0
    add     r9, rax
    adc     rdx, 0
    mov     rbp, rdx
    mov     rax, r14
    mul     rbx
    add     rax, rbp
    adc     rdx, 0
    add     r10, rax
    adc     rdx, 0
    mov     rbp, rdx
    mov     rax, r15
    mul     rbx
    add     rax, rbp
    adc     rdx, 0
    add     r11, rax
    adc     rdx, 0
    imul    rax, rdx, 38
    restore r15, r14, r13, r12, rbp, rbx
    jmp     add_small

plus:
    mov     r8, [rsi]
    mov     r9, [rsi + 8]
    mov     r10, [rsi + 16]
    mov     r11, [rsi + 24]
    add     r8, [rdx]
    adc     r9, [rdx + 8]
    adc     r10, [rdx + 16]
    adc     r11, [rdx + 24]
    sbb     rax, rax
    and     eax, 38
# Adds rax to the number in r8 to r11, and writes it to rdi.
add_small:
    add     r8, rax
    adc     r9, 0
    adc     r10, 0
    adc     r11, 0
    sbb     rax, rax
    and     eax, 38
    add     r8, rax                     # after this second turn r8 is small, so nothing is lost
write_number:
    mov     [rdi], r8
    mov     [rdi + 8], r9
    mov     [rdi + 16], r10
    mov     [rdi + 24], r11
    ret

minus:
    mov     r8, [rsi]
    mov     r9, [rsi + 8]
    mov     r10, [rsi + 16]
    mov     r11, [rsi + 24]
    sub     r8, [rdx]
    sbb     r9, [rdx + 8]
    sbb     r10, [rdx + 16]
    sbb     r11, [rdx + 24]
    sbb     rax, rax
    and     eax, 38
    sub     r8, rax
    sbb     r9, 0
    sbb     r10, 0
    sbb     r11, 0
    sbb     rax, rax
    and     eax, 38
    sub     r8, rax
    jmp     write_number

# settle(rdi = number): the one form of the number, below p.
settle:
    mov     r8, [rdi]
    mov     r9, [rdi + 8]
    mov     r10, [rdi + 16]
    mov     r11, [rdi + 24]
    mov     ecx, 2
1:  mov     rax, r11                    # 2^255 is 19
    shr     rax, 63
    imul    eax, eax, 19
    btr     r11, 63
    add     r8, rax
    adc     r9, 0
    adc     r10, 0
    adc     r11, 0
    dec     ecx
    jnz     1b
    call    write_number
    # Now it is below 2^255. When 19 more is 2^255 or more, it is p or more.
    add     r8, 19
    adc     r9, 0
    adc     r10, 0
    adc     r11, 0
    btr     r11, 63
    jc      write_number
    ret

# Are the numbers at rdi and rsi, in their one form, the same?
same_number:
    mov     rax, [rdi]
    xor     rax, [rsi]
    mov     rdx, [rdi + 8]
    xor     rdx, [rsi + 8]
    or      rax, rdx
    mov     rdx, [rdi + 16]
    xor     rdx, [rsi + 16]
    or      rax, rdx
    mov     rdx, [rdi + 24]
    xor     rdx, [rsi + 24]
    or      rax, rdx
    sete    al
    movzx   eax, al
    test    eax, eax
    ret

# power(rdi = number, ebx = bits, r12d and r13d = two bits): the number to a power with all its bits 1,
# but not these two. The number itself changes.
power:
    copy    power_of, rdi
    copy    rdi, one
    mov     rbp, rdi
1:  dec     ebx
    field   times, rbp, rbp, rbp
    cmp     ebx, r12d
    je      2f
    cmp     ebx, r13d
    je      2f
    field   times, rbp, rbp, power_of
2:  test    ebx, ebx
    jnz     1b
    ret

# add_point(rbx = p, rbp = q): p = p + q. This one formula is right for each two points of the curve,
# also when they are the same. Keeps rbx, rbp and r12 to r15.
add_point:
    field   minus, a, rbx + 32, rbx
    field   minus, c, rbp + 32, rbp
    field   times, a, a, c              # a = (y1 - x1)(y2 - x2)
    field   plus, b, rbx + 32, rbx
    field   plus, c, rbp + 32, rbp
    field   times, b, b, c              # b = (y1 + x1)(y2 + x2)
    field   times, c, rbx + 96, rbp + 96
    field   times, c, c, d2             # c = 2 d t1 t2
    field   times, e, rbx + 64, rbp + 64
    field   plus, e, e, e               # e = 2 z1 z2
    field   minus, f, b, a
    field   plus, h, b, a
    field   minus, g, e, c
    field   plus, e, e, c
    field   times, rbx, f, g
    field   times, rbx + 32, e, h
    field   times, rbx + 64, g, e
    field   times, rbx + 96, f, h
    ret

# read_point(rdi = the 32 bytes of a key): puts the point in `key`. A no means that it is not a point,
# or not in its one form.
read_point:
    save    rbx, rbp, r12, r13, r14
    copy    key + 32, rdi
    mov     r14, [key + 56]
    shr     r14, 63                     # the lowest bit of x
    btr     qword ptr [key + 56], 63
    copy    a, key + 32
    mov     edi, offset a
    call    settle
    mov     esi, offset key + 32
    call    same_number
    jz      .Lno_point
    # x^2 = a / b, with a = y^2 - 1 and b = d y^2 + 1
    field   times, a, key + 32, key + 32
    field   times, b, a, d
    field   minus, a, a, one
    field   plus, b, b, one
    # x = a b^3 (a b^7)^((p - 5) / 8)
    field   times, c, b, b
    field   times, c, c, b              # c = b^3
    field   times, key, a, c
    field   times, e, c, c
    field   times, e, e, b
    field   times, e, e, a
    mov     edi, offset e
    mov     ebx, 252                    # (p - 5) / 8 is 2^252 - 3
    mov     r12d, 1
    mov     r13d, 1
    call    power
    field   times, key, key, e
    # Now b x^2 is a, or -a, or x does not exist.
    field   times, c, key, key
    field   times, c, c, b
    mov     edi, offset c
    call    settle
    mov     edi, offset a
    call    settle
    mov     esi, offset c
    call    same_number
    jnz     1f
    field   minus, a, zero, a
    mov     edi, offset a
    call    settle
    mov     esi, offset c
    call    same_number
    jz      .Lno_point
    field   times, key, key, root
1:  mov     edi, offset key
    call    settle
    mov     eax, [key]
    and     eax, 1
    cmp     eax, r14d
    je      2f
    field   minus, key, zero, key
    mov     edi, offset key
    call    settle
    mov     eax, [key]
    and     eax, 1
    cmp     eax, r14d
    jne     .Lno_point                  # x is 0, and 0 has no other sign
2:  copy    key + 64, one
    field   times, key + 96, key, key + 32
    mov     eax, 1
    jmp     3f
.Lno_point:
    xor     eax, eax
3:  restore r14, r13, r12, rbp, rbx
    test    eax, eax
    ret

# below_order: is the number in r8 to r11 below the order? The number minus the order is then in rax,
# rcx, rdx and rsi. The carry flag says yes.
below_order:
    mov     rax, r8
    mov     rcx, r9
    mov     rdx, r10
    mov     rsi, r11
    sub     rax, [order]
    sbb     rcx, [order + 8]
    sbb     rdx, [order + 16]
    sbb     rsi, [order + 24]
    ret

# ed25519_is_good(rdi = signature, rsi = key). The hash is in v_digest.
fn ed25519_is_good
    save    rbx, rbp, r12, r13, r14
    mov     r13, rdi
    mov     r14, rsi
    # The second half of the signature must be in its one form.
    mov     r8, [r13 + 32]
    mov     r9, [r13 + 40]
    mov     r10, [r13 + 48]
    mov     r11, [r13 + 56]
    call    below_order
    jnc     .Lnot_good
    mov     rdi, r14
    call    read_point
    jz      .Lnot_good

    # The hash modulo the order, one bit after the other from the top.
    xor     r8d, r8d
    xor     r9d, r9d
    xor     r10d, r10d
    xor     r11d, r11d
    mov     r12d, 512
1:  dec     r12
    bt      qword ptr [v_digest], r12
    adc     r8, r8
    adc     r9, r9
    adc     r10, r10
    adc     r11, r11
    call    below_order
    jc      2f
    mov     r8, rax
    mov     r9, rcx
    mov     r10, rdx
    mov     r11, rsi
2:  test    r12, r12
    jnz     1b
    mov     edi, offset scalar
    call    write_number

    # A key of small order says yes too often. Eight times such a key is nothing.
    mov     ecx, 16
    mov     esi, offset key
    mov     edi, offset sum
    rep movsq
    mov     ebx, offset sum
    mov     rbp, rbx
    call    add_point
    call    add_point
    call    add_point
    mov     edi, offset sum
    call    settle
    mov     esi, offset zero
    call    same_number
    jnz     .Lnot_good

    # sum = s B - h A, for all bits from the top.
    field   minus, key, zero, key
    field   minus, key + 96, zero, key + 96
    copy    sum, zero
    copy    sum + 32, one
    copy    sum + 64, one
    copy    sum + 96, zero
    mov     r12d, 256
3:  dec     r12
    mov     rbp, rbx
    call    add_point
    bt      qword ptr [r13 + 32], r12
    jnc     4f
    mov     ebp, offset base
    call    add_point
4:  bt      qword ptr [scalar], r12
    jnc     5f
    mov     ebp, offset key
    call    add_point
5:  test    r12, r12
    jnz     3b

    # As 32 bytes, it must be the first half of the signature.
    mov     r14, r13
    mov     edi, offset sum + 64
    mov     ebx, 255                    # 1/z is z^(p - 2), and p - 2 is 2^255 - 21
    mov     r12d, 2
    mov     r13d, 4
    call    power
    field   times, sum, sum, sum + 64
    field   times, sum + 32, sum + 32, sum + 64
    mov     edi, offset sum
    call    settle
    mov     edi, offset sum + 32
    call    settle
    mov     rax, [sum]
    shl     rax, 63
    or      [sum + 56], rax
    mov     rsi, r14
    call    same_number
    jmp     .Lgood_done
.Lnot_good:
    xor     eax, eax
.Lgood_done:
    restore r14, r13, r12, rbp, rbx
    test    eax, eax
    ret

.section .note.GNU-stack, "", @progbits
