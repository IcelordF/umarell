# Comportamento. Le coordinate del mouse rimangono in RAM. Nessun accesso
# ai dispositivi di input, ai tasti premuti o ai contenuti delle finestre.
.section .rodata
mutter: .asciz "org.gnome.Mutter.IdleMonitor"
core:   .asciz "/org/gnome/Mutter/IdleMonitor/Core"
idlefn: .asciz "GetIdletime"
uint64: .asciz "t"
absf:   .long 0x7fffffff
.data
idle:       .quad 0
lastIdle:   .quad 0
.bss
bus:        .skip 8
reply:      .skip 8
now:        .skip 8
prev:       .skip 8
refresh:    .skip 8
lastmotion: .skip 8
nextwalk:   .skip 8
footstep:   .skip 4
delta:      .skip 4
seconds:    .skip 4
buttons:    .skip 4
focusID:    .skip 8
oldfocus:   .skip 8
revert:     .skip 4
nod:        .skip 4
desired:    .skip 4
goalPitch:  .skip 4
walking:    .skip 4
mx:         .skip 4
my:         .skip 4
lastX:      .skip 4
lastY:      .skip 4
centerX:         .skip 4
target:     .skip 4
ground:     .skip 4
bounds:     .skip 16
monitor:    .skip 4
monID:      .skip 4
.balign 8
dwellState: .skip 16
candidate:  .skip 4
manual:     .skip 8
walkNow:    .skip 4
reposition: .skip 4
.text
# Se GNOME non espone il timer, resta attivo il solo movimento del mouse.
query_idle:
    sub rsp,24
    mov rax,[now]
    sub rax,[lastmotion]
    mov [idle],rax
    # Del focus interessa soltanto il cambio di finestra, mai il titolo.
    mov rdi,[dpy]
    mov esi,offset focusID
    mov edx,offset revert
    call XGetInputFocus
    mov rax,[focusID]
    xchg [oldfocus],rax
    cmp rax,[focusID]
    je 1f
    mov eax,[now]
    mov [nod],eax
1:  call focus_geometry
    mov rdi,[bus]
    test rdi,rdi
    jz .idone
    mov esi,offset mutter
    mov edx,offset core
    mov ecx,offset mutter
    mov r8d,offset idlefn
    xor r9d,r9d
    mov qword ptr [rsp],offset reply
    mov qword ptr [rsp+8],0
    xor eax,eax
    call sd_bus_call_method
    test eax,eax
    js .disable
    mov rdi,[reply]
    mov esi,offset uint64
    mov edx,offset idle
    xor eax,eax
    call sd_bus_message_read
    mov rdi,[reply]
    call sd_bus_message_unref
    jmp .idone
.disable:
    mov rdi,[bus]
    call sd_bus_unref
    mov qword ptr [bus],0
.idone:
    mov rax,[idle]
    cmp rax,[lastIdle]
    jae 1f
    cmp qword ptr [lastIdle],3000
    jb 1f
    mov rax,[now]
    mov [nod],eax
1:  mov rax,[idle]
    mov [lastIdle],rax
    call sense_work
    add rsp,24
    ret

# Monitor scelto dal menu oppure puntato per almeno 2 secondi.
# Aggiorna anche il piano d'appoggio dopo cambi di risoluzione.
place:
    push rbx
    push r12
    sub rsp,24
    mov rdi,rsp
    call SDL_GetDisplays
    test rax,rax
    jz .pdone
    mov r12,rax
    mov ecx,[rsp]
    test ecx,ecx
    jz .pfree
    mov eax,[monitor]
    xor edx,edx
    div ecx
    mov [monitor],edx
    mov ebx,[r12+rdx*4]
    mov edi,ebx
    mov esi,offset bounds
    call SDL_GetDisplayUsableBounds
    test al,al
    jz .pfree
    mov eax,[bounds+4]
    add eax,[bounds+12]
    sub eax,[height]
    mov [ground],eax
    cmp ebx,[monID]
    jne .initpos
    cvtss2si eax,[centerX]
    sub eax,[bounds]
    cmp eax,[bounds+8]
    jb .pfree
