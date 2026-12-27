# Server voice state for the two registered RPCs.
# Self and the operation survive both engine argument readers.
# UFunction dispatch treats bit 0 of a member pointer as a virtual-method tag.
# Both native entry points must be even, independently of the preceding code.
.balign 2,0x90
whisper_arg:
    xor eax,eax
    jmp voice_read
.balign 2,0x90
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
    mov [rbx+0x105a],al
voice_done:
    add rsp,32
    pop rbx
    ret

# Both normal authority paths in AShooterPlayerController::TickActor enter
# here with RBX = self. The disconnect and non-authority paths bypass this.
# Linux's FWeakObjectPtr::Get rejects stale serials, unreachable and
# pending-kill objects. Apply the same dead-character check as the getter.
.global controller_tick
controller_tick:
    lea rdi,[rbx+0x10fc]
    call 0x20c0b20
    test rax,rax
    jz controller_resume
    test byte ptr [rax+0x8f0],0x20
    jnz controller_resume
    mov cl,[rbx+0x105a]
    mov [rax+0x1735],cl
controller_resume:
    jmp 0x1191066

# The no-controller path resets the local yell byte alongside the engine's
# existing voice flags. Replay the displaced store, then resume at the latch.
.global clear_yell
clear_yell:
    mov byte ptr [r14+0x1735],0
    mov byte ptr [r14+0x13f4],0
    jmp 0xf6e6d1
