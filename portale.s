# Attraversamento. Il portale è fisso rispetto al monitor. Spostiamo
# la finestra soltanto nel fotogramma vuoto fra i due varchi.
.bss
phase:    .skip 4             # 0 normale, 1 partenza, 2 arrivo
nextMon:  .skip 4
elapsed:  .skip 4
side:     .skip 4             # -1 o +1
shiftPx:  .skip 4
opacity:  .skip 4
anchor:   .skip 4
preview:  .skip 4
.text
# ecx = indice di destinazione. Dispone il varco verso il centro se
# il personaggio si trova molto vicino al bordo.
enter_gate:
    cmp dword ptr [phase],0
    jne 3f
    mov [nextMon],ecx
    mov dword ptr [phase],1
    mov dword ptr [elapsed],0
    mov dword ptr [walking],0
    mov dword ptr [footstep],0
    mov eax,[bounds+8]
    shr eax,1
    add eax,[bounds]
    cvtsi2ss xmm0,eax
    comiss xmm0,[centerX]
    mov eax,1
    ja 1f
    neg eax
1:  mov [side],eax
    cvtsi2ss xmm1,eax
    cvtsi2ss xmm0,dword ptr [width]
    F mulss,xmm0,0.5520833333
    mulss xmm0,xmm1
    addss xmm0,[centerX]
    movss [anchor],xmm0
3:  ret

# Una sola finestra reale per tutti i monitor.
cross_gate:
    push rbx
    movss xmm0,[elapsed]
    addss xmm0,[delta]
    movss [elapsed],xmm0
    F comiss,xmm0,1.90
    jb .timeline
    cmp dword ptr [phase],2
    je .land
    mov dword ptr [phase],2
    mov dword ptr [elapsed],0
    cmp dword ptr [preview],0
    jne .timeline
    mov eax,[nextMon]
    mov [monitor],eax
    call place
    call calc_size
    call place
    mov rdi,[win]
    mov esi,[width]
    add esi,esi
    mov edx,[height]
    call SDL_SetWindowSize
    call passthrough
    # Appare sul lato che lascia più spazio alla finestra osservata.
    cvtsi2ss xmm0,dword ptr [bounds+8]
    cvtsi2ss xmm1,dword ptr [bounds]
    movaps xmm2,xmm0
    F mulss,xmm2,0.5
    addss xmm2,xmm1
    comiss xmm2,[watchX]
    jb 1f
    F mulss,xmm0,0.76
    jmp 2f
1:  F mulss,xmm0,0.24
2:  addss xmm0,xmm1
    movss [anchor],xmm0
    mov dword ptr [candidate],0
.timeline:
    # Apertura, passo, chiusura. All'arrivo si inverte il tempo
    # per l'apertura ma si mantiene il verso della camminata.
    movss xmm0,[elapsed]
    cmp dword ptr [phase],1
    je 1f
    F movss,xmm1,1.90
    subss xmm1,xmm0
    movaps xmm0,xmm1
1:  F movss,xmm1,1.90
    subss xmm1,xmm0
    minss xmm1,xmm0
    F mulss,xmm1,870.0
    F minss,xmm1,255.0
    cvtss2si eax,xmm1
    mov [opacity],eax
    F subss,xmm0,0.54
    pxor xmm1,xmm1
    maxss xmm0,xmm1
    F minss,xmm0,1.04
    F mulss,xmm0,355.77
    F subss,xmm0,212.0
    mov eax,[side]
    cmp dword ptr [phase],1
    je 1f
    neg eax
1:  cvtsi2ss xmm1,eax
    mulss xmm0,xmm1
    cvtss2si eax,xmm0
    mov [shiftPx],eax
    cvtsi2ss xmm1,dword ptr [width]
    F mulss,xmm1,0.002604166667
    mulss xmm1,xmm0
    addss xmm1,[anchor]
    movss [centerX],xmm1
    cvtsi2ss xmm0,dword ptr [side]
    F mulss,xmm0,1.54
    ease yaw,8.0
    pxor xmm0,xmm0
    ease turn,8.0
    F movss,xmm0,0.085
    ease pitch,7.0
    movss xmm0,[elapsed]
    cmp dword ptr [phase],1
    jne 2f
    F subss,xmm0,0.54
    jmp 3f
2:  F movss,xmm1,1.36
    subss xmm1,xmm0
    movaps xmm0,xmm1
3:  pxor xmm1,xmm1
    comiss xmm0,xmm1
    jbe .settle
    F mulss,xmm0,6.042
    cmp dword ptr [phase],1
    je 4f
    F mulss,xmm0,-1.0
4:  movss [footstep],xmm0
    call sinf
    F mulss,xmm0,9.9
    movss [stride],xmm0
    movss xmm0,[footstep]
    call cosf
    F mulss,xmm0,2.4
    movss [lift],xmm0
    pop rbx
    ret
.settle:
    pxor xmm0,xmm0
    ease stride,9.0
    pxor xmm0,xmm0
    ease lift,9.0
    pop rbx
    ret
