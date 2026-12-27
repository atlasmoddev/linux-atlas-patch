# Standalone ATLAS state-machine fixture with synthetic actors and argument readers.
.intel_syntax noprefix
.section .bss
.balign 16
character: .zero 0x1740
controller: .zero 0x1068
frame: .zero 0x88
arg: .zero 0x40
leaf: .zero 0x40
base: .zero 0x40
pc_base: .zero 8
requested: .zero 1
sent: .zero 1
whisper_property: .zero 8
.text
.global _start
_start:
    mov qword ptr [pc_base],offset base
    mov qword ptr [controller+16],offset leaf
    mov qword ptr [leaf+48],offset base
    mov qword ptr [character+0x4a8],offset controller
    mov r14,offset character
    mov dword ptr [controller+0x1058],0x5a00c33c
    mov dword ptr [character+0x1734],0xa55a55a4
    mov qword ptr [arg+40],offset leaf
# TESTS
    xor edi,edi
    mov eax,60
    syscall
fail:
    mov edi,1
    mov eax,60
    syscall
script_read:
    cmp rdi,offset frame
    jne fail
    cmp rsi,offset arg
    jne fail
    movzx eax,byte ptr [requested]
    mov [rdx],eax
    ret
native_read:
    cmp rdi,offset frame
    jne fail
    cmp rdx,offset arg
    jne fail
    movzx eax,byte ptr [requested]
    mov [rsi],eax
    ret
make_name:
    cmp rsi,offset whisper_property
    jne fail
    cmp edx,1
    jne fail
    cmp ecx,1
    jne fail
    mov qword ptr [rdi],1234
    ret
notify:
    cmp rdi,offset character
    jne fail
    cmp rsi,1234
    jne fail
    test edx,edx
    jnz fail
    inc byte ptr [sent]
    ret
no_cost:
    xor eax,eax
    ret
existing_cost:
    mov eax,1
    ret
# HANDLERS
