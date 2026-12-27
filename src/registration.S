# ATLAS 557.6 x86-64. Keep the original registration order outside this block.
.intel_syntax noprefix
.section .character,"ax"
.global character, character_rpc, controller_rpc, character_map, controller_map
.global character_native, controller_native, voice_lifetime, whisper_arg, yell_arg
character:
# Compact four packed bool declarations using masks from the four generated
# mask setters on this build. Declarations are prepended, last first.
.macro packed name,byte,bit,flags
    mov rdi,[0x615bcb8]
    mov esi,\name
    mov edx,\byte
    mov ecx,\bit
    mov r8,\flags
    xor r9d,r9d
    call make_bool
.endm
    mov rdi,[0x615bcb8]
    mov esi,offset whisper_property
    mov edx,0x1734
    mov ecx,1
    mov r8,0x80000000002020
    xor r9d,r9d
    call make_bool
    packed 0x47c0be4,0x1733,16,0x2000
    packed 0x47c0c28,0x1733,2,0x10000001002000
    packed 0x47c0c70,0x1733,1,0x2014
    packed 0x45f1fb4,0x1732,128,0x2034
    jmp 0x1abed9a

# (outer, name, byte, mask, flags, native). A zero mask denotes UFunction.
make_bool:
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp,0x180
    mov rbx,rdi
    mov r12d,edx
    mov r13d,ecx
    mov r14,r8
    mov r15d,r9d
    lea rdi,[rsp+0x170]
    mov edx,1
    mov ecx,1
    call 0x1ff4cc0
    mov edi,0x44da6c8
    test r13d,r13d
    jz fn_type
    call 0x2086940
    jmp allocate
fn_type:
    call 0x2036050
allocate:
    mov rdi,rax
    mov rsi,rbx
    mov rdx,[rsp+0x170]
    mov ecx,0x45
    xor r8d,r8d
    xor r9d,r9d
    call 0x20b90a0
    mov rbx,rax
    mov rdi,rsp
    call 0x20b9b30
    mov rdi,rbx
    mov rsi,rsp
    xor edx,edx
    test r13d,r13d
    jz construct_rpc
    mov ecx,r12d
    mov r8,r14
    mov r9d,r13d
    push r15
    push 1
    call 0x2085810
    add rsp,16
    jmp destroy_init
construct_rpc:
    mov ecx,0x220cc0
    mov r8d,0xffff
    mov r9d,1
    call 0x20354c0
destroy_init:
    mov rdi,rsp
    call 0x20b9bd0
    mov rax,rbx
    add rsp,0x180
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

character_rpc:
    mov esi,offset whisper
    mov edx,offset do_whisper
    mov eax,0x1ad5ef0
    jmp voice_rpc
controller_rpc:
    mov esi,offset yell
    mov edx,offset do_yell
    mov eax,0x1a02bb0
voice_rpc:
    push rax
    push r12
    push r13
    mov r13d,edx
    mov rdi,rbx
    xor ecx,ecx
    call make_bool
    mov r12,rax
    mov rdi,rax
    mov esi,r13d
    xor edx,edx
    mov ecx,1
    mov r8d,0x80
    mov r9d,1
    call make_bool
    mov rdi,r12
    mov rax,[rdi]
    call [rax+0x248]
    mov rdi,r12
    xor esi,esi
    call 0x200d2d0
    mov rcx,[rbx+0x38]
    mov [r12+0x28],rcx
    mov [rbx+0x38],r12
    pop r13
    pop r12
    pop rax
    jmp rax

character_map:
    push r14
    call 0x1ad5ef0
    jmp voice_map
controller_map:
    push r14
    call 0x1a02bb0
voice_map:
    mov r14,rax
    mov rdi,[rax+0x28]
    mov [rbp-0x30],rdi
    call 0x20b05c0
    mov [rbp-0x28],rax
    mov [rbp-0x178],r15
    mov [rbp-0x170],r12
    lea rsi,[rbp-0x178]
    xor edx,edx
    mov rdi,rbx
    call 0x18ec670
    mov rax,r14
    pop r14
    ret

character_native:
    push rdi
    call 0x202afc0
    pop rdi
    mov esi,offset whisper_ascii
    mov edx,offset whisper_arg
    xor ecx,ecx
    jmp 0x202afc0
controller_native:
    push rdi
    call 0x202afc0
    pop rdi
    mov esi,offset yell_ascii
    mov edx,offset yell_arg
    xor ecx,ecx
    jmp 0x202afc0

.include "voice_state.S"

# GetLifetimeReplicatedProps after bIsLockedOn. Resolve by name.
voice_lifetime:
    push rbx
    push r15
    sub rsp,24
    mov rdi,rsp
    mov esi,offset whisper_property
    mov edx,1
    mov ecx,1
    call 0x1ff4cc0
    mov rdi,[0x615bcb8]
    mov rsi,[rsp]
    call 0x7f07e0
    movzx ebx,word ptr [rax+0x40]
    mov rax,[r13]
    movsxd r15,dword ptr [r13+8]
    xor ecx,ecx
check_index:
    cmp ecx,r15d
    jae append_index
    cmp word ptr [rax+rcx*8],bx
    je lifetime_done
    inc ecx
    jmp check_index
append_index:
    lea edi,[r15+1]
    mov [r13+8],edi
    mov esi,[r13+12]
    cmp r15d,esi
    jl store_index
    mov edx,8
    call 0x1e0e6b0
    mov [r13+12],eax
    movsxd rsi,eax
    shl rsi,3
    mov rdi,[r13]
    xor edx,edx
    call 0x1e19060
    mov [r13],rax
store_index:
    bts rbx,32
    mov [rax+r15*8],rbx
lifetime_done:
    add rsp,24
    pop r15
    pop rbx
    mov al,byte ptr [0x6119a90]
    ret

whisper_ascii: .asciz "ServerSetWhispering"
yell_ascii: .asciz "ServerSetYelling"
.balign 4
# bIsWhispering
whisper_property: .long 98,73,115,87,104,105,115,112,101,114,105,110,103,0
# ServerSetWhispering
whisper: .long 83,101,114,118,101,114,83,101,116,87,104,105,115,112,101,114,105,110,103,0
# ServerSetYelling
yell: .long 83,101,114,118,101,114,83,101,116,89,101,108,108,105,110,103,0
# bDoWhisper
do_whisper: .long 98,68,111,87,104,105,115,112,101,114,0
# bYelling
do_yell: .long 98,89,101,108,108,105,110,103,0

.include "lifetime.S"