.land:
    mov dword ptr [phase],0
    mov dword ptr [candidate],0
    mov dword ptr [working],0
    mov rax,[now]
    add rax,5800
    mov [nextwalk],rax
    pop rbx
    ret

# Rifrazione. Tutti i campioni provengono dalla figura, mai dallo schermo.
# Ogni riga ha una diversa deviazione ottica. Il piano di taglio dipende
# dalla profondità, così i due piedi attraversano la superficie separatamente.
compose:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov edi,offset canvas
    mov ecx,W*H
    xor eax,eax
    rep stosq
    mov esi,offset pixels
    mov edi,offset canvas+W*2
    cmp dword ptr [phase],0
    jne .glass
    mov edx,H
.copy:
    mov ecx,W/2
    rep movsq
    add edi,W*4
    dec edx
    jnz .copy
    jmp .composed
.glass:
    mov r12d,[side]
    cmp dword ptr [phase],1
    je 1f
    neg r12d
1:  mov r13d,offset canvas+W*4
    mov r14d,offset pixels
    xor r15d,r15d
.rowgate:
    cvtsi2ss xmm0,r15d
    F mulss,xmm0,0.038
    cvtsi2ss xmm1,dword ptr [now]
    F mulss,xmm1,0.0075
    subss xmm0,xmm1
    call sinf
    F mulss,xmm0,10.0
    cvtss2si ebx,xmm0
    lea eax,[r15-288]
    cvtsi2ss xmm0,eax
    F mulss,xmm0,0.00368
    mulss xmm0,xmm0
    F movss,xmm1,1.0
    subss xmm1,xmm0
    pxor xmm0,xmm0
    maxss xmm1,xmm0
    cvtsi2ss xmm0,dword ptr [opacity]
    mulss xmm0,xmm1
    cvtss2si r10d,xmm0
    mov eax,535
    sub eax,r15d
    cvtsi2ss xmm6,eax
    F mulss,xmm6,0.13155
    F addss,xmm6,250.0
    mov r8d,ebx
    sar r8d,1
    mov rcx,-W
.column:
    mov edi,ecx
    sub edi,[shiftPx]
    add edi,W/2
    mov r9d,ecx
    sub r9d,r8d
    imul r9d,r12d               # distanza orientata dalla superficie
    cmp r9d,40
    jg .advance
    cmp r9d,-58
    jge .refract
    cmp edi,W
    jae .advance
    mov eax,[r14+rdi*4]
    mov [r13+rcx*4],eax
    jmp .advance
.refract:
    # Luce e ombra morbide adiacenti, come su un vetro sottile.
    mov eax,r9d
    sar eax,31
    mov edx,r9d
    xor edx,eax
    sub edx,eax
    mov r11d,edx
    cmp edx,28
    jae 1f
    mov esi,28
    sub esi,edx
    imul esi,esi
    imul esi,r10d
    shr esi,12
    shl esi,24
    and eax,0xd3e7ed
    or eax,esi
    mov [r13+rcx*4],eax
1:  mov eax,58
    sub eax,r11d
    imul eax,ebx
    sar eax,6
    sub edi,eax
    cmp edi,12
    jb .advance
    cmp edi,W-12
    jae .advance
    movss xmm0,[r14+rdi*4+depth-pixels]
    pxor xmm1,xmm1
    comiss xmm0,xmm1
    jbe 2f
    subss xmm0,xmm6
    F mulss,xmm0,0.18
    cvtss2si eax,xmm0
    add r9d,eax
2:  cmp r9d,18
    jge .advance
    # Filtro a cinque campioni, con raggio crescente verso il varco.
    mov eax,58
    sub eax,r11d
    shr eax,3
    mov edx,edi
    sub edx,eax
    mov esi,edi
    add esi,eax
    movd xmm0,[r14+rdi*4]
    movd xmm1,[r14+rdx*4]
    movd xmm2,[r14+rsi*4]
    pavgb xmm1,xmm2
    cmp r15d,8
    jb 3f
    cmp r15d,H-8
    jae 3f
    imul eax,eax,W
    mov edx,edi
    sub edx,eax
    movsxd rdx,edx
    add eax,edi
    movd xmm2,[r14+rdx*4]
    movd xmm3,[r14+rax*4]
    pavgb xmm2,xmm3
    pavgb xmm1,xmm2
3:  pavgb xmm0,xmm1
    movd eax,xmm0
    test eax,eax
    jz .advance
    cmp r9d,-14
    jle 4f
    mov edx,18
    sub edx,r9d
    mov esi,eax
    shr esi,24
    imul edx,esi
    shr edx,5
    shl edx,24
    and eax,0xffffff
    or eax,edx
4:  mov [r13+rcx*4],eax
.advance:
    inc rcx
    cmp ecx,W
    jl .column
    add r14,W*4
    add r13,W*8
    inc r15d
    cmp r15d,H
    jb .rowgate
.composed:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