.initpos:
    mov [monID],ebx
    mov dword ptr [working],0
    mov qword ptr [returnAt],0
    cvtsi2ss xmm0,dword ptr [bounds+8]
    F mulss,xmm0,0.84
    cvtsi2ss xmm1,dword ptr [bounds]
    addss xmm0,xmm1
    movss [centerX],xmm0
    movss [target],xmm0
    mov rax,[now]
    add rax,5000
    mov [nextwalk],rax
    mov dword ptr [walking],0
.pfree:
    mov rdi,r12
    call SDL_free
.pdone:
    add rsp,24
    pop r12
    pop rbx
    ret

follow_monitor:
    sub rsp,24
    cvtss2si eax,[mx]
    mov [rsp],eax
    cvtss2si eax,[my]
    mov [rsp+4],eax
    mov rdi,rsp
    call SDL_GetDisplayForPoint
    test eax,eax
    jz 1f
    cmp eax,[manual]
    je .fend
1:
    mov dword ptr [manual],0
    mov edi,offset dwellState
    mov rsi,[now]
    mov edx,eax
    mov ecx,[monID]
    call dwell
    test eax,eax
    jz .fend
    mov rdi,rsp
    call SDL_GetDisplays
    test rax,rax
    jz .fend
    mov rdi,rax
    mov edx,[candidate]
    xor ecx,ecx
2:  cmp ecx,[rsp]
    jae 3f
    cmp edx,[rdi+rcx*4]
    je 4f
    inc ecx
    jmp 2b
3:  call SDL_free
    jmp .fend
4:  mov [rsp+8],ecx
    call SDL_free
    mov ecx,[rsp+8]
    call enter_gate
.fend:
    add rsp,24
    ret

# Destinazione a lato del lavoro. Si muove solo per una distanza sensata.
choose:
    sub rsp,8
    call chance
    F mulss,xmm0,0.25
    F addss,xmm0,0.46
    movss [speed],xmm0
    cvtsi2ss xmm1,dword ptr [bounds+8]
    cvtsi2ss xmm2,dword ptr [bounds]
    movaps xmm5,xmm1
    F mulss,xmm5,0.5
    addss xmm5,xmm2
    cmp dword ptr [walkNow],0
    je .automatic
    mov dword ptr [walkNow],0
    movaps xmm4,xmm1
    F mulss,xmm4,0.35
    comiss xmm5,[centerX]
    ja 1f
    F mulss,xmm4,-1.0
1:  addss xmm4,xmm5
    jmp .restrict
.automatic:
    # Non partire verso la vecchia destinazione durante i due secondi.
    mov eax,[candidate]
    cmp eax,[monID]
    je 1f
    cmp dword ptr [manual],0
    je .later
1:  cmp dword ptr [working],0
    jne .work_side
    call chance
    F comiss,xmm0,0.68
    jb .wander
    cmp qword ptr [idle],4000
    ja .wander
.work_side:
    # Vicino al bordo della finestra, evitando il centro del lavoro.
    movss xmm4,[watchX]
    cvtsi2ss xmm3,dword ptr [height]
    F mulss,xmm3,0.80
    cmp dword ptr [working],0
    je 1f
    cvtsi2ss xmm0,dword ptr [focusRect+8]
    F mulss,xmm0,0.46
    maxss xmm3,xmm0
    movaps xmm0,xmm1
    F mulss,xmm0,0.29
    minss xmm3,xmm0
1:  comiss xmm4,[centerX]
    ja 2f
    addss xmm4,xmm3
    jmp .restrict
2:  subss xmm4,xmm3
    jmp .restrict
