# Umarell — desktop animato per Linux, x86-64 System V, GAS Intel.
.intel_syntax noprefix
.macro F op,reg,value
    .pushsection .rodata
    .balign 4
.Lf\@: .float \value
    .popsection
    \op \reg,[.Lf\@]
.endm
.include "disegno.s"
.include "movimento.s"
.include "demo.s"
.include "sessione.s"
.include "attenzione.s"
.include "portale.s"

.set ARGB,0x16362004
.section .rodata
shot: .asciz "--shot"
help: .asciz "Uso: ./umarell | ./umarell --shot file.png [gradi] [colore 0..4] | ./umarell --test | ./umarell --demo > video.bgra | ./umarell --portal > portal.bgra"
.text
surface:
    mov edi,W
    mov esi,H
    mov edx,ARGB
    mov ecx,offset pixels
    mov r8d,W*4
    jmp SDL_CreateSurfaceFrom

.globl main
main:
    push rbx
    push r12
    push r13
    mov ebx,edi
    mov r12,rsi
    call shadow
    F movss,xmm0,-0.93
    movss [yaw],xmm0
    cmp ebx,1
    je .live
    mov rdi,[r12+8]
    mov esi,offset shot
    call strcmp
    test eax,eax
    jnz .other
    cmp ebx,3
    jl .usage
    je .save
    mov rdi,[r12+24]
    call atoi
    cvtsi2ss xmm0,eax
    F mulss,xmm0,0.017453293
    movss [yaw],xmm0
    cmp ebx,5
    jl .save
    mov rdi,[r12+32]
    call atoi
    cmp eax,NC
    jae .usage
    mov [color],eax
.save:
    call draw
    call surface
    test rax,rax
    jz .error
    mov r13,rax
    mov rdi,rax
    mov rsi,[r12+16]
    call SDL_SavePNG
    movzx ebx,al
    mov rdi,r13
    call SDL_DestroySurface
    test ebx,ebx
    jz .error
    xor eax,eax
    jmp .done
.error:
    call SDL_GetError
    mov rdi,rax
    call puts
    mov eax,1
    jmp .done
.other:
    mov rdi,[r12+8]
    mov esi,offset demoarg
    call strcmp
    test eax,eax
    jnz 1f
    call demo
    jmp .done
1:  mov rdi,[r12+8]
    mov esi,offset gatearg
    call strcmp
    test eax,eax
    jnz 1f
    call gate_demo
    jmp .done
1:
    mov rdi,[r12+8]
    mov esi,offset testarg
    call strcmp
    test eax,eax
    jnz .usage
    mov dword ptr [testmode],1
.live:
    rdtsc
    mov [seed],eax
    call session_init
    mov edi,offset hint
    mov esi,offset x11
    call SDL_SetHint
    mov edi,offset bypass
    mov esi,offset zero
    call SDL_SetHint
    mov edi,0x20
    call SDL_Init
    test al,al
    jnz 1f
    mov edi,offset noDisplay
    call puts
    jmp .error
1:
    call place
    cmp dword ptr [testmode],0
    je 2f
    call test_destination
2:  cmp dword ptr [monID],0
    je .error
    call calc_size
    call place
    mov edi,offset title
    mov esi,[width]
    add esi,esi
    mov edx,[height]
    mov ecx,0xc0030018        # trasparente, nascosta, senza focus o bordi
    call SDL_CreateWindow
    test rax,rax
    jz .error
    mov [win],rax
    mov rdi,rax
    xor esi,esi
    call SDL_CreateRenderer
    test rax,rax
    jz .error
    mov [ren],rax
    mov rdi,rax
    mov esi,ARGB
    mov edx,1
    mov ecx,W*2
    mov r8d,H
    call SDL_CreateTexture
    test rax,rax
    jz .error
    mov [tex],rax
    mov rdi,rax
    mov esi,1
    call SDL_SetTextureBlendMode
    mov rdi,[win]
    call SDL_GetWindowProperties
    mov ebx,eax
    mov edi,ebx
    mov esi,offset propd
    xor edx,edx
    call SDL_GetPointerProperty
    test rax,rax
    jz .error
    mov [dpy],rax
    mov edi,ebx
    mov esi,offset propw
    xor edx,edx
    call SDL_GetNumberProperty
    test rax,rax
    jz .error
    mov [xid],rax
    mov rdi,[dpy]
    mov rsi,rax
    mov edx,512
    mov ecx,offset attrs
    mov dword ptr [attrs+88],1  # override_redirect come in acquario
    call XChangeWindowAttributes
    call passthrough
    call move
    call draw
    call present
    mov rdi,[win]
    call SDL_ShowWindow
    test al,al
    jz .error
    call passthrough
    call raise_overlay
    call make_tray
    mov edi,offset bus
    call sd_bus_open_user
    test eax,eax
    js .loop
    mov rdi,[bus]
    mov esi,60000
    call sd_bus_set_method_call_timeout
