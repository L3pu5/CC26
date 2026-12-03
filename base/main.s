# A
.intel_syntax noprefix

.global _start

_start:
    mov rax, 0x3c
    mov rdi, 0
    syscall
    