.wander:
    # Si sgranchisce le gambe, anche durante una pausa.
    call chance
    F mulss,xmm0,0.22
    F addss,xmm0,0.10
    mulss xmm0,xmm1
    movaps xmm4,xmm0
    call chance
    movaps xmm3,xmm1
    F mulss,xmm3,0.21
    movaps xmm6,xmm5
    addss xmm6,xmm3
    comiss xmm6,[centerX]
    jb 1f
    subss xmm5,xmm3
    comiss xmm5,[centerX]
    ja 2f
    F comiss,xmm0,0.5
    ja 2f
1:  F mulss,xmm4,-1.0
2:  addss xmm4,[centerX]
.restrict:
    movaps xmm3,xmm1
    F mulss,xmm3,0.08
    addss xmm1,xmm2
    subss xmm1,xmm3
    addss xmm2,xmm3
    maxss xmm4,xmm2
    minss xmm4,xmm1
    movaps xmm0,xmm4
    subss xmm4,[centerX]
    movd xmm3,[absf]
    andps xmm4,xmm3
    cvtsi2ss xmm3,dword ptr [height]
    F mulss,xmm3,0.37
    comiss xmm4,xmm3
    jb .later
    movss [target],xmm0
    mov dword ptr [walking],1
    mov dword ptr [footstep],0
    add rsp,8
    ret
.later:
    add rsp,8
    jmp schedule_walk

# Avvicinamento esponenziale (xmm0 = obiettivo).
.macro ease param,rate
    subss xmm0,[\param]
    mulss xmm0,[delta]
    F mulss,xmm0,\rate
    addss xmm0,[\param]
    movss [\param],xmm0
.endm

update:
    push rbx
    call SDL_GetTicks
    mov [now],rax
    mov rbx,rax
    sub rbx,[prev]
    mov [prev],rax
    cvtsi2ss xmm0,rbx
    F mulss,xmm0,0.001
    F minss,xmm0,0.10
    movss [delta],xmm0
    addss xmm0,[seconds]
    F comiss,xmm0,628.31853
    jb 1f
    F subss,xmm0,628.31853
1:  movss [seconds],xmm0
    mov edi,offset mx
    mov esi,offset my
    call SDL_GetGlobalMouseState
    and eax,7
    cmp eax,[buttons]
    je 6f
    mov [buttons],eax
    test eax,eax
    jz 6f
    mov eax,[now]
    sub eax,[nod]
    cmp eax,1250
    jb 6f
    mov eax,[now]
    mov [nod],eax
6:
    mov eax,[mx]
    mov edx,[my]
    cmp eax,[lastX]
    jne 1f
    cmp edx,[lastY]
    je 2f
1:  mov [lastX],eax
    mov [lastY],edx
    mov rax,[now]
    mov [lastmotion],rax
    call .clear_work
2:  mov rax,[now]
    cmp rax,[refresh]
    jb 3f
    add rax,320
    mov [refresh],rax
    call query_idle
3:  cmp dword ptr [phase],0
    jne 4f
    call attention
    cmp dword ptr [testGoal],0
    je 5f
    mov rax,[testPoint]
    mov [mx],rax
    mov [watchX],rax
5:  call follow_monitor
    cmp dword ptr [phase],0
    jne 4f
    call animate
    pop rbx
    ret
4:  call cross_gate
    pop rbx
    ret

animate:
    sub rsp,8
    cmp dword ptr [walkNow],0
    jne 4f
    cmp dword ptr [walking],0
    jne .walk
    mov rax,[now]
    cmp rax,[nextwalk]
    jb .look
4:  call choose
    cmp dword ptr [walking],0
    je .look
.walk:
    movss xmm0,[target]
    subss xmm0,[centerX]
    F movss,xmm1,1.52
    pxor xmm2,xmm2
    comiss xmm0,xmm2
    ja 1f
    F movss,xmm1,-1.52
