# Sequenza deterministica senza display. Stesso movimento e renderer del desktop.
# 240 fotogrammi BGRA, 768 x 576, 24 fps, su stdout.
.section .rodata
demoarg: .asciz "--demo"
.bss
.balign 64
canvas: .skip W*2*H*4
.text
demo:
    push rbx
    mov dword ptr [bounds+8],1180
    mov dword ptr [bounds+12],1080
    mov dword ptr [height],576
    mov dword ptr [ground],504
    mov qword ptr [nextwalk],60000
    F movss,xmm0,0.041666667
    movss [delta],xmm0
    F movss,xmm0,555.0
    movss [centerX],xmm0
    F movss,xmm0,120.0
    movss [mx],xmm0
    F movss,xmm0,355.0
    movss [my],xmm0
    xor ebx,ebx
.dframe:
    cvtsi2ss xmm0,ebx
    mulss xmm0,[delta]
    movss [seconds],xmm0
    F mulss,xmm0,1000.0
    cvtss2si eax,xmm0
    add eax,5000
    mov [now],rax
    mov [lastmotion],rax
    cmp ebx,34
    jne 1f
    F movss,xmm0,5.0
    movss [my],xmm0
    mov [nod],eax
1:  cmp ebx,65
    jne 2f
    F movss,xmm0,213.0
    movss [target],xmm0
    mov dword ptr [walking],1
    F movss,xmm0,725.0
    movss [mx],xmm0
2:  cmp ebx,128
    jne 3f
    F movss,xmm0,675.0
    movss [my],xmm0
    mov [nod],eax
3:  cmp ebx,165
    jne 4f
    mov qword ptr [idle],15000
4:  cmp ebx,203
    jne 5f
    mov qword ptr [idle],0
    mov [nod],eax
    F movss,xmm0,180.0
    movss [my],xmm0
5:  call attention
    call animate
    call draw
    mov edi,offset canvas
    mov ecx,W*H
    xor eax,eax
    rep stosq
    cvtss2si eax,[centerX]
    lea edi,[canvas+rax*4-W*2]
    mov esi,offset pixels
    mov edx,H
6:  mov ecx,W/2
    rep movsq
    add edi,W*4
    dec edx
    jnz 6b
    mov edi,offset canvas
    mov esi,W*2*H*4
    mov edx,1
    mov rcx,[stdout]
    call fwrite
    test rax,rax
    jz 7f
    inc ebx
    cmp ebx,240
    jb .dframe
    xor eax,eax
    pop rbx
    ret
7:  mov eax,1
    pop rbx
    ret

.section .rodata
gatearg: .asciz "--portal"
.text
gate_demo:
    push rbx
    mov dword ptr [preview],1
    mov dword ptr [width],W
    mov dword ptr [bounds+8],W*2
    F movss,xmm0,172.0
    movss [centerX],xmm0
    F movss,xmm0,0.041666667
    movss [delta],xmm0
    xor ecx,ecx
    call enter_gate
    xor ebx,ebx
1:  add qword ptr [now],42
    call cross_gate
    call draw
    call compose
    mov edi,offset canvas
    mov esi,W*2*H*4
    mov edx,1
    mov rcx,[stdout]
    call fwrite
    inc ebx
    cmp ebx,91
    jb 1b
    xor eax,eax
    pop rbx
    ret
