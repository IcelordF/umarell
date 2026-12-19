# Renderer ortografico SSE4.1. Sistema locale in mm, schermo in pixel.
.include "modello.inc"
.set W,384
.set H,576
.section .rodata
.balign 16
points: .incbin "punti.bin"
faces:  .incbin "facce.bin"
ramps:  .incbin "colori.bin"
key:    .float -0.51,-0.75,0.42,0
rim:    .float 0.88,-0.38,-0.28,0
shine:  .float -0.31,-0.44,0.842,0
limit:  .float 383,575,0,0
.bss
.balign 64
pixels: .skip W*H*4
depth:  .skip W*H*4
proj:   .skip NP*16
shade:  .skip W*64*4
color:  .skip 4
yaw:    .skip 4
turn:   .skip 4
pitch:  .skip 4
lean:   .skip 4
stride: .skip 4
lift:   .skip 4
sn:     .skip 4
cosyaw:     .skip 4
hs:     .skip 4
hc:     .skip 4
ps:     .skip 4
pc:     .skip 4

.text
# Ombra ellittica sfumata su fondo trasparente, precalcolata.
shadow:
    mov edi,offset shade
    mov ecx,-25
.sy:
    cvtsi2ss xmm1,ecx
    F mulss,xmm1,0.036
    mulss xmm1,xmm1
    mov edx,-W/2
.sx:
    cvtsi2ss xmm0,edx
    F mulss,xmm0,0.0061
    mulss xmm0,xmm0
    addss xmm0,xmm1
    F movss,xmm2,1.0
    subss xmm2,xmm0
    pxor xmm3,xmm3
    maxss xmm2,xmm3
    mulss xmm2,xmm2
    mulss xmm2,xmm2
    F mulss,xmm2,112.0
    cvtss2si eax,xmm2
    shl eax,24
    stosd
    inc edx
    cmp edx,W/2
    jl .sx
    inc ecx
    cmp ecx,39
    jl .sy
    ret

.macro trig angle, sine, cosine
    movss xmm0,[\angle]
    mov edi,offset \sine
    mov esi,offset \cosine
    call sincosf
.endm

draw:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov edi,offset pixels
    xor eax,eax
    mov ecx,W*(H-64)/2
    rep stosq
    mov esi,offset shade
    mov ecx,W*64/2
    rep movsq
    mov edi,offset depth
    mov ecx,W*H/2
    rep stosq
    trig yaw,sn,cosyaw
    trig turn,hs,hc
    trig pitch,ps,pc
    mov esi,offset points
    mov edi,offset proj
.vertex:
    movss xmm0,[rsi]             # avanti
    movss xmm1,[rsi+4]           # sinistra
    movss xmm2,[rsi+8]           # quota
    movss xmm3,[rsi+12]          # peso della testa
    movss xmm4,[rsi+16]
    movaps xmm5,xmm4
    mulss xmm4,[stride]
    addss xmm0,xmm4
    mulss xmm5,[lift]
    pxor xmm6,xmm6
    maxss xmm5,xmm6
    addss xmm2,xmm5
    movss xmm5,[lift]
    mulss xmm5,xmm5
    F mulss,xmm5,0.16
    mulss xmm5,[rsi+24]
    addss xmm2,xmm5
    # Inclinazione e rotazione attorno al collo (5,0,74).
    movaps xmm4,xmm0
    F subss,xmm4,5.0
    movaps xmm5,xmm2
    F subss,xmm5,74.0
    movaps xmm6,xmm4
    mulss xmm6,[pc]
    movaps xmm7,xmm5
    mulss xmm7,[ps]
    subss xmm6,xmm7
    movaps xmm7,xmm4
    mulss xmm7,[ps]
    movaps xmm8,xmm5
    mulss xmm8,[pc]
    addss xmm7,xmm8
    subss xmm7,xmm5
    mulss xmm7,xmm3
    addss xmm2,xmm7
    movaps xmm7,xmm6
    mulss xmm7,[hc]
    movaps xmm8,xmm1
    mulss xmm8,[hs]
    addss xmm7,xmm8
    subss xmm7,xmm4
    mulss xmm7,xmm3
    addss xmm0,xmm7
    movaps xmm7,xmm1
    mulss xmm7,[hc]
    mulss xmm6,[hs]
    subss xmm7,xmm6
    subss xmm7,xmm1
    mulss xmm7,xmm3
    addss xmm1,xmm7
    movss xmm4,[rsi+28]
    mulss xmm4,[lean]
    addss xmm0,xmm4
    # Rotazione della figura intera e camera leggermente rialzata.
    movaps xmm4,xmm0
    mulss xmm4,[sn]
    movaps xmm5,xmm1
    mulss xmm5,[cosyaw]
    subss xmm4,xmm5
    mulss xmm0,[cosyaw]
    mulss xmm1,[sn]
    addss xmm0,xmm1
    F mulss,xmm4,5.85
    F addss,xmm4,192.0
    movss [rdi],xmm4
    movaps xmm5,xmm2
    F mulss,xmm5,-5.80
    movaps xmm6,xmm0
    F mulss,xmm6,-0.763
    addss xmm5,xmm6
    F addss,xmm5,535.0
    movss [rdi+4],xmm5
    F mulss,xmm0,-5.80
    F mulss,xmm2,0.763
    addss xmm2,xmm0
    F addss,xmm2,250.0
    movss [rdi+8],xmm2
    add rsi,32
    add rdi,16
    cmp edi,offset proj+NP*16
    jb .vertex

    mov r15d,offset faces
    mov r14d,[color]
    shl r14d,10
    add r14d,offset ramps
