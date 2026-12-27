"""Re-link the candidate against fixed stand-ins for the ATLAS engine calls."""
from pathlib import Path
here=Path(__file__).resolve().parent
def fixture():
    source=(here/'voice_state.S').read_text()
    for a,b in [('0x20a8710','script_read'),('0x20a8750','native_read'),('0x1ff4cc0','make_name'),
                ('0x28ef840','notify'),('0x615a430','pc_base'),('0xf6e8fd','no_cost'),('0xf6e86a','existing_cost')]:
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
                    equal('dword ptr [controller+0x1058]',hex(0x5a00c33c+((before if whisper else new+2)<<16)))
    for relation in ['subclass','direct','other','none']:
        for prior in [0,2]:
            for state in [0,1,2,3]:
                count+=1
                test('mov qword ptr [character+0x4a8],'+('0' if relation=='none' else 'offset controller'))
                test('mov qword ptr [controller+16],offset '+('base' if relation=='direct' else 'leaf'))
                test('mov qword ptr [leaf+48],'+('0' if relation=='other' else 'offset base'))
                test(f'mov dword ptr [character+0x13f0],{prior}')
                test(f'mov byte ptr [controller+0x105a],{state}')
                test('call yelling_tick')
                equal('eax',state-2 if relation in ('direct','subclass') and state>=2 else int(prior==2))
    code=(here/'voice_fixture.S').read_text().replace('# HANDLERS',source).replace('# TESTS','\n'.join(seq))
    assert count==56
    return code
if __name__=='__main__':
    print('Prepared 56 synthetic checks',len(fixture()))
