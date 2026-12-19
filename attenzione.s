# L'area di lavoro è il rettangolo della finestra attiva. In mancanza di
# coordinate valide rimangono il puntatore e il timer di inattività.
.bss
.balign 8
focusRect:  .skip 16
focusAttr:  .skip 144
watchX:     .skip 4
watchY:     .skip 4
working:    .skip 4
activity:   .skip 4
workUntil:  .skip 8
returnAt:   .skip 8
seed:       .skip 4
.data
speed:      .float 0.56
.text

# Una finestra può sparire tra GetInputFocus e GetWindowAttributes.
gone_window:
    xor eax,eax
    ret

focus_geometry:
    push rbx
    sub rsp,16
    mov dword ptr [focusRect+8],0
    cmp qword ptr [focusID],1
    jbe .geo_done
    mov edi,offset gone_window
    call XSetErrorHandler
    mov rbx,rax
    mov rdi,[dpy]
    mov rsi,[focusID]
    mov edx,offset focusAttr
    call XGetWindowAttributes
    test eax,eax
    jz .restore
    cmp dword ptr [focusAttr+8],96
    jl .restore
    cmp dword ptr [focusAttr+12],64
    jl .restore
    mov rdi,[dpy]
    mov rsi,[focusID]
    mov rdx,[focusAttr+32]
    xor ecx,ecx
    xor r8d,r8d
    mov r9d,offset focusRect
    lea rax,[rsp+8]
    # Due ultimi parametri: y di destinazione e finestra figlia.
    sub rsp,16
    mov qword ptr [rsp],offset focusRect+4
    mov [rsp+8],rax
    call XTranslateCoordinates
    add rsp,16
    test eax,eax
    jz .restore
    mov rax,[focusAttr+8]
    mov [focusRect+8],rax
.restore:
    mov rdi,rbx
    call XSetErrorHandler
.geo_done:
    add rsp,16
    pop rbx
    ret

# Due campioni di attività recente a puntatore fermo. Nessun evento tastiera.
sense_work:
    mov rax,[now]
    sub rax,[lastmotion]
    cmp rax,1100
    jb .clear_work
    cmp qword ptr [idle],580
    ja .quiet
    inc dword ptr [activity]
    cmp dword ptr [activity],2
    jb .quiet
    mov rax,[now]
    add rax,4200
    mov [workUntil],rax
    ret
.quiet:
    cmp qword ptr [idle],1600
    jb 1f
    mov dword ptr [activity],0
1:  ret
.clear_work:
    mov dword ptr [activity],0
    mov qword ptr [workUntil],0
    ret

attention:
    mov rax,[mx]
    mov [watchX],rax
    mov rax,[now]
    cmp rax,[workUntil]
    jae .mouse
    sub rax,[lastmotion]
    cmp rax,2200
    jb .mouse
    cmp dword ptr [focusRect+8],0
    je .approach
    # Il focus influenza la passeggiata solo sullo schermo corrente.
    mov eax,[focusRect+8]
    sar eax,1
    add eax,[focusRect]
    mov edx,eax
    sub edx,[bounds]
    cmp edx,[bounds+8]
    jae .mouse
    mov ecx,[focusRect+12]
    sar ecx,1
    add ecx,[focusRect+4]
    mov edx,ecx
    sub edx,[bounds+4]
    cmp edx,[bounds+12]
    jae .mouse
    cvtsi2ss xmm0,eax
    movss [watchX],xmm0
    cvtsi2ss xmm0,ecx
    movss [watchY],xmm0
.approach:
    cmp dword ptr [working],0
    jne .att_done
    mov dword ptr [working],1
    mov rax,[now]
    cmp rax,[returnAt]
    jb .att_done
    cmp dword ptr [walking],0
    jne .att_done
    mov [nextwalk],rax
    add rax,8500
    mov [returnAt],rax
.att_done:
    ret
.mouse:
    mov dword ptr [working],0
    ret

# Generatore per tempi, direzione e andatura. Restituisce un float in [0,1).
chance:
    imul eax,[seed],1664525
    add eax,1013904223
    mov [seed],eax
    shr eax,8
    cvtsi2ss xmm0,eax
    F mulss,xmm0,0.000000059604644775390625
    ret
schedule_walk:
    sub rsp,8
    call chance
    F mulss,xmm0,16000.0
    cvttss2si eax,xmm0
    add rax,9500
    add rax,[now]
    mov [nextwalk],rax
    add rsp,8
    ret