1:  movss [desired],xmm1
    subss xmm1,[yaw]
    movd xmm2,[absf]
    andps xmm1,xmm2
    F comiss,xmm1,0.30
    ja .plant
    # Un passo per semiperiodo, con sollevamento del piede di ritorno.
    cvtsi2ss xmm1,dword ptr [height]
    mulss xmm1,[speed]
    mulss xmm1,[delta]
    movaps xmm3,xmm0
    andps xmm3,xmm2
    comiss xmm3,xmm1
    jbe .arrive
    pxor xmm2,xmm2
    comiss xmm0,xmm2
    ja 2f
    F mulss,xmm1,-1.0
2:  addss xmm1,[centerX]
    movss [centerX],xmm1
    movss xmm0,[delta]
    mulss xmm0,[speed]
    F mulss,xmm0,10.18
    addss xmm0,[footstep]
    F comiss,xmm0,6.2831853
    jb 1f
    F subss,xmm0,6.2831853
1:  movss [footstep],xmm0
    call sinf
    F mulss,xmm0,9.3
    movss [stride],xmm0
    movss xmm0,[footstep]
    call cosf
    F mulss,xmm0,2.4
    movss [lift],xmm0
    jmp .walkinghead
.arrive:
    mov dword ptr [walking],0
    movss xmm0,[target]
    movss [centerX],xmm0
    call schedule_walk
    jmp .look
.plant:
    pxor xmm0,xmm0
    ease stride,9.0
    pxor xmm0,xmm0
    ease lift,9.0
.walkinghead:
    F movss,xmm0,0.11
    movss [goalPitch],xmm0
    jmp .pose
.look:
    pxor xmm0,xmm0
    ease stride,9.0
    pxor xmm0,xmm0
    ease lift,9.0
    # Proiezione dello sguardo: avanti è dentro lo schermo.
    movss xmm0,[watchX]
    subss xmm0,[centerX]
    cvtsi2ss xmm1,dword ptr [bounds+8]
    F mulss,xmm1,0.20
    cvtss2sd xmm0,xmm0
    cvtss2sd xmm1,xmm1
    call atan2
    cvtsd2ss xmm0,xmm0
    movss [desired],xmm0
    cvtsi2ss xmm0,dword ptr [ground]
    subss xmm0,[watchY]
    cvtsi2ss xmm1,dword ptr [bounds+12]
    divss xmm0,xmm1
    F mulss,xmm0,0.69
    F addss,xmm0,0.015
    F maxss,xmm0,-0.17
    F minss,xmm0,0.49
    movss [goalPitch],xmm0
    cmp qword ptr [idle],12000
    jb .working
    # Quando si ferma il cantiere, si volta e scuote la testa.
    movss xmm0,[seconds]
    F mulss,xmm0,0.53
    call sinf
    F mulss,xmm0,0.83
    movss [desired],xmm0
    F movss,xmm0,-0.05
    movss [goalPitch],xmm0
    jmp .pose
.working:
    mov eax,[now]
    sub eax,[nod]
    cmp eax,980
    ja .pose
    cvtsi2ss xmm0,eax
    F mulss,xmm0,0.01282
    call cosf
    F subss,xmm0,1.0
    F mulss,xmm0,0.14
    addss xmm0,[goalPitch]
    movss [goalPitch],xmm0
.pose:
    movss xmm0,[desired]
    cmp dword ptr [walking],0
    jne 3f
    # La testa precede il busto e conserva parte della rotazione.
    F mulss,xmm0,0.71
3:  ease yaw,3.8
    movss xmm0,[desired]
    subss xmm0,[yaw]
    F minss,xmm0,0.43
    F maxss,xmm0,-0.43
    cmp dword ptr [walking],0
    jne 1f
    cmp qword ptr [idle],12000
    jb 1f
    movss xmm0,[seconds]
    F mulss,xmm0,3.7
    call sinf
    F mulss,xmm0,0.27
1:  ease turn,8.0
    movss xmm0,[goalPitch]
    ease pitch,9.0
    movss xmm0,[seconds]
    F mulss,xmm0,1.85
    call sinf
    F mulss,xmm0,0.010
    cmp qword ptr [idle],650
    ja 2f
    F addss,xmm0,0.043
2:  ease lean,3.0
    add rsp,8
    ret
