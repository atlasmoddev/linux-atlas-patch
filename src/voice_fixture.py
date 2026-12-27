"""Re-link the candidate against fixed stand-ins for the ATLAS engine calls."""
from pathlib import Path
here=Path(__file__).resolve().parent
def fixture():
    source=(here/'voice_state.S').read_text()
    for a,b in [('0x20a8710','script_read'),('0x20a8750','native_read'),('0x1ff4cc0','make_name'),
                ('0x28ef840','notify'),('0x20c0b20','get_pawn'),('0x1191066','tick_resume'),
                ('0xf6e6d1','reset_resume')]:
        assert source.count(a)==1
        source=source.replace(a,b)
    seq=[]
    def test(s):seq.append('    '+s)
    def equal(field,expected):
        test(f'cmp {field},{expected}')
        test('jne fail')
    count=0
    for vm in (False,True):
        for name,owner in [('whisper_arg','character'),('yell_arg','controller')]:
            for before in (0,1):
                for value in (0,1,255):
                    count+=1
                    test('mov byte ptr [sent],0')
                    test(f'mov byte ptr [requested],{value}')
                    test(f'mov byte ptr [character+0x1734],{164+before}')
                    test(f'mov byte ptr [controller+0x105a],{before}')
                    test('mov qword ptr [frame+24],offset arg')
                    test('mov qword ptr [frame+128],offset arg')
                    test(f'mov qword ptr [frame+32],{5 if vm else 0}')
                    test(f'mov rdi,offset {owner}')
                    test('mov rsi,offset frame')
                    test('mov rbx,8808')
                    test('call '+name)
                    equal('rbx',8808)
                    equal('qword ptr [frame+32]',6 if vm else 0)
                    equal('qword ptr [frame+128]','offset arg' if vm else 'offset leaf')
                    new=int(bool(value))
                    whisper=owner=='character'
                    equal('byte ptr [sent]',int(whisper and new!=before))
                    equal('dword ptr [character+0x1734]',hex(0xa55a55a4+(new if whisper else before)))
                    equal('dword ptr [controller+0x1058]',hex(0x5a00c33c+((before if whisper else new)<<16)))
    test('mov rbx,offset controller')
    for relation in ('live','dead','missing'):
        for before in (0,1):
            for state in (0,1):
                count+=1
                test('mov qword ptr [pawn],'+('0' if relation=='missing' else 'offset character'))
                test(f'mov byte ptr [character+0x8f0],{32 if relation=="dead" else 0}')
                test(f'mov byte ptr [controller+0x105a],{state}')
                test(f'mov byte ptr [character+0x1735],{before}')
                test('call controller_tick')
                wanted=state if relation=='live' else before
                equal('dword ptr [character+0x1734]',hex(0xa55a00a5+(wanted<<8)))
                equal('dword ptr [controller+0x1058]',hex(0x5a00c33c+(state<<16)))
    for before in (0,1):
        for whisper in (0,1):
            count+=1
            test(f'mov byte ptr [character+0x1734],{164+whisper}')
            test(f'mov byte ptr [character+0x1735],{before}')
            test('mov dword ptr [character+0x13f4],0x5501ff01')
            test('call clear_yell')
            equal('dword ptr [character+0x1734]',hex(0xa55a00a4+whisper))
            equal('dword ptr [character+0x13f4]',hex(0x5501ff00))
    code=(here/'voice_fixture.S').read_text().replace('# HANDLERS',source).replace('# TESTS','\n'.join(seq))
    assert count==40
    return code
if __name__=='__main__':
    print('Prepared 40 synthetic checks',len(fixture()))