.loop:
    mov edi,offset event
    call SDL_PollEvent
    test al,al
    jz .frame
    cmp dword ptr [event],0x100
    je .quit
    mov eax,[event]
    and eax,0xffffff00
    cmp eax,0x100
    jne .loop
    mov dword ptr [reposition],1
    jmp .loop
.frame:
    cmp dword ptr [finished],0
    jne .quit
    cmp dword ptr [paused],0
    je 1f
    mov edi,90
    call SDL_Delay
    jmp .loop
1:  cmp dword ptr [reposition],0
    je 2f
    mov dword ptr [reposition],0
    call place
    call calc_size
    call place
    mov rdi,[win]
    mov esi,[width]
    add esi,esi
    mov edx,[height]
    call SDL_SetWindowSize
    call passthrough
2:  call update
    call move
    mov rax,[now]
    cmp rax,[raiseAt]
    jb 3f
    add rax,2200
    mov [raiseAt],rax
    call raise_overlay
3:  call draw
    call present
    cmp dword ptr [testmode],0
    je .delay
    inc dword ptr [frames]
    cmp dword ptr [frames],6
    jne 4f
    call cb_walk
4:  cmp dword ptr [frames],24
    jne 5f
    call cb_color
    call cb_size
5:  cmp dword ptr [frames],190
    jb .delay
    cmp dword ptr [testGoal],0
    je 6f
    mov eax,[testGoal]
    cmp eax,[monID]
    je 6f
    or dword ptr [failure],4
6:  call report
    jmp .quit
.delay:
    call SDL_GetTicks
    sub rax,[now]
    mov edi,33
    cmp dword ptr [phase],0
    jne 1f
    cmp qword ptr [idle],12000
    jb 1f
    mov edi,64
1:  sub edi,eax
    jle .loop
    call SDL_Delay
    jmp .loop
.quit:
    mov rdi,[bus]
    call sd_bus_unref
    mov rdi,[tray]
    test rdi,rdi
    jz 1f
    call SDL_DestroyTray
1:  mov rdi,[tex]
    call SDL_DestroyTexture
    mov rdi,[ren]
    call SDL_DestroyRenderer
    mov rdi,[win]
    call SDL_DestroyWindow
    call SDL_Quit
    mov eax,[failure]
    jmp .done
.usage:
    mov edi,offset help
    call puts
    mov eax,2
.done:
    pop r13
    pop r12
    pop rbx
    ret

.section .rodata
title: .asciz "Umarell"
testarg: .asciz "--test"
hint: .asciz "SDL_VIDEO_DRIVER"
x11: .asciz "x11"
bypass: .asciz "SDL_VIDEO_X11_NET_WM_BYPASS_COMPOSITOR"
zero: .asciz "0"
propd: .asciz "SDL.window.x11.display"
propw: .asciz "SDL.window.x11.window"
lbl_walk: .asciz "Fai due passi"
lbl_monitor: .asciz "Cambia monitor"
lbl_color: .asciz "Cambia colore"
lbl_size: .asciz "Cambia dimensione"
lbl_pause: .asciz "Pausa caffè"
lbl_resume: .asciz "Torna al cantiere"
lbl_exit: .asciz "Esci"
no_tray: .asciz "Menu non disponibile. Per uscire usa Ctrl+C o pkill -x umarell."
status: .asciz "Test: %d fotogrammi, monitor %d, menu %d, timer GNOME %d, rettangoli di input %d\n"
sizes: .float 0.175,0.235,0.12
.bss
.balign 16
event: .skip 128
attrs: .skip 128
win: .skip 8
ren: .skip 8
tex: .skip 8
dpy: .skip 8
xid: .skip 8
tray: .skip 8
pause_entry: .skip 8
raiseAt: .skip 8
width: .skip 4
height: .skip 4
sizeidx: .skip 4
paused: .skip 4
finished: .skip 4
testmode: .skip 4
frames: .skip 4
failure: .skip 4
.text
calc_size:
    mov eax,[sizeidx]
    cvtsi2ss xmm0,dword ptr [bounds+12]
    mulss xmm0,[sizes+rax*4]
    F maxss,xmm0,120.0
    F minss,xmm0,576.0
    cvtss2si eax,xmm0
    mov [height],eax
    F mulss,xmm0,0.666667
    cvtss2si eax,xmm0
    mov [width],eax
    ret
