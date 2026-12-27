# Numeric diagnostics on stdout for the Linux character lifetime list.
# The caller's r13 is OutLifetimeProps, rbp-0x38 is the character.
# Never write to the character. Exercise UBoolProperty on scratch bytes only.
.global character_audit
character_audit:
    sub rsp,0x500
    mov rax,[0x615bcb8]
    cmp dword ptr [rax+240],176
    jne audit_done
    mov rax,[rax+232]
    mov r12,[rax+80*16]
    cmp qword ptr [r12],0x48d4828
    jne audit_done
    cmp dword ptr [r12+76],0x1734
    jne audit_done
    cmp dword ptr [r12+112],0x01010001
    jne audit_done
    mov rax,0x4546494c534c5441
    mov [rsp],rax
    mov rax,[rbp-0x38]
    movzx eax,byte ptr [rax+0x1734]
    mov [rsp+8],eax
    mov dword ptr [rsp+12],0
    # Scratch archive. Only the SerializeBits slot is used by this build.
    lea rax,[rsp+0x470]
    mov [rsp+0x440],rax
    mov qword ptr [rsp+0x470+0x48],offset one_bit
    mov qword ptr [rsp+0x458],0x5aa55aa5
    mov dword ptr [rsp+0x45c],0x5aa55aa5
    xor ebx,ebx
audit_bit:
    mov dword ptr [rsp+0x448],-1
    mov rdi,r12
    lea rsi,[rsp+0x440]
    xor edx,edx
    lea rcx,[rsp+0x45b]
    xor r8d,r8d
    call 0x2086800
    test al,al
    je audit_done
    mov eax,[rsp+0x448]
    mov [rsp+16+rbx*4],eax
    mov rax,[rsp+0x458]
    mov [rsp+24+rbx*8],rax
    inc ebx
    cmp ebx,2
    jb audit_bit
    # Only numeric index / condition pairs, no memory addresses or actor names.
    mov edx,[r13+8]
    cmp edx,240
    ja audit_done
    test edx,edx
    jz audit_done
    mov [rsp+12],edx
    mov rsi,[r13]
    xor ecx,ecx
audit_rows:
    mov ax,[rsi+rcx*8]
    mov [rsp+40+rcx*4],ax
    mov ax,[rsi+rcx*8+4]
    mov [rsp+42+rcx*4],ax
    inc ecx
    cmp ecx,edx
    jb audit_rows
    lea edx,[rdx*4+40]
    mov rsi,rsp
    mov edi,1
    mov eax,1
    syscall
audit_done:
    add rsp,0x500
    add rsp,0x18
    pop rbx
    jmp 0xf77ea7
one_bit:
    movzx eax,byte ptr [rsi]
    mov [rdi+8],ax
    mov [rdi+10],dx
    xor byte ptr [rsi],1
    ret
