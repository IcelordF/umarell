# Prima di SDL_Init. Per i lanci locali senza ambiente grafico chiedi al
# gestore di sessione dell'utente i valori esportati dal desktop corrente.
.section .rodata
runtimeName: .asciz "XDG_RUNTIME_DIR"
runtimeFmt:  .asciz "/run/user/%u"
displayName: .asciz "DISPLAY"
authName:    .asciz "XAUTHORITY"
busName:     .asciz "DBUS_SESSION_BUS_ADDRESS"
manager:     .asciz "org.freedesktop.systemd1"
managerPath: .asciz "/org/freedesktop/systemd1"
managerIf:   .asciz "org.freedesktop.systemd1.Manager"
envProp:     .asciz "Environment"
noDisplay:   .asciz "Umarell: impossibile aprire X11/XWayland. Avvia ./umarell dal terminale del desktop, con accesso alla sessione grafica."
.bss
runtimePath: .skip 40
.text

# rdi = nome. Considera assente anche una variabile impostata a stringa vuota.
env_value:
    sub rsp,8
    call getenv
    add rsp,8
    test rax,rax
    jz 1f
    cmp byte ptr [rax],0
    jne 1f
    xor eax,eax
1:  ret

# Copia una sola variabile dalla lista in r12. Non sovrascrivere valori
# espliciti del chiamante. Il puntatore restituito rimane nella lista.
from_session:
    push rbx
    push r13
    push r14
    mov rbx,rdi
    call strlen
    mov r13,rax
    mov r14,r12
1:  mov rdi,[r14]
    test rdi,rdi
    jz 3f
    mov rsi,rbx
    mov rdx,r13
    call strncmp
    mov rdi,[r14]
    add r14,8
    test eax,eax
    jnz 1b
    cmp byte ptr [rdi+r13],61
    jne 1b
    lea r14,[rdi+r13+1]
    mov rdi,rbx
    call env_value
    test rax,rax
    jnz 2f
    mov rdi,rbx
    mov rsi,r14
    mov edx,1
    call setenv
2:  mov rax,r14
    jmp 4f
3:  xor eax,eax
4:  pop r14
    pop r13
    pop rbx
    ret

session_init:
    push rbx
    push r12
    sub rsp,24
    mov edi,offset runtimeName
    call env_value
    test rax,rax
    jnz 1f
    call getuid
    mov ecx,eax
    mov edi,offset runtimePath
    mov esi,40
    mov edx,offset runtimeFmt
    xor eax,eax
    call snprintf
    mov edi,offset runtimePath
    mov esi,1
    call access
    test eax,eax
    jnz 1f
    mov edi,offset runtimeName
    mov esi,offset runtimePath
    mov edx,1
    call setenv
1:  mov edi,offset displayName
    call env_value
    mov rbx,rax
    test rax,rax
    jz 2f
    mov edi,offset authName
    call env_value
    test rax,rax
    jz 2f
    mov edi,offset busName
    call env_value
    test rax,rax
    jnz .session_done
2:  lea rdi,[rsp+8]
    call sd_bus_open_user
    test eax,eax
    js .session_done
    mov rdi,[rsp+8]
    mov esi,500000
    call sd_bus_set_method_call_timeout
    mov rdi,[rsp+8]
    mov esi,offset manager
    mov edx,offset managerPath
    mov ecx,offset managerIf
    mov r8d,offset envProp
    xor r9d,r9d
    lea rax,[rsp+16]
    mov [rsp],rax
    call sd_bus_get_property_strv
    test eax,eax
    js .session_close
    mov r12,[rsp+16]
    test r12,r12
    jz .session_close
    mov edi,offset busName
    call from_session
    mov edi,offset displayName
    call from_session
    test rax,rax
    jz .session_free
    test rbx,rbx
    jz 3f
    # Un DISPLAY esplicito diverso (es. inoltro SSH) ha la propria autorità.
    mov rdi,rbx
    mov rsi,rax
    call strcmp
    test eax,eax
    jnz .session_free
3:  mov edi,offset authName
    call from_session
.session_free:
    mov rbx,r12
4:  mov rdi,[rbx]
    test rdi,rdi
    jz 5f
    call free
    add rbx,8
    jmp 4b
5:  mov rdi,r12
    call free
.session_close:
    mov rdi,[rsp+8]
    call sd_bus_unref
.session_done:
    add rsp,24
    pop r12
    pop rbx
    ret
