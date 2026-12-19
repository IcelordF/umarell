/* unsigned dwell(State *state, uint64_t now_ms, unsigned pointer, unsigned current)
 * State = { uint64_t last, since; uint32_t candidate; }
 * Un cambio di schermo o una pausa nei campioni riavviano il conteggio.
 */
.text
#ifdef __APPLE__
.globl _dwell
_dwell:
#else
.globl dwell
dwell:
#endif
#if defined(__aarch64__) || defined(__arm64__)
    ldr x4,[x0]
    str x1,[x0]
    sub x4,x1,x4
    cmp x4,500
    b.hi 1f
    ldr w4,[x0,16]
    cmp w4,w2
    b.ne 1f
    cmp w2,w3
    b.eq 2f
    ldr x4,[x0,8]
    sub x1,x1,x4
    cmp x1,2000
    b.lo 2f
    mov w0,w2
    ret
1:  str x1,[x0,8]
    str w2,[x0,16]
2:  mov w0,0
    ret
#else
.intel_syntax noprefix
#ifndef _WIN32
    /* System V -> registri volatili di Win64 */
    mov r9d,ecx
    mov r8d,edx
    mov rdx,rsi
    mov rcx,rdi
#endif
    mov rax,rdx
    sub rax,[rcx]
    mov [rcx],rdx
    cmp rax,500
    ja 1f
    cmp r8d,[rcx+16]
    jne 1f
    cmp r8d,r9d
    je 2f
    mov rax,rdx
    sub rax,[rcx+8]
    cmp rax,2000
    jb 2f
    mov eax,r8d
    ret
1:  mov [rcx+8],rdx
    mov [rcx+16],r8d
2:  xor eax,eax
    ret
#endif
#ifdef __ELF__
.section .note.GNU-stack,"",@progbits
#endif
