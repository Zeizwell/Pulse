// Пересборка таблиц анализатора Pulse. Из корня: node tools/spectrum.mjs
import { writeFileSync } from 'node:fs';
const clock = 1750000;
const c1 = 440 * 2 ** (-45 / 12);
// 60 полос. Плотнее в средних октавах, последние четыре — C-8..B-8.
const widths=[7,9,9,9,9,8,5,4];
const start=[0];
for(const width of widths)start.push(start.at(-1)+width);
function position(p,k=1){
    const oct=Math.log2(clock*k/(16*c1*p));
    if(!p || oct>=8 || oct<-.5) return -1;
    if(oct<0)return 0;
    const i=Math.floor(oct);
    return Math.min(59,start[i]+widths[i]*(oct-i));
}
const seq = f => Array.from({length:256}, (_,i) => f(i));
function page(name,bytes) {
    let out = '    align 256\n'+name+'\n';
    for (let i=0; i<bytes.length; i+=16) out+='    db '+bytes.slice(i,i+16).join(',')+'\n';
    return out;
}
// В окне 2 четыре массива по 4096 байт, индекс — период без деления.
// 0xff за пределами шкалы. Гармоники адресуются по своей частоте.
const periods=Array.from({length:4096},(_,p)=>p);
const pos=p=>Math.round(8*position(p));
const bin=(p,k)=>position(p,k)<0?255:Math.min(59,Math.round(position(p,k)));
const header='; Генератор tools/spectrum.mjs. Изменять только генератор.\n';
writeFileSync('src/view/spectrum_pitch.inc',header+
    page('ToneCentre',periods.map(p=>pos(p)<0?255:pos(p)>>3))+
    page('ToneFraction',periods.map(p=>pos(p)&7))+
    page('ToneThird',periods.map(p=>bin(p,3)))+
    page('ToneSecond',periods.map(p=>bin(p,2))));

// Амплитуды 1..15, тон с огибающей, пила и треугольник.
// До 6 тонов и двух огибающих. Сумма в одной полосе помещается в байт.
const fullTone=24;
const levels=Array.from({length:19},(_,v)=>v===0?0:v<=15?
    Math.max(1,Math.round(fullTone*2**((v-15)/2))):v===16?14:18);
const scale=seq(i=>Math.min(32,Math.round(32*Math.log1p(i/4)/Math.log1p(fullTone/4))));
let out=header+page('BandScale',scale);
// Четыре соседние полосы. Нормировка по максимуму сохраняет высоту
// одиночного тона F между делениями. Индекс = громкость * 8 + фаза.
for(let k=-1;k<=2;k++){
    const bytes=levels.flatMap(amp=>Array.from({length:8},(_,q)=>{
        const d=q/8, nearest=Math.min(d,1-d);
        return Math.round(amp*Math.exp((nearest**2-(k-d)**2)/1.05));
    }));
    out+=page('BandWeight'+(k+1),bytes);
}
// Один обертон. Меандр — третья гармоника, пила — вторая.
// У треугольника третья даёт меньше единицы в выбранном масштабе.
out+=page('BandOvertone',levels.flatMap((v,i)=>
    Array(8).fill(Math.round(v/(i===17?4:i===18?81:9)))));
writeFileSync('src/view/spectrum_tables.inc',out);
// Для каждого пика допустимы высоты 0..peak. Внутри страницы
// пара (peak,level) адресуется без переноса. INC H даёт следующий знак.
const rows=[], blocks=[];
let offset=256;
for(let peak=0;peak<=32;peak++){
    if(offset+peak>=256){
        blocks.push(Array.from({length:4},()=>Array(256).fill(32)));
        offset=0;
    }
    rows.push({block:blocks.length-1,offset});
    for(let level=0;level<=peak;level++,offset++){
        for(let q=0;q<4;q++){
            const n=Math.max(0,Math.min(8,level-q*8));
            const cap=peak>q*8 && peak<=q*8+8?peak-q*8:0;
            // A solid bar uses its top pixel as the cap in the preceding group.
            const body=cap>n?n:Math.max(0,n-1);
            const code=body*(17-body)/2+Math.max(cap,n)-body;
            blocks.at(-1)[q][offset]=code?175+code:32;
        }
    }
}
let glyphs=header+page('BandTileLo',rows.map(r=>r.offset));
glyphs+=page('BandTileHi',rows.map(r=>'high BandTiles'+r.block));
blocks.forEach((block,i)=>block.forEach((bytes,j)=>{
    glyphs+=page(j?'    ; row '+j:'BandTiles'+i,bytes);
}));
writeFileSync('src/view/band_tiles.inc',glyphs);
