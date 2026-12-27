# Server voice state for the two registered RPCs.
# Self and the operation survive both engine argument readers.
whisper_arg:
    xor eax,eax
    jmp voice_read
yell_arg:
    mov eax,1
voice_read:
    push rbx
    sub rsp,32
    mov rbx,rsi
    mov [rsp+8],rdi
    mov [rsp+16],eax
    mov dword ptr [rsp],0
    mov rdi,rbx
    cmp qword ptr [rbx+0x20],0
    je compiled
    mov rsi,[rbx+0x18]
    mov rdx,rsp
    call 0x20a8710
    inc qword ptr [rbx+0x20]
    jmp voice_apply
compiled:
    mov rdx,[rbx+0x80]
    mov rax,[rdx+0x28]
    mov [rbx+0x80],rax
    mov rsi,rsp
    call 0x20a8750
voice_apply:
    mov rbx,[rsp+8]
    xor eax,eax
    cmp byte ptr [rsp],0
    setne al
    cmp dword ptr [rsp+16],0
    jne voice_yell
    xor al,[rbx+0x1734]
    test al,1
    jz voice_done
    xor byte ptr [rbx+0x1734],1
    lea rdi,[rsp+24]
    mov esi,offset whisper_property
    mov edx,1
    mov ecx,1
    call 0x1ff4cc0
    mov rsi,[rsp+24]
    xor edx,edx
    mov rdi,rbx
    call 0x28ef840
    jmp voice_done
voice_yell:
    # Reserved byte between the two GPS flags and CurrentPlayerCharacterLocation.
    or al,2  # distinguish an explicit false from a client with no request yet
    mov [rbx+0x105a],al
voice_done:
    add rsp,32
    pop rbx
    ret

# The existing tick already applies the start cost and per-second cost.
# Supply the player controller state to its predicate. Keep other controllers
# on the original voice mode test. No change to the amounts or tick rate.
.global yelling_tick
yelling_tick:
    push rax
    push rcx
    push rdx
    mov rax,[r14+0x4a8]
    test rax,rax
    jz prior_mode
    mov rcx,[rax+0x10]
    mov edx,48
walk_parent:
    test rcx,rcx
    jz prior_mode
    cmp rcx,[0x615a430]
    je player_voice
    mov rcx,[rcx+0x30]
    dec edx
    jnz walk_parent
prior_mode:
    cmp dword ptr [r14+0x13f0],2
    jmp voice_resume
player_voice:
    test byte ptr [rax+0x105a],2
    jz prior_mode
    cmp byte ptr [rax+0x105a],3
voice_resume:
    pop rdx
    pop rcx
    pop rax
    jne 0xf6e8fd
    jmp 0xf6e86a