move:
    mov rdi,[dpy]
    mov rsi,[xid]
    cvtss2si edx,[centerX]
    cmp dword ptr [phase],0
    je 1f
    cvtss2si edx,[anchor]
1:  sub edx,[width]
    mov ecx,[ground]
    jmp XMoveWindow
raise_overlay:
    push rbx
    mov rdi,[dpy]
    mov rsi,[xid]
    call XRaiseWindow
    mov rdi,[dpy]
    pop rbx
    jmp XFlush
# Regione vuota anche in corrispondenza della figura.
passthrough:
    push rbx
    mov rdi,[dpy]
    xor esi,esi
    xor edx,edx
    call XFixesCreateRegion
    mov rbx,rax
    mov rdi,[dpy]
    mov rsi,[xid]
    mov edx,2
    xor ecx,ecx
    xor r8d,r8d
    mov r9,rbx
    call XFixesSetWindowShapeRegion
    mov rdi,[dpy]
    mov rsi,rbx
    pop rbx
    jmp XFixesDestroyRegion
present:
    push rbx
    call compose
    mov rdi,[tex]
    xor esi,esi
    mov edx,offset canvas
    mov ecx,W*8
    call SDL_UpdateTexture
    mov rdi,[ren]
    xor esi,esi
    xor edx,edx
    xor ecx,ecx
    xor r8d,r8d
    call SDL_SetRenderDrawColor
    mov rdi,[ren]
    call SDL_RenderClear
    mov rdi,[ren]
    mov rsi,[tex]
    xor edx,edx
    xor ecx,ecx
    call SDL_RenderTexture
    cmp dword ptr [testmode],0
    je 1f
    cmp dword ptr [frames],12
    jne 1f
    call check_pixels
1:  mov rdi,[ren]
    pop rbx
    jmp SDL_RenderPresent

.macro item label,callback
    mov rdi,rbx
    mov esi,-1
    mov edx,offset \label
    mov ecx,1
    call SDL_InsertTrayEntryAt
    mov rdi,rax
    mov esi,offset \callback
    xor edx,edx
    call SDL_SetTrayEntryCallback
.endm
make_tray:
    push rbx
    push r12
    push r13
    call surface
    mov r12,rax
    mov rdi,rax
    mov esi,64
    mov edx,64
    mov ecx,1
    call SDL_ScaleSurface
    mov r13,rax
    mov rdi,rax
    mov esi,offset title
    call SDL_CreateTray
    mov [tray],rax
    mov rdi,r13
    call SDL_DestroySurface
    mov rdi,r12
    call SDL_DestroySurface
    mov rdi,[tray]
    test rdi,rdi
    jz .notray
    call SDL_CreateTrayMenu
    test rax,rax
    jz .notray
    mov rbx,rax
    item lbl_walk,cb_walk
    item lbl_monitor,cb_monitor
    item lbl_color,cb_color
    item lbl_size,cb_size
    mov rdi,rbx
    mov esi,-1
    mov edx,offset lbl_pause
    mov ecx,1
    call SDL_InsertTrayEntryAt
    mov [pause_entry],rax
    mov rdi,rax
    mov esi,offset cb_pause
    xor edx,edx
    call SDL_SetTrayEntryCallback
    item lbl_exit,cb_exit
    jmp .trayend
.notray:
    mov edi,offset no_tray
    call puts
