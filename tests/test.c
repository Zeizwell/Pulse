// Проверка готовых банков Z80. Подменяем секторный порт, не сам FAT32.
#define _CRT_SECURE_NO_WARNINGS
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <windows.h>
#include "Z80.h"
static int (*tgs_in)(int);
static void (*tgs_out)(int,int);
// PULSE_AY_DLL подключает прошивку только для проверки реального опроса портов.
static void (*cardRun)(unsigned);
static byte (*cardRead)(void);
static void (*cardWrite)(int,byte);
static Z80 cpu;
static byte mem[256][16384], page[4]={0,4,2,3};
static int capBytes,ay,reads,stream,gsdata,ready,seen,playing,available=1,handle=1;
static byte ayreg[2][16], chip, reg, chips=1;
static int neogs,fxreply,fxpos;
static unsigned gsTotal=4194304,gsFree=3145728,memReply;
static int noFree;
static unsigned read24(word a){return mem[0][a]+256u*mem[0][a+1]+65536u*mem[0][a+2];}
static int ayMask, fmMask, statusRead, badFX, fxBusy, fxIndex[2];
static byte card[8192*512],mod[2700001];
static int modlen=19001;
#define REQUIRE(x) do {if(!(x)){printf("FAIL line %d: %s PC=%04x AF=%04x pages=%x,%x,%x,%x reads=%d\n",__LINE__,#x,cpu.PC.W,cpu.AF.W,page[0],page[1],page[2],page[3],reads);exit(1);}}while(0)
byte RdZ80(word a){return mem[page[a>>14]][a&16383];}
static int r13[2],scopeReads=-1;
static int front,videoWrites,flips,checkVideo,inFrame;
void WrZ80(word a,byte v){
    int bank=page[a>>14];
    if(checkVideo && (bank==16||bank==18) && (a&16383)<36*256) {
        REQUIRE(front!=bank);
        videoWrites++;
    }
    // Вид не должен писать в векторы и обработчик IM1 при печати текста.
    if(checkVideo && bank==0 && a<0xc0 && page[1]==4)REQUIRE(0);
    mem[bank][a&16383]=v;
}
void PatchZ80(Z80 *r){}
byte InZ80(word p){
    if(cardRun && p==0xfffd){cardRun(5);return cardRead();}
    if(scopeReads>=0 && reg==0xc1 && p==0xfffd && cpu.PC.W>=0x8000 && cpu.PC.W<0x8100)
        return (byte)scopeReads++;
    if(p==0xfffd && statusRead && (fmMask&(1<<chip)))return chip?0x7f:0;
    if(p==0xfffd && (fxreply&(1<<chip))){
        if(reg==0xc0)return fxBusy?128:64;
        if(reg==0xc1 && fxIndex[chip]<5){
            int i=fxIndex[chip]++;
            fxpos++;
            return i==4?3:(badFX?"TRIX":"TRIN")[i];
        }
    }
    if(p==0xfffd)return chips&&reg<16?ayreg[chip][reg]:255;
    if(tgs_in && ((byte)p==0xbb || (byte)p==0xb3))return (byte)tgs_in(p);
    if((byte)p==0xbb)return available?(ready?254:126):255;
    if((byte)p==0xb3){if(capBytes){byte v=(byte)memReply;memReply>>=8;ready=--capBytes>0;return v;} ready=0;return gsdata;}
    return 0;
}
static byte dma[256],sat[66],waveSat[36];
static int syncCopies;
typedef struct {byte val[2][14],writes[2][14];} AyLog;
static AyLog *trace;
static AyLog *viewTrace,*rpTrace;
typedef struct {unsigned ns;byte reg,val,chip;} RpWrite;
static const RpWrite *(*rpWrites)(int*);
static void (*rpRun)(unsigned);
static void collectRP(unsigned us){
    rpRun(us);
    int n=0;const RpWrite *events=rpWrites(&n);
    for(int i=0;i<n;i++){
        RpWrite w=events[i];
        REQUIRE(w.reg<14 && w.chip<2);
        rpTrace->val[w.chip][w.reg]=w.val;
        rpTrace->writes[w.chip][w.reg]++;
    }
}
static int traceReg,traceChip,refMode;
static int cycles,borderCount,borderLast,borderAt,blockT[16];
void OutZ80(word p,byte v){
    if(p==0x0faf){
        REQUIRE((v&0xf0)==0xd0);
        if(borderLast)blockT[borderLast]+=cycles-borderAt;
        borderLast=v&15;borderAt=cycles;borderCount++;
    }
    if(trace||refMode){
        if((p&0xc0ff)==0xc0fd){
            if(v>=0xf0)traceChip=!(v&1);else traceReg=v;
        }
        if(trace && (p&0xc0ff)==0x80fd && traceReg<14){
            trace->val[traceChip][traceReg]=v;
            trace->writes[traceChip][traceReg]++;
        }
        if(refMode)return;
        if(rpTrace && (p==0xfffd || p==0xbffd)){
            collectRP(2);
            cardWrite(p==0xbffd,v);
        }
    }
    if(cardRun && (p==0xfffd || p==0xbffd)){cardRun(5);cardWrite(p==0xbffd,v);return;}
    if((byte)p==0xaf)dma[p>>8]=v;
    if(p==0x27af && v==1){
        int src=dma[0x1c], dst=dma[0x1f];
        REQUIRE((src==0x21&&dst==0x24)||(src==0x24&&dst==0x21));
        REQUIRE(dma[0x26]==255&&dma[0x28]<96);
        for(int j=0;j<=dma[0x28];j++)
            memcpy(mem[dst+j/32]+(j%32)*512,mem[src+j/32]+(j%32)*512,512);
    }
    if(p==0x27af && v==0x14){
        int dst=dma[0x1f];
        REQUIRE((dst==9||dst==10) && dma[0x26]==95 && dma[0x28]==23);
        int src=dma[0x1a]+256*dma[0x1b];
        REQUIRE(!mem[4][src] && !mem[4][src+1]);
        for(int y=0;y<24;y++)memset(mem[dst]+256*y,0,192);
    }
    if(p==0x27af && v==0x85 && dma[0x1c]==4 && dma[0x1d]==66){
        REQUIRE(dma[0x26]==17 && !dma[0x1e]);
        memcpy(waveSat,mem[4]+dma[0x1a]+256*dma[0x1b],36);
    }else if(p==0x27af && v==0x85 && dma[0x1c]==4){
        REQUIRE(dma[0x26]==sizeof(sat)/2-1 && !dma[0x1d] && !dma[0x1e]);
        memcpy(sat,mem[4]+dma[0x1a]+256*dma[0x1b],sizeof sat);
    }
    if(p==0x27af && v==0x31 && dma[0x28]==5){
        int from=dma[0x1c], to=dma[0x1f], col=dma[0x1a];
        REQUIRE((from==0x1c && to==(front^2)) || (to==0x1c && from==(front^2)));
        REQUIRE(dma[0x26]==12 && dma[0x1b]==7 && dma[0x1e]==7 && dma[0x1d]==col);
        for(int r=7;r<13;r++)memcpy(mem[to]+256*r+col,mem[from]+256*r+col,26);
    }else if(p==0x27af && v==0x31 && dma[0x28]==6){
        REQUIRE(dma[0x1c]==(front^2) && dma[0x1f]==(front^2));
        REQUIRE(dma[0x26]==31 && dma[0x1b]==16 && dma[0x1e]==15 && !dma[0x1a] && !dma[0x1d]);
        for(int r=15;r<22;r++)memcpy(mem[front^2]+256*r,mem[front^2]+256*(r+1),64);
    }else if(p==0x27af && v==0x31){
        REQUIRE(dma[0x1c]==front && dma[0x1f]==(front^2));
        REQUIRE(dma[0x26]==127 && dma[0x28]==35);
        memcpy(mem[front^2],mem[front],36*256);
        syncCopies++;
    }
    if(p==0x1af){if(checkVideo)REQUIRE(inFrame && v!=front);front=v;flips++;}
    if((byte)p==175 && p>=0x10af && p<=0x13af)page[(p>>8)-16]=v;
    if(p==0xfffd){
        if(v>=0xf0){chip=chips==2 && !(v&1);statusRead=!(v&2);}
        else reg=v;
    }
    if(p==0xbffd && reg==0xc1 && v==4)fxIndex[chip]=0;
    if(p==0xbffd && reg==1 && (ayMask&(1<<chip)))v&=15;
    if((p & 0xc0ff)==0x80fd){ay++;if(reg==13)r13[chip]++;if(chips&&reg<16)ayreg[chip][reg]=v;}
    if((byte)p==0xfa && page[0]==0x15){
        uint32_t lba=cpu.DE.W*65536u+cpu.HL.W;
        reads++;
        for(int i=0;i<512;i++) WrZ80(cpu.BC.W+i,lba<8192?card[lba*512+i]:0);
    }
    if(tgs_out && ((byte)p==0xbb || (byte)p==0xb3)){tgs_out(p,v);return;}
    if((byte)p==0xb3 && stream){
        REQUIRE(seen<modlen && mod[seen]==v);
        seen++;
    }
    if((byte)p==0xbb && available){
        if(v==0x1d){ready=1;gsdata=neogs?0x8b:0;}
        if(v==0x23){ready=1;gsdata=31;}
        if(v==0x20 || (v==0x21 && !noFree)){
            memReply=v==0x20?gsTotal:gsFree;
            ready=1;capBytes=3;
        } if(v==0x30){gsdata=handle;seen=0;}
        if(v==0xd1)stream=1;
        if(v==0xd2)stream=0;
        if(v==0x31||v==0x33)playing=1;
        if(v==0x32)playing=0;
    }
}
static void put32(byte *p,unsigned n){memcpy(p,&n,4);}
static byte singlePT3[1024];
static void disk(const char *pt){
    // Раздел на секторе 1. Достаточно первых 8192 секторов, остальное нули.
    byte *b=card+512;
    card[450]=12;put32(card+454,1);put32(card+458,100000);
    card[510]=b[510]=85;card[511]=b[511]=170;
    b[0]=0xeb;b[1]=0x58;b[2]=0x90;b[12]=2;b[13]=1;b[14]=32;b[16]=1;
    b[21]=248;put32(b+28,1);put32(b+32,100000);put32(b+36,800);put32(b+44,2);
    b[48]=1;b[50]=6;b[66]=41;memcpy(b+82,"FAT32   ",8);
    byte *fat=card+33*512,*dir=card+833*512;
    put32(fat,0xffffff8);put32(fat+4,0xfffffff);put32(fat+8,0xfffffff);
    FILE *f=fopen(pt,"rb");REQUIRE(f);
    size_t n=fread(dir+512,1,49153,f);fclose(f);REQUIRE(n>=132 && n<=49152);
    memcpy(dir,"TUNE    PT3",11);dir[11]=32;dir[26]=3;put32(dir+28,(unsigned)n);
    int count=(int)(n+511)/512;
    for(int j=0;j<count;j++)put32(fat+4*(3+j),j==count-1?0xfffffff:4+j);
    for(int j=0;j<sizeof mod;j++)mod[j]=(j*73+j/16384)&255;
    memcpy(dir+32,"DEMO    MOD",11);dir[43]=32;dir[58]=105;put32(dir+60,modlen);
    memcpy(dir+103*512,mod,modlen);
    memcpy(dir+64,"TRACKS     ",11);dir[75]=16;dir[90]=100;put32(fat+400,0xfffffff);
    byte *sub=dir+98*512;
    memcpy(sub,".          ",11);sub[11]=16;sub[26]=100;
    memcpy(sub+32,"..         ",11);sub[43]=16;
    memcpy(sub+64,dir,32);
    for(int j=0;j<38;j++)put32(fat+4*(105+j),j==37?0xfffffff:106+j);
}
static void bank(int n,const char*name){
    FILE*f=fopen(name,"rb");REQUIRE(f);REQUIRE(fread(mem[n],1,16384,f)>0);fclose(f);
}
static int peak;
// PC checkpoints in the host only. No border writes or extra Z80 instructions.
typedef struct {unsigned input,view,tail,play,publish,send,sent,spectrum,draw,end,wave,waveEnd;} Timing;
static Timing pc,stamp;
static int measuring;
static unsigned captureAddr,captureEnd,captureStart,captureCost,opcodes;
static void checkpoint(void){
    unsigned p=cpu.PC.W;
    if(page[1]==0x21 && p==captureAddr){
        captureStart=cycles;
        opcodes++;
    }else if(page[1]==0x21 && p==captureEnd && captureStart){
        captureCost+=cycles-captureStart;
        captureStart=0;
    }
    if(p<0x4000){
        if(p==pc.input)stamp.input=cycles;
        if(p==pc.view)stamp.view=cycles;
        if(p==pc.tail && stamp.view)stamp.tail=cycles;
        if(p==pc.publish)stamp.publish=cycles;
        if(p==pc.send){stamp.send=cycles;pc.sent=RdZ80(cpu.SP.W)+256*RdZ80(cpu.SP.W+1);}
        if(p==pc.sent && stamp.send && !stamp.sent)stamp.sent=cycles;
    }else if(page[1]==4){
        if(p==pc.wave){stamp.wave=cycles;pc.waveEnd=RdZ80(cpu.SP.W)+256*RdZ80(cpu.SP.W+1);}
        if(p==pc.waveEnd && stamp.wave && !stamp.waveEnd)stamp.waveEnd=cycles;
        if(p==pc.spectrum){stamp.spectrum=cycles;pc.end=RdZ80(cpu.SP.W)+256*RdZ80(cpu.SP.W+1);}
        if(p==pc.draw)stamp.draw=cycles;
        if(p==pc.end && stamp.spectrum && !stamp.end)stamp.end=cycles;
    }else if(page[1]==0x21 && p==pc.play)stamp.play=cycles;
}
// Force IM1 while the PT3 decoder has the shadow registers selected.
// The producer has not published its packet yet. No AY writes are legal.
static unsigned injectAt;
static void interruptCapture(void){
    Z80 saved=cpu;
    byte banks[4];memcpy(banks,page,4);
    int writes=ay, fuel=50000;
    REQUIRE(cpu.IFF&IFF_1);
    injectAt=0;
    cpu.IFF&=~(IFF_1|IFF_2);
    WrZ80(--cpu.SP.W,saved.PC.B.h);
    WrZ80(--cpu.SP.W,saved.PC.B.l);
    cpu.PC.W=0x38;
    inFrame=1;
    while(cpu.PC.W!=saved.PC.W && --fuel)ExecZ80(&cpu,1);
    inFrame=0;
    REQUIRE(fuel && ay==writes && !memcmp(banks,page,4));
    REQUIRE(!memcmp(&saved.AF,&cpu.AF,12*sizeof(pair)));
    puts("IM1 during PT3 EXX / registers and mapping restored / no extra OUT OK");
}
static void run(void){
    int i;
    cycles=0;
    for(i=0;i<160000000&&cpu.PC.W!=0x3e00;i++){
        if(injectAt && cpu.PC.W==injectAt && page[1]==0x21)interruptCapture();
        if(measuring)checkpoint();
        cycles+=1-ExecZ80(&cpu,1);
    }
    if(inFrame&&cycles>peak)peak=cycles;
    REQUIRE(i<160000000 && cpu.SP.W==0x4000);
    for(i=0;i<4;i++)REQUIRE(page[i]==mem[0][0x3d01+i]);
    REQUIRE(page[0]==0&&page[1]==4&&page[2]==2&&page[3]==3);
}
static int call(int addr,int a){
    cpu.AF.B.h=a;cpu.SP.W=0x3ffe;WrZ80(0x3ffe,0);WrZ80(0x3fff,0x3e);
    cpu.PC.W=addr;run();return cpu.AF.B.h;
}
static int api(int i,int a){return call(0x3800+i*3,a);}
static unsigned symbol(const char *path,const char *key){
    FILE *f=fopen(path,"r");REQUIRE(f);
    char line[256],name[128];unsigned value;
    while(fgets(line,sizeof line,f)){
        if(sscanf(line,"%127[^:]: EQU %x",name,&value)==2 && !strcmp(key,name)){
            fclose(f);return value;
        }
    }
    fclose(f);REQUIRE(0);return 0;
}
// DrawScopes uses the same LUT window as DrawLevels. Restore window 2
// before the regular call() checks the map and stack.
static void waveTest(unsigned src){
    unsigned draw=symbol("build/view.sym","DrawScopes");
    unsigned deck=symbol("build/view.sym","DeckMode")-0x4000;
    unsigned count=symbol("build/view.sym","DeckChannels")-0x4000;
    byte code[]={1,0xaf,0x12,0x3e,0x1b,0xed,0x79,0xcd,draw&255,draw>>8,
                 1,0xaf,0x12,0x3e,2,0xed,0x79,0xc9};
    memcpy(mem[0]+0x37c0,code,sizeof code);
    mem[4][count]=6;
    for(int t=0;t<4;t++){
        mem[4][deck]=t&1;
        for(int i=0;i<192;i++)mem[0][src+i]=t<2?12:((i/3+i/32)&1)*23;
        call(0x37c0,0);
        printf("Wave mode=%d pattern=%d %d T (no WAIT)\n",t&1,t/2,cycles);
        int bank=8+(waveSat[5]&15)/2;
        REQUIRE(bank==9+(t&1));
        for(int c=0;c<6;c++){
            REQUIRE(waveSat[c*6+1]==0x24 && waveSat[c*6+4]==8*c);
            REQUIRE(waveSat[c*6]==((t&1)?188:124+72*(c/3)));
            for(int x=0;x<32;x++){
                int curr=mem[0][src+32*c+x],prev=x?mem[0][src+32*c+x-1]:curr;
                for(int y=0;y<24;y++){
                    byte pair=mem[bank][256*y+32*c+((t&1)?x/2:x)];
                    int on=(y>=curr&&y<=prev)||(y>=prev&&y<=curr);
                    int pixel=(t&1)?((x&1)?pair&15:pair>>4):pair;
                    REQUIRE(pixel==(on?((t&1)?15:255):0));
                }
            }
        }
    }
    call(symbol("build/view.sym","WaveHide"),0);
    for(int i=0;i<36;i++)REQUIRE(!waveSat[i]);
}
static void chipSweep(unsigned entry,byte shape){
    unsigned phase=symbol("build/view.sym","BandPhase");
    for(int i=0;i<3;i++){
        mem[4][phase-0x4000]=i;
        cpu.IY.W=0x8000;call(entry,shape);
    }
}
// ClockAdvance modifies digits in window 3. Temporarily use the scratch bank.
static void clockTest(void){
    unsigned step=symbol("build/view.sym","ClockAdvance");
    unsigned mode=symbol("build/view.sym","ClockHours")-0x4000;
    static const char *before[]={"09:59","59:59","89:59","00:59:59","09:59:59"};
    static const char *after[] ={"10:00","60:00","90:00","01:00:00","10:00:00"};
    for(int i=0;i<5;i++){
        int wide=i>=3,n=wide?8:5;
        byte *text=mem[3]+symbol("build/view.sym",wide?"LongTimeAt":"TimeAt")-0xc000;
        byte saved[8];memcpy(saved,text,n);memcpy(text,before[i],n);
        mem[4][mode]=wide;
        call(step,50);
        REQUIRE(!memcmp(text,after[i],n));
        memcpy(text,saved,n);
    }
    mem[4][mode]=0;
    puts("Clock short minutes / hours carry OK");
}
static void spectrumTest(void){
    unsigned chipEntry=symbol("build/view.sym","SpectrumChip");
    byte *bands=mem[4]+symbol("build/view.sym","BandInput")-0x4000;
    byte *regs=mem[2],backup[14],tone[60];
    memcpy(backup,regs,14);memset(regs,0,14);
    regs[0]=64;regs[7]=0x37;regs[8]=15;regs[6]=5;
    for(int i=0;i<7;i++){
        memset(bands,0,104);
        if(i==1)regs[7]=0x3e;
        if(i==2){regs[7]=0x36;regs[6]=29;}
        if(i==3){regs[7]=0x3f;regs[8]=16;regs[11]=4;}
        if(i==5)regs[9]=regs[10]=16;
        cpu.IY.W=0x8000;
        chipSweep(chipEntry,i==3?8:i==4||i==5?10:15);
        int peakBin=0;
        for(int b=1;b<60;b++)if(bands[b+2]>bands[peakBin+2])peakBin=b;
        if(i==0||i==6)REQUIRE(!bands[peakBin+2]);
        if(i==1){REQUIRE(peakBin==43 && bands[45]==24);memcpy(tone,bands+2,60);}
        if(i==2)REQUIRE(!memcmp(tone,bands+2,60));
        if(i==3)REQUIRE(peakBin==43 && bands[45]==18);
        if(i==4||i==5)REQUIRE(peakBin==35 && bands[37]==18);
    }
    byte *scale=mem[4]+symbol("build/view.sym","BandScale")-0x4000;
    REQUIRE(scale[0]==0 && scale[24]==32);
    for(int i=1;i<256;i++)REQUIRE(scale[i]>=scale[i-1] && scale[i]<=32);
    memset(bands,0,104);regs[7]=0x3e;regs[8]=8;regs[9]=regs[10]=0;
    chipSweep(chipEntry,0);
    REQUIRE(scale[bands[45]]==7);
    // Одиночный F должен сохраниться даже на чужой фазе. После него тишина.
    unsigned phaseAddr=symbol("build/view.sym","BandPhase")-0x4000;
    for(int phase=0;phase<3;phase++){
        memset(bands,0,104);
        mem[4][phaseAddr]=phase;
        regs[8]=15;cpu.IY.W=0x8000;call(chipEntry,0);
        regs[8]=0;cpu.IY.W=0x8000;call(chipEntry,0);
        REQUIRE(scale[bands[45]]==32);
    }
    // Один канал: тон P=256, пила P=4. Два раздельных максимума.
    memset(bands,0,104);memset(regs,0,14);
    regs[1]=1;regs[7]=0x3e;regs[8]=16;regs[11]=4;
    cpu.IY.W=0x8000;chipSweep(chipEntry,8);
    REQUIRE(bands[2+28]==14 && bands[2+43]==18);
    // Крайние октавы. Низкая нота слева, высокая справа.
    for(int i=0;i<2;i++){
        memset(bands,0,104);regs[8]=15;
        int period=i?14:3344;
        regs[0]=period;regs[1]=period>>8;
        cpu.IY.W=0x8000;chipSweep(chipEntry,0);
        REQUIRE(bands[2+(i?59:0)]==24);
    }
    memcpy(regs,backup,14);
    puts("Spectrum tone / noise ignored / saw x16 / triangle x32 / shared envelope OK");
}
static int audioT;
static void frame(void){inFrame=1;call(0x38,0);inFrame=0;audioT=cycles;REQUIRE(api(36,0)==0);audioT+=cycles;}
static void queueKey(byte code){
    int h=mem[0][0x3d1e];
    mem[0][0x3d60+h*2]=code;
    mem[0][0x3d1e]=(h+1)&15;
}
static void press(byte code){
    queueKey(code);
    call(0x4003,0);
    frame();
}
static void click(int x,int y){
    mem[0][0x3d11]=x;mem[0][0x3d12]=y;mem[0][0x3d20]++;mem[0][0x3d21]++;
    call(0x4003,0);frame();
}
// Тест только времени передачи. Готовые байты в #C1 выдаёт модель порта.
// Короткая развёртка, BC постоянно #FFFD. INIR менял бы старший байт порта.
static void scopeCost(void){
    byte prev=reg, backup[256]; memcpy(backup,mem[2],256);
    byte *code=mem[2];
    for(int i=0;i<32;i++){
        *code++=0xed; *code++=0x78; // IN A,(C)
        *code++=0x77; *code++=0x23; // LD (HL),A / INC HL
    }
    *code++=0x1d; *code++=0xc2; *code++=0; *code++=0x80; *code++=0xc9;
    reg=0xc1;
    int lengths[]={960,1152,1344,2016,2688};
    for(int i=0;i<5;i++){
        int n=lengths[i];scopeReads=0;
        cpu.HL.W=0x9000;cpu.BC.W=0xfffd;cpu.DE.W=n/32;
        call(0x8000,0);
        REQUIRE(scopeReads==n);
        for(int j=0;j<n;j++)REQUIRE(mem[2][0x1000+j]==(byte)j);
        printf("FRAME mock #FFFD %d bytes = %d T (no WAIT)\n",n,cycles);
    }
    scopeReads=-1;reg=prev;memcpy(mem[2],backup,256);
}
static int verify_events(int channels){
    int mask=0;
    for(int c=0;c<channels;c++){
        byte *ev=mem[0]+0x3100+64*c;
        int count=ev[4]&127;
        REQUIRE(count<=19);
        for(int j=0;j<count;j++){
            int off=ev[25+j*2]+256*ev[26+j*2];
            int n=mem[0][0x300a]+256*mem[0][0x300b];
            REQUIRE(off<n);
            REQUIRE(mem[0x21+((4096+off)>>14)][(4096+off)&16383]==ev[6+j]);
        }
        if(count && ev[5]!=255)mask|=1<<c;
    }
    return mask;
}
#include "compare_pt3.inc"
int main(int argc,char **argv){
    if(argc<2){puts("run.bat path-to-test.pt3");return 2;}
    disk(argv[1]);
    bank(0,"build/core.bin");bank(4,"build/view.bin");bank(0x1b,"build/view_lut.bin");bank(2,"build/start.bin");
    bank(0x14,"drivers/fat32/build/fat32.bin");bank(0x15,"build/fatwork.bin");
    bank(0x1a,"build/pt.bin");bank(0x18,"build/disk.bin");bank(0x19,"build/player.bin");
    byte *port=mem[0x15]+0x3900;
    byte stub[]={8,57,10,57,8,57,8,57,0xaf,0xc9,0xd3,0xfa,0xaf,0xc9};
    memcpy(port,stub,sizeof stub);
    ResetZ80(&cpu);memcpy(mem[0]+0x3d01,page,4);
    REQUIRE(api(12,0)==3);
    REQUIRE(api(0,0)==0 && api(1,0)==1);
    available=0;chips=0;
    REQUIRE(api(16,0)==0 && api(0,0)==0 && cpu.BC.B.l==0);
    chips=2;ayreg[0][0]=12;ayreg[1][0]=34;
    REQUIRE(api(16,0)==0 && api(0,0)==0 && cpu.BC.B.l==48);
    REQUIRE(ayreg[0][0]==12&&ayreg[1][0]==34&&chip==0);
    // #FF и #FE могут отвечать по-разному. Детект не трогает R13.
    int shapes=r13[0]+r13[1];
    ayreg[0][1]=7;ayreg[1][1]=10;
    chips=0;
    REQUIRE(api(16,0)==0 && mem[0][0x3009]==0);
    cpu.BC.B.h=0; REQUIRE(api(37,1)==5);
    chips=2;
    ayMask=1;
    REQUIRE(api(16,0)==0 && mem[0][0x3009]==0x21);
    cpu.BC.B.h=0; REQUIRE(api(37,2)==0);
    cpu.BC.B.h=1; REQUIRE(api(37,2)==10);
    ayMask=2;
    REQUIRE(api(16,0)==0 && mem[0][0x3009]==0x12);
    ayMask=0;fmMask=3;
    REQUIRE(api(16,0)==0 && mem[0][0x3009]==0x33);
    fmMask=1;ayMask=2;
    REQUIRE(api(16,0)==0 && mem[0][0x3009]==0x13);
    fmMask=0;ayMask=0;fxreply=2;
    REQUIRE(api(16,0)==0 && mem[0][0x3009]==0x42 && mem[0][0x3011]==2);
    REQUIRE(mem[0][0x300f]==0 && mem[0][0x3010]==3);
    cpu.BC.B.h=1; REQUIRE(api(37,2)==10);
    cpu.BC.B.h=2; REQUIRE(api(37,2)==0);
    cpu.BC.B.h=3; REQUIRE(api(37,2)==10);
    fxreply=3;
    REQUIRE(api(16,0)==0 && mem[0][0x3011]==3 && mem[0][0x3009]==0x44);
    cpu.BC.B.h=3; REQUIRE(api(37,2)==0);
    badFX=1;
    REQUIRE(api(16,0)==0 && mem[0][0x3011]==0 && mem[0][0x300f]==0);
    badFX=0;fxBusy=1;
    REQUIRE(api(16,0)==0 && mem[0][0x3011]==0);
    fxBusy=0;fxreply=0;chips=1;
    REQUIRE(api(16,0)==0 && mem[0][0x3009]==2);
    cpu.BC.B.h=0; REQUIRE(api(37,2)==9);
    cpu.BC.B.h=0; REQUIRE(api(37,1)==0);
    REQUIRE(ayreg[0][0]==12 && ayreg[1][0]==34 && ayreg[0][1]==7 && ayreg[1][1]==10);
    REQUIRE(chip==0 && reg==0 && shapes==r13[0]+r13[1]);
    puts("AY single / mixed TS / FM status / per-chip FX / requirements OK");
    if(getenv("PULSE_AY_DLL")){
        HMODULE rp=LoadLibraryA(getenv("PULSE_AY_DLL"));REQUIRE(rp);
        int (*initAY)(const char*)=(int (*)(const char*))GetProcAddress(rp,"trin_init");
        cardRun=(void (*)(unsigned))GetProcAddress(rp,"trin_run");
        cardRead=(byte (*)(void))GetProcAddress(rp,"trin_read");
        cardWrite=(void (*)(int,byte))GetProcAddress(rp,"trin_write");
        REQUIRE(initAY && cardRun && cardRead && cardWrite && initAY(NULL));
        REQUIRE(api(16,0)==0 && api(0,0)==0 && cpu.BC.B.l==112);
        REQUIRE(mem[0][0x3009]==0x44 && mem[0][0x3011]==3);
        REQUIRE(mem[0][0x300f]==3 && mem[0][0x3010]==3);
        puts("Z80 ProbeAY through trinity_card.dll: #FF FX3 / #FE FX3 OK");
        rpWrites=(const RpWrite *(*)(int*))GetProcAddress(rp,"trin_writes");
        REQUIRE(rpWrites);
        if(getenv("PULSE_SCOPE_TEST")){
            unsigned pump=symbol("build/pulse.sym","ScopePump");
            mem[0][0x3000]=2;mem[0][0x3001]=1;mem[0][0x3060]=2;
            cardWrite(0,0xfe);cardWrite(0,7);cardWrite(1,63);
            cardWrite(0,10);cardWrite(1,15);
            for(int i=0;i<4;i++){call(pump,0);cardRun(20000);}
            if(getenv("PULSE_OLD_SCOPE")){
                REQUIRE(api(40,0)==0);
                puts("Z80 Pulse_Scope: old firmware safely ignored");
            }else{
                printf("Z80 Pulse_Scope: pump %d T (no WAIT)\n",cycles);
                REQUIRE(api(40,0)==3 && cpu.BC.W==0x2018);
                unsigned y=cpu.HL.W;
                REQUIRE(mem[0][y]==12 && mem[0][y+160]==0 && mem[0][y+191]==0);
                waveTest(y);
                mem[0][0x3060]=1;
                for(int i=0;i<2;i++){call(pump,0);cardRun(20000);}
                REQUIRE(api(40,0)==1 && cpu.HL.W==y);
                puts("Z80 Pulse_Scope through Trinity SDK: 192 and 96 bytes OK");
            }
            mem[0][0x3000]=0;call(pump,0);REQUIRE(api(40,0)==0);
            mem[0][0x3001]=0;mem[0][0x3060]=0;
            puts("Z80 Pulse_Scope stop OK");
        }
        rpRun=cardRun;
        cardRun=NULL; // поток watchdog DLL живёт до завершения процесса
    }
    chips=2;fxreply=1;fxpos=0;
    REQUIRE(api(16,0)==0 && api(0,0)==0 && cpu.BC.B.l==112 && fxpos==5);
    fxreply=0;chips=0;available=1;neogs=1;
    REQUIRE(api(16,0)==0 && api(15,0)==0 && RdZ80(cpu.HL.W+1)==2 && RdZ80(cpu.HL.W)==1);
    puts("Trinity AY independent / NeoGS compatible OK");
    REQUIRE(api(38,0)==0 && cpu.BC.B.h==2 && cpu.BC.B.l==31);
    REQUIRE(read24(cpu.HL.W)==gsTotal && read24(cpu.DE.W)==gsFree);
    neogs=0;chips=1;
    gsTotal=114688;gsFree=65537;
    REQUIRE(api(16,0)==0 && api(38,0)==0 && cpu.BC.B.h==1);
    REQUIRE(read24(cpu.HL.W)==gsTotal && read24(cpu.DE.W)==65537 && mem[0][0x30e5]==3);
    gsFree=0;
    REQUIRE(api(16,0)==0 && mem[0][0x30e5]==3 && !read24(0x30e9));
    gsFree=gsTotal+1;
    REQUIRE(api(16,0)==0 && mem[0][0x30e5]==1);
    noFree=1;
    REQUIRE(api(16,0)==0 && mem[0][0x30e5]==1 && !read24(0x30e9));
    noFree=0;available=0;
    REQUIRE(api(16,0)==0 && api(38,0)==5 && !mem[0][0x30e5] && !read24(0x30e6));
    available=1;gsTotal=4194304;gsFree=3145728;
    puts("GS total / free LE24 / empty / invalid / timeout / absent OK");
    REQUIRE(api(16,0)==0 && api(0,0)==0 && cpu.BC.B.l==17);
    puts("Probe absent / TS only / classic GS + AY / restore OK");
    chips=2;
    REQUIRE(api(16,0)==0 && api(0,0)==0 && cpu.BC.B.l==49);
    if(argc>7){
        memset(card,0,sizeof card);disk(argv[7]);
    }
    REQUIRE(api(6,0)==0);
    printf("FAT entries %d\n",api(9,0));
    REQUIRE(api(9,0)==3);
    REQUIRE(api(7,2)==0 && api(9,0)==2);
    REQUIRE(api(7,0)==0 && api(9,0)==3);
    puts("FAT32 root / subdirectory / parent OK");
    // Подменяем содержимое TUNE.PT3 только в тестовом образе FAT.
    // Проверяем полный путь Pulse_Load -> AY_CHECK, без запуска PLAY.
    {
        byte *file=card+834*512;
        static byte original[49152];
        unsigned len=0;
        memcpy(&len,card+833*512+28,4);
        memcpy(original,file,len);
        memset(file,'A',len);
        REQUIRE(api(5,0)==3 && api(0,0)==0);
        memcpy(file,original,len);
        unsigned base=0;
        if(len>=16 && !memcmp(file+len-4,"02TS",4))
            base=file[len-12]+256u*file[len-11]; // проверить и вторую половину
        REQUIRE(base+203<len);
        byte *part=file+base;
        part[102]=part[101];
        REQUIRE(api(5,0)==3);
        part[102]=original[base+102];
        part[201]=1; // индекс не кратен 3
        REQUIRE(api(5,0)==3);
        part[201]=original[base+201];
        unsigned p=part[103]+256u*part[104]+2u*part[201];
        REQUIRE(base+p+6<=len);
        for(unsigned ch=0;ch<3;ch++){
            unsigned off=p+ch*2;
            part[off]=part[off+1]=ch==1 ? 0xff : 0;
            REQUIRE(api(5,0)==3 && api(0,0)==0);
            memcpy(part+off,original+base+off,2);
        }
        puts("PT3 reject text / loop / order / A B C pointers OK");
    }
    REQUIRE(api(13,0)==1 && api(13,1)==2);
    // Даже при рабочем FX одиночный PSG не принимает пару 02TS.
    unsigned tuneSize=0;
    memcpy(&tuneSize,card+833*512+28,4);
    if(tuneSize>=16 && !memcmp(card+834*512+tuneSize-4,"02TS",4)){
        chips=1;fxreply=1;fxpos=0;
        REQUIRE(api(16,0)==0 && api(6,0)==0);
        REQUIRE(mem[0][0x3011]==1 && mem[0][0x3009]==4);
        REQUIRE(api(5,0)==9 && api(0,0)==0);
        chips=2;fxreply=0;
        REQUIRE(api(16,0)==0 && api(6,0)==0);
        puts("TS2 single AY rejection OK");
    }
    REQUIRE(api(5,0)==0 && api(0,0)==1);
    REQUIRE(api(1,0)==0 && api(0,0)==2);
    REQUIRE(api(34,0)==0);
    byte *track=mem[0]+cpu.HL.W;
    int extended=(argc>7 || getenv("PULSE_LOOP_TEST")!=NULL);
    unsigned estimate=track[6]+256*track[7]+65536*track[8];
    printf("ROW orders=%d patterns=%d speed=%d ticks=%u\n",track[1],track[2],track[3],estimate);
    REQUIRE(estimate && track[1]>=track[2] && track[2]);
    if(getenv("PULSE_COMPARE")){compare_pt3(estimate);if(argc>7){free(viewTrace);viewTrace=NULL;}}
    peak=0;
    int before=ay;
    int active[6]={0},eventMask=0;
    for(int i=0;i<(extended?1500:100);i++){
        int prev[]={r13[0],r13[1]};
        frame();
        for(int c=0;c<mem[0][0x3060];c++){
            byte shape=mem[0][0x3060+24+14*c+13];
            REQUIRE(r13[c]-prev[c]==(shape<128));
            if(shape<128)REQUIRE(ayreg[c][13]==shape);
        }
        if(i==0){
            cpu.DE.W=0;
            REQUIRE(api(33,0)==0 && cpu.BC.B.h==1);
            word serial=cpu.DE.W;
            REQUIRE(serial && api(33,0)==0 && !cpu.BC.B.h && cpu.DE.W==serial);
        }
        eventMask|=verify_events(6);
        for(int c=0;c<6;c++){
            byte *r=ayreg[c/3];
            if((r[8+c%3]&31) && ((r[7]>>(c%3))&9)!=9)active[c]++;
        }
    }
    if(extended){
        REQUIRE(eventMask==63);
        printf("ROW IM1 peak %d T over 1500 ticks\n",peak);
        if(estimate>=1500 && estimate<50000){
            for(unsigned t=1500;t<estimate;t++)frame();
            cpu.DE.W=0;REQUIRE(api(35,0)==0 && cpu.DE.W==0);
            frame();cpu.DE.W=0;REQUIRE(api(35,0)==0 && cpu.DE.W==1);
            REQUIRE(api(0,0)==1);
            int endedWrites=ay;
            frame();frame();REQUIRE(ay==endedWrites);
            for(int c=0;c<6;c++)REQUIRE(ayreg[c/3][8+c%3]==0);
            REQUIRE(api(1,0)==0);frame();
            cpu.DE.W=0;REQUIRE(api(35,0)==0 && cpu.DE.W==0);
            printf("ROW first loop at %u ticks OK\n",estimate);
        }
        printf("TS2 active A-F %d %d %d %d %d %d\n",active[0],active[1],active[2],active[3],active[4],active[5]);
        for(int c=0;c<6;c++)REQUIRE(active[c]>0);
    }
    REQUIRE(ay>before+100);
    REQUIRE(api(6,0)==7);
    REQUIRE(api(3,0)==0 && api(0,0)==3);
    before=ay;frame();REQUIRE(ay==before);
    REQUIRE(api(4,0)==0);frame();REQUIRE(ay>before);
    REQUIRE(api(2,0)==0 && api(0,0)==1);
    if(extended){
        for(int c=0;c<6;c++)REQUIRE(ayreg[c/3][8+c%3]==0);
        byte *dir=card+833*512,*song=dir+512;
        int old=dir[28]+256*dir[29];
        REQUIRE(!memcmp(song+old-4,"02TS",4));
        for(int n=43008;n<=45057;n+=n==43008?2048:1){
            memmove(song+n-16,song+old-16,16);
            memset(song+old-16,0,n-old);
            int second=song[n-6]+256*song[n-5]+n-old;
            song[n-6]=(byte)second;song[n-5]=(byte)(second>>8);
            old=n;put32(dir+28,n);
            for(int j=0;j<(n+511)/512;j++)put32(card+33*512+4*(3+j),j==(n-1)/512?0xfffffff:4+j);
            REQUIRE(api(6,0)==0);
            if(n>45056){REQUIRE(api(5,0)==4 && api(0,0)==0);break;}
            REQUIRE(api(5,0)==0);
            for(int j=0;j<n;j++)REQUIRE(mem[0x21+((4096+j)>>14)][(4096+j)&16383]==song[j]);
            REQUIRE(api(1,0)==0);frame();REQUIRE(api(29,0)==0 && cpu.BC.B.h==52);
            REQUIRE(RdZ80(cpu.HL.W)==2 && RdZ80(cpu.HL.W+8)==1);
            REQUIRE(api(2,0)==0);
        }
        // Two patterns, three orders, two different speeds, loop to order 1.
        memset(song,0,1024);put32(dir+28,1024);
        memcpy(song,"ProTracker 3.6",14);song[98]=32;song[100]=5;
        song[101]=3;song[102]=1;song[103]=210;
        song[201]=0;song[202]=3;song[203]=0;song[204]=255;
        for(int j=0;j<6;j++){song[210+j*2]=32*j;song[211+j*2]=1;}
        for(int j=0;j<32;j++){song[105+2*j]=0;song[106+2*j]=2;}
        for(int j=0;j<16;j++){song[169+2*j]=16;song[170+2*j]=2;}
        song[513]=song[529]=1;
        byte a0[]={0xb1,1,0xd2,0x43,0xcf,0xb9,0x12,0x34,9,3,0x59,0,4,0xb9,0x12,0x34,0xc0,0};
        byte a1[]={9,0xd0,2,0};
        byte b0[]={0xb1,2,0x10,6,0xd0,0};
        byte c0[]={0xb1,2,0xf3,8,0xd0,0};
        byte b1[]={0xb1,1,0x18,0x45,0x67,10,0xd0,0};
        memcpy(song+256,a0,sizeof a0);memcpy(song+352,a1,sizeof a1);
        memcpy(song+288,b0,sizeof b0);memcpy(song+320,c0,sizeof c0);
        memcpy(song+384,b1,sizeof b1);memcpy(song+416,c0,sizeof c0);
        memcpy(singlePT3,song,sizeof singlePT3);
        int triggers=r13[0];
        REQUIRE(api(6,0)==0 && api(5,0)==0 && api(1,0)==0 && api(34,0)==0);
        REQUIRE(r13[0]==triggers);
        for(int j=0;j<13;j++)REQUIRE(ayreg[0][j]==0);
        track=mem[0]+cpu.HL.W;
        printf("ROW fixture ticks=%d orders=%d patterns=%d loop=%d\n",track[6],track[1],track[2],track[10]);
        REQUIRE(track[6]==18 && track[10]==8 && track[1]==3 && track[2]==2);
        cpu.DE.W=0;REQUIRE(api(33,0)==0 && !cpu.DE.W);
        word last=0;
        injectAt=symbol("build/pulse.sym","PT.PD_Save");
        for(int t=0;t<=18;t++){
            if(!t){
                inFrame=1;call(0x38,0);inFrame=0;
                int writes=ay;
                inFrame=1;call(0x38,0);inFrame=0;
                REQUIRE(ay==writes && mem[0][0x3068]==1);
                REQUIRE(api(36,0)==0);
            }else frame();
            cpu.DE.W=last;
            if(t==0||t==4||t==8||t==10||t==14)triggers++;
            REQUIRE(r13[0]==triggers && ayreg[0][13]==8);
            REQUIRE(api(33,0)==0);
            REQUIRE(cpu.BC.B.h==(t==0||t==4||t==8||t==10||t==14));
            last=cpu.DE.W;
            byte *row=mem[0]+cpu.HL.W,*cell=row+8;
            if(t==0){
                REQUIRE(cell[32+5]==3 && cell[32+16]==9);
                REQUIRE(cell[64+5]==4 && cell[64+6]==3 && cell[64+16]==9);
                REQUIRE(cell[4]==9 && cell[5]==2 && cell[6]==3 && cell[7]==64);
                REQUIRE(cell[9]==4 && cell[12]==11 && cell[13]==1);
                REQUIRE(cell[16]==8 && cell[17]==8 && cell[18]==0x34 && cell[19]==0x12);
                REQUIRE(cell[20]==1 && cell[21]==4 && cell[24]==4 && cell[25]==0);
            }
            if(t==4)REQUIRE(cell[4]==254 && cell[5]==255 && cell[9]==1 && cell[32+4]==255 && !cell[32+9]);
            if(t==8)REQUIRE(cell[32+5]==5 && cell[32+16]==8 && cell[32+18]==0x67 && cell[32+19]==0x45);
            if(t==8)REQUIRE(cell[4]==255 && cell[0]==1 && cell[1]==1 && cell[3]==2);
            cpu.DE.W=0;
            REQUIRE(api(35,0)==0 && cpu.BC.B.h==(t==18));
            if(t==18)REQUIRE(cpu.DE.W==1 && api(35,0)==0 && !cpu.BC.B.h && row[4]==18 && api(0,0)==1);
        }
        REQUIRE(api(2,0)==0);
        REQUIRE(!injectAt);
        puts("ROW R13 retrigger / speed / reversed arguments / empty / release / end OK");
        // Nineteen entries fit in a channel log. The twentieth sets bit 7.
        for(int count=19;count<=20;count++){
            memset(song+256,0xcf,count-1);
            song[256+count-1]=0x59;song[256+count]=0;
            REQUIRE(api(6,0)==0 && api(5,0)==0 && api(1,0)==0);
            frame();
            byte *log=mem[0]+0x3100;
            REQUIRE(log[4]==(count==19?19:147));
            REQUIRE(log[24]==(count==19?0x59:0xcf));
            REQUIRE(log[61]==18 && log[62]==1 && !log[63]);
            REQUIRE(log[64+4]==3 && log[64+6]==0xb1);
            REQUIRE(api(2,0)==0);
        }
        puts("PT3 log limit / next channel intact OK");
        put32(dir+28,4096);song[100]=0;
        REQUIRE(api(6,0)==0 && api(5,0)==3 && api(0,0)==0);
        puts("EVA 42/44 KiB exact / overflow / invalid PT3 OK");
        memset(card,0,sizeof card);disk(argv[1]);
    }
    puts("PT3 IM1 / pause / resume / stop OK");
    if(getenv("PULSE_PT2_TEST")){
        memset(card,0,sizeof card);disk(getenv("PULSE_PT2_TEST"));
        card[833*512+10]='2';
        REQUIRE(api(6,0)==0 && api(5,0)==0 && api(1,0)==0);
        int steps=0;
        while(mem[0][0x3000]==2 && steps++<50000)frame();
        REQUIRE(steps>1 && api(0,0)==1);
        cpu.DE.W=0;REQUIRE(api(35,0)==0 && cpu.DE.W==1);
        for(int c=0;c<3;c++)REQUIRE(ayreg[0][8+c]==0);
        int lastWrite=ay;
        frame();REQUIRE(ay==lastWrite);
        printf("PT2 loop stopped at %d frames OK\n",steps);
        memset(card,0,sizeof card);disk(argv[1]);
    }
    // Запуск с нуля до HALT, реальный старт, детект, отрисовка и клавиатура.
    memset(mem[0]+0x3000,0,256);
    page[0]=254; page[1]=5; cpu.PC.W=0x8000;
    for(int i=0;i<5000000 && !(cpu.IFF&IFF_HALT);i++)ExecZ80(&cpu,1);
    REQUIRE(cpu.IFF&IFF_HALT);
    cpu.IFF&=~IFF_HALT;
    checkVideo=1;
    frame();
    REQUIRE(front==18 && !memcmp(mem[front]+66,"GS:   Compatible",16));
    REQUIRE(!memcmp(mem[front]+256+72,"4096 KB",7));
    for(int x=84;x<88;x++) REQUIRE(mem[front][x]==0);
    REQUIRE(!memcmp(mem[front]+2*256+66,"Chip: TS",8));
    REQUIRE(front==18 && sat[31]==0x24 && sat[37]==0x24 && sat[32]==6 && sat[38]==70);
    FILE *art=fopen("docs/Pulse-TS/logo.4bpp","rb");REQUIRE(art);
    for(int y=0;y<24;y++)for(int x=0;x<64;x++)REQUIRE(fgetc(art)==mem[8][y*256+x]);
    fclose(art);
    art=fopen("docs/Pulse-TS/buttons.4bpp","rb");REQUIRE(art);
    for(int i=0;i<10;i++)for(int y=0;y<16;y++)for(int x=0;x<8;x++)
        REQUIRE(fgetc(art)==mem[8][y*256+64+i*8+x]);
    fclose(art);
    clockTest();
    spectrumTest();
    unsigned nt=symbol("build/view.sym","Note_T")-0x8000;
    REQUIRE(!(nt&255) && nt+768<=16384);
    for(unsigned n=0;n<256;n++){
        byte *p=mem[0x1b]+nt+n;
        if(n<96)REQUIRE(p[0]=="CCDDEFFGGAAB"[n%12] && p[256]=="-#-#--#-#-#-"[n%12] && p[512]=='1'+n/12);
        if(n==254)REQUIRE(p[0]=='O' && p[256]=='F' && p[512]=='F');
        if(n==255)REQUIRE(p[0]=='.' && p[256]=='.' && p[512]=='.');
    }
    puts("Silent probe / player on first frame OK");
    videoWrites=0; // считаем записи только за интервал простоя
    int initial=flips, copies=syncCopies;
    REQUIRE(copies==1);
    for(int k=0;k<10;k++){call(0x4003,0);frame();}
    REQUIRE(flips==initial && videoWrites==0 && syncCopies==copies);
    press(0xf2);
    REQUIRE(front==16 && mem[front][9*256+193]==0xc0);
    videoWrites=0;
    press(0xf2);
    REQUIRE(front==18 && mem[front][10*256+193]==0xc0 && mem[front][8*256+193]==5);
    REQUIRE(videoWrites==47 && syncCopies==copies+2);
    printf("Flip in IM1 / idle 0 / cursor %d video writes OK\n",videoWrites);
    press(0xf5);press(0xf5);
    REQUIRE(api(0,0)==0 && cpu.BC.B.l==49);
    for(int i=0;i<5;i++) REQUIRE(sat[6*i]==76 && sat[6*i+1]==0x22 &&
        sat[6*i+2]==80+i*20 && sat[6*i+4]==16+2*i);
    click(67,6);
    REQUIRE(!memcmp(mem[front]+7*256+67,"SD 1",4) && !memcmp(mem[front]+8*256+67,"SD 2",4));
    click(68,8);REQUIRE(mem[0][0x3015]==1);
    press(0x23);press(0xf5);press(0x5a);REQUIRE(!mem[0][0x3015]);
    click(79,6);REQUIRE(!memcmp(mem[front]+8*256+77,"PT3",3));
    click(77,8);REQUIRE(mem[0][0x3016]==1 && !memcmp(mem[front]+9*256+66,"tracks",6));
    press(0x2b);press(0xf2);press(0x76);REQUIRE(mem[0][0x3016]==1 && api(0,0)==0);
    press(0x2b);click(68,9);REQUIRE(mem[0][0x3016]==1 && !mem[0][0x3017]);
    press(0x2b);press(0xf5);press(0x5a);REQUIRE(!mem[0][0x3016]);
    REQUIRE(!memcmp(mem[front]+9*256+66,"demo",4) && !memcmp(mem[front]+9*256+84,"mod",3));
    REQUIRE(!memcmp(mem[front]+4*256+66,"SD1:/",5));
    click(67,10); click(67,10);
    REQUIRE(!memcmp(mem[front]+4*256+66,"SD1:/tracks/",12));
    click(67,4);
    REQUIRE(!memcmp(mem[front]+4*256+66,"SD1:/ ",6));
    puts("MENU drive / filter / outside / Esc OK");
    // Вызываем только вход экрана. В очередь PS/2 кладём Enter, затем Space.
    press(0x5a);
    REQUIRE(api(0,0)==2 && cpu.BC.B.h==1);
    frame();
    REQUIRE(api(34,0)==0);
    track=mem[0]+cpu.HL.W;
    estimate=track[6]+256*track[7]+65536*track[8];
    // Один IM1 и настоящий FrameWork за период. Не использовать frame():
    // он отдельно вызывает PlayerPump, маскируя пропуски основного цикла.
    if(getenv("PULSE_TIMING")){
        unsigned work=symbol("build/pulse.sym","FrameWork");
        unsigned late=symbol("build/pulse.sym","PT3Late");
        unsigned ready=symbol("build/pulse.sym","PT3Ready");
        unsigned start=read24(0x3068),worst=0,when=0,over7=0,over14=0;
        REQUIRE(viewTrace && start==2);
        pc.input=symbol("build/pulse.sym","Interrupt.input");
        pc.view=symbol("build/pulse.sym","ViewDispatch");
        pc.tail=symbol("build/pulse.sym","PlayerPump");
        pc.play=symbol("build/pulse.sym","PT.PLAY");
        pc.publish=symbol("build/pulse.sym","PT3Publish");
        pc.send=symbol("build/pulse.sym","PT3Send");
        pc.spectrum=symbol("build/view.sym","SpectrumAY");
        pc.draw=symbol("build/view.sym","SpectrumDraw");
        pc.wave=symbol("build/view.sym","DrawScopes");
        unsigned waveMax=0,waveSum=0,waveFrames=0;
        if(rpRun && getenv("PULSE_SCOPE_TEST")){
            cardRun=rpRun;
            mem[0][0x3011]=3;
            mem[0][0x300f]=mem[0][0x3010]=3;
            mem[0x19][symbol("build/pulse.sym","ScopePhase")-0x4000]=0;
        }
        unsigned sum=0,peakSpec=0,low=~0u,sumMix=0,sumDraw=0,peakTick=0;
        captureAddr=symbol("build/pulse.sym","PT.PD_LP2");
        captureEnd=symbol("build/pulse.sym","PT.PD_Read");unsigned max1=0,max2=0,maxBoth=0,maxFull=0;
        double totalRef=0;
        for(unsigned i=0;i<estimate;i++){
            if(max1<refOne[i])max1=refOne[i];
            if(max2<refTwo[i])max2=refTwo[i];
            if(maxBoth<refCore[i])maxBoth=refCore[i];
            if(maxFull<refT[i])maxFull=refT[i];
            totalRef+=refCore[i];
        }
        printf("REFERENCE max1=%u max2=%u both=%u mean=%.1f withOUT=%u\n",max1,max2,maxBoth,totalRef/estimate,maxFull);
        FILE *journal=fopen("build/pt-events.bin","wb");REQUIRE(journal);
        measuring=1;
        for(unsigned t=start;t<estimate;t++){
            AyLog out={0};
            captureCost=opcodes=0;
            REQUIRE(mem[0][ready]);memset(&stamp,0,sizeof stamp);
            trace=&out;traceReg=reg;traceChip=chip;
            inFrame=1;call(0x38,0);inFrame=0;trace=NULL;
            unsigned irq=cycles;
            REQUIRE(fwrite(mem[0]+0x3100,64,6,journal)==6);
            REQUIRE(!memcmp(&out,viewTrace+t,sizeof out));
            if(cardRun)cardRun(3000);
            call(work,0);
            if(cardRun && mem[0][0x35ff]){
                unsigned w=stamp.waveEnd-stamp.wave;
                if(w>waveMax)waveMax=w;
                waveSum+=w;waveFrames++;
            }
            unsigned cost=irq+cycles+13+4+17+12;
            REQUIRE(stamp.end>stamp.draw && stamp.draw>stamp.spectrum && stamp.tail>stamp.view);
            unsigned spec=stamp.end-stamp.spectrum;
            sum+=spec;sumMix+=stamp.draw-stamp.spectrum;sumDraw+=stamp.end-stamp.draw;
            if(spec>peakSpec){peakSpec=spec;peakTick=t;}
            if(spec<low)low=spec;
            if(t+1<estimate && cost>worst)printf("REFERENCE next=%u one=%u two=%u core=%u withOUT=%u opcodes=%u inline=%u play=%u\n",t+1,refOne[t+1],refTwo[t+1],refCore[t+1],refT[t+1],opcodes,captureCost,stamp.publish-stamp.play);
            if(cost>worst){
                worst=cost;when=t;
                printf("BREAKDOWN tick=%u irq=%u send=%u input=%u prep=%u play=%u view=%u spectrum=%u rest=%u total=%u\n",
                    t,irq,stamp.sent-stamp.send,irq-stamp.input,stamp.view,stamp.publish-stamp.play,
                    stamp.tail-stamp.view,spec,cycles-stamp.tail+46,cost);
            }
            over7+=cost>140000;over14+=cost>280000;
        }
        printf("SPECTRUM min=%u mean=%.1f mix=%.1f draw=%.1f max=%u tick=%u\n",low,
            (double)sum/(estimate-start),(double)sumMix/(estimate-start),(double)sumDraw/(estimate-start),peakSpec,peakTick);
        if(cardRun){
            REQUIRE(waveFrames>estimate/2);
            printf("SCOPE T frames=%u avg=%u peak=%u\n",waveFrames,waveSum/waveFrames,waveMax);
        }
        fclose(journal);
        unsigned skipped=mem[0][late]+256*mem[0][late+1];
        printf("TIMING ticks=%u worst=%u tick=%u over140k=%u over280k=%u late=%u (no WAIT)\n",estimate-start,worst,when,over7,over14,skipped);
        REQUIRE(!skipped && !over14);
        return 0;
    }
    int maxT=0,maxAudio=0,maxView=0,maxMenu=0,maxRun=0;long long sumView=0;
    printf("FRAME channels=%d\n",track[0]);
    scopeCost();
    int playingFlips=flips;
    // Укороченный прогон для треков короче 30 с. Основной тест проверяет
    // также управление и события после 1500-го тика на длинном модуле.
    unsigned viewTicks=getenv("PULSE_BENCH") && estimate<1504?estimate-3:1500;
    REQUIRE(viewTicks && viewTicks<=1500);
    byte *levels=mem[4]+symbol("build/view.sym","BandLevel")-0x4000+2;
    unsigned peakFrames=0;
    for(unsigned i=0;i<viewTicks;i++){
        AyLog shown={0};
        unsigned tickBefore=read24(0x3068);
        if(viewTrace){trace=&shown;traceReg=reg;traceChip=chip;}
        frame();int sound=audioT;
        if(viewTrace){
            trace=NULL;
            REQUIRE(tickBefore==i+2 && tickBefore<1502);
            REQUIRE(!memcmp(&shown,viewTrace+tickBefore,sizeof shown));
        }
        if(i==600||i==680){
            int h=mem[0][0x3d1e];
            mem[0][0x3d60+h*2]=i==600?0x2b:0x76;
            mem[0][0x3d61+h*2]=0;
            mem[0][0x3d1e]=(h+1)&15;
        }
        call(0x4003,0);int view=cycles;
        if(i==600)REQUIRE(sat[64]==221);
        if(i==680)REQUIRE(sat[64]==209);
        if(i==494 && getenv("PULSE_SCREEN")){
            FILE *edges=fopen("build/edges.bin","wb");REQUIRE(edges);
            fwrite(mem[8],1,16384,edges);fwrite(sat,1,sizeof sat,edges);fclose(edges);
            FILE *screen=fopen("build/stellar09.scr","wb");REQUIRE(screen);
            fwrite(mem[front],256,36,screen);fclose(screen);
        }
        peakFrames+=memchr(levels,32,60)!=NULL;
        sumView+=view;
        if(view>30000)printf("HIGH tick %u %d\n",i,view);
        if((i<600||i>680) && view>maxRun)maxRun=view;
        REQUIRE(api(36,0)==0);
        int total=sound+view+cycles;
        if(i>=600 && i<=680){if(total>maxMenu)maxMenu=total;}
        else if(total>maxT)maxT=total;
        if(sound>maxAudio)maxAudio=sound;
        if(view>maxView)maxView=view;
    }
    frame();
    if(viewTrace){puts("AY TRACE view 1500 ticks OK");free(viewTrace);viewTrace=NULL;}
    REQUIRE(!memcmp(mem[front]+35*256+2,"C-1",3));
    REQUIRE(!memcmp(mem[front]+35*256+59,"B-8",3));
    printf("AY frames displayed %d / %u\n",flips-playingFlips,viewTicks);
    REQUIRE(flips-playingFlips+1>=viewTicks);
    printf("Spectrum full scale %u / %u frames\n",peakFrames,viewTicks);
    printf("VIEW peak=%d (with menu %d) mean=%lld\n",maxRun,maxView,sumView/viewTicks);
    if(getenv("PULSE_BENCH")){REQUIRE(maxView<=30000);return 0;}
    REQUIRE(!memcmp(mem[front]+4*256+3,"Song: tune.pt3",14));
    REQUIRE(!memcmp(mem[front]+6*256+49,"00:30",5));
    const byte *panelAttrs=mem[front]+6*256+128;
    REQUIRE(panelAttrs[3]==mem[front][4*256+128+3]);
    REQUIRE(panelAttrs[10]==mem[front][4*256+128+9]);
    REQUIRE(panelAttrs[10]==panelAttrs[26] && panelAttrs[10]==panelAttrs[39]);
    REQUIRE(panelAttrs[10]==panelAttrs[49] && panelAttrs[10]!=panelAttrs[3]);
    REQUIRE(!memcmp(mem[front]+33*256+66,"1-3/3",5));
    printf("FRAME filter peak=%d T\n",maxMenu);
    printf("FRAME 1500 ticks Z80 peaks combined=%d audio=%d view=%d (no DMA waits)\n",maxT,maxAudio,maxView);
    if(getenv("PULSE_SCREEN")){
        FILE *screen=fopen("build/files.scr","wb");REQUIRE(screen);
        fwrite(mem[front],256,36,screen);fclose(screen);
    }
    REQUIRE(mem[front][8*256+3]==0x1c && mem[front][8*256+131]==0x1b && mem[front][8*256+189]==0x13);
    REQUIRE(!memcmp(mem[front]+6*256+3,"Order: ",7));
    for(int x=1;x<=62;x++)REQUIRE(!(mem[front][22*256+128+x]&0xf0));
    for(int x=9;x<=59;x+=10)REQUIRE(mem[front][22*256+128+x]==mem[front][22*256+128+x+3]);
    REQUIRE(mem[front][22*256+129]==0x0f && !memcmp(mem[front]+13*256+4," AY1 Ch A",9));
    REQUIRE(!memcmp(mem[front]+6*256+51,":",1));
    REQUIRE(sat[10]==28);
    // Статический резерв осциллографа в Tracker остаётся пустым.
    for(int y=23;y<=26;y++)for(int x=2;x<62;x++)REQUIRE(mem[front][256*y+x]==0);
    int lit=0,detachedPeak=0;
    byte font[2048];
    FILE *fnt=fopen("build/font.bin","rb");REQUIRE(fnt);
    REQUIRE(fread(font,1,sizeof font,fnt)==sizeof font);fclose(fnt);
    // Высокая точка над просветом означает удержание пика после спада.
    for(int x=2;x<62;x++){
        int gap=0;
        for(int y=34;y>=31;y--){
            byte code=mem[front][y*256+x];
            for(int line=7;line>=0;line--){
                if(!font[8*code+line])gap=1;
                else if(gap)detachedPeak++;
            }
        }
    }
    REQUIRE(detachedPeak>0);
    for(int x=2;x<62;x++)for(int y=31;y<=34;y++){
        byte glyph=mem[front][y*256+x];
        REQUIRE(glyph==' ' || (glyph>=0xb0 && glyph<=0xd3));
        lit+=glyph!=' ';
    }
    REQUIRE(lit>0);
    printf("Spectrum peak pixels %d, lit cells %d\n",detachedPeak,lit);
    REQUIRE(mem[front][27*256+2]==0x1d && mem[front][29*256+2]=='T');
    // Both channels retain the old data in RowFront. Only updated cells
    // may enter the scrolling history, even when the two chips drift apart.
    byte *live=mem[0]+symbol("build/pulse.sym","RowFront");
    for(int half=0;half<2;half++){
        live[0]++;live[3]=half?56:7;
        for(int c=0;c<6;c++){
            byte *cell=live+8+32*c;
            cell[2]=c<3?0x12:0x34;
            cell[4]=0;cell[5]=cell[6]=cell[7]=cell[11]=255;
        }
        call(0x4003,0);frame();
        byte *line=mem[front]+22*256;
        REQUIRE(!memcmp(line+1,half?"34":"12",2));
        for(int c=0;c<6;c++)
            REQUIRE(!memcmp(line+5+10*c,c/3==half?"C-1 ....":"... ....",8));
    }
    puts("Tracker asynchronous chip rows OK");
    click(57,10);
    REQUIRE(!memcmp(mem[front]+13*256+1," AY1 Ch A",9) && !memcmp(mem[front]+22*256+1," AY2 Ch A",9));
    REQUIRE(mem[front][20*256+2]==0x1d && mem[front][29*256+2]==0x1d);
    // В Scope обе области волн также пусты.
    for(int y=14;y<=19;y++)for(int x=2;x<62;x++)REQUIRE(mem[front][256*y+x]==0);
    for(int y=23;y<=28;y++)for(int x=2;x<62;x++)REQUIRE(mem[front][256*y+x]==0);
    click(78,1);
    REQUIRE(!memcmp(mem[front]+22*256+1," AY2 Ch A",9));
    click(86,1);
    click(48,10);
    REQUIRE(!memcmp(mem[front]+13*256+34," AY2 Ch A",9) && mem[front][22*256+129]==0x0f);
    puts("ROW progress bar / time / position / sprites OK");
    if(getenv("PULSE_PROFILE")){
        unsigned work=symbol("build/pulse.sym","FrameWork");
        REQUIRE(!borderCount);
        queueKey(0x32);call(work,0);REQUIRE(!borderLast);
        int peaks[16]={0},totalPeak=0;
        for(int t=0;t<250;t++){
            memset(blockT,0,sizeof blockT);
            inFrame=1;call(0x38,0);inFrame=0;int cost=cycles;
            REQUIRE(!borderLast);
            call(work,0);cost+=cycles;REQUIRE(!borderLast);
            if(cost>totalPeak)totalPeak=cost;
            for(int c=1;c<16;c++)if(blockT[c]>peaks[c])peaks[c]=blockT[c];
        }
        printf("BORDER 250 frames peak=%d T (no WAIT)\n",totalPeak);
        for(int c=1;c<16;c++)if(peaks[c])printf("BORDER %X peak=%d T\n",c,peaks[c]);
        REQUIRE(peaks[14] && peaks[13] && peaks[11] && peaks[7] && peaks[5] && peaks[12]);
        REQUIRE(peaks[15] && peaks[10] && peaks[6] && peaks[4]);
        queueKey(0x32);call(work,0);REQUIRE(!borderLast);
        int off=borderCount;
        frame();call(work,0);REQUIRE(borderCount==off && !borderLast);
    }
    FILE *sym=fopen("build/pulse.sym","r");REQUIRE(sym);
    unsigned dispatch=0;char line[256];
    while(fgets(line,sizeof line,sym))if(sscanf(line,"ViewDispatch: EQU %x",&dispatch)==1)break;
    fclose(sym);REQUIRE(dispatch);
    press(0x0d);call(dispatch,0);frame();
    REQUIRE(page[1]==4 && sat[1]==0x22 && sat[31]==0x24);
    REQUIRE(api(30,1)==5 && api(30,0)==0);
    int ticks=mem[0][0x3068];
    call(dispatch,0);frame();
    REQUIRE(mem[0][0x3068]==(byte)(ticks+1));
    press(0x0d);call(dispatch,0);frame();
    REQUIRE(page[1]==4 && api(0,0)==2 && api(9,0)==3);
    puts("Tab leaves player active / AY IM1 / catalog OK");
    press(0x29);
    REQUIRE(api(0,0)==3);
    // Мышь: клик Resume, затем Stop.
    mem[0][0x3d11]=31;mem[0][0x3d12]=10;mem[0][0x3d20]++;mem[0][0x3d21]++;
    call(0x4003,0);frame();REQUIRE(api(0,0)==2);
    mem[0][0x3d11]=36;mem[0][0x3d12]=10;mem[0][0x3d20]++;mem[0][0x3d21]++;
    call(0x4003,0);frame();REQUIRE(api(0,0)==1);
    mem[0][0x3d11]=26;mem[0][0x3d12]=10;mem[0][0x3d20]++;
    call(0x4003,0);frame();
    REQUIRE(sat[10]==28);
    for(int y=31;y<=34;y++)for(int x=2;x<62;x++)REQUIRE(mem[front][256*y+x]==' ');
    mem[0][0x3d11]=31;mem[0][0x3d12]=10;mem[0][0x3d21]++;
    call(0x4003,0);frame();
    REQUIRE(api(0,0)==1 && sat[10]==18);
    puts("View / keys / mouse / release outside OK");
    click(41,10);
    REQUIRE(mem[0][0x3017]==1);
    click(41,10); // после MOD только папка, в неё не заходим
    REQUIRE(mem[0][0x3017]==1 && api(9,0)==3);
    click(21,10);
    REQUIRE(mem[0][0x3017]==0 && api(0,0)==2 && cpu.BC.B.h==1);
    click(36,10);
    REQUIRE(api(0,0)==1);
    puts("Transport skip track / folder boundary OK");
    if(singlePT3[0]){
        memcpy(card+834*512,singlePT3,sizeof singlePT3);
        put32(card+833*512+28,sizeof singlePT3);
        card[834*512+258]=0xdf; // sample F
        card[834*512+323]=62;   // sample V
        REQUIRE(api(6,0)==0 && api(5,0)==0 && api(1,0)==0);
        for(int t=0;t<3;t++){frame();call(0x4003,0);}
        frame();
        REQUIRE(api(34,0)==0 && mem[0][cpu.HL.W]==3);
        for(int c=0;c<3;c++){
            REQUIRE(!memcmp(mem[front]+13*256+4+c*20," AY1 Ch ",8));
            REQUIRE(mem[front][13*256+12+c*20]=='A'+c);
        }
        printf("PT3 columns %.62s\n",mem[front]+22*256+1);
        REQUIRE(!memcmp(mem[front]+22*256+5,"A-1 F83F",8));
        REQUIRE(!memcmp(mem[front]+22*256+25,"... 3F..",8));
        REQUIRE(!memcmp(mem[front]+22*256+45,"... VF3.",8));
        puts("Single PT3 on TS / 3 columns OK");
        // Проверяем границы SDK на синтетической строке, не расширяя формат PT3.
        sym=fopen("build/pulse.sym","r");REQUIRE(sym);
        unsigned rowAddr=0;
        while(fgets(line,sizeof line,sym))if(sscanf(line,"RowFront: EQU %x",&rowAddr)==1)break;
        fclose(sym);REQUIRE(rowAddr && rowAddr+200<16384);
        byte *published=mem[0]+rowAddr;
        published[0]++;
        published[8+5]=32;published[8+6]=32;
        published[40+5]=255;published[40+6]=0;
        published[72+5]=0;published[72+6]=255;
        call(0x4003,0);frame();
        REQUIRE(!memcmp(mem[front]+22*256+9,"W8WF",4));
        REQUIRE(!memcmp(mem[front]+22*256+29,".F0.",4));
        REQUIRE(!memcmp(mem[front]+22*256+49,"0F..",4));
        puts("AY columns sample/ornament W, zero and empty OK");
        click(36,10);
        memset(card,0,sizeof card);disk(argv[1]);press(0xec);
    }
    byte *root=card+833*512;
    put32(card+33*512+8,101);put32(card+33*512+4*101,0xfffffff);
    for(int i=3;i<31;i++){
        byte *entry=root+(i>=16?99*512:0)+(i%16)*32;
        memcpy(entry,root+32,32);
        entry[0]='A'+i/10;entry[1]='0'+i%10;
    }
    press(0xec);
    REQUIRE(api(9,0)==31);
    for(int i=0;i<23;i++)press(0xf2);
    REQUIRE(mem[front][31*256+193]==0xc0);
    mem[0][0x3d11]=87;mem[0][0x3d12]=31;mem[0][0x3d20]++;mem[0][0x3d21]++;
    call(0x4003,0);frame();
    REQUIRE(!memcmp(mem[front]+8*256+66,"demo",4) && mem[front][31*256+193]==0xc0);
    REQUIRE(mem[front][8*256+87]==26 && mem[front][31*256+87]==27);
    memset(root+3*32,0,13*32);put32(card+33*512+8,0xfffffff);
    press(0xec);REQUIRE(api(9,0)==3 && mem[front][31*256+193]==0);
    puts("FT2 scroll / 31 entries / short directory redraw OK");
    mem[0x23][0]=0xa5;REQUIRE(api(5,1)==0);REQUIRE(mem[0x23][0]==0xa5);
    REQUIRE(seen==modlen && !stream);
    REQUIRE(api(1,0)==0&&playing);
    REQUIRE(api(3,0)==0&&!playing);
    REQUIRE(api(4,0)==0&&playing);
    REQUIRE(api(2,0)==0&&!playing);
    int lengths[]={16384,65536,2700001};
    for(int i=0;i<3;i++){
        modlen=lengths[i];
        byte *dir=card+833*512;
        int count=(modlen+511)/512;
        put32(dir+60,modlen);dir[58]=127;
        memcpy(dir+125*512,mod,modlen);
        for(int j=0;j<count;j++)put32(card+33*512+4*(127+j),j==count-1?0xfffffff:128+j);
        REQUIRE(api(6,0)==0);
        REQUIRE(api(5,1)==0 && seen==modlen && !stream);
        REQUIRE(mem[0x23][0]==0xa5);
        printf("Single buffer / %d bytes OK\n",modlen);
    }
    available=0;REQUIRE(api(1,0)==6);
    puts("Boot / screen / GS exact stream / timeout OK");
    if(argc>3){
        HMODULE dll=LoadLibraryA(argv[2]);REQUIRE(dll);
        int (*init)(const char*)=(void*)GetProcAddress(dll,"tgs_init");
        tgs_in=(void*)GetProcAddress(dll,"tgs_in");
        tgs_out=(void*)GetProcAddress(dll,"tgs_out");
        REQUIRE(tgs_in && tgs_out && init);
        FILE *f=fopen(argv[3],"rb");REQUIRE(f);
        byte *dir=card+833*512;
        int n=(int)fread(dir+125*512,1,512*768,f);REQUIRE(feof(f)&&n>100);fclose(f);
        memcpy(dir+32,"TUNE    XM ",11);dir[58]=127;put32(dir+60,n);
        int count=(n+511)/512;
        for(int j=0;j<count;j++)put32(card+33*512+4*(127+j),j==count-1?0xfffffff:128+j);
        if(argc>5)for(int k=0;k<2;k++){
            int start=1000+k*1024;
            byte *record=dir+96+k*32;
            memset(record,0,32);
            memcpy(record,k?"STAGE1  S3M":"SHIP    MOD",11);
            record[11]=32; record[26]=start&255;record[27]=start>>8;
            f=fopen(argv[4+k],"rb");REQUIRE(f);
            size_t bytes=fread(dir+(start-2)*512,1,512*1024,f);REQUIRE(feof(f)&&bytes>100);fclose(f);
            put32(record+28,(unsigned)bytes);
            int sectors=(int)(bytes+511)/512;
            for(int j=0;j<sectors;j++)put32(card+33*512+4*(start+j),j==sectors-1?0xfffffff:start+j+1);
        }
        if(argc>7){
            f=fopen(argv[7],"rb");REQUIRE(f);
            int ptbytes=(int)fread(dir+512,1,45056,f);fclose(f);
            put32(dir+28,ptbytes);
            for(int j=0;j<(ptbytes+511)/512;j++)put32(card+33*512+4*(3+j),j==(ptbytes-1)/512?0xfffffff:4+j);
        }
        char img[128],tmp[80];
        sprintf(tmp,"build/test-sd-%lu/",GetCurrentProcessId());
        REQUIRE(CreateDirectoryA(tmp,NULL));
        sprintf(img,"%strinity_sd.img",tmp);
        f=fopen(img,"wbx");REQUIRE(f);
        REQUIRE(fwrite(card,1,sizeof card,f)==sizeof card);fclose(f);
        REQUIRE(init(tmp));
        checkVideo=0;
        bank(0,"build/core.bin");bank(4,"build/view.bin");bank(0x1b,"build/view_lut.bin");bank(0x15,"build/fatwork.bin");
        memcpy(port,stub,sizeof stub);
        fxreply=3;
        ResetZ80(&cpu);page[0]=254;page[1]=5;cpu.PC.W=0x8000;
        for(int i=0;i<5000000 && !(cpu.IFF&IFF_HALT);i++)ExecZ80(&cpu,1);
        REQUIRE(cpu.IFF&IFF_HALT);cpu.IFF&=~IFF_HALT;
        checkVideo=1;frame();
        REQUIRE(api(0,0)==0 && cpu.BC.B.l==127);
        REQUIRE(api(38,0)==0 && cpu.BC.B.h==3 && mem[0][0x30e5]==3);
        REQUIRE(!memcmp(mem[front]+66,"GS:   Trinity",13));
        REQUIRE(!memcmp(mem[front]+2*256+66,"Chip: TS+FX",11));
        REQUIRE(!memcmp(mem[front]+9*256+84,"xm ",3));
        REQUIRE(!memcmp(mem[front]+256+66,"RAM:  ",6));
        REQUIRE(!memcmp(mem[front]+256+72,"8192 KB",7));
        const unsigned char *attrs=mem[front]+128;
        REQUIRE(attrs[66]==attrs[256+66] && attrs[66]==attrs[512+66]);
        REQUIRE(attrs[72]==attrs[256+72] && attrs[72]==attrs[512+72] && attrs[72]==attrs[512+76]);
        REQUIRE(read24(cpu.HL.W)>=read24(cpu.DE.W) && read24(cpu.HL.W)>0);
        press(0x23);
        REQUIRE(!memcmp(mem[front]+9*256+67,"Trinity SD",10));
        click(68,9);
        REQUIRE(mem[0][0x3015]==2 && api(9,0)==(argc>5?5:3));
        press(0x23);click(68,7);REQUIRE(mem[0][0x3015]==0);
        puts("MENU Trinity SD / EVA OK");
        REQUIRE(!memcmp(mem[front]+6*256+3,"Order: --/--  Pattern: --    Speed: --",38));
        REQUIRE(!mem[front][13*256+4]);
        if(getenv("PULSE_SCREEN")){
            FILE *idle=fopen("build/stopped.scr","wb");REQUIRE(idle);
            fwrite(mem[front],256,36,idle);fclose(idle);
        }
        if(getenv("PULSE_SCREEN")){
            press(0x5a);
            REQUIRE(api(0,0)==2 && cpu.BC.B.h==1);
            for(int t=0;t<1500;t++){frame();call(0x4003,0);}
            frame();
            FILE *screen=fopen("build/trinity.scr","wb");REQUIRE(screen);
            fwrite(mem[front],256,36,screen);fclose(screen);
            press(0x1b);
            REQUIRE(!memcmp(mem[front]+13*256+1," AY1 Ch A",9));
            press(0x2c);
            REQUIRE(!memcmp(mem[front]+13*256+4," AY1 Ch A",9));
            press(0x76);
        }
        REQUIRE(api(25,0)==0 && cpu.BC.B.h==80);
        REQUIRE(memcmp(mem[front]+34*256+2,"MASTER %",8));
        click(14,34);
        REQUIRE(api(25,0)==0 && cpu.BC.B.h==80);
        REQUIRE(api(26,81)==0);
        REQUIRE(api(25,0)==0 && cpu.BC.B.h==81);
        REQUIRE(api(13,1)==3);
        mem[0x23][0]=0xa5;REQUIRE(api(5,1)==0);REQUIRE(mem[0x23][0]==0xa5);
        REQUIRE(api(1,0)==0 && api(14,0)==0);
        click(16,34);
        REQUIRE(api(25,0)==0 && cpu.BC.B.h==81);
        REQUIRE(api(26,80)==0);
        REQUIRE(api(25,0)==0 && cpu.BC.B.h==80 && api(0,0)==2);
        cpu.DE.W=0;REQUIRE(api(19,4)==0 && RdZ80(cpu.HL.W+1)==1);
        REQUIRE(api(14,0)==0);
        REQUIRE(!memcmp(mem[front]+6*256+17,"Row: ",5));
        REQUIRE(!memcmp(mem[front]+6*256+48,"BPM: ",5));
        puts("Live master while XM playing OK");
        printf("GS order %d row %d speed %d bpm %d\n",cpu.BC.B.h,cpu.BC.B.l,cpu.DE.B.h,cpu.DE.B.l);
        REQUIRE(api(3,0)==0 && api(4,0)==0 && api(2,0)==0);
        int r=reads;
        int total=argc>5?5:3;
        REQUIRE(api(6,2)==0 && api(9,0)==total);
        REQUIRE(api(7,2)==0 && api(9,0)==2 && api(7,0)==0 && api(9,0)==total);
        if(argc>5)for(int k=0;k<2;k++){
            REQUIRE(api(5,3+k)==0 && api(1,0)==0);
            REQUIRE(api(19,1)==0 && RdZ80(cpu.HL.W+1)==2+2*k);
            cpu.DE.W=1;REQUIRE(api(19,2)==0);
            cpu.DE.W=0;cpu.BC.W=0;REQUIRE(api(19,3)==0 && cpu.BC.B.h==(k?64:20));
            REQUIRE(api(2,0)==0);
            printf("Trinity SD / %s / names and row OK\n",k?"S3M":"MOD");
        }
        REQUIRE(api(17,1)==0 && api(0,0)==4 && api(18,0)==0 && api(2,0)==0 && api(0,0)==0);
        mem[0x22][0]=0xa6;
        REQUIRE(api(5,1)==0 && api(1,0)==0 && api(14,0)==0 && api(2,0)==0);
        REQUIRE(api(19,1)==0 && RdZ80(cpu.HL.W+1)==3 && RdZ80(cpu.HL.W+2)>0);
        cpu.DE.W=1;REQUIRE(api(19,2)==0);
        cpu.DE.W=0;cpu.BC.W=0;REQUIRE(api(19,3)==0 && cpu.BC.B.h==64);
        REQUIRE(api(1,0)==0);
        cpu.DE.W=0;REQUIRE(api(19,4)==0 && RdZ80(cpu.HL.W+1)==1);
        cpu.DE.W=1;REQUIRE(api(19,6)==0);
        cpu.DE.W=0;cpu.BC.W=0;REQUIRE(api(19,5)==0);
        cpu.DE.W=0;REQUIRE(api(19,7)==0 && api(2,0)==0);
        puts("Query title / instrument / row / voices / solo / mute / seek OK");
        REQUIRE(mem[0x22][0]==0xa6 && reads==r);
        REQUIRE(api(17,0)==0);
        int polls=0;
        while(api(0,0)==4){REQUIRE(api(18,0)==0);polls++;}
        int ptlen=dir[28]+256*dir[29];
        REQUIRE(polls==(ptlen+2015)/2016);
        for(int j=0;j<ptlen;j++)REQUIRE(mem[0x21+((4096+j)>>14)][(4096+j)&16383]==dir[512+j]);
        REQUIRE(api(1,0)==0 && api(2,0)==0 && reads==r);
        printf("Native PT3 %d bytes %d polls OK\n",ptlen,polls);
        puts("Trinity SD / directory / cancel / XM direct / PT3 reverse OK");
        REQUIRE(init("build/absent/")); REQUIRE(DeleteFileA(img)); REQUIRE(RemoveDirectoryA(tmp));
        REQUIRE(api(6,2)==2);
        REQUIRE(api(15,0)==0 && !(RdZ80(cpu.HL.W+6)&4));
        if(argc>6) {
            REQUIRE(init(argv[6]) && api(6,2)==0 && api(9,0)==4);
            REQUIRE(api(15,0)==0 && (RdZ80(cpu.HL.W+6)&4));
            for(int i=0;i<4;i++){
                REQUIRE(api(13,i)==i+1 && api(5,i)==0 && api(1,0)==0 && api(2,0)==0);
            }
            puts("Installed Unreal SD / PT3 MOD XM S3M OK");
        }
        printf("Trinity DLL / detect / XM (%d bytes) / transport OK\n",n);
    }
    return 0;
}
