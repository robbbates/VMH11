const fs=require('fs'),{Machine,CLOCK}=require('../../simulator/machine.js');
const rom=fs.readFileSync('banks/shared/flash.bin'), enc=s=>[...Buffer.from(s,'latin1')];
const life=fs.readFileSync('../B8Script/games/LIFE.B8S','latin1');
function go(label,bank,img,keys){ const m=new Machine(); m.rom.set(rom); m.bank=bank; if(img) m.card.open(new Uint8Array(fs.readFileSync(img))); m.powerUp(); m.type(enc(keys));
 let text='',seen=new Map(); m.out=[];
 while(m.steps<160*CLOCK && seen.size<9){ m.run(m.steps+CLOCK/20); if(m.out.length){ text=(text+String.fromCharCode(...m.out)).slice(-3000); m.out=[]; const g=text.match(/Generation (\d+)(?=\D)/g); if(g){const n=+g[g.length-1].slice(11); if(!seen.has(n)) seen.set(n,m.steps);} } }
 const k=[...seen.keys()]; const a=k[1],b=k[k.length-1]; console.log(label.padEnd(24), k.length>2?((seen.get(b)-seen.get(a))/CLOCK/(b-a)).toFixed(2)+' s a generation':'?? '+JSON.stringify(text.slice(-200))); }
const F='12,29,26\r';
const all={ native:()=>go('ROM bank 0, native',0,null,'\x12'+life+'\x1a\x07'),
 a:()=>go('8080 base checked',8,'/tmp/cpm.img','B8S LIFE.B8S\r'), b:()=>go('8080 fast checked',8,'/tmp/cpm.img','B8SF LIFE.B8S\r'),b2:()=>go('8080 fast unchecked',8,'/tmp/cpm.img','F80U LIFE.B8S\r'),
 c:()=>go('Z80 base checked',9,'/tmp/cpm.img','B8SZ LIFE.B8S\r'), c1:()=>go('Z80 fast checked',9,'/tmp/cpm.img','FZ LIFE.B8S\r'),c2:()=>go('Z80 fast unchecked',9,'/tmp/cpm.img','FZU LIFE.B8S\r'),
 d:()=>go('6809 base checked',10,'/tmp/flexc.img',F+'B8S LIFE\r'), e:()=>go('6809 fast checked',10,'/tmp/flexc.img',F+'B8SF LIFE\r'), f:()=>go('6809 base unchecked',10,'/tmp/flexu.img',F+'B8S LIFE\r'), g:()=>go('6809 fast unchecked',10,'/tmp/flexu.img',F+'B8SF LIFE\r')};
all[process.argv[2]]();