.trayend:
    pop r13
    pop r12
    pop rbx
    ret
cb_exit:
    mov dword ptr [finished],1
    ret
cb_color:
    inc dword ptr [color]
    cmp dword ptr [color],NC
    jb 1f
    mov dword ptr [color],0
1:  ret
cb_walk:
    mov dword ptr [walkNow],1
    ret
cb_monitor:
    cmp dword ptr [phase],0
    jne 1f
    mov eax,[candidate]
    mov [manual],eax
    mov dword ptr [candidate],0
    mov ecx,[monitor]
    inc ecx
    jmp enter_gate
1:  ret
cb_size:
    inc dword ptr [sizeidx]
    cmp dword ptr [sizeidx],3
    jb 1f
    mov dword ptr [sizeidx],0
1:  mov dword ptr [reposition],1
    ret
cb_pause:
    push rbx
    xor dword ptr [paused],1
    mov rdi,[win]
    jz .resume
    call SDL_HideWindow
    mov esi,offset lbl_resume
    jmp .label
.resume:
    mov dword ptr [candidate],0
    call SDL_ShowWindow
    call passthrough
    mov esi,offset lbl_pause
.label:
    mov rdi,[pause_entry]
    pop rbx
    jmp SDL_SetTrayEntryLabel
# Verifica nel nostro framebuffer che angolo e busto abbiano alfa 0 e 255.
check_pixels:
    push rbx
    mov rdi,[ren]
    xor esi,esi
    call SDL_RenderReadPixels
    test rax,rax
    jz .bad
    mov rbx,rax
    mov rdi,rax
    mov esi,ARGB
    call SDL_ConvertSurface
    mov rdi,rbx
    mov rbx,rax
    call SDL_DestroySurface
    test rbx,rbx
    jz .bad
    mov rdi,[rbx+24]
    mov eax,[rbx+12]
    shr eax,1
    imul eax,[rbx+16]
    mov ecx,[rbx+8]
    shr ecx,1
    lea rax,[rax+rcx*4]
    cmp byte ptr [rdi+3],0
    jne .badframe
    cmp byte ptr [rdi+rax+3],255
    je .goodframe
.badframe:
    mov dword ptr [failure],2
.goodframe:
    mov rdi,rbx
    pop rbx
    jmp SDL_DestroySurface
.bad:
    mov dword ptr [failure],2
    pop rbx
    ret
# Punto simulato nel secondo schermo. Il cursore reale resta fermo.
.bss
testGoal: .skip 4
testPoint: .skip 8
.text
test_destination:
    push rbx
    sub rsp,16
    mov rdi,rsp
    call SDL_GetDisplays
    test rax,rax
    jz 2f
    mov rbx,rax
    cmp dword ptr [rsp],2
    jb 1f
    mov edi,[rbx+4]
    mov rsi,rsp
    call SDL_GetDisplayBounds
    test al,al
    jz 1f
    mov eax,[rbx+4]
    mov [testGoal],eax
    mov eax,[rsp+8]
    shr eax,1
    add eax,[rsp]
    cvtsi2ss xmm0,eax
    movss [testPoint],xmm0
    mov eax,[rsp+12]
    shr eax,1
    add eax,[rsp+4]
    cvtsi2ss xmm0,eax
    movss [testPoint+4],xmm0
1:  mov rdi,rbx
    call SDL_free
2:  add rsp,16
    pop rbx
    ret

report:
    sub rsp,24
    mov dword ptr [rsp],-1
    mov rdi,[dpy]
    mov rsi,[xid]
    mov edx,2
    mov rcx,rsp
    lea r8,[rsp+4]
    call XShapeGetRectangles
    test rax,rax
    jz 1f
    mov rdi,rax
    call XFree
1:  mov edi,offset status
    mov esi,[frames]
    mov edx,[monitor]
    inc edx
    xor ecx,ecx
    cmp qword ptr [tray],0
    setne cl
    xor r8d,r8d
    cmp qword ptr [bus],0
    setne r8b
    mov r9d,[rsp]
    test r9d,r9d
    setne al
    or [failure],al
    xor eax,eax
    call printf
    add rsp,24
    ret
.section .note.GNU-stack,"",@progbits
