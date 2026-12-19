// Пересборка таблиц анализатора Pulse. Из корня: node tools/spectrum.mjs
import { writeFileSync } from 'node:fs';
const clock = 1750000;
const c1 = 440 * 2 ** (-45 / 12);
const count = 60, perOctave = count / 8;
const band = p => p ? Math.max(0, Math.round(perOctave * Math.log2(clock / (16 * c1 * p)))) : 255;
const seq = f => Array.from({length:256}, (_,i) => f(i));
function page(name,bytes) {
    let out = '    align 256\n'+name+'\n';
    for (let i=0; i<bytes.length; i+=16) out+='    db '+bytes.slice(i,i+16).join(',')+'\n';
    return out;
}
// P<256 напрямую, иначе старшие восемь бит + порог внутри группы из 16.
const coarse = seq(i => band(i*16));
const threshold = seq(i => {
    if(i>=16) for(let j=1;j<16;j++) if(band(i*16+j)<coarse[i]) return j;
    return 16;
});
for(let p=256;p<=4095;p++){
    const i=p>>4;
    if(coarse[i]-Number((p&15)>=threshold[i])!==band(p)) throw Error('period '+p);
}
let out='; Генератор tools/spectrum.mjs. 60 полос, от C-1 до B-8.\n';
out+=page('ToneFine',seq(band))+page('ToneCoarse',coarse)+page('ToneThreshold',threshold);
// Суммируем линейные амплитуды, переводим в высоту только после сложения.
// Полная шкала — один тон на уровне 15. Совпадения ограничены верхней
// границей. Огибающая и гармоники сохраняют отдельные коэффициенты.
const fullTone=24;
const scale=seq(i=>Math.min(32,Math.round(32*Math.log1p(i/4)/Math.log1p(fullTone/4))));
out+='BandFullTone equ '+fullTone+'\n';
out+=page('BandScale',scale);
// 1..15: около 3 дБ на ступень. 16: тон с огибающей (24/sqrt(3)).
// 17: пила, все гармоники 1/k. 18: треугольник, нечётные 1/k².
const phases=3;
// Таблица смещений выбирает только столбцы текущей фазы без деления Z80.
out+=page('BandOffset',seq(i=>38*((i+2)%phases)));
out+='    align 256\nBandRows\n';
for(let group=0;group<phases;group++)
    out+='    dw '+Array.from({length:19},(_,v)=>'Harm'+v+'_'+group).join(',')+'\n';
for(let v=0; v<=18; v++){
    const peak=v===0?0:v<=15?Math.max(1,Math.round(fullTone*2**((v-15)/2))):v===16?14:18;
    const bins=Array(45).fill(0);
    for(let k=1;k<=41;k+=v===17?1:2){
        const pos=2+Math.round(perOctave*Math.log2(k));
        const amplitude=Math.round(peak/(v===18?k*k:k));
        bins[pos]=Math.max(bins[pos],amplitude);
        if(k===1) bins[pos-1]=bins[pos+1]=Math.round(amplitude/3);
    }
    // На F основную частоту запоминает SpectrumAdd на каждом тике.
    if(v===15) bins[2]=0;
    // Пары (смещение, уровень). Совпадение гармоник внутри полосы не суммируем.
    for(let group=0;group<phases;group++){
        const pairs=bins.flatMap((a,i)=>a && i%phases===group?[i,a]:[]);
        out+='Harm'+v+'_'+group+' db '+[...pairs,255].join(',')+'\n';
    }
}
writeFileSync('src/view/spectrum_tables.inc',out);
// Для каждой пары высота/пик четыре кода знаков снизу вверх.
let glyphs='; Генератор tools/spectrum.mjs. H = high BandTiles + высота, L = пик*4.\n    align 256\nBandTiles\n';
for(let level=0; level<=32; level++){
    const bytes=[];
    for(let peak=0;peak<=32;peak++)for(let q=0;q<4;q++){
        const n=Math.max(0, Math.min(8,level-q*8));
        const cap=peak>q*8 && peak<=q*8+8?peak-q*8:0;
        const base=n*(17-n)/2;
        const code=base+Math.max(0,cap-n);
        bytes.push(code?175+code:32);
    }
    glyphs+=page('    ; уровень '+level,bytes);
}
writeFileSync('src/view/band_tiles.inc',glyphs);
