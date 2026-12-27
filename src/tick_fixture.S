# Link small slices of the user's verified local image at their original addresses.
# The test uses synthetic actors and a status component that counts debits.
.intel_syntax noprefix
.macro slice va, limit
    .incbin "verified.bin",(\va-0x400000),(\limit-\va)
.endm
.section .dispatch,"ax"
dispatch:
    slice 0x1190e91,0x1190eb2
    jmp done_tick                    # disconnect path
    .org 0x1191066-0x1190e91
done_tick:
    add rsp,8
    ret
.section .handlers,"ax"
    slice 0x1abe688,0x1abed9a

# Capture the actual member pointers from the two registration functions.
# The registrar, frame reader and multicast are local test doubles.
.section .registrar,"ax"
    mov [rdi+0xb8],rdx
    mov [rdi+0xc0],rcx
    ret
.section .invoke,"ax"
invoke:
    slice 0x2035796,0x20357bc
    jmp after_invoke
.section .reader,"ax"
    movzx eax,byte ptr [requested]
    mov [rdx],eax
    ret
.section .make_name,"ax"
    mov qword ptr [rdi],123
    ret
.section .multicast,"ax"
    cmp rdi,offset pawn
    jne fail
    cmp rsi,123
    jne fail
    inc byte ptr [notified]
    ret
.section .resolver,"ax"
    slice 0x20c0b20,0x20c0b6d
.section .tick,"ax"
    slice 0xf6e6c9,0xf6e6d9
    jmp done_charge
    .org 0xf6e84e-0xf6e6c9
charge:
    slice 0xf6e84e,0xf6e8fd
done_charge:
    add rsp,8
    ret
.section .amount,"a"
    slice 0x4530ce4,0x4530ce8
.section .rate,"a"
    slice 0x4546c48,0x4546c4c
.section .objects,"aw"
    .quad chunks
    .zero 12
    .long 1
.data
chunks: .quad slots
slots: .quad pawn
    .long 1234,0
status: .quad vtable
vtable: .zero 0x460
    .quad debit
control_table: .zero 0x1168
    .quad connected
.bss
.balign 16
pawn: .zero 0x1740
control: .zero 0x1108
accum: .zero 4
calls: .zero 4
valid: .zero 1
requested: .zero 1
notified: .zero 1
.balign 16
frame: .zero 0x90
whisper_fn: .zero 0xc8
yell_fn: .zero 0xc8
.text
.macro register object, native, expected
    mov rdi,offset \object
    xor edx,edx
    xor ecx,ecx
    mov eax,offset \native
    call rax
    mov rax,[\object+0xb8]
    cmp rax,offset \expected
    jne fail
    test al,1
    jnz fail
    cmp qword ptr [\object+0xc0],0
    jne fail
.endm
.macro request object, owner, state
    mov r13,offset \object
    mov r12,offset \owner
    mov r15,offset frame
    mov byte ptr [requested],\state
    mov qword ptr [r15+0x20],1
    call enter_invoke
    cmp qword ptr [r15+0x20],2
    jne fail
.endm
enter_invoke:
    sub rsp,8
    jmp invoke
after_invoke:
    add rsp,8
    ret
connected:
    mov al,[valid]
    ret
debit:
    cmp rdi,offset status
    jne fail
    cmp esi,1
    jne fail
    addss xmm0,[accum]
    movss [accum],xmm0
    inc dword ptr [calls]
    ret
controller_tick:
    sub rsp,8
    jmp dispatch
character_tick:
    sub rsp,8
    jmp charge
.macro check state, count, sum
    cmp byte ptr [r14+0x1735],\state
    jne fail
    cmp byte ptr [r14+0x1734],0xa5
    jne fail
    cmp dword ptr [calls],\count
    jne fail
    cmp dword ptr [accum],\sum
    jne fail
.endm
.global _start
_start:
    mov rbp,rsp
    sub rsp,80
    mov dword ptr [rbp-0x40],0x3f000000    # half a second
    mov rbx,offset control
    mov r14,offset pawn
    mov qword ptr [rbx],offset control_table
    mov dword ptr [rbx+0x1100],1234
    mov [r14+0x4a8],rbx
    mov qword ptr [r14+0xd58],offset status
    register whisper_fn,character_native,whisper_arg
    register yell_fn,controller_native,yell_arg
    mov byte ptr [r14+0x1734],0xa4
    request whisper_fn,pawn,1
    request whisper_fn,pawn,1
    cmp byte ptr [r14+0x1734],0xa5
    jne fail
    cmp byte ptr [notified],1
    jne fail
    request whisper_fn,pawn,0
    cmp byte ptr [r14+0x1734],0xa4
    jne fail
    cmp byte ptr [notified],2
    jne fail
    request whisper_fn,pawn,1
    cmp byte ptr [notified],3
    jne fail
    mov dword ptr [r14+0x13f0],2
    call controller_tick
    call character_tick
    check 0,0,0                          # no request, even in old mode 2
    mov dword ptr [r14+0x13f0],0
    request yell_fn,control,1
    call character_tick
    check 0,0,0                          # waits for controller tick
    inc dword ptr [rbx+0x1100]
    call controller_tick
    check 0,0,0                          # stale serial
    dec dword ptr [rbx+0x1100]
    mov byte ptr [r14+9],0x40
    call controller_tick
    check 0,0,0                          # pending kill
    mov byte ptr [r14+9],1
    call controller_tick
    check 0,0,0                          # unreachable
    mov byte ptr [r14+9],0
    mov byte ptr [r14+0x8f0],0x20
    call controller_tick
    check 0,0,0                          # dead
    mov byte ptr [r14+0x8f0],0
    mov byte ptr [rbx+0x850],1
    call controller_tick
    check 0,0,0                          # disconnect branch
    mov byte ptr [valid],1
    call controller_tick
    call character_tick
    check 1,2,0xc1300000                 # -10 - 2 * 0.5 = -11
    mov dword ptr [rbp-0x40],0x3e800000  # quarter of a second
    call character_tick
    check 1,3,0xc1380000                 # -11.5
    mov byte ptr [rbx+0x850],0
    request yell_fn,control,0
    call controller_tick
    call character_tick
    check 0,3,0xc1380000                 # released
    request yell_fn,control,1
    call controller_tick
    call character_tick
    check 1,4,0xc1400000                 # -12, existing start latch still set
    mov byte ptr [r14+0x13f4],1
    mov qword ptr [r14+0x4a8],0
    call character_tick
    check 0,4,0xc1400000
    cmp dword ptr [r14+0x13f4],0
    jne fail
    mov [r14+0x4a8],rbx
    call controller_tick
    call character_tick
    check 1,6,0xc1b40000                 # -22.5, new start after reset
    xor edi,edi
    jmp exit_test
fail:
    mov edi,1
exit_test:
    mov eax,60
    syscall