.face:
    mov eax,[r15]
    mov ecx,[r15+4]
    mov edx,[r15+8]
    movaps xmm0,[proj+rax]
    movaps xmm1,[proj+rcx]
    movaps xmm2,[proj+rdx]
    movaps xmm3,xmm0
    movaps xmm4,xmm0
    minps xmm3,xmm1
    minps xmm3,xmm2
    maxps xmm4,xmm1
    maxps xmm4,xmm2
    subps xmm1,xmm0              # b = B-A
    subps xmm2,xmm0              # c = C-A
    movaps xmm5,xmm2
    movaps xmm6,xmm1
    shufps xmm5,xmm5,0xc9       # yzx
    shufps xmm6,xmm6,0xd2       # zxy
    mulps xmm5,xmm6
    movaps xmm6,xmm2
    movaps xmm7,xmm1
    shufps xmm6,xmm6,0xd2
    shufps xmm7,xmm7,0xc9
    mulps xmm6,xmm7
    subps xmm5,xmm6              # n = c × b
    movaps xmm8,xmm5
    shufps xmm8,xmm8,0xaa        # area orientata
    F comiss,xmm8,0.0001
    jbe .next
    # Intensità per faccia: luce principale, bordo, riflesso e occlusione.
    movaps xmm6,xmm5
    dpps xmm6,xmm6,0x7f
    rsqrtps xmm6,xmm6
    mulps xmm5,xmm6
    movaps xmm6,xmm5
    movaps xmm7,xmm5
    dpps xmm6,[key],0x71
    dpps xmm7,[rim],0x71
    dpps xmm5,[shine],0x71
    pxor xmm9,xmm9
    maxss xmm5,xmm9
    maxss xmm7,xmm9
    mulss xmm5,xmm5
    mulss xmm5,xmm5
    mulss xmm5,xmm5
    mulss xmm5,xmm5
    F mulss,xmm5,45.0
    F mulss,xmm7,114.0
    F maxss,xmm6,-0.4
    F mulss,xmm6,120.0
    F addss,xmm6,79.0
    addss xmm6,xmm7
    addss xmm6,xmm5
    mulss xmm6,[r15+12]
    F minss,xmm6,255.0
    cvtss2si eax,xmm6
    mov r13d,[r14+rax*4]

    # Rettangolo di ritaglio incluso.
    maxps xmm3,xmm9
    minps xmm4,[limit]
    roundps xmm3,xmm3,2
    roundps xmm4,xmm4,1
    cvttps2dq xmm6,xmm3
    cvttps2dq xmm7,xmm4
    movd r8d,xmm6
    pextrd r9d,xmm6,1
    movd r10d,xmm7
    pextrd r11d,xmm7,1
    sub r10d,r8d
    jl .next
    sub r11d,r9d
    jl .next
    imul r9d,r9d,W
    add r9d,r8d
    # Ogni vettore contiene tre coordinate baricentriche e la profondità.
    # d/dx = (by,-cy,cy-by,by*cz-cy*bz)/area. d/dy analogo.
    movaps xmm10,xmm1
    subps xmm9,xmm2
    unpcklps xmm10,xmm9          # bx -cx by -cy
    movaps xmm11,xmm10
    movhlps xmm10,xmm10
    xorps xmm9,xmm9
    subps xmm9,xmm11
    movaps xmm11,xmm9
    movaps xmm12,xmm2
    unpckhps xmm12,xmm1          # cz bz 0 0
    .irp v,xmm10,xmm11
        movaps xmm13,\v
        dpps xmm13,xmm12,0x31
        movaps xmm14,\v
        haddps xmm14,xmm14
        pxor xmm15,xmm15
        subss xmm15,xmm14
        insertps \v,xmm15,0x20
        insertps \v,xmm13,0x30
        divps \v,xmm8
    .endr
    subps xmm3,xmm0
    movaps xmm6,xmm3
    shufps xmm3,xmm3,0
    shufps xmm6,xmm6,0x55
    mulps xmm3,xmm10
    mulps xmm6,xmm11
    addps xmm3,xmm6
    pxor xmm7,xmm7
    F movss,xmm6,1.0
    insertps xmm7,xmm6,0x20
    insertps xmm7,xmm0,0xb0      # az (lane 2) -> lane 3
    addps xmm3,xmm7
    F movss,xmm6,0.00004
    shufps xmm6,xmm6,0
    addps xmm3,xmm6
.row:
    movaps xmm4,xmm3
    xor ecx,ecx
    lea edx,[r9+r10]
    mov eax,r9d
.sample:
    movmskps ecx,xmm4
    test ecx,7
    jnz .skip
    movaps xmm5,xmm4
    shufps xmm5,xmm5,0xff
    comiss xmm5,[depth+rax*4]
    jbe .skip
    movss [depth+rax*4],xmm5
    mov [pixels+rax*4],r13d
.skip:
    addps xmm4,xmm10
    inc eax
    cmp eax,edx
    jle .sample
    addps xmm3,xmm11
    add r9d,W
    dec r11d
    jns .row
.next:
    add r15,16
    cmp r15,offset faces+NF*16
    jb .face
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
