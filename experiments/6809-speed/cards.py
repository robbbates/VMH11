import sys,os; sys.path.insert(0,'tools'); C=os.path.abspath('../B8Script')
sys.argv=['x']
import build_cpm,build_flex,flexdisk,card
build_cpm.PROGRAMS.append('games/LIFE')
build_cpm.B8S.append(('B8S:B8Script-interpreters/8080/fast/B8SF.COM','x'))
made=build_cpm.card(C,z80=True)
for n,w in [('F80U.COM','8080/fast/B8SUF.COM'),('FZ.COM','z80/fast/B8SF.COM'),('FZU.COM','z80/fast/B8SUF.COM')]:
    p=C+'/B8Script-interpreters/'+w
    if os.path.exists(p): made.drive('A').add(n,open(p,'rb').read())
    else: print('no',w,os.listdir(os.path.dirname(p)))
open('/tmp/cpm.img','wb').write(made.image())
import test_6809 as t
p='B8Script-interpreters/6809/'
for n,b in [('c',build_flex.BUILDS),('u',[('B8S.CMD',p+'base/b8s-6809-base-rom-unchecked-F000.bin',0xF000),('B8SF.CMD',p+'fast/b8s-6809-fast-rom-unchecked-E000.bin',0xE000)])]:
    build_flex.BUILDS=b; t.card(f'/tmp/flex{n}.img',build_flex.system_disk(C))
