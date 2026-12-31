// Проверка готовых банков Z80. Подменяем секторный порт, не сам FAT32.
#define _CRT_SECURE_NO_WARNINGS
#include <stdint.h>
#include <wchar.h>
#include <math.h>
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
static int resetFlags, stuckData;
static int dropPages, pagesRequests, pagesBusy, bootBusy, probeDelay;
static byte ayreg[2][16], chip, reg, chips=1;
static int brokenSlot;
static int fxreply,fxpos,peekLo,peekWait;
static const char *gsBanner="1.05a";
static unsigned gsTotal=4194304,gsFree=3145728,memReply;
static int noFree;
static unsigned read24(word a){return mem[0][a]+256u*mem[0][a+1]+65536u*mem[0][a+2];}
static int ayMask, fmMask, statusRead, badFX, fxBusy, fxIndex[2];
static byte card[8192*512],mod[2700001];
static int modlen=19001;
static unsigned gsCalls[256];
static int classicFault, blockedGS, blockedCount;
static byte gsOrder, gsRow=60;
static int lastByteBusy, lastBytePolls;
static int playDelay, playWrites, initDelay;
static const byte modCommands[]={0x20,0xf3,0x30,0xd1,0xd2,0x31};
static int modStep=-1;
static int testingGsScreen;
#define REQUIRE(x) do {if(!(x)){printf("FAIL line %d: %s PC=%04x AF=%04x pages=%x,%x,%x,%x reads=%d\n",__LINE__,#x,cpu.PC.W,cpu.AF.W,page[0],page[1],page[2],page[3],reads);exit(1);}}while(0)
byte RdZ80(word a){return mem[page[a>>14]][a&16383];}
static int compareFT,ftCount;
static byte ftWrites[64];
static int r13[2],scopeReads=-1;
static unsigned fontFirst, fontLast, fontBytes;
static byte bootSat[512],fmAddress;
static int front=16,videoWrites,flips,checkVideo,inFrame;
void WrZ80(word a,byte v){
    if(fmAddress==0x10 && a>=0x200 && a<0x400){bootSat[a-0x200]=v;return;}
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
#include "sd_spi.inc"
#include "sndh.inc"
byte InZ80(word p){
    if(sndActive&&p==0xfffd){
        if(reg==0xc0)return sndReply[0]?64:0;
        REQUIRE(reg==0xc1&&sndIndex<sizeof sndReply);
        return sndReply[sndIndex++];
    }
    if(spiMode && (byte)p==0x57)return spiRead<spiSize?spiReply[spiRead++]:255;
    // Every single glyph byte must use the exact AY register port.
    if(cardRun && page[1]==0x19 && cpu.PC.W>fontFirst && cpu.PC.W<=fontLast){
        REQUIRE(p==0xfffd);
        fontBytes++;
    }
    if(cardRun && p==0xfffd){cardRun(5);return cardRead();}
    if(scopeReads>=0){
        REQUIRE(page[1]==0x19 && p==0xfffd);
        return (byte)scopeReads++;
    }
    if(p==0xfffd && statusRead && (fmMask&(1<<chip)))return chip?0x7f:0;
    if(p==0xfffd && (fxreply&(1<<chip))){
        if(reg==0xc0)return fxBusy?128:64;
        if(reg==0xc1 && fxIndex[chip]<5){
            int i=fxIndex[chip]++;
            fxpos++;
            return i==4?3:(badFX?"TRIX":"TRIN")[i];
        }
    }
    if(p==0xfffd && (brokenSlot&(1<<chip)))return 0;
    if(p==0xfffd)return chips&&reg<16?ayreg[chip][reg]:255;
    if(tgs_in && ((byte)p==0xbb || (byte)p==0xb3))return (byte)tgs_in(p);
    if((byte)p==0xbb && bootBusy){bootBusy--;return 127;}
    if((byte)p==0xbb && initDelay && resetFlags){initDelay--;return 127;}
    if((byte)p==0xbb && probeDelay && pagesRequests){probeDelay--;return 127;}
    if((byte)p==0xbb && playDelay && playWrites){playDelay--;return 127;}
    if((byte)p==0xbb && lastByteBusy){lastByteBusy--;lastBytePolls++;return 0xfe;}
    if((byte)p==0xbb)return available?(pagesBusy?127:ready?254:126):255;
    if((byte)p==0xb3){if(capBytes){byte v=(byte)memReply;memReply>>=8;ready=--capBytes>0;return v;} ready=0;return gsdata;}
    return 0;
}
static byte dma[256],sat[48],themeCram[128];
static int menuEdges;
static int frameTransfers, frameSprites, dividerInk;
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
    if(sndActive&&p==0xbffd)sndPort(v);
    if(p==0x15af)fmAddress=v;
    if(p==0x10af)REQUIRE(v==0);
    if(spiMode && ((byte)p==0x57 || (byte)p==0x77)){spiWrite((byte)p,v);return;}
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
    if(p==0x27af && v==0x14 && dma[0x1c]==4){
        unsigned src=dma[0x1a]+256*dma[0x1b],dst=dma[0x1f];
        REQUIRE(!(src&1) && src<0x4000 && dst==mem[0][0x3014]);
        REQUIRE(!dma[0x1e] && !(dma[0x1d]&127) && dma[0x26]==63 && dma[0x28]==35);
        for(int y=0;y<36;y++)for(int x=0;x<128;x++)
            mem[dst][256*y+dma[0x1d]+x]=mem[4][src+(x&1)];
    }
    if(p==0x27af && v==0x84){
        unsigned src=dma[0x1a]+256*dma[0x1b],dst=dma[0x1d]+256*dma[0x1e];
        REQUIRE(!(src&1) && src<=0x3fe0 && !dma[0x28] && dma[0x26]==15);
        REQUIRE(dst>=11*32 && dst<=14*32 && !(dst&31));
        if(dma[0x1c]==2)REQUIRE(inFrame && (src&255)==dst-11*32);
        else REQUIRE(!dma[0x1c]);
        memcpy(themeCram+dst-11*32,mem[dma[0x1c]]+src,32);
    }
    if(p==0x27af && v==1){
        int src=dma[0x1c], dst=dma[0x1f];
        if(src>=0xb7 && src<=0xbf){
            unsigned from=dma[0x1a]+256*dma[0x1b],to=dma[0x1d]+256*dma[0x1e];
            unsigned bytes=2*(dma[0x26]+1);
            REQUIRE(dst>=0x41 && dst<0x58 && (dst&1) && !dma[0x28]);
            REQUIRE((bytes==160 || bytes==320) && !((from|to)&15));
            REQUIRE((from%512)+bytes<=512 && from+bytes<=16384);
            REQUIRE(to>=1024 && to+bytes<=1984);
            memcpy(mem[dst]+to,mem[src]+from,bytes);
            return;
        }
        if(src==0x20 && dst==0x20){
            REQUIRE(dma[0x1b]==16 && dma[0x1e]==23 && dma[0x1d]==128);
            REQUIRE((dma[0x1a]==0 || dma[0x1a]==64) && dma[0x26]==31 && !dma[0x28]);
            memcpy(mem[dst]+23*256+128,mem[src]+16*256+dma[0x1a],64);
            return;
        }
        if(!src && !dst){
            unsigned from=dma[0x1a]+256*dma[0x1b],to=dma[0x1d]+256*dma[0x1e];
            unsigned bytes=2*(dma[0x26]+1);
            REQUIRE(!dma[0x28] && !((from|to)&1));
            REQUIRE(from+bytes<=16384 && to+bytes<=16384);
            REQUIRE(from+bytes<=to || to+bytes<=from);
            REQUIRE(bytes==52 || bytes==192 || bytes==200 || bytes==384);
            memcpy(mem[0]+to,mem[0]+from,bytes);
            return;
        }
        if(src==0x1b && dst>=64 && dst<88){
            REQUIRE(!dma[0x1a] && !dma[0x1d] && dma[0x26]==255 && !dma[0x28]);
            memcpy(mem[dst]+256*dma[0x1e],mem[src]+256*dma[0x1b],512);
            return;
        }
        REQUIRE((src==0x21&&dst==0x24)||(src==0x24&&dst==0x21));
        REQUIRE(dma[0x26]==255&&dma[0x28]<96);
        for(int j=0;j<=dma[0x28];j++)
            memcpy(mem[dst+j/32]+(j%32)*512,mem[src+j/32]+(j%32)*512,512);
    }
    if(p==0x27af && v==0x21){
        int from=dma[0x1a]+256*dma[0x1b],to=dma[0x1d]+256*dma[0x1e];
        REQUIRE(dma[0x1c]==page[3] && dma[0x1f]==4);
        REQUIRE(dma[0x1a]==64 && !(to&1) && dma[0x26]==12 && dma[0x28]==1);
        REQUIRE(to+52<=16384 && from+256+26<=16384);
        for(int i=0;i<2;i++)memcpy(mem[4]+to+i*26,mem[page[3]]+from+i*256,26);
    }
    if(p==0x27af && v==0x85 && dma[0x1c]==4){
        byte *src=mem[4]+dma[0x1a]+256*dma[0x1b];
        if(dma[0x1d]==sizeof sat){
            REQUIRE(!dma[0x1e] && dma[0x26]==12*3-1);
            frameTransfers++; frameSprites=0;
            for(int i=0;i<12;i++,src+=6){
                if(!(src[1]&32))continue;
                frameSprites++;
                int tile=src[4]+256*(src[5]&15), x=(tile%64)*8, y=(tile/64)*8;
                int h=((src[1]&14)+2)*4;
                REQUIRE(!src[3]); // vertical dividers only
                int w=src[3]?40:8;
                REQUIRE((src[3]==8 || !src[3]) && x>=320 && (x+w<=456 && y+h<=64));
                for(int j=0;j<h;j++)for(int k=0;k<w;k++){
                    int u=x+k,v=y+j;
                    int line=u-320<2;
                    int ink=(mem[8][v*256+u/2]>>((u&1)?0:4))&15;
                    REQUIRE(ink==(line?dividerInk:0));
                }
            }
        }else{
            REQUIRE(dma[0x26]==sizeof(sat)/2-1 && !dma[0x1d] && !dma[0x1e]);
            memcpy(sat,src,sizeof sat);
        }
    }
    if(p==0x27af && v==0x31 && dma[0x1c]==0x20 && dma[0x1e]==7){
        REQUIRE(dma[0x1f]==0x20 && dma[0x26]==31 && dma[0x28]==5 && dma[0x1d]==128);
        for(int row=7;row<=12;row++)
            memcpy(mem[0x20]+row*256+128,mem[0x20]+(row-7+dma[0x1b])*256+dma[0x1a],64);
    }else if(p==0x27af && v==0x31 && dma[0x1c]==6 && dma[0x1b]==0x20){
        REQUIRE(dma[0x1f]==0x20 && dma[0x26]==31 && dma[0x28]==28 && dma[0x1e]==7 && dma[0x1d]==128);
        REQUIRE(dma[0x1a]==0 || dma[0x1a]==64 || dma[0x1a]==192);
        for(int row=0;row<29;row++)
            memcpy(mem[0x20]+(row+7)*256+128,mem[6]+0x2000+row*256+dma[0x1a],64);
    }else if(p==0x27af && v==0x31 && dma[0x1c]==0x20 && dma[0x1b]==17){
        REQUIRE(dma[0x1f]==0x20 && dma[0x26]==31 && dma[0x28]==18 && dma[0x1d]==128);
        REQUIRE(dma[0x1b]==dma[0x1e] && (dma[0x1a]==0 || dma[0x1a]==64));
        for(int row=dma[0x1b];row<dma[0x1b]+19;row++)
            memcpy(mem[0x20]+row*256+128,mem[0x20]+row*256+dma[0x1a],64);
    }else if(p==0x27af && v==0x31 && dma[0x1c]==0x20 && dma[0x1b]==0){
        REQUIRE(dma[0x1f]==0x20 && dma[0x26]==19 && dma[0x28]==4);
        REQUIRE(dma[0x1e]==16 && dma[0x1d]==140 && (dma[0x1a]==0 || dma[0x1a]==40));
        for(int row=0;row<5;row++)
            memcpy(mem[0x20]+(row+16)*256+140,mem[0x20]+row*256+dma[0x1a],40);
    }else if(p==0x27af && v==0x31 && dma[0x1c]==0x20){
        REQUIRE(dma[0x1f]==0x20 && dma[0x26]==12 && dma[0x28]==2);
        REQUIRE(dma[0x1b]==13 && dma[0x1e]==6 && dma[0x1d]==192);
        REQUIRE(dma[0x1a]<=52 && dma[0x1a]%26==0);
        menuEdges=dma[0x1a]/26;
        for(int row=6;row<=8;row++)
            memcpy(mem[0x20]+row*256+192,mem[0x20]+(row+7)*256+dma[0x1a],26);
    }else if(p==0x27af && v==0x31 && (dma[0x1c]==0x1c || dma[0x1f]==0x1c)){
        int from=dma[0x1c], to=dma[0x1f], col=dma[0x1a];
        REQUIRE((from==0x1c && to==(front^2)) || (to==0x1c && from==(front^2)));
        REQUIRE(dma[0x28]==19 && dma[0x26]==11 && dma[0x1b]==9 && dma[0x1e]==9 && dma[0x1d]==col);
        for(int r=9;r<=9+dma[0x28];r++)memcpy(mem[to]+256*r+col,mem[from]+256*r+col,24);
    }else if(p==0x27af && v==0x31 && dma[0x1c]==0x0e){
        REQUIRE(dma[0x1f]==0x0e && dma[0x26]==44 && dma[0x28]==29);
        REQUIRE(dma[0x1b]==6 && dma[0x1e]==5 && !dma[0x1a] && !dma[0x1d]);
        for(int y=5;y<35;y++)memcpy(mem[14]+256*y,mem[14]+256*(y+1),90);
    }else if(p==0x27af && v==0x31 && ((dma[0x28]>=6 && dma[0x28]<=8) || dma[0x28]==10)){
        REQUIRE(dma[0x1c]==(front^2) && dma[0x1f]==(front^2));
        int rows=dma[0x28]==10?12:10, lines=rows-1-dma[0x28];
        REQUIRE(dma[0x26]==31 && dma[0x1b]==14+lines && dma[0x1e]==14 && !dma[0x1a] && !dma[0x1d]);
        for(int r=14;r<14+rows-lines;r++)memcpy(mem[front^2]+256*r,mem[front^2]+256*(r+lines),64);
    }else if(p==0x27af && v==0x31){
        REQUIRE(dma[0x1c]==front && dma[0x1f]==(front^2));
        REQUIRE(dma[0x26]==127 && dma[0x28]==35);
        memcpy(mem[front^2],mem[front],36*256);
        syncCopies++;
    }
    if(p==0x1af && !(dma[0x23]|dma[0x24])){if(checkVideo)REQUIRE(inFrame && v!=front);front=v;flips++;}
    if((byte)p==175 && p>=0x10af && p<=0x13af)page[(p>>8)-16]=v;
    if(p==0xfffd){
        if(v>=0xf0){chip=chips==2 && !(v&1);statusRead=!(v&2);}
        else reg=v;
    }
    if(p==0xbffd && reg==0xc1 && v==4)fxIndex[chip]=0;
    if(p==0xbffd && reg==1 && (ayMask&(1<<chip)))v&=15;
    if((p & 0xc0ff)==0x80fd){
        if(compareFT){REQUIRE((compareFT==2 || chip==0) && ftCount<=62);ftWrites[ftCount++]=(byte)(reg+16*chip);ftWrites[ftCount++]=v;}
        ay++;if(reg==13)r13[chip]++;if(chips&&reg<16 && !(brokenSlot&(1<<chip)))ayreg[chip][reg]=v;}
    if((byte)p==0xfa && page[2]==0x15 && page[1]==0x14){
        uint32_t lba=cpu.DE.W*65536u+cpu.HL.W;
        reads++;
        for(int i=0;i<512;i++) WrZ80(cpu.BC.W+i,lba<8192?card[lba*512+i]:0);
    }
    if(tgs_out && ((byte)p==0xbb || (byte)p==0xb3)){tgs_out(p,v);return;}
    if(available && ((byte)p==0xbb || (byte)p==0xb3))
        REQUIRE(!pagesBusy && !bootBusy && !(playDelay && playWrites));
    if((byte)p==0xb3 && peekWait){
        REQUIRE(v==1 && peekLo>=0x38 && peekLo<=0x3c);
        peekWait=0;
        if(gsBanner){gsdata=gsBanner[peekLo-0x38];ready=1;}
        return;
    }
    if((byte)p==0xb3)peekLo=v;
    if((byte)p==0xb3 && available && !v && !stream && resetFlags>=1)ready=1;
    if((byte)p==0xb3 && stream){
        REQUIRE(seen<modlen && mod[seen]==v);
        seen++;
        if(seen==modlen)lastByteBusy=12;
    }
    if((byte)p==0xbb && available){
        if(modStep>=0 && modStep<(int)sizeof modCommands){
            REQUIRE(v==modCommands[modStep]);
            modStep++;
        }
        if(v==0){resetFlags++;ready=stuckData;}
        else {if(v==0x23 && probeDelay && !pagesRequests)REQUIRE(resetFlags==3);resetFlags=0;}
        if(v==0x17)peekWait=1;
        gsCalls[v]++;
        if(blockedGS && v==blockedGS){pagesBusy=1;blockedCount++;return;}
        if(v==0x23){REQUIRE(!bootBusy);pagesRequests++;pagesBusy=dropPages>0;ready=0;if(dropPages)dropPages--;gsdata=31;}
        if(v==0x60||v==0x61||v==0x67||v==0x68){
            ready=0;gsdata=v==0x60?gsOrder:v==0x61?gsRow:v==0x67?(classicFault==3?0:6):125;
        }
        if(v==0x63||v==0x64){
            memReply=v==0x63?0xff3c8030u:0x00a010c0u;
            ready=0;capBytes=(classicFault==1&&v==0x64)||(classicFault==2&&v==0x63)?3:4;
        }
        if(v==0x20 || (v==0x21 && !noFree)){
            memReply=v==0x20?gsTotal:gsFree;
            ready=0;capBytes=3;
        } if(v==0x30){gsdata=0;seen=0;}
        if(v==0xd1)stream=1;
        if(v==0xd2){REQUIRE(!lastByteBusy);stream=0;gsdata=handle;}
        if(v==0x31){if(playDelay)REQUIRE(peekLo==handle);playWrites++;}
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
    mod[950]=1;mod[952]=14;memcpy(mod+1080,"M.K.",4);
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
typedef struct {unsigned input,view,tail,play,publish,send,sent,spectrum,draw,end,wave,waveEnd;
    unsigned render,deck,levels,timeline,menu,font,fontEnd,fontCost,frameIRQ,pack,outputEnd;} Timing;
static Timing pc,stamp;
static int measuring;
static unsigned ldirHits[65536],ldirBytes[65536],ldirPrev=65536;
static int traceMoves;
static unsigned captureAddr,captureEnd,captureStart,captureCost,opcodes;
static void checkpoint(void){
    unsigned p=cpu.PC.W;
    if(traceMoves){
        if(p!=ldirPrev && RdZ80(p)==0xed && RdZ80((word)(p+1))==0xb0){
            ldirHits[p]++;
            ldirBytes[p]+=cpu.BC.W?cpu.BC.W:65536;
        }
        ldirPrev=p;
    }
    if(page[1]==0x21 && p==captureAddr){
        captureStart=cycles;
        opcodes++;
    }else if(page[1]==0x21 && p==captureEnd && captureStart){
        captureCost+=cycles-captureStart;
        captureStart=0;
    }
    if(p<0x4000){
        if(p==pc.input)stamp.input=cycles;
        if(p==pc.outputEnd)stamp.outputEnd=cycles;
        if(p==pc.pack && !stamp.pack)stamp.pack=cycles;
        if(p==pc.view)stamp.view=cycles;
        if(p==pc.tail && stamp.view)stamp.tail=cycles;
        if(p==pc.publish)stamp.publish=cycles;
        if(p==pc.send){stamp.send=cycles;pc.sent=RdZ80(cpu.SP.W)+256*RdZ80(cpu.SP.W+1);}
        if(p==pc.sent && stamp.send && !stamp.sent)stamp.sent=cycles;
    }else if(page[1]==4){
        if(p==pc.render)stamp.render=cycles;
        if(p==pc.deck)stamp.deck=cycles;
        if(p==pc.levels)stamp.levels=cycles;
        if(p==pc.timeline)stamp.timeline=cycles;
        if(p==pc.menu)stamp.menu=cycles;
        if(p==pc.wave){stamp.wave=cycles;pc.waveEnd=RdZ80(cpu.SP.W)+256*RdZ80(cpu.SP.W+1);}
        if(p==pc.waveEnd && stamp.wave && !stamp.waveEnd)stamp.waveEnd=cycles;
        if(p==pc.spectrum){stamp.spectrum=cycles;pc.end=RdZ80(cpu.SP.W)+256*RdZ80(cpu.SP.W+1);}
        if(p==pc.draw)stamp.draw=cycles;
        if(p==pc.end && stamp.spectrum && !stamp.end)stamp.end=cycles;
    }else if(page[1]==0x21 && p==pc.play && !stamp.play)stamp.play=cycles;
    else if(page[1]==0x19){
        if(p==pc.font){
            stamp.font=cycles;
            pc.fontEnd=RdZ80(cpu.SP.W)+256*RdZ80(cpu.SP.W+1);
        }else if(p==pc.fontEnd && stamp.font){
            stamp.fontCost+=cycles-stamp.font;
            stamp.font=0;
        }
    }
}
// Force IM1 while the PT3 decoder has the shadow registers selected.
// The producer has not published its packet yet. No AY writes are legal.
static unsigned injectAt, injectFont, configEntry, configCalls;
static void interruptCapture(void){
    Z80 saved=cpu;
    byte banks[4];memcpy(banks,page,4);
    int writes=ay, fuel=50000;
    REQUIRE(cpu.IFF&IFF_1);
    injectAt=injectFont=0;
    cpu.IFF&=~(IFF_1|IFF_2);
    WrZ80(--cpu.SP.W,saved.PC.B.h);
    WrZ80(--cpu.SP.W,saved.PC.B.l);
    cpu.PC.W=0x38;
    inFrame=1;
    while(cpu.PC.W!=saved.PC.W && --fuel)ExecZ80(&cpu,1);
    inFrame=0;
    REQUIRE(fuel && ay==writes && !memcmp(banks,page,4));
    REQUIRE(!memcmp(&saved.AF,&cpu.AF,12*sizeof(pair)));
    if(banks[1]==0x19)puts("Raster IM1 during INI / registers and mapping restored OK");
    else puts("IM1 during PT3 EXX / registers and mapping restored / no extra OUT OK");
}
// Fire the real IM1 vector in the SD read stub and inside the FAT code.
// A frame must reach AY and leave the interrupted operation intact.
static int diskInject,diskFrames;
static void interruptDisk(void){
    Z80 saved=cpu;
    byte banks[4];memcpy(banks,page,4);
    int savedAY=ay, fuel=100000;
    unsigned tick=read24(0x3068);
    REQUIRE((cpu.IFF&(IFF_IM1|IFF_1))==(IFF_IM1|IFF_1));
    IntZ80(&cpu,diskFrames?0xff:0);
    REQUIRE(cpu.PC.W==0x0038);
    inFrame=1;
    while(cpu.PC.W!=saved.PC.W && --fuel)ExecZ80(&cpu,1);
    inFrame=0;
    REQUIRE(fuel && ay>savedAY && read24(0x3068)==tick+1);
    // Finish the scope's line IRQs before injecting the next disk frame.
    for(int i=0;dma[0x23]|dma[0x24];i++){
        REQUIRE(i<8);
        IntZ80(&cpu,0xff);
        REQUIRE(cpu.PC.W==0x0038);
        while(cpu.PC.W!=saved.PC.W && --fuel)ExecZ80(&cpu,1);
        REQUIRE(fuel && read24(0x3068)==tick+1);
    }
    REQUIRE(!memcmp(banks,page,4) && cpu.SP.W==saved.SP.W);
    REQUIRE(!memcmp(&saved.AF,&cpu.AF,12*sizeof(pair)));
    diskFrames++;
}
static int gsLoadTicks;
static void run(void){
    int i;
    cycles=0;
    for(i=0;i<160000000&&cpu.PC.W!=0x3e00;i++){
        if(cpu.IFF&IFF_HALT){
            if(cpu.PC.W!=symbol("build/view.sym","LoadingWait")){
                int wait=symbol("build/pulse.sym","GSLoadWait");
                REQUIRE(cpu.PC.W==wait || cpu.PC.W==wait+1);
                gsLoadTicks++;
            }
            REQUIRE(cpu.IFF&IFF_1);
            unsigned resumeSP=cpu.SP.W;
            int fuel=100000;
            inFrame=1;
            IntZ80(&cpu,0xff);
            REQUIRE(cpu.PC.W==0x38);
            while(cpu.SP.W!=resumeSP && --fuel)cycles+=1-ExecZ80(&cpu,1);
            REQUIRE(fuel);
            inFrame=0;
        }
        if(diskInject && page[0]==0 && page[1]==0x14 && page[2]==0x15 &&
           ((!diskFrames && cpu.PC.W>=0x4000 && cpu.PC.W<0x8000) ||
            (diskFrames==1 && cpu.PC.W==0xb90c)))interruptDisk();
        if(injectAt && cpu.PC.W==injectAt && page[1]==0x21)interruptCapture();
        if(configEntry && cpu.PC.W==configEntry && page[1]==0x19)configCalls++;
        if(injectFont && cpu.PC.W==injectFont && page[1]==0x19)interruptCapture();
        if(measuring)checkpoint();
        cycles+=1-ExecZ80(&cpu,1);
    }
    if(inFrame&&cycles>peak)peak=cycles;
    REQUIRE(i<160000000 && cpu.SP.W==0x4000);
    for(i=0;i<4;i++)REQUIRE(page[i]==mem[0][0x3d01+i]);
    REQUIRE(page[0]==0&&page[1]==4&&(page[2]==2 || (testingGsScreen==2 && page[2]==6)) &&
            (page[3]==3 || (testingGsScreen && page[3]==(front^2))));
}
static int call(int addr,int a){
    cpu.AF.B.h=a;cpu.SP.W=0x3ffe;WrZ80(0x3ffe,0);WrZ80(0x3fff,0x3e);
    cpu.PC.W=addr;run();return cpu.AF.B.h;
}
static void ftReference(int addr){
    cpu.SP.W=0x3ffe;WrZ80(0x3ffe,0);WrZ80(0x3fff,0x3e);
    cpu.PC.W=addr;
    for(int i=0;i<200000 && cpu.PC.W!=0x3e00;i++)ExecZ80(&cpu,1);
    REQUIRE(cpu.PC.W==0x3e00 && cpu.SP.W==0x4000);
    REQUIRE(page[1]==0xd0 && page[2]==0xd1 && page[3]==0xd2);
}
static int api(int i,int a){return call(0x3800+i*3,a);}
static int modCheck(int cmd){
    unsigned before[256];
    memcpy(before,gsCalls,sizeof before);
    cpu.DE.W=0;
    int result=api(19,cmd);
    for(int i=0;i<256;i++)
        REQUIRE(gsCalls[i]==before[i]+(i==cmd));
    return result;
}
static int driver(int op,const char *tag,int value){
    if(tag){
        int addr=symbol("build/pulse.sym","DriverTag");
        for(int j=0;j<4;j++)WrZ80(addr+j,tag[j]);
        cpu.HL.W=addr;
    }
    cpu.DE.W=(word)value;
    return api(50,op);
}
static int setting(const char *tag){
    REQUIRE(!driver(0,tag,0));
    return (short)(RdZ80(cpu.HL.W)+256*RdZ80(cpu.HL.W+1));
}
static HMODULE trackerDll(const char *name){
    char path[MAX_PATH];
    DWORD size=GetFullPathNameA(name,sizeof path,path,NULL);
    REQUIRE(size && size<sizeof path);
    return LoadLibraryA(path);
}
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
// Model line IRQs independently of the one music interrupt.
static void interrupts(void){
    call(0x38,0);
    unsigned cost=cycles;
    stamp.frameIRQ=cycles;
    for(int i=0;dma[0x23]|dma[0x24];i++){
        REQUIRE(i<8);
        call(0x38,0);
        cost+=cycles+13;
    }
    cycles=cost;
}
static void catalogLimitsTest(void){
    unsigned store=symbol("build/pulse.sym","StoreEntry");
    unsigned get=symbol("build/pulse.sym","GetEntry16");
    unsigned total=symbol("build/pulse.sym","DirTotal");
    unsigned ptr=symbol("build/pulse.sym","DirNamePtr");
    unsigned bankNo=symbol("build/pulse.sym","DirNamePage");
    byte *record=mem[3]+(symbol("build/pulse.sym","DirTemp")&0x3fff)+12;
    REQUIRE(symbol("build/pulse.sym","PAGE_DIR_NAMES")==0x5e);
    REQUIRE(symbol("build/pulse.sym","PAGE_DIR_END")==0x7e);
    mem[0][symbol("build/pulse.sym","Source")]=0;
    memset(mem[0x7e],0xa5,16384);
    // Short names hit the descriptor limit first. 32-byte records fill
    // every page exactly. 257-byte records leave a gap before each switch.
    const int sizes[]={12,32,257};
    for(int j=0;j<3;j++){
        int size=sizes[j],count=j==2?32*(16384/257):16384;
        mem[0][total]=mem[0][total+1]=0;
        mem[0][bankNo]=0x5e;
        mem[0][ptr]=0;mem[0][ptr+1]=0xc0;
        record[0]=1;
        memset(record+1,'x',size-2);
        memcpy(record+size-5,".pt3",5);
        for(int i=0;i<count;i++){
            record[1]='A'+i%26;
            call(store,0);
            REQUIRE(!(cpu.AF.B.l&1));
        }
        call(store,0);
        REQUIRE(cpu.AF.B.l&1);
        REQUIRE(mem[0][total]+256*mem[0][total+1]==count);
        REQUIRE(mem[0][bankNo]==0x5e+(count-1)/(16384/size));
        for(int i=0;i<count;i++){
            cpu.HL.W=i;
            call(get,0);
            record[1]='A'+i%26;
            REQUIRE(!(cpu.AF.B.l&1) && !memcmp(mem[0]+cpu.HL.W,record,size));
        }
        for(int i=0;i<16384;i++)REQUIRE(mem[0x7e][i]==0xa5);
    }
    puts("Catalog: 512 KiB, exact page ends, 16384 entries, 255-byte names and guard OK");
}

static void localScopeTest(void){
    byte *ay=mem[0]+0x3078;
    mem[0][0x3000]=2;
    mem[0][0x3001]=1;
    mem[0][0x3011]=0;
    for(int mode=1;mode<=4;mode++){
        int width=mode==2?10:20, groups=mode==4?2:1;
        for(int n=0;n<=16;n++){
            int base=(n&1)?0x4c:0x40;
            mem[0][0x3014]=(n&1)?18:16;
            for(int ch=0;ch<6;ch++){
                byte *chip=ay+14*(ch/3);
                int k=ch%3, period=819*ch;
                chip[2*k]=period&255;
                chip[2*k+1]=0xf0|(period>>8);
                chip[7]=n==16?63:56;
                chip[8+k]=(n+ch)&15;
            }
            REQUIRE(api(41,mode)==mode);
            for(int g=0;g<groups;g++)for(int x=0;x<60;x++){
                int ch=3*g+x/width, vol=n==16?0:(n+ch)&15;
                int offset=819*ch+x%width;
                for(int y=0;y<32;y++){
                    int plane=y==15-vol?0:y==16+vol?2:1;
                    int expected=!vol?(y==16?255:0):
                        y<15-vol||y>16+vol?0:mem[7][4116*plane+offset];
                    REQUIRE(mem[base+1+4*g+2*(y/16)][1024+16*x+y%16]==expected);
                }
            }
        }
    }
    // Independent R13 latches, tone disabled on chip 0 and enabled on chip 1.
    // The other voices are silent, so any overrun into the next channel shows.
    static const int periods[]={0,28,56,84,112,140,168,196,256,65535};
    for(int mode=2;mode<=4;mode+=2)for(int n=0;n<10;n++)for(int swap=0;swap<2;swap++){
        int width=mode==2?10:20;
        mem[0][0x3014]=16;
        memset(ay,0,28);
        for(int chip=0;chip<2;chip++){
            byte *r=ay+14*chip;
            int tri=chip^swap, p=periods[n];
            if(tri && p<256)p/=2;
            r[7]=chip?0:7;
            r[8]=16;
            r[11]=p&255;
            r[12]=p>>8;
            r[13]=255;
            ay[28+chip]=8+2*tri+4*(n&1);
        }
        REQUIRE(api(41,mode)==mode);
        for(int chip=0;chip<2;chip++)for(int half=0;half<2;half++){
            int cols=n<8?n+1:8;
            int src=0x3400+(chip^swap)*1152+half*576+8*cols*(cols-1);
            int dest=1024+(mode==2?chip*480:0);
            byte *out=mem[0x41+2*half+(mode==4?4*chip:0)]+dest;
            for(int i=0;i<width*16;i++)
                REQUIRE(out[i]==mem[7][src+i%(16*cols)]);
            for(int i=width*16;i<3*width*16;i++)
                REQUIRE(out[i]==(half && i%16==0?255:0));
        }
    }
    byte *phase=mem[0x19]+(symbol("build/pulse.sym","NoisePhase")-0x4000);
    int pos[2]={206,207};
    phase[0]=206;phase[1]=207;
    for(int n=0;n<64;n++){
        int mode=n<32?2:4, width=mode==2?10:20;
        for(int chip=0;chip<2;chip++){
            byte *r=ay+14*chip;
            int p=chip?31-(n&31):n&31;
            r[6]=p|224;
            r[7]=(n&1)?0:3;
            pos[chip]=(pos[chip]+32-(p?p:1))%208;
            for(int k=0;k<3;k++){
                r[2*k]=255;r[2*k+1]=0xf1+2*((n+k)&7);
                r[8+k]=(n+k)&15;
            }
        }
        REQUIRE(api(41,mode)==mode);
        for(int chip=0;chip<2;chip++)for(int k=0;k<3;k++){
            REQUIRE(phase[chip]==pos[chip]);
            int vol=(n+k)&15, mix=(n&1)||k==2;
            for(int x=0;x<width;x++){
                int i=(pos[chip]>>4)+x;
                int bankId=0xb7+(mix?1+((n+k)&7):0);
                for(int y=0;y<32;y++){
                    int expected=mem[bankId][1024*vol+512*(y/16)+16*i+y%16];
                    if(!vol)REQUIRE(expected==(y==16?255:0));
                    int col=(mode==2?chip*30:0)+k*width+x;
                    int pg=0x41+(mode==4?chip*4:0)+2*(y/16);
                    REQUIRE(mem[pg][1024+16*col+y%16]==expected);
                }
            }
        }
    }
    for(int mode=2;mode<=4;mode+=2)for(int gate=0;gate<3;gate++){
        for(int i=0;i<2;i++){
            byte *r=ay+i*14;
            r[7]=gate==0?56:gate==1?7:0;
            r[8]=r[9]=r[10]=15;
        }
        REQUIRE(api(41,mode)==mode);
        printf("Scope mode %d gate %d: %u T\n",mode,gate,cycles);
    }
    puts("Local scope: tone, 8 envelope widths, R6 0..31, noise and mixed gates OK");
}

static void waveTest(void){
    configEntry=symbol("build/pulse.sym","Ayfx_FontConfig");
    configCalls=0;
    fontFirst=symbol("build/pulse.sym","Ayfx_FontBlock.read");
    fontLast=fontFirst+16*3;
    unsigned draw=symbol("build/view.sym","DrawScopes");
    unsigned deck=symbol("build/view.sym","DeckMode")-0x4000;
    unsigned count=symbol("build/view.sym","DeckChannels")-0x4000;
    unsigned active=symbol("build/pulse.sym","RasterFront");
    unsigned pending=symbol("build/pulse.sym","RasterPending");
    unsigned arm=symbol("build/pulse.sym","RasterArm");
    byte code[]={1,0xaf,0x13,0x3e,16,0x32,4,0x3d,0xed,0x79,0xcd,draw&255,draw>>8,
                 1,0xaf,0x13,0x3e,3,0x32,4,0x3d,0xed,0x79,0xc9};
    memcpy(mem[0]+0x37c0,code,sizeof code);
    mem[0][0x3014]=16;
    mem[17][8*0x95]=0x56;
    for(int y=14;y<29;y++)mem[16][256*y+65]=0x95;
    for(int t=0;t<4;t++){
        mem[4][deck]=t<2;
        mem[4][count]=t&1?6:3;
        static const int meterX[]={5,4,4,4}, flagsX[]={16,8,15,15};
        call(symbol("build/view.sym","MeterOrigin"),0);
        REQUIRE(cpu.DE.W==0xc000+(t<2?28:t==3?20:27)*256+meterX[t]);
        call(symbol("build/view.sym","MeterFlags"),0);
        REQUIRE(cpu.DE.W==0xc000+(t==2?14:13)*256+flagsX[t]);
        for(int j=0;j<5;j++){
            fontBytes=0;
            call(0x37c0,0);cardRun(20000);
            if(j>=3 && !getenv("PULSE_OLD_SCOPE"))REQUIRE(fontBytes==(t<2?1920:5760));
            if(j>=3)REQUIRE(mem[0][0x35ff]==(getenv("PULSE_OLD_SCOPE")?0:t+1));
        }
        if(getenv("PULSE_OLD_SCOPE"))return;
        REQUIRE(configCalls==(unsigned)t+1);
        printf("Wave mode=%d %d T (no WAIT)\n",t,cycles);
        memcpy(mem[0]+active,mem[0]+pending,2);
        call(arm,0);
        int bands=t<2?2:6,w=t==1?10:20,h=t<2?32:t==2?96:48;
        for(int b=0;b<bands;b++){
            int y=(t<2?24:t==2?15:14)+2*b+(t==3&&b>=3?3:0);
            REQUIRE(dma[0x23]+256*dma[0x24]==31+8*y);
            call(0x38,0);
            REQUIRE(dma[1]==64+2*b);
            REQUIRE(mem[65+2*b][8]==0x56);
            for(int k=0;k<960;k++){
                int col=k/8%w;
                int line=(t==3?b%3:b)*16+(k/8/w%2)*8+k%8;
                int x=(t<2?3:2)+k/(16*w)*w+k/8%w;
                REQUIRE(mem[64+2*b][256*(y+k/8/w%2)+x]==128+k/8);
                int bits=col==0?0x3f:col==w-1?0xfc:255;
                REQUIRE(mem[65+2*b][1024+k]==(line==h/2?bits:0));
            }
            if(b==bands-1 || (t==3 && b==2)){
                REQUIRE(dma[0x23]+256*dma[0x24]==31+8*(y+2));
                call(0x38,0);REQUIRE(dma[1]==16);
            }
        }
        REQUIRE(!(dma[0x23]|dma[0x24]));
        // Interrupt after INI, before INC B restores the high port byte.
        call(arm,0);
        injectFont=symbol("build/pulse.sym","Ayfx_FontBlock.read")+2;
        cpu.IFF|=IFF_1|IFF_2;
        memset(mem[65]+1024,0xaa,960);
        call(0x37c0,0);
        REQUIRE(!injectFont && dma[1]==64 && mem[0][0x35ff]==t+1);
        for(int i=0;i<960;i++)
            REQUIRE(mem[65][1024+i]==0);
        while(dma[0x23]|dma[0x24])call(0x38,0);
        cardRun(20000);
    }
    // Scope 6: C2 has volume F, no tone. Enable only its noise gate.
    // First response is still the previous frame. Top of the lower triple
    // must then contain edges exclusively in the last 40 glyphs.
    cardWrite(0,0xfe);cardWrite(0,6);cardWrite(1,1);
    cardWrite(0,7);cardWrite(1,31);
    for(int pass=0;pass<2;pass++){call(0x37c0,0);cardRun(20000);}
    int edges=0;
    for(int i=0;i<960;i++){
        byte bits=mem[71][1024+i];
        if(i<640)REQUIRE(!bits);else edges+=!!bits;
    }
    REQUIRE(edges>0);
    cardWrite(0,0xfe);cardWrite(0,7);cardWrite(1,63);
    for(int pass=0;pass<2;pass++){call(0x37c0,0);cardRun(20000);}
    for(int i=0;i<960;i++)REQUIRE(!mem[71][1024+i]);
    REQUIRE(configCalls==4);
    configEntry=0;
    puts("Exactly one FontConfig per mode OK");
    puts("RP-AY noise gate on C2 / font blocks / disable OK");
    memset(mem[0]+active,0,2);
    mem[4][deck]=1;
    memset(mem[16],0,16384);
    mem[17][8*0x95]=0;
}
static void chipSweep(unsigned entry,byte shape){
    cpu.IY.W=0xc000;call(entry,shape);
}
// ClockAdvance modifies digits in window 3. Temporarily use the scratch bank.
static void clockTest(void){
    unsigned step=symbol("build/view.sym","ClockAdvance");
    byte *text=mem[3]+symbol("build/view.sym","TimeAt")-0xc000;
    byte saved[9]; memcpy(saved,text,9);
    unsigned clock=symbol("build/view.sym","Clock");
    unsigned samples[]={0,29999,179999,299999,300000,0xffffff};
    for(unsigned i=0;i<sizeof samples/sizeof *samples;i++){
        unsigned ticks=samples[i],seconds=ticks/50;
        char expected[16];
        cpu.HL.W=ticks&65535; cpu.DE.W=symbol("build/view.sym","TimeAt");
        text[5]='/';
        call(clock,ticks>>16);
        for(int n=0;n<2;n++,seconds++){
            if(n)call(step,50);
            unsigned shown=seconds>5999?5999:seconds;
            sprintf(expected,"%02u:%02u",shown/60,shown%60);
            REQUIRE(!memcmp(text,expected,5) && text[5]=='/');
        }
    }
    memcpy(text,saved,9);
    puts("Clock MM:SS / rollover / 24-bit limit OK");
}
// Independent pitch calculation from the AY writes. Check the bottom
// glyph of each expected bass fundamental, excluding detached peak dots.
static unsigned lowChecks,lowMiss;
static void testBandStates(void){
    byte lutSave[16384], saved[16384];
    memcpy(saved,mem[3],sizeof saved);
    memcpy(lutSave,mem[2],sizeof lutSave);memcpy(mem[2],mem[0x1b],sizeof lutSave);
    byte *input=mem[4]+symbol("build/view.sym","BandInput")-0x4000;
    byte *level=mem[4]+symbol("build/view.sym","BandState")-0x4000;
    byte *peak=mem[4]+symbol("build/view.sym","BandPeak")-0x4000;
    int draw=symbol("build/view.sym","SpectrumDraw");
    int clear=symbol("build/view.sym","SpectrumClear");
    int base=symbol("build/view.sym","BandStart")-0xc000;
    byte font[2048];
    FILE *file=fopen("build/font.bin","rb");REQUIRE(file);
    REQUIRE(fread(font,1,sizeof font,file)==sizeof font);fclose(file);
    call(clear,0);
    for(int t=0;t<=82;t++){
        if(!t)input[2]=input[61]=24;
        if(t==8)input[61]=24;
        call(draw,0);
        for(int x=2;x<=61;x+=59){
            int tick=t-(x==61 && t>=8?8:0);
            int bar=tick<32?32-tick:0;
            int cap=tick<10?32:tick<74?32-(tick-10)/2:0;
            REQUIRE(level[x]==bar && peak[x]==cap && !input[x]);
            for(int y=0;y<32;y++){
                int glyph=mem[3][base+x-2+(3-y/8)*256];
                REQUIRE(!!font[glyph*8+7-y%8]==(y<bar || y+1==cap));
            }
        }
    }
    call(clear,0);
    memcpy(mem[3],saved,sizeof saved);
    memcpy(mem[2],lutSave,sizeof lutSave);
    puts("Spectrum Z80 peak: hold 10, fall 1/2, retrigger, glyphs and silence OK");
}
static int bandFor(unsigned p){
    const int edge[]={0,7,16,25,34,43,51,56,60};
    double oct=log2(1750000.0/(16*32.70319566*p));
    if(!p||oct>=8||oct<-.5)return -1;
    if(oct<0)return 0;
    int i=(int)oct;
    int n=(int)floor(0.5+edge[i]+(oct-i)*(edge[i+1]-edge[i]));
    return n>59?59:n;
}
static void verifyBass(const AyLog *out,unsigned tick){
    static int shape[2],pending,base,level;
    if(!pending){
        pending=symbol("build/pulse.sym","PendingPage");
        base=symbol("build/view.sym","BandStart")-0xc000;
        level=symbol("build/view.sym","BandState")-0x4000+2;
        for(int c=0;c<2;c++)shape[c]=mem[0][0x3094+c];
    }
    for(int c=0;c<2;c++){
        const byte *r=out->val[c];
        if(out->writes[c][13])shape[c]=r[13]&15;
        for(int j=0;j<4;j++){
            unsigned p;
            if(j<3){
                if((r[7]&(1<<j)) || !(r[8+j]&31))continue;
                p=r[2*j]+256*(r[2*j+1]&15);
            }else{
                if(!((r[8]|r[9]|r[10])&16) || (shape[c]&9)!=8)continue;
                p=(r[11]+256*r[12])*(shape[c]&2?32:16);
            }
            if(!p)continue;
            int x=bandFor(p);
            if(x<0 || x>=15)continue;
            int page=mem[0][pending],hit=0;
            for(int b=x?x-1:x;b<=x+1;b++){
                int glyph=mem[page][base+3*256+b];
                if(mem[4][level+b] && (glyph==176 || glyph>=184))hit=1;
            }
            lowChecks++;
            if(!hit && lowMiss++<4)printf("Bass missing tick=%u chip=%d voice=%d period=%u bin=%d page=%d\n",tick,c,j,p,x,page);
        }
    }
}
static void spectrumTest(void){
    unsigned chipEntry=symbol("build/view.sym","SpectrumChip");
    byte *bands=mem[4]+symbol("build/view.sym","BandInput")-0x4000;
    byte savedPage[16384];
    memcpy(savedPage,mem[2],sizeof savedPage);
    memcpy(mem[2],mem[0x1d],sizeof savedPage);
    byte *regs=mem[3],backup[14],tone[60];
    memcpy(backup,regs,14);memset(regs,0,14);
    regs[0]=64;regs[7]=0x37;regs[8]=15;regs[6]=5;
    for(int i=0;i<7;i++){
        memset(bands,0,64);
        if(i==1)regs[7]=0x3e;
        if(i==2){regs[7]=0x36;regs[6]=29;}
        if(i==3){regs[7]=0x3f;regs[8]=16;regs[11]=4;}
        if(i==5)regs[9]=regs[10]=16;
        chipSweep(chipEntry,i==3?8:i==4||i==5?10:15);
        int peakBin=0;
        for(int b=1;b<60;b++)if(bands[b+2]>bands[peakBin+2])peakBin=b;
        if(i==0||i==6)REQUIRE(!bands[peakBin+2]);
        if(i==1){REQUIRE(peakBin==bandFor(64) && bands[peakBin+2]==24);memcpy(tone,bands+2,60);}
        if(i==2)REQUIRE(!memcmp(tone,bands+2,60));
        if(i==3)REQUIRE(peakBin==bandFor(64) && bands[peakBin+2]==18);
        if(i==4||i==5)REQUIRE(peakBin==bandFor(128) && bands[peakBin+2]==18);
    }
    byte *scale=mem[4]+symbol("build/view.sym","BandScale")-0x4000;
    REQUIRE(scale[0]==0 && scale[24]==scale[0]+32);
    for(int i=1;i<256;i++)REQUIRE(scale[i]>=scale[i-1] && scale[i]<=scale[0]+32);
    memset(bands,0,64);regs[7]=0x3e;regs[8]=8;regs[9]=regs[10]=0;
    chipSweep(chipEntry,0);
    REQUIRE(scale[bands[2+bandFor(64)]]==scale[0]+7);
    // Real vibrato from Chuta at 02:27. Only adjacent activity moves.
    int last=-1, moved=0;
    for(int period=215;period<=218;period++){
        memset(bands,0,64);
        regs[8]=15;regs[0]=period;
        chipSweep(chipEntry,0);
        int centre=bandFor(period);
        REQUIRE(bands[2+centre]==24);
        int left=bands[1+centre];
        if(last>=0 && left!=last)moved=1;
        last=left;
    }
    REQUIRE(moved);
    // All tone periods: no wrap, no spurious high bins at the edges.
    for(int p=0;p<4096;p++){
        memset(bands,0,64);regs[0]=p;regs[1]=p>>8;
        chipSweep(chipEntry,0);
        int centre=bandFor(p),best=0;
        for(int j=1;j<60;j++)if(bands[j+2]>bands[best+2])best=j;
        if(centre<0)REQUIRE(!bands[2+best]);
        else REQUIRE(abs(best-centre)<=1 && bands[2+best]>=24);
    }
    puts("4096 AY pitch lookups OK");
    // Один канал: тон P=256, пила P=4. Два раздельных максимума.
    memset(bands,0,64);memset(regs,0,14);
    regs[1]=1;regs[7]=0x3e;regs[8]=16;regs[11]=4;
    chipSweep(chipEntry,8);
    REQUIRE(bands[2+bandFor(256)]==14 && bands[2+bandFor(64)]==18);
    // Крайние октавы. Низкая нота слева, высокая справа.
    for(int i=0;i<2;i++){
        memset(bands,0,64);regs[8]=15;
        int period=i?14:3344;
        regs[0]=period;regs[1]=period>>8;
        chipSweep(chipEntry,0);
        REQUIRE(bands[2+(i?59:0)]==24);
    }
    memcpy(regs,backup,14);
    memcpy(mem[2],savedPage,sizeof savedPage);
    puts("Spectrum tone / noise ignored / saw x16 / triangle x32 / shared envelope OK");
}
static int audioT;
static void frame(void){inFrame=1;interrupts();inFrame=0;audioT=cycles;REQUIRE(api(36,0)==0);audioT+=cycles;}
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
static void driverScreen(const char *name){
    for(int y=8;y<35;y++)for(int x=0;x<64;x++){
        int field=x>=23 && x<29 && (y==14||y==16||y==18||y==21||y==23||y==25)
            && mem[front][y*256+21]=='-';
        REQUIRE((mem[front][y*256+128+x]&0xf0)==(field?0:0x10));
    }
    if(!getenv("PULSE_SCREEN"))return;
    char path[128];snprintf(path,sizeof path,"build/driver-%s.scr",name);
    FILE *file=fopen(path,"wb"); REQUIRE(file);
    fwrite(mem[front],256,36,file);
    fwrite(mem[0x20],1,16384,file);fclose(file);
}
// The PC DLL has no bootloader or real-time block counter. Feed just the
// formatters a #D4 / #D9 fixture in the hidden page, outside the PCM test.
static void driverRecords(void){
    int reply=symbol("build/pulse.sym","DriverReply");
    byte *data=mem[0]+reply,*out=mem[front^2];
    byte saved[36*256];memcpy(saved,out,sizeof saved);
    memset(out,' ',sizeof saved);
    testingGsScreen=2;
    mem[0][0x3d03]=page[2]=6;
    mem[0][0x3d04]=page[3]=front^2;
    memset(data,0,64);
    put32(data,342u|(673u<<16));put32(data+4,12);
    put32(data+8,160);put32(data+16,250000);
    cpu.HL.W=reply;
    call(symbol("build/view.sym","Drv.Stats.ok"),0);
    REQUIRE(!memcmp(out+31*256+10,"250MHz",6));
    REQUIRE(!memcmp(out+31*256+34,"34.2%   67.3%    12 ",20));
    memset(data,0,64);
    put32(data,5);memcpy(data+4,"same or older",13);
    put32(data+20,0x1234abcd);memset(data+24,'X',16);
    memcpy(data+44,"no file",7);
    cpu.HL.W=reply;
    call(symbol("build/view.sym","Drv.Firmware.records"),0);
    REQUIRE(!memcmp(out+14*256+16,"5 ",2) && !memcmp(out+14*256+39,"same or older",13));
    REQUIRE(!memcmp(out+16*256+16,"#1234ABCD",9) && out[16*256+55]==' ');
    REQUIRE(!memcmp(out+18*256+16,"--",2) && !memcmp(out+18*256+39,"no file",7));
    mem[0][0x3d03]=page[2]=2;
    mem[0][0x3d04]=page[3]=3;
    testingGsScreen=0;
    memcpy(out,saved,sizeof saved);
    puts("Driver records OK");
}
static void checkDriverTabs(int selected){
    const byte *row=mem[0x20]+8*256+128;
    REQUIRE(!memcmp(mem[0x20]+27*256+128+50,mem[6]+(selected<2?0x2780:0x2794),10));
    REQUIRE(!memcmp(mem[0x20]+24*256+128+2,mem[6]+(selected==4?0x278a:0x2794),10));
    if(selected<2)REQUIRE(!memcmp(mem[front]+27*256+51,"  Save  ",8));
    if(selected==4)REQUIRE(!memcmp(mem[front]+24*256+3,"  Check  ",9));
    REQUIRE(!memcmp(row+2,mem[6]+0x2280+selected*256,60));
    for(int i=0;i<5;i++){
        int col=2+11*i;
        for(int x=col;x<col+10;x++)REQUIRE(mem[front][8*256+128+x]==0x13);
        int slot=(col+3)&~1;
        const byte *middle=mem[6]+(i==selected?0x21d2:0x2182);
        REQUIRE(!memcmp(row+slot,middle,2));
    }
}
static void driverUI(int digital){
    int active=symbol("build/view.sym","DriverActive");
    int level=setting("MAST");
    click(73,1);
    REQUIRE(RdZ80(active) && !memcmp(mem[front]+8*256+4,"Paula",5));
    REQUIRE(!memcmp(mem[front]+31*256+3,"RP-GS",5));
    REQUIRE(mem[front][21*256+21]=='-' && mem[front][21*256+30]=='+');
    REQUIRE(!memcmp(mem[front]+21*256+24,"80%",3));
    for(int x=23;x<29;x++)REQUIRE(mem[front][21*256+128+x]==15);
    REQUIRE(!memcmp(mem[0x20]+21*256+128+20,mem[6]+0x2080,12));
    REQUIRE(!memcmp(mem[front]+31*256+34,"-----",5)); // DLL has no RP timings
    driverScreen(digital?"digital":"paula");
    checkDriverTabs(digital);
    driverRecords();
    if(digital){
        REQUIRE(!memcmp(mem[front]+14*256+3,"Low pass Hz",11));
        click(30,14);REQUIRE(setting("PCLP")==500);
        click(21,14);REQUIRE(setting("PCLP")==0);
        click(30,16);REQUIRE(setting("PCHP")==10);
        click(21,16);REQUIRE(setting("PCHP")==0);
        REQUIRE(!driver(1,"PCLP",20000));
        REQUIRE(!driver(1,"BASS",-12));
        click(15,8);
        REQUIRE(!memcmp(mem[front]+14*256+23,"20000",5));
        REQUIRE(!memcmp(mem[front]+23*256+24,"-12",3));
        driverScreen("limits");
        REQUIRE(!driver(1,"PCLP",0) && !driver(1,"BASS",0));
    }else{
        REQUIRE(!memcmp(mem[front]+12*256+3,"Preset",6));
        for(int k=0;k<4;k++){
            click(14+10*k,12);REQUIRE(setting("MODE")==k);
            click(23+10*k,12);REQUIRE(setting("MODE")==k);
            for(int j=0;j<4;j++){
                byte *p=mem[front]+12*256+14+10*j;
                REQUIRE(p[0]==' ' && p[8]==' ' && p[130]==0x13);
                REQUIRE(!memcmp(mem[0x20]+12*256+128+14+10*j,mem[6]+(j==k?0x21d0:0x2180),10));
            }
        }
        click(36,12);REQUIRE(setting("MODE")==2);
    }
    click(22,21);REQUIRE(setting("MAST")==level-1);
    click(23,21);click(28,21);click(39,21);REQUIRE(setting("MAST")==level-1);
    click(29,21);REQUIRE(setting("MAST")==level);
    click(20,23);REQUIRE(setting("BASS")==-1 && !memcmp(mem[front]+23*256+25,"-1",2));
    click(31,23);REQUIRE(setting("BASS")==0);
    click(26,8);REQUIRE(!memcmp(mem[front]+12*256+3,"RP-AY",5));
    checkDriverTabs(2);
    for(int x=14;x<54;x++)REQUIRE(!mem[0x20][12*256+128+x]);
    for(int x=20;x<32;x++)REQUIRE(!mem[0x20][21*256+128+x]);
    click(37,8);REQUIRE(!memcmp(mem[front]+14*256+24,"48000",5));
    checkDriverTabs(3);
    click(47,8);REQUIRE(!memcmp(mem[front]+12*256+3,"Device",6));
    checkDriverTabs(4);
    click(6,24);driverScreen("firmware");
    click(60,8);REQUIRE(!RdZ80(active) && api(0,0)==2);
    REQUIRE(memcmp(mem[front]+8*256+4,"Paula",5));
    puts("Driver UI OK");
}
static void finishTrackerLoad(void){
    for(int i=0;i<200 && api(0,0)==4;i++){call(0x4003,0);frame();}
    REQUIRE(api(0,0)!=4);
}
static void checkTrackerPage(int channels,int start){
    byte *header=mem[front]+13*256+3, *row=mem[front]+23*256+1;
    int count=channels-start;
    if(count>20)count=20;
    int width=channels>12?3:5, step=width+(count*(width+1)<=60);
    if(width==5)header++;
    REQUIRE(row[0]!=' ' && row[1]!=' ');
    for(int k=0;k<count;k++){
        char digits[4];sprintf(digits,"%02d",start+k+1);
        REQUIRE(!memcmp(header+k*step,digits,2));
        for(int x=0;x<width;x++) REQUIRE(row[2+step*k+x]!=' ');
        if(step>width) REQUIRE(row[2+step*k+width]==' ');
    }
    for(int x=step*count;x<60;x++) REQUIRE(row[2+x]==' ' && (mem[front]+13*256+3)[x]<=32);
    printf("Tracker channels %d..%d, single row %.62s\n",start+1,start+count,row);
}
static void (*gsMix)(unsigned *,unsigned,unsigned);
static void gsAudio(const char *format){
    if(!gsMix){ REQUIRE(!getenv("PULSE_REQUIRE_AUDIO")); return; }
    REQUIRE(!api(14,0));
    unsigned start=cpu.BC.W, peak=0, moved=0;
    for(int i=0;i<100;i++){
        unsigned pcm[882]={0};
        gsMix(pcm,882,44100);
        for(int j=0;j<882;j++){
            unsigned a=abs((short)pcm[j]),b=abs((short)(pcm[j]>>16));
            if(a>peak)peak=a;
            if(b>peak)peak=b;
        }
        REQUIRE(!api(14,0));
        if(cpu.BC.W!=start)moved=1;
    }
    printf("GS audio %s peak=%u moved=%u\n",format,peak,moved);
    REQUIRE(peak>0 && moved);
}
static void gsScreen(void){
    const byte *modData=mod;
    int mod=RdZ80(symbol("build/view.sym","Format"))==2, last=mod?25:23;
    {
        call(symbol("build/view.sym","TrackRedraw"),0);
        call(symbol("build/view.sym","SelectScope"),0);
        call(symbol("build/view.sym","Render"),0);frame();
        int notes=mem[0x1b][symbol("build/view.sym","GSChannels")-0x8000]>12;
        REQUIRE(memcmp(mem[front]+6*256+37,"Ch: ",4));
        REQUIRE(memcmp(mem[front]+6*256+43,"Instr:",6));
        REQUIRE(mem[front][symbol("build/view.sym","ProgressAt")&16383]==0x1c);
        REQUIRE(memcmp(mem[front]+9*256+13,"Pattern: ",9));
        REQUIRE(!memcmp(mem[front]+11*256+1,"Channels:",9));
        for(int y=17;y<=35;y++)
            REQUIRE(!memcmp(mem[0x20]+y*256+128,mem[0x20]+y*256+(mod?64:0),64));
        {
            REQUIRE(RdZ80(symbol("build/view.sym","DeckMode"))==1);
            REQUIRE(!memcmp(mem[front]+8*256+1,"Size:",5));
            REQUIRE(!memcmp(mem[front]+9*256+1,"Position:",9));
            REQUIRE(!memcmp(mem[front]+8*256+17,"Len:",4));
            int n=mem[0x1b][symbol("build/view.sym","GSChannels")-0x8000];
            for(int x=1;x<=62;x++) REQUIRE(mem[front][13*256+128+x]==symbol("build/view.sym","InkChannelName"));
            REQUIRE(!memcmp(mem[front]+13*256+(notes?3:n==4?9:n<7?6:4),"01",2));
            int colors=symbol("build/view.sym",notes?"TrackerNoteColors":n==4?"GSFourColors":n<7?"GSWideColors":n<=10?"GSSpacedColors":"GSCompactColors")-0x8000;
            for(int y=14;y<=last;y++)
                REQUIRE(!memcmp(mem[front]+y*256+129,mem[0x1b]+colors,62));
            if(n==4){
                byte *row=mem[front]+last*256;
                if(mod){
                    for(int id=1;id<=31;id++){
                        if(id==17)click(40,30);
                        int y=(id-1)%8, x=((id-1)&8)?35:4;
                        byte *name=mem[front]+(27+y)*256+x;
                        char num[4];sprintf(num,"%02X ",id);
                        REQUIRE(!memcmp(name,num,3));
                        cpu.DE.W=id;cpu.BC.W=0;
                        REQUIRE(api(19,2)==0);
                        int ended=0;
                        for(int j=0;j<22;j++){
                            int ch=RdZ80(cpu.HL.W+2+j);
                            if(!ch)ended=1;
                            REQUIRE(name[3+j]==(ended||ch<=32?'.':ch));
                        }
                    }
                    REQUIRE(!memcmp(mem[front]+27*256+4,"11 ",3));

                    REQUIRE(!memcmp(mem[front]+33*256+35,"1F ",3));
                    click(8,27);
                    REQUIRE(!memcmp(mem[front]+34*256+35,"10 ",3));
                    row=mem[front]+last*256;
                }
                REQUIRE(row[3]==32);
                for(int i=0;i<4;i++){
                    int x=4+15*i;
                    REQUIRE(mem[front][13*256+x+6]==49+i);
                    REQUIRE(row[x+3]==32 && row[x+6]==32 && row[x+11]==32);
                    if(mod && !tgs_in){
                        const byte *cell=modData+1084+modData[952]*1024+gsRow*16+i*4;
                        char fx[5];
                        sprintf(fx,"%X%02X ",cell[2]&15,cell[3]);
                        REQUIRE(!memcmp(row+x+7,fx,4));
                    }
                }
                printf("MOD timeline %.62s\n",row+1);
            }
            if(n>=7) checkTrackerPage(n,0);
            char rn[3];
            sprintf(rn,"%02X",mem[4][symbol("build/view.sym","GSLastPosition")-0x4000]);
            REQUIRE(!memcmp(mem[front]+last*256+1,rn,2));
        }
        static byte originalLut[16384], saved[16384];
        memcpy(originalLut,mem[2],16384);
        memcpy(mem[2],mem[0x1b],16384);
        byte *back=mem[0]+symbol("build/view.sym","BackPage"), old=*back;
        *back=front^2;
        memcpy(saved,mem[*back],16384);
        memcpy(mem[*back],mem[front],36*256);
        testingGsScreen=1;
        page[3]=mem[0][0x3d04]=*back;
        call(symbol("build/view.sym","DrawTimeline"),0);
        printf("GS static timeline %d T\n",cycles);
        {
            mem[2][symbol("build/view.sym","GSHistoryPos")-0x8000]^=1;
            mem[4][symbol("build/view.sym","GSLastPosition")-0x4000]^=1;
            int lines=1;
            for(int i=0;i<lines;i++)mem[*back][(last-i)*256+1]='X';
            call(symbol("build/view.sym","DrawTimeline"),0);
            printf("GS new row timeline %d T\n",cycles);
            REQUIRE(mem[*back][(last-lines)*256+1]=='X');
            for(int i=0;i<lines;i++){
                int at=(last-i)*256+1;
                REQUIRE(!memcmp(mem[*back]+at,mem[front]+at,62));
            }
            call(symbol("build/view.sym","DrawTimeline"),0);
            REQUIRE(mem[*back][(last-lines)*256+1]=='X');
            if(mod){
                byte notes[]={36,16,37,64,83,32,127,64};
                memcpy(mem[*back]+0x3000,notes,8);
                cpu.HL.W=0xf000;cpu.BC.W=0x400;
                call(symbol("build/view.sym","ModBands"),0);
                byte *levels=mem[4]+symbol("build/view.sym","BandState")-0x4000;
                REQUIRE(!levels[38] && levels[39]==32 && levels[62]>=23 && !levels[63]);
                for(int y=5;y<=11;y++)if(y!=7){
                    byte *attrs=mem[front]+y*256+128;
                    REQUIRE(!(attrs[62]&0xf0) && (attrs[63]&0xf0)==0x10);
                }
                REQUIRE(!memcmp(mem[*back]+34*256+35,"10 ",3));
                if(getenv("PULSE_MOD_SCREEN")){
                    FILE *f=fopen("build/mod.scr","wb");REQUIRE(f);
                    fwrite(mem[*back],256,36,f);fwrite(mem[0x20],1,16384,f);fclose(f);
                }
            }
        }
        page[3]=mem[0][0x3d04]=3;
        testingGsScreen=0;
        memcpy(mem[*back],saved,16384);
        *back=old;
        memcpy(mem[2],originalLut,16384);
    }
    puts("GS module / pattern / tracker and meters OK");
}
// Exercise the actual SDK entry with every legal group count. Use a stub
// outside window 1 to map the player bank and restore the view on return.
static void scopeCost(void){
    unsigned entry=symbol("build/pulse.sym","Ayfx_FontBlock");
    byte stub[]={1,0xaf,0x11,0x3e,0x19,0xed,0x79,0xcd,entry&255,entry>>8,
                 1,0xaf,0x11,0x3e,4,0xed,0x79,0xc9};
    byte backup[8192];
    memcpy(backup,mem[2],sizeof backup);
    memcpy(mem[2],stub,sizeof stub);
    for(int groups=1;groups<=255;groups++){
        scopeReads=0;
        int length=groups*16;
        memset(mem[2]+0xfff,0xaa,length+2);
        cpu.HL.W=0x9000;cpu.DE.B.h=(byte)groups;
        call(0x8000,0);
        REQUIRE(scopeReads==length);
        REQUIRE(mem[2][0xfff]==0xaa && mem[2][0x1000+length]==0xaa);
        for(int j=0;j<length;j++)REQUIRE(mem[2][0x1000+j]==(byte)j);
    }
    scopeReads=-1;
    memcpy(mem[2],backup,sizeof backup);
    puts("SDK FontBlock groups 1..255 / strict #FFFD / bytes / bounds OK");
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
#include "stc.inc"
#include "asc.inc"
#include "vtx.inc"
#include "psg.inc"
int main(int argc,char **argv){
    dividerInk=symbol("build/view.sym","ChannelDivider")&15;
    if(argc<2){puts("run.bat path-to-test.pt3");return 2;}
    disk(argv[1]);
    bank(0x20,"build/panels.bin");
    bank(6,"build/driver.bin");
    bank(7,"assets/meandr.bin");
    for(int i=0;i<9;i++){
        char name[40];
        sprintf_s(name,sizeof name,"build/noise%d.bin",i);
        bank(0xb7+i,name);
    }
    bank(0,"build/core.bin");bank(4,"build/view.bin");bank(0x1b,"build/view_lut.bin");bank(0x1d,"build/spectrum.bin");bank(2,"build/start.bin");
    bank(0x14,"drivers/fat32/build/fat32.bin");bank(0x15,"build/fatwork.bin");
    bank(13,"build/vtx.bin");bank(12,"build/fxm.bin");bank(11,"build/psm.bin");bank(10,"build/psc.bin");bank(9,"build/pt1.bin");bank(0x16,"build/stp.bin");bank(0x17,"build/sqt.bin");bank(0x18,"build/asc.bin");bank(0x1f,"build/stc.bin");bank(0x1e,"build/ft1.bin");bank(0x1a,"build/pt.bin");bank(0x19,"build/player.bin");
    byte *port=mem[0x15]+0x3900;
    byte stub[]={14,0xb9,10,0xb9,8,0xb9,8,0xb9,0xaf,0xc9,0xd3,0xfa,0xaf,0xc9,
                 0x32,0x20,0xb9,0xaf,0xc9}; // SD init: record unit at #b920
    memcpy(port,stub,sizeof stub);
    ResetZ80(&cpu);memcpy(mem[0]+0x3d01,page,4);
    if(getenv("PULSE_CATALOG_LIMITS")){catalogLimitsTest();return 0;}
    if(getenv("PULSE_LOCAL_SCOPE")){localScopeTest();return 0;}
    {
        byte *dir=card+833*512,*sub=dir+98*512,*file=dir+99*512;
        unsigned entry=symbol("build/pulse.sym","ThemeLoad");
        unsigned text=symbol("build/pulse.sym","TextPalette");
        unsigned btn=symbol("build/pulse.sym","Tr_Colors");
        unsigned ptr=symbol("build/pulse.sym","Spr_Pal_Data");
        call(entry,0);
        // Without an INI every RGB channel must use DAC bits only.
        const unsigned palettes[]={text,btn,btn+32,ptr};
        for(unsigned i=0;i<4;i++)for(unsigned j=0;j<16;j++){
            const byte *q=mem[0]+palettes[i]+j*2;
            REQUIRE(!((q[0]+256*q[1])&0x9ce7));
        }
        // Black well < shade < panel < highlight in the default theme.
        REQUIRE(!mem[0][text] && !mem[0][text+1]);
        REQUIRE(mem[0][btn+2]==8 && mem[0][btn+3]==0x21);
        REQUIRE(mem[0][btn+10]==0x18 && mem[0][btn+11]==0x63);
        REQUIRE(mem[0][btn+12]==0x18 && mem[0][btn+13]==0x63);
        REQUIRE(mem[0][text+2]==8 && mem[0][text+3]==0x21);
        memcpy(dir+64,"PULSE      ",11);
        memcpy(sub+64,"PULSE   INI",11);sub[90]=101;
        put32(card+33*512+404,0xfffffff);
        strcpy((char*)file,"Theme=Night\r\n[Other]\nT0=5555\n[Night]\r\nT0=1234\nB1=00ab\nLF=0112\nP7=0444\nT1=8000\nT1=112Z\n[Other]\nT0=0000");
        put32(sub+92,(unsigned)strlen((char*)file));
        call(entry,0);
        REQUIRE(!mem[0][text] && !mem[0][text+1]);
        REQUIRE(mem[0][symbol("build/pulse.sym","ThemeCurrent")]==0);
        memmove(file+7,file,strlen((char*)file)+1);
        memcpy(file,"VDAC=1\n",7);
        put32(sub+92,(unsigned)strlen((char*)file));
        call(entry,0);
        REQUIRE(mem[0][text]==0x34 && mem[0][text+1]==0x12 && mem[0][text+2]==8 && mem[0][text+3]==0x21);
        REQUIRE(mem[0][btn+2]==0xab && mem[0][btn+62]==0x12 && mem[0][ptr+14]==0x44);
        memcpy(dir+64,"TRACKS     ",11);
        unsigned current=symbol("build/pulse.sym","ThemeCurrent");
        for(int side=0;side<2;side++){
            byte *wc=mem[0xf7];
            memset(wc,0,16384);
            wc[0x1ffc]=0x41+side;
            memcpy(wc+(side?0x2000:0x1000),"1:\\TRACKS\\\xff",11);
            call(entry,0);REQUIRE(!mem[0][current]); // no PULSE.SPG
            memcpy(sub+96,dir,32);memcpy(sub+96,"PULSE   SPG",11);
            sub[64]='X';
            call(entry,0);REQUIRE(!mem[0][current]); // no PULSE.INI
            sub[64]='P';
            call(entry,0);REQUIRE(mem[0][current]==2);
            wc[side?0x2000:0x1000]='3';
            call(entry,0);REQUIRE(!mem[0][current]); // NeoGS is not SD-ZC
            memset(sub+96,0,32);
        }
        memset(mem[0xf7],0,16384);
        puts("WC both panels / SPG + INI OK");
        bank(0,"build/core.bin");memcpy(mem[0]+0x3d01,page,4);
        memcpy(sub+64,dir,32);
        memset(file,0,512);put32(card+33*512+404,0);
        puts("Theme / FAT32 / defaults / four palettes OK");
    }
    REQUIRE(api(12,0)==3);
    REQUIRE(api(0,0)==0 && api(1,0)==1);
    available=0;chips=0;
    REQUIRE(api(16,0)==0 && api(0,0)==0 && cpu.BC.B.l==0);
    chips=2;ayreg[0][0]=12;ayreg[1][0]=34;
    REQUIRE(api(16,0)==0 && api(0,0)==0 && cpu.BC.B.l==48);
    REQUIRE(ayreg[0][0]==12&&ayreg[1][0]==34&&chip==0);
    // #FF и #FE могут отвечать по-разному. Детект не трогает R13.
    int shapes=r13[0]+r13[1];
    brokenSlot=1;
    REQUIRE(!api(16,0) && !(mem[0][0x3002]&48));
    REQUIRE(!memcmp(mem[0]+0x30fb,"\0\0\xaa\x55\0",5));
    brokenSlot=2;
    REQUIRE(!api(16,0) && (mem[0][0x3002]&48)==16);
    REQUIRE(!memcmp(mem[0]+0x30fb,"\x55\xaa\0\0\xaa",5));
    brokenSlot=0;
    chips=1;REQUIRE(!api(16,0) && (mem[0][0x3002]&48)==16 && mem[0][0x30ff]==0x55);
    puts("AY slots / missing FF, missing FE, alias OK");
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
            waveTest();
            mem[0][0x3000]=0;call(pump,0);REQUIRE(api(40,0)==0);
            mem[0][0x3001]=0;mem[0][0x3060]=0;
            puts("Z80 Pulse_Fonts stop OK");
        }
        rpRun=cardRun;
        cardRun=NULL; // поток watchdog DLL живёт до завершения процесса
    }
    chips=2;fxreply=1;fxpos=0;
    REQUIRE(api(16,0)==0 && api(0,0)==0 && cpu.BC.B.l==112 && fxpos==5);
    fxreply=0;chips=0;available=1;
    REQUIRE(api(16,0)==0 && api(15,0)==0 && RdZ80(cpu.HL.W+1)==1 && RdZ80(cpu.HL.W)==1);
    REQUIRE(!strcmp((char*)&mem[0][0x3280],"1.05a"));
    REQUIRE(api(38,0)==0 && cpu.BC.B.h==1 && cpu.BC.B.l==31);
    REQUIRE(read24(cpu.HL.W)==gsTotal && read24(cpu.DE.W)==gsFree);
    gsBanner="1.05b";
    REQUIRE(api(16,0)==0 && !strcmp((char*)&mem[0][0x3280],"1.05b"));
    gsBanner="1.08 ";
    REQUIRE(api(16,0)==0 && !strcmp((char*)&mem[0][0x3280],"1.08"));
    gsBanner="1.0X ";
    REQUIRE(api(16,0)==0 && !mem[0][0x3280]);
    gsBanner="1.05a";
    REQUIRE(api(16,0)==0 && mem[0][0x3280]);
    gsBanner=NULL;
    REQUIRE(api(16,0)==0 && !mem[0][0x3280] && mem[0][0x3003]==1);
    gsBanner="1.05a";chips=1;
    puts("GS ROM 1.05a / 1.05b / 1.08 / invalid / timeout OK");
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
    bootBusy=65537;resetFlags=0;pagesRequests=0;
    REQUIRE(api(16,0)==0 && !resetFlags && !pagesRequests && api(38,0)==5);
    bootBusy=0;
    stuckData=1;pagesRequests=0;
    REQUIRE(api(16,0)==0 && !pagesRequests && api(38,0)==5);
    stuckData=0;resetFlags=0;
    bootBusy=12000;initDelay=70000;probeDelay=70000;pagesRequests=0;
    REQUIRE(api(16,0)==0 && pagesRequests==1 && !initDelay && !probeDelay && api(38,0)==0);
    dropPages=1;pagesRequests=0;
    REQUIRE(api(16,0)==0 && pagesRequests==1 && api(38,0)==5);
    REQUIRE(api(16,0)==0 && pagesRequests==1 && api(38,0)==5);
    pagesBusy=0;
    REQUIRE(api(16,0)==0 && pagesRequests==2 && api(38,0)==0);
    puts("GS busy on boot / no #23 resend / recovery OK");
    puts("GS total / free LE24 / empty / invalid / timeout / absent OK");
    REQUIRE(api(16,0)==0 && api(0,0)==0 && cpu.BC.B.l==17);
    puts("Probe absent / TS only / classic GS + AY / restore OK");
    chips=2;
    REQUIRE(api(16,0)==0 && api(0,0)==0 && cpu.BC.B.l==49);
    if(getenv("PULSE_MOD_END")){
        REQUIRE(argc==4 || argc==5);
        HMODULE dll=trackerDll(argv[2]);REQUIRE(dll);
        int (*init)(const char*)=(void*)GetProcAddress(dll,"tgs_init");
        gsMix=(void*)GetProcAddress(dll,"tgs_mix");
        tgs_in=(void*)GetProcAddress(dll,"tgs_in");
        tgs_out=(void*)GetProcAddress(dll,"tgs_out");
        char tmp[80];
        sprintf(tmp,"build/test-mod-%lu/",GetCurrentProcessId());
        REQUIRE(CreateDirectoryA(tmp,NULL));
        REQUIRE(gsMix && tgs_in && tgs_out && init && init(tmp));
        RemoveDirectoryA(tmp);
        REQUIRE(!api(16,0));
        REQUIRE(!api(38,0) && cpu.BC.B.h==3);
    }
    if(argc>7){
        memset(card,0,sizeof card);disk(argv[7]);
    }
    REQUIRE(api(6,0)==0);
    REQUIRE(port[32]==0);
    REQUIRE(!api(6,1) && port[32]==1);
    REQUIRE(!api(6,0) && port[32]==0);
    port[17]=0x3e;port[18]=0xe1;port[19]=0xb7;port[20]=0xc9; // LD A,E1 / OR A / RET
    REQUIRE(api(6,0)==2 && mem[0][0x30f9]==1 && mem[0][0x30fa]==0xe1);
    memcpy(port,stub,sizeof stub);
    REQUIRE(!api(6,0));
    puts("FAT32 / SD1 + SD2 selection / SD timeout OK");
    bank(0x15,"build/fatwork.bin");
    for(spiMode=1;spiMode<=2;spiMode++){
        spiUnit=spiMode-1;
        REQUIRE(!api(6,spiUnit) && api(9,0)==3);
        REQUIRE(!api(17,0) && !api(2,0));
    }
    spiMode=2;spiFault=1;
    REQUIRE(api(6,spiUnit)==2 && mem[0][0x30f9]==2);
    spiMode=spiFault=0;
    memcpy(port,stub,sizeof stub);
    REQUIRE(!api(6,0));
    puts("FAT32 / SD-ZC SPI SDSC SDHC CRC16 OK");
    printf("FAT entries %d\n",api(9,0));
    REQUIRE(api(9,0)==3);
    REQUIRE(api(7,2)==0 && api(9,0)==2);
    REQUIRE(api(7,0)==0 && api(9,0)==3);
    puts("FAT32 root / subdirectory / parent OK");
    if(getenv("PULSE_MOD_END")){
        byte *dir=card+833*512,*data=dir+103*512;
        FILE *f=fopen(argv[3],"rb");REQUIRE(f);
        int n=(int)fread(data,1,sizeof mod,f);REQUIRE(feof(f)&&n>1084);fclose(f);
        put32(dir+60,n);
        for(int j=0;j<(n+511)/512;j++)put32(card+33*512+4*(105+j),j==(n-1)/512?0xfffffff:106+j);
        if(!memcmp(data,"Extended Module: ",17)){
            memcpy(dir+40,"XM ",3);
            printf("Trinity XM %.20s bytes=%d\n",data+17,n);
        }else if(!memcmp(data+44,"SCRM",4)){
            memcpy(dir+40,"S3M",3);
            printf("Trinity S3M %.28s bytes=%d\n",data,n);
        }else printf("Trinity MOD %.20s bytes=%d len=%d\n",data,n,data[950]);
        if(argc==5){
            int cluster=105+(n+511)/512;
            data=dir+(cluster-2)*512;
            f=fopen(argv[4],"rb");REQUIRE(f);
            n=(int)fread(data,1,sizeof card-(data-card),f);REQUIRE(feof(f)&&n>1084);fclose(f);
            memcpy(dir,"NEXT    MOD",11);
            dir[26]=(byte)cluster;dir[27]=(byte)(cluster>>8);put32(dir+28,n);
            for(int j=0;j<(n+511)/512;j++)put32(card+33*512+4*(cluster+j),j==(n-1)/512?0xfffffff:cluster+j+1);
            printf("Next MOD %.20s bytes=%d len=%d\n",data,n,data[950]);
        }
        REQUIRE(!api(6,0) && api(9,0)==3);
    }
    if(getenv("PULSE_GS_ONLY") || getenv("PULSE_MOD_END")){
        cpu.HL.W=symbol("build/pulse.sym","GSLogInit");
        call(symbol("build/pulse.sym","Backend_Call"),0);
        REQUIRE(!memcmp(mem[14]+2,"GS console",10));
        mem[0][0x3014]=front^2;
        call(symbol("build/view.sym","UiInit"),0);
        call(symbol("build/view.sym","Tr_Init"),0);
        call(symbol("build/view.sym","Reindex"),0);
        int visible=symbol("build/view.sym","Visible");
        REQUIRE(RdZ80(visible)==3);
        if(getenv("PULSE_MOD_END")){
            int tick=symbol("build/view.sym","Tick"),item=symbol("build/view.sym","CurrentItem");
            int active=symbol("build/view.sym","PlayingItem"),pos=symbol("build/pulse.sym","GSLocalPos");
            int row=symbol("build/pulse.sym","GSPrevious"),sound=0,started=0;
            int last=0,nextSound=0,first=-1,seconds=-1;
            int probe=getenv("PULSE_DRIVER")!=NULL;
            double energy=0; int peak=0,oldMode=0;
            int s3m=!memcmp(card+936*512+44,"SCRM",4);
            int xm=!memcmp(card+936*512,"Extended Module: ",17);
            int meterFrames=0;
            byte *bands=mem[4]+symbol("build/view.sym","BandState")-0x4000+(symbol("build/view.sym","ModMeter")&255);
            WrZ80(item,2);
            call(symbol("build/view.sym","Open"),0);
            for(int i=0;i<30000;i++){
                unsigned pcm[882]={0};
                gsMix(pcm,882,44100);
                for(int j=0;j<882;j++)if(pcm[j]){sound++;break;}
                call(tick,0);frame();
                int state=api(0,0);
                if(i%1000==0 || (started && state!=2 && state!=4))
                    printf("frame=%d state=%d item=%d pos=%d row=%d audio=%d\n",i,state,RdZ80(active),mem[0x19][pos-0x4000],mem[0x19][row-0x4000],sound);
                if(state==2 && RdZ80(active)==2){
                    REQUIRE(mem[0][0x3001]==(xm?3:s3m?4:2));
                    if(xm || s3m){
                        int lit=0;
                        for(int j=0;j<24;j++){REQUIRE(bands[j]<=32);lit|=bands[j];}
                        if(lit)meterFrames++;
                    }
                    if(first<0)first=i;
                    if(probe && i==first+12)driverUI(xm||s3m);
                    if(probe && i==first+18)click(73,1);
                    if(probe && i==first+180){
                        REQUIRE(!memcmp(mem[front]+8*256+4,"Paula",5));
                        REQUIRE(mem[front][3*256+52+4]>='2');
                    }
                    if(probe && i>=first+20 && i<first+420){
                        int offset=i-first-20, pass=offset/100;
                        if(offset%100==0){
                            if(!pass){
                                oldMode=setting("MODE");
                                REQUIRE(driver(2,NULL,4)!=0);
                                REQUIRE(driver(0,"????",0)!=0 && !cpu.HL.W);
                                REQUIRE(!driver(3,NULL,0));
                                REQUIRE(read24(cpu.HL.W+12)==48000);
                                REQUIRE(!driver(1,"BASS",-2) && setting("BASS")==-2);
                                REQUIRE(!driver(1,"BASS",0));
                            }
                            if(!xm && !s3m){
                                REQUIRE(!driver(2,NULL,pass) && setting("MODE")==pass);
                            }else{
                                int lp[]={0,9000,15000,0},hp[]={0,80,150,0};
                                REQUIRE(!driver(1,"PCLP",lp[pass]) && setting("PCLP")==lp[pass]);
                                REQUIRE(!driver(1,"PCHP",hp[pass]) && setting("PCHP")==hp[pass]);
                                REQUIRE(setting("MODE")==oldMode);
                            }
                            energy=0;peak=0;
                        }else{
                            for(int k=0;k<882;k++)for(int sh=0;sh<=16;sh+=16){
                                int v=abs((short)(pcm[k]>>sh));
                                energy+=(double)v*v;if(peak<v)peak=v;
                            }
                        }
                        if(offset%100==99){
                            printf("Driver %d PCM peak=%d power=%.0f\n",pass,peak,energy/(882*2*99));
                            REQUIRE(peak && energy>0);
                            if(pass==3){
                                REQUIRE(!driver(4,NULL,0));
                                REQUIRE(!driver(3,NULL,0) && api(0,0)==2);
                                puts("Driver audio OK");
                            }
                        }
                    }
                    if(i==first+5){
                        byte *timer=mem[front]+symbol("build/view.sym","TimeAt")-0xc000;
                        printf("Tracker timer %.11s\n",timer);
                        REQUIRE(timer[5]=='/' && timer[8]==':' && timer[6]!='-');
                        if(s3m || xm){
                            cpu.DE.W=1;cpu.BC.W=0;
                            REQUIRE(!api(19,0x41) && cpu.BC.B.h==9);
                            unsigned duration=read24(cpu.HL.W+6);
                            cpu.DE.W=0;cpu.BC.W=0;
                            REQUIRE(!api(19,0x41) && cpu.BC.B.h==33);
                            REQUIRE(duration && duration==read24(cpu.HL.W+6));
                            for(int j=0;j<24;j++)REQUIRE(RdZ80(cpu.HL.W+9+j)<=24);
                            for(int y=7;y<=12;y++)
                                REQUIRE(!memcmp(mem[0x20]+y*256+128,mem[0x20]+y*256+64,64));
                            byte *file=card+936*512;
                            int orders=xm?file[64]+256*file[65]:file[32]+256*file[33];
                            if(s3m)while(orders && file[96+orders-1]>=254)orders--;
                            byte *len=mem[0x1b]+symbol("build/view.sym","GSOrders")-0x8000;
                            REQUIRE(len[0]+256*len[1]==orders);
                            printf("Tracker orders=%d\n",orders);
                            int n=mem[0x1b][symbol("build/view.sym","GSChannels")-0x8000];
                            if(n>=7)checkTrackerPage(n,0);
                            if(n>20){
                                click(8,13);checkTrackerPage(n,20);
                                click(8,13);checkTrackerPage(n,0);
                            }
                        }
                        seconds=60*(10*(timer[6]-'0')+timer[7]-'0')+10*(timer[9]-'0')+timer[10]-'0';
                    }
                    started=1;
                    last=mem[0x19][pos-0x4000];
                }
                if(started && state==2 && RdZ80(active)==1){
                    if(probe){
                        REQUIRE(i-first>=420);
                        REQUIRE(!memcmp(mem[front]+8*256+4,"Paula",5));
                        click(73,1);
                        REQUIRE(!RdZ80(symbol("build/view.sym","DriverActive")));
                        REQUIRE(memcmp(mem[front]+8*256+4,"Paula",5));
                    }
                    printf("%s -> %s at frame %d, audio frames=%d\n",xm?"XM":s3m?"S3M":"MOD",argc==5?"MOD":"PT3",i,sound);
                    REQUIRE(sound>50 && RdZ80(item)==1);
                    if(s3m || xm){
                        printf("Meter active frames=%d, played=%d\n",meterFrames,i-first);
                        REQUIRE(seconds>0 && abs(i-first-seconds*50)<100);
                        if(getenv("PULSE_REQUIRE_METER"))REQUIRE(meterFrames>0);
                    }
                    else REQUIRE(last+1==card[936*512+950]);
                    REQUIRE(mem[0][0x3001]==(argc==5?2:1));
                    if(argc==5){
                        for(int k=0;k<150;k++){
                            memset(pcm,0,sizeof pcm);
                            gsMix(pcm,882,44100);
                            for(int j=0;j<882;j++)if(pcm[j]){nextSound++;break;}
                            call(tick,0);frame();
                            REQUIRE(api(0,0)==2 && RdZ80(active)==1);
                        }
                        printf("Next MOD row=%d audio frames=%d\n",mem[0x19][row-0x4000],nextSound);
                        REQUIRE(nextSound>0 && mem[0x19][row-0x4000]<64 && mem[0x19][row-0x4000]>0);
                    }
                    return 0;
                }
                REQUIRE(started || i<500);
            }
            REQUIRE(0);
        }
        for(int n=1;n<=3;n++){
            call(symbol("build/view.sym","FilterMenu"),0);
            REQUIRE(RdZ80(visible)==(n==3?3:2) && mem[0][0x3016]==n%3);
        }
        puts("ALL / PSG / DIGI / ALL OK");
        int pending=symbol("build/view.sym","Pending");
        for(int i=0;i<9;i++)WrZ80(pending+i,"DEMO.MOD"[i]);
        call(symbol("build/view.sym","ShowLoading"),0);
        REQUIRE(!memcmp(mem[front]+0x110e,"Loading: DEMO.MOD",17));
        REQUIRE(!memcmp(mem[front]+0x120e,"Size:    ...",12));
        int loadingPaper=mem[front][0x138d]&0xf0;
        REQUIRE(loadingPaper!=0);
        for(int i=0;i<36;i++) REQUIRE(mem[front][0x130e+i]==28 && mem[front][0x138e+i]==(loadingPaper|2));
        for(int y=0;y<40;y++) for(int x=0;x<160;x++){
            byte *map=mem[0x20]+0x108c+(y/8)*256+(x/8)*2;
            int tile=map[0]+256*(map[1]&1);
            int pair=mem[0x20][tile/64*2048+tile%64*4+(y%8)*256+x%8/2];
            int ink=tile ? (pair>>(x%2?0:4))&15 : 0;
            REQUIRE(ink==(x<4||x>155?0:y==0?2:y==39?9:x==4?2:x==155?9:0));
        }
        if(getenv("PULSE_TRINITY_WRAP")){
            int caps=symbol("build/pulse.sym","Caps");
            WrZ80(symbol("build/pulse.sym","GS_Kind"),3);
            WrZ80(caps,RdZ80(caps)|2|8);
        }
        modStep=0;
        REQUIRE(!api(17,1) && RdZ80(cpu.HL.W+1)==64);
        int ptr=symbol("build/view.sym","LoadPtr");
        WrZ80(ptr,cpu.HL.B.l);WrZ80(ptr+1,cpu.HL.B.h);
        REQUIRE(api(0,0)==4);
        call(symbol("build/view.sym","Render"),0);
        frame();
        REQUIRE(!memcmp(mem[front]+0x120e,"Size:    18 KB",14));
        for(int i=0;i<36;i++) REQUIRE(mem[front][0x130e+i]==28 && mem[front][0x138e+i]==(loadingPaper|(i<31?11:2)));
        puts("Loading 38x5 frame / filename, size, SD 0/36 -> 31/36 OK");
        gsLoadTicks=0;
        REQUIRE(!api(18,0) && seen==modlen && api(0,0)==1);
        REQUIRE(gsLoadTicks==2);
        REQUIRE(lastBytePolls>=12 && !lastByteBusy);
        playWrites=0;playDelay=70000;
        REQUIRE(!api(1,0) && playing);
        REQUIRE(!playDelay && playWrites==1 && modStep==sizeof modCommands);
        modStep=-1;
        call(symbol("build/view.sym","SelectScope"),0);
        call(symbol("build/view.sym","Render"),0);
        frame();
        for(int y=16;y<20;y++) for(int i=154;i<166;i++) REQUIRE(!mem[0x20][y*256+i]);
        REQUIRE(!modCheck(0x67) && RdZ80(cpu.HL.W+1)==6);
        REQUIRE(!modCheck(0x68) && RdZ80(cpu.HL.W+1)==125);
        REQUIRE(!api(14,0) && cpu.BC.W==60 && cpu.DE.W==0x067d);
        REQUIRE(!modCheck(0x63) && !modCheck(0x64));
        cpu.DE.W=0;
        REQUIRE(!api(19,4) && RdZ80(cpu.HL.W+6)==48 && RdZ80(cpu.HL.W+7)==64);
        classicFault=1;cpu.DE.W=0;
        REQUIRE(modCheck(0x64)==6 && playing);
        byte *logline=mem[14]+35*256;
        REQUIRE(!memcmp(logline+9,"64",2) && !memcmp(logline+15,"WN",2));
        REQUIRE(!memcmp(logline+28,"03",2) && !memcmp(logline+33,"C0 10 A0 --",11));
        REQUIRE(RdZ80(symbol("build/view.sym","GSTimeoutCmd"))==0x64);
        ready=1;capBytes=1; /* fourth volume byte arrives late */
        classicFault=0;cpu.DE.W=0;
        REQUIRE(!modCheck(0x63) && playing);
        classicFault=2; /* fourth note never arrives, both interface flags clear */
        REQUIRE(modCheck(0x63)==6);
        REQUIRE(!memcmp(logline-256+9,"64",2) && !memcmp(logline+9,"63",2));
        REQUIRE(!modCheck(0x64) && RdZ80(cpu.HL.W+1)==64);
        REQUIRE(!api(14,0) && cpu.BC.W==60 && playing);
        classicFault=0;
        puts("GS truncated #63 / independent #64 and #61 OK");
        blockedGS=0x61;
        REQUIRE(api(14,0)==6 && playing);
        REQUIRE(!memcmp(logline+9,"61",2) && !memcmp(logline+15,"WC",2));
        REQUIRE(!memcmp(logline+22,"7F",2) && !memcmp(logline+33,"-- -- -- --",11));
        puts("GS console WN / WC / raw bytes / DMA scroll OK");
        cpu.DE.W=0;
        REQUIRE(api(19,0x63)==6 && playing && pagesBusy);
        pagesBusy=0;
        classicFault=3;
        REQUIRE(modCheck(0x67)==3 && !memcmp(logline+15,"DV",2));
        REQUIRE(!memcmp(logline+9,"67",2) && !memcmp(logline+33,"00 -- -- --",11));
        classicFault=0;
        blockedGS=0x67;
        REQUIRE(!api(14,0) && cpu.BC.W==60 && cpu.DE.W==0x067d);
        REQUIRE(modCheck(0x67)==6 && playing);
        pagesBusy=0;
        cpu.DE.W=0;
        REQUIRE(!api(19,4) && RdZ80(cpu.HL.W+7)==64 && blockedCount==2);
        blockedGS=0x68;
        REQUIRE(!api(14,0) && cpu.BC.W==60 && cpu.DE.W==0x067d && playing);
        REQUIRE(modCheck(0x68)==6 && playing);
        pagesBusy=0;blockedGS=0;
        unsigned speedReads=gsCalls[0x67],tempoReads=gsCalls[0x68];
        REQUIRE(!api(14,0) && blockedCount==3 && cpu.DE.W==0x067d);
        REQUIRE(gsCalls[0x67]==speedReads && gsCalls[0x68]==tempoReads);
        REQUIRE(!modCheck(0x67) && !modCheck(0x68));
        REQUIRE(!api(5,1) && !api(1,0) && playing);
        REQUIRE(!api(14,0) && cpu.DE.W==0);
        puts("GS first byte / optional speed and tempo / channel timeout OK");
        int render=symbol("build/view.sym","Render"),notice=symbol("build/view.sym","NoticeVisible");
        int retry=symbol("build/view.sym","GSRetry"),ticks=symbol("build/view.sym","SV_FRAMES");
        blockedGS=0x61;
        int beforeTimeout=blockedCount;
        call(symbol("build/view.sym","TrackRedraw"),0);
        call(render,0);frame();
        REQUIRE(blockedCount==beforeTimeout+1);
        REQUIRE(playing && RdZ80(notice)==2);
        REQUIRE(!memcmp(mem[front]+0x1204,"GS timeout #61",14));
        mem[0][ticks]+=50;
        call(render,0);frame();
        REQUIRE(playing && !RdZ80(notice) && RdZ80(retry));
        int hits=blockedCount;
        call(render,0);frame();
        REQUIRE(blockedCount==hits);
        blockedGS=0;pagesBusy=0;mem[0][ticks]+=50;
        mem[0][ticks+1]++; /* longer than the 200-frame watchdog */
        call(render,0);frame();
        REQUIRE(playing && !RdZ80(retry) && !RdZ80(notice));
        cpu.DE.W=0;REQUIRE(!api(35,0) && !cpu.BC.B.h);
        puts("GS position timeout / dismissal / retry / recovery OK");
        gsRow=63;REQUIRE(!api(14,0) && playing);
        unsigned rows=gsCalls[0x61];
        classicFault=1;cpu.DE.W=0;
        REQUIRE(modCheck(0x64)==6 && playing);
        REQUIRE(gsCalls[0x61]==rows);
        classicFault=0;ready=1;capBytes=1;
        gsRow=0;
        REQUIRE(!api(14,0) && !playing && api(0,0)==1);
        cpu.DE.W=0;REQUIRE(!api(35,0) && cpu.BC.B.h==1 && cpu.DE.W==1);
        REQUIRE(!api(35,0) && !cpu.BC.B.h);
        REQUIRE(!api(1,0) && playing);
        REQUIRE(!api(14,0) && playing);
        REQUIRE(!api(2,0) && !playing);
        cpu.DE.W=0;REQUIRE(!api(35,0) && !cpu.BC.B.h);
        puts("MOD row wrap / TRACK_END / replay / manual stop OK");
        mem[0x19][symbol("build/pulse.sym","GSLength")&0x3fff]=3;
        REQUIRE(!api(1,0) && playing);
        gsOrder=0;
        for(int pos=0;pos<3;pos++){
            gsRow=0;REQUIRE(!api(14,0) && playing && cpu.BC.B.h==pos);
            gsRow=60;REQUIRE(!api(14,0) && playing);
            gsRow=45;REQUIRE(!api(14,0) && playing && cpu.BC.B.h==pos);
            gsRow=0;REQUIRE(!api(14,0) && playing==(pos<2));
        }
        cpu.DE.W=0;REQUIRE(!api(35,0) && cpu.BC.B.h==1);
        puts("MOD WC repeated zero / partial rollback / final wrap OK");
        REQUIRE(!api(1,0) && !api(14,0) && playing);
        REQUIRE(!api(3,0));
        mem[0][ticks]=240;mem[0][ticks+1]=255;
        REQUIRE(!api(4,0) && playing);
        mem[0][ticks]=183;mem[0][ticks+1]=0;
        REQUIRE(!api(14,0) && playing);
        gsRow=1;REQUIRE(!api(14,0) && playing);
        mem[0][ticks]=126;mem[0][ticks+1]=1;
        REQUIRE(!api(14,0) && playing);
        mem[0][ticks]++;
        REQUIRE(!api(14,0) && !playing);
        cpu.DE.W=0;REQUIRE(!api(35,0) && cpu.BC.B.h==1);
        puts("MOD delayed #31 ACK / pause / frame rollover / stalled row 200 frames OK");
        int tick=symbol("build/view.sym","Tick"),item=symbol("build/view.sym","CurrentItem");
        WrZ80(item,2); // Visible order after filtering: folder, PT3, MOD.
        gsOrder=0;gsRow=63;
        call(symbol("build/view.sym","StartTitle"),0);
        int fault=getenv("PULSE_TICK_FAULT")?atoi(getenv("PULSE_TICK_FAULT")):0;
        for(int pos=0;pos<3;pos++){
            gsRow=62;call(tick,0);frame();
            if(pos==2 && fault)blockedGS=fault;
            unsigned levels=gsCalls[0x64],notes=gsCalls[0x63],polls=gsCalls[0x61];
            gsRow=63;call(tick,0);frame();
            int failed=pos==2?fault:0;
            REQUIRE(gsCalls[0x61]==polls+1 && gsCalls[0x63]==notes+(failed!=0x61)
                    && gsCalls[0x64]==levels+(failed!=0x61 && failed!=0x63));
            if(pos==2 && fault){
                REQUIRE(blockedCount==hits+1);
                blockedGS=0;pagesBusy=0;
                if(fault==0x63 || fault==0x64)capBytes=4;
            }
            REQUIRE(playing);
            gsRow=0;call(tick,0);frame();
        }
        REQUIRE(!playing && api(0,0)==1);
        call(tick,0);frame();
        REQUIRE(RdZ80(item)==1);
        for(int i=0;i<64 && api(0,0)==4;i++){call(tick,0);frame();}
        REQUIRE(api(0,0)==2);
        REQUIRE(RdZ80(symbol("build/view.sym","PlayingItem"))==1);
        puts("MOD WC #61 / Tick advances past folder to next file OK");
        return 0;
    }
    // A fragmented directory crossing the 4K descriptor boundary and many NXTBU refills.
    {
        static byte backup[sizeof card];
        memcpy(backup,card,sizeof card);
        byte *fat=card+33*512;
        for(int s=0;s<1025;s++){
            int cluster=s?6000+s:2;
            put32(fat+4*cluster,s==1024?0xfffffff:6001+s);
            byte *dir=card+(831+cluster)*512;
            memset(dir,0,512);
            for(int i=0;i<16 && s*16+i<16384;i++){
                byte *entry=dir+32*i;
                sprintf((char*)entry,"T%07dPT3",s*16+i);
                entry[11]=32;entry[26]=3;
                memcpy(entry+28,backup+833*512+28,4);
            }
        }
        REQUIRE(!api(6,0));
        REQUIRE(api(9,0)==255 && cpu.HL.W==16384);
        for(int i=0;i<16384;i++){
            char expected[32];sprintf(expected,"t%07d.pt3",i);
            cpu.HL.W=i;api(43,0);
            if(strcmp((char*)mem[0]+cpu.HL.W+1,expected))printf("mismatch %s vs %.20s\n",expected,mem[0]+cpu.HL.W+1);
            REQUIRE(!(cpu.AF.B.l&1) && !strcmp((char*)mem[0]+cpu.HL.W+1,expected));
        }
        cpu.HL.W=16384;api(43,0);REQUIRE(cpu.AF.B.l&1);
        int beforeFilter=reads;
        api(48,1);REQUIRE(cpu.HL.W==16384);
        cpu.HL.W=16383;api(49,0);REQUIRE(cpu.HL.W==16383 && !(cpu.AF.B.l&1));
        api(48,2);REQUIRE(!cpu.HL.W && beforeFilter==reads);
        api(48,0);REQUIRE(cpu.HL.W==16384);
        call(symbol("build/view.sym","Reindex"),0);
        cpu.HL.W=16383;call(symbol("build/view.sym","SelectItem"),0);
        call(symbol("build/view.sym","DrawRange"),0);
        REQUIRE(!memcmp(mem[3]+(symbol("build/view.sym","RangeAt")&16383),"16384/16384",11));
        call(symbol("build/view.sym","Next"),0);
        // Open draws the loading window before this test has booted the UI.
        mem[0][symbol("build/view.sym","BackPage")]=front^2;
        REQUIRE(!call(symbol("build/view.sym","Open"),0));
        REQUIRE(syncCopies==2); // initial window and synchronous completion
        REQUIRE(!memcmp(mem[front]+0x120e,"Size:    ",9) && mem[front][0x1217]!='.');
        for(int i=0;i<36;i++) REQUIRE((mem[front][0x138e+i]&15)==11);
        REQUIRE(api(0,0)==2);
        REQUIRE(!api(2,0));
        memcpy(card,backup,sizeof card);
        REQUIRE(!api(6,0) && api(9,0)==3);
        puts("FAT32 / 16384 entries / open last OK");
    }
    if(getenv("PULSE_CORPUS")){
        FILE *list=fopen("build/modules.lst","rb"),*out=fopen("build/results.tsv","wb");
        REQUIRE(list && out);
        wchar_t path[1024];
        byte *dir=card+833*512,*fat=card+33*512;
        for(int j=0;j<96;j++)put32(fat+4*(3+j),j==95?0xfffffff:4+j);
        int nfiles=0,ok=0;
        for(;;){
            unsigned short size;
            if(!fread(&size,2,1,list))break;
            REQUIRE(size<1024 && fread(path,2,size,list)==size);path[size]=0;
            FILE *f=_wfopen(path,L"rb");REQUIRE(f);
            int n=(int)fread(dir+512,1,49153,f);fclose(f);
            wchar_t *name=wcsrchr(path,L'\\');
            name=name?name+1:path;
            int len=(int)wcslen(name),parts=(len+12)/13;
            REQUIRE(parts<16);
            memset(dir,0,512);
            byte *sfn=dir+parts*32;
            memcpy(sfn,"PULSE~01PT3",11);sfn[10]=(byte)path[size-1];
            sfn[11]=32;sfn[26]=3;put32(sfn+28,n);
            byte sum=0;
            for(int k=0;k<11;k++)sum=(byte)(((sum&1)<<7)+(sum>>1)+sfn[k]);
            const int offsets[]={1,3,5,7,9,14,16,18,20,22,24,28,30};
            for(int m=0;m<parts;m++){
                byte *record=sfn-32*(m+1);
                record[0]=(m+1)|(m+1==parts?64:0);record[11]=15;record[13]=sum;
                for(int k=0;k<13;k++){
                    int idx=m*13+k;
                    unsigned ch=idx<=len?name[idx]:65535;
                    record[offsets[k]]=ch&255;record[offsets[k]+1]=ch>>8;
                }
            }
            int result=api(6,0);
            if(!result)result=api(9,0)?api(17,0):100;
            if(!result){
                if(mem[0][0x3000]!=1)result=101;
                for(int i=0;i<n;i++){
                    int at=i+4096;
                    if(mem[0x21+at/16384][at%16384]!=dir[512+i]){result=101;break;}
                }
            }
            fprintf(out,"%d\t%d\t%d\t%d\n",nfiles,n,result,result==3?mem[0][0x3000+237]:0);
            if(!result)ok++;
            if(!(++nfiles%500))fflush(out);
        }
        printf("Corpus %d of %d loaded\n",ok,nfiles);
        fclose(list);fclose(out);return 0;
    }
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
    REQUIRE(api(6,0)==0 && api(0,0)==2);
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
                inFrame=1;interrupts();inFrame=0;
                int writes=ay;
                inFrame=1;interrupts();inFrame=0;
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
    {
        byte caps=mem[0][0x3002],mask=mem[0][0x3011];
        memset(card,0,sizeof card);disk(argv[1]);
        byte *dir=card+833*512,*song=dir+512;
        memcpy(dir+8,"SND",3);
        for(int i=3;i<131;i++)put32(card+33*512+4*i,i+1);
        put32(card+33*512+4*131,0xfffffff);
        put32(dir+28,65549);
        memset(song,0,65549);
        REQUIRE(!api(6,0)&&api(13,0)==19);
        mem[0][0x3002]=caps&~64;
        REQUIRE(api(5,0)==5);
        mem[0][0x3002]=caps|64;mem[0][0x3011]=1;
        sndActive=1;
        REQUIRE(api(5,0)==3&&!sndSlots);
        song[0]=0x60;memcpy(song+12,"SNDH",4);song[65548]=7;
        byte *phase=&mem[0x19][symbol("build/pulse.sym","ScopePhase")-0x4000];
        *phase=2;
        sndFault=1;REQUIRE(api(5,0)==8&&!sndSlots);
        REQUIRE(!*phase);
        sndFault=0;REQUIRE(!api(5,0)&&sndSlots==2&&sndOffset==65549);
        sndFault=2;REQUIRE(api(1,0)==3&&!sndState);
        sndFault=0;REQUIRE(!api(1,0)&&sndState==1);
        REQUIRE(!api(19,129)&&cpu.BC.B.h==15);
        for(int i=0;i<15;i++)REQUIRE(RdZ80(cpu.HL.W+i)=="Artist - Track"[i]);
        cpu.DE.W=4;REQUIRE(api(19,130)==3&&sndSong==1&&sndState==1);
        call(symbol("build/view.sym","Key"),0x5b);REQUIRE(sndSong==2);
        call(symbol("build/view.sym","Key"),0x54);REQUIRE(sndSong==1);
        cpu.DE.W=2;REQUIRE(!api(19,130)&&sndSong==2&&sndState==1);
        sndFault=4;cpu.DE.W=1;REQUIRE(!api(19,130)&&sndSong==1&&sndState==1);
        REQUIRE(!api(19,129)&&cpu.BC.B.h==1);sndFault=0;
        REQUIRE(!api(19,128)&&cpu.BC.B.h==55&&RdZ80(cpu.HL.W)==50&&RdZ80(cpu.HL.W+9)==3&&RdZ80(cpu.HL.W+33)==25);
        sndFault=3;REQUIRE(api(19,128)==6&&!cpu.BC.B.h);sndFault=0;
        call(symbol("build/view.sym","Tr_Init"),0);
        int sndMode=symbol("build/view.sym","DeckMode")-0x4000,oldMode=mem[4][sndMode];
        mem[4][sndMode]=0;
        static byte sndSaved[16384];
        memcpy(sndSaved,mem[3],sizeof sndSaved);
        static byte originalLut[16384]; memcpy(originalLut,mem[2],16384); memcpy(mem[2],mem[0x1b],16384);
        call(symbol("build/view.sym","DrawDeck"),0);
        call(symbol("build/view.sym","DrawTimeline"),0);
        REQUIRE(RdZ80(symbol("build/view.sym","DeckChannels"))==3);
        REQUIRE((RdZ80(symbol("build/view.sym","MeterCache"))&31)==9);
        REQUIRE(RdZ80(symbol("build/view.sym","BandTick"))==50);
        int litSnd=0;
        for(int x=0;x<64;x++)litSnd+=RdZ80(symbol("build/view.sym","BandState")+x);
        REQUIRE(litSnd>0);
        int bandBase=symbol("build/view.sym","BandStart")-0xc000;
        byte bands[4][60];
        for(int y=0;y<4;y++)memcpy(bands[y],mem[3]+bandBase+y*256,60);
        mem[0][symbol("build/view.sym","SV_FRAMES")]++;
        call(symbol("build/view.sym","TimelineDue"),0);
        REQUIRE(!(cpu.AF.B.l&0x40));
        sndTestFrame=51;sndTestVolume=0;
        call(symbol("build/view.sym","DrawTimeline"),0);
        REQUIRE(RdZ80(symbol("build/view.sym","BandTick"))==51);
        int faded=0;
        for(int x=0;x<64;x++)faded+=RdZ80(symbol("build/view.sym","BandState")+x);
        REQUIRE(faded<litSnd);
        // The held peak covers the first pixel of decay.
        mem[0][symbol("build/view.sym","SV_FRAMES")]++;
        call(symbol("build/view.sym","TimelineDue"),0);
        REQUIRE(!(cpu.AF.B.l&0x40));
        sndTestFrame=52;
        call(symbol("build/view.sym","DrawTimeline"),0);
        int changedBands=0;
        for(int y=0;y<4;y++)changedBands|=memcmp(bands[y],mem[3]+bandBase+y*256,60);
        REQUIRE(changedBands);
        sndTestFrame=53;sndTestVolume=9;
        call(symbol("build/view.sym","DrawTimeline"),0);
        printf("SNDH timeline %d T\n",cycles);
        memcpy(mem[2],originalLut,16384);
        REQUIRE(!memcmp(mem[3]+symbol("build/view.sym","TimeAt")-0xc000,"00:01/00:04",11));
        REQUIRE(!memcmp(mem[3]+symbol("build/view.sym","OrderValueAt")-0xc000,"01/03",5));
        REQUIRE(!memcmp(mem[3]+symbol("build/view.sym","PatternValueAt")-0xc000,"50%",3));
        REQUIRE(!memcmp(mem[3]+symbol("build/view.sym","SpeedLabelAt")-0xc000,"Peak",4));
        REQUIRE(!memcmp(mem[3]+symbol("build/view.sym","SpeedValueAt")-0xc000,"00%",3));
        int sndBack=symbol("build/view.sym","BackPage"),sndOld=mem[0][sndBack];

        testingGsScreen=1;
        mem[0][sndBack]=page[3]=mem[0][0x3d04]=front^2;
        memcpy(mem[2],mem[0x1b],16384);
        mem[4][sndMode]=1;
        unsigned sndNote=symbol("build/view.sym","FirstNoteAt")&16383;
        mem[front^2][sndNote]='X';
        sndTestFrame++;sndTestVolume=6;
        call(symbol("build/view.sym","DrawTimeline"),0);
        REQUIRE(RdZ80(symbol("build/view.sym","BandTick"))==sndTestFrame);
        REQUIRE(mem[front^2][sndNote]=='X');
        sndTestFrame=50;sndTestVolume=9;
        mem[4][sndMode]=oldMode;
        memcpy(mem[2],originalLut,16384);
        mem[0][sndBack]=sndOld;
        page[3]=mem[0][0x3d04]=3;
        testingGsScreen=0;
        memcpy(mem[3],sndSaved,sizeof sndSaved);
        REQUIRE(!api(3,0)&&sndState==2);
        REQUIRE(!api(4,0)&&sndState==1);
        REQUIRE(!api(2,0)&&!sndState);
        REQUIRE(!api(1,0)&&sndState==1);
        *phase=255;
        memset(card,0,sizeof card);disk(argv[1]);
        REQUIRE(!api(6,0)&&!api(5,0)&&!sndSlots&&!sndState);
        REQUIRE(!*phase);
        sndActive=0;mem[0][0x3002]=caps;mem[0][0x3011]=mask;
        *phase=255;
        REQUIRE(!api(1,0)&&!*phase);
        REQUIRE(!api(6,0));
        puts("SNDH upload / controls / rejection / cleanup OK");
    }
    if(getenv("PULSE_AS0_LIST"))checkSingleAY(getenv("PULSE_AS0_LIST"),argv[1],"AS0",getenv("PULSE_ASC_REF"),1458,0xc006,0);
    if(getenv("PULSE_PSG_LIST"))checkPSG(getenv("PULSE_PSG_LIST"),argv[1]);
    if(getenv("PULSE_VTX_LIST"))checkVTX(getenv("PULSE_VTX_LIST"),argv[1],0);
    if(getenv("PULSE_YM_LIST"))checkVTX(getenv("PULSE_YM_LIST"),argv[1],1);
    if(getenv("PULSE_FXM_LIST"))checkSingleAY(getenv("PULSE_FXM_LIST"),argv[1],"FXM",getenv("PULSE_FXM_REF"),1297,0xc006,getenv("PULSE_FXM_LIMIT")?atoi(getenv("PULSE_FXM_LIMIT")):0);
    if(getenv("PULSE_PSM_LIST"))checkSingleAY(getenv("PULSE_PSM_LIST"),argv[1],"PSM",getenv("PULSE_PSM_REF"),1172,0xc006,getenv("PULSE_PSM_LIMIT")?atoi(getenv("PULSE_PSM_LIMIT")):0);
    if(getenv("PULSE_PSC_LIST"))checkSingleAY(getenv("PULSE_PSC_LIST"),argv[1],"PSC",getenv("PULSE_PSC_REF"),2987,0xc006,getenv("PULSE_PSC_LIMIT")?atoi(getenv("PULSE_PSC_LIMIT")):0);
    if(getenv("PULSE_PT1_LIST"))checkSingleAY(getenv("PULSE_PT1_LIST"),argv[1],"PT1",getenv("PULSE_PT1_REF"),1734,0xc006,getenv("PULSE_PT1_LIMIT")?atoi(getenv("PULSE_PT1_LIMIT")):0);
    if(getenv("PULSE_ASC_LIST"))checkSingleAY(getenv("PULSE_ASC_LIST"),argv[1],"ASC",getenv("PULSE_ASC_REF"),1458,0xc006,getenv("PULSE_ASC_LIMIT")?atoi(getenv("PULSE_ASC_LIMIT")):0);
    if(getenv("PULSE_STP_LIST"))checkSingleAY(getenv("PULSE_STP_LIST"),argv[1],"STP",getenv("PULSE_STP_REF"),1896,0xc006,getenv("PULSE_STP_LIMIT")?atoi(getenv("PULSE_STP_LIMIT")):0);
    if(getenv("PULSE_SQT_LIST"))checkSingleAY(getenv("PULSE_SQT_LIST"),argv[1],"SQT",getenv("PULSE_SQT_REF"),1348,0xc064,getenv("PULSE_SQT_LIMIT")?atoi(getenv("PULSE_SQT_LIMIT")):0);
    if(getenv("PULSE_STC_LIST"))checkSoundTracker(getenv("PULSE_STC_LIST"),argv[1]);
    if(getenv("PULSE_FTC_LIST")){
        // Run the unmodified FT2 comparator in private banks. Compare every
        // register write, including its order, repeated shapes and retriggers.
        FILE *list=fopen(getenv("PULSE_FTC_LIST"),"r");REQUIRE(list);
        char path[1024];int songs=0,total=0,maxFrame=0;
        while(fgets(path,sizeof path,list)){
            path[strcspn(path,"\r\n")]=0;
            memset(card,0,sizeof card);disk(path);
            memcpy(card+833*512+8,"FTC",3);
            REQUIRE(api(6,0)==0 && api(5,0)==0 && api(1,0)==0);
            REQUIRE(api(34,0)==0 && RdZ80(cpu.HL.W)==3);
            unsigned predicted=read24(cpu.HL.W+6);
            bank(0xd0,"build/ft1ref.bin");
            memcpy(mem[0xd0]+4096,card+834*512,12288);
            memcpy(mem[0xd1],card+858*512,16384);
            memcpy(mem[0xd2],card+890*512,16384);
            byte saved[4];memcpy(saved,page,4);
            page[1]=0xd0;page[2]=0xd1;page[3]=0xd2;memcpy(mem[0]+0x3d01,page,4);
            ftReference(0x4000);
            int loop=RdZ80(0x4006)+256*RdZ80(0x4007);
            memcpy(page,saved,4);memcpy(mem[0]+0x3d01,page,4);
            frame(); // initial silent frame
            int steps=0;
            byte opening[32][64],counts[32];

            for(;;){
                REQUIRE(++steps<100000);
                page[1]=0xd0;page[2]=0xd1;page[3]=0xd2;memcpy(mem[0]+0x3d01,page,4);
                compareFT=1;ftCount=0;
                ftReference(0x4003);
                int end=RdZ80(loop),n=ftCount;
                byte ref[64];memcpy(ref,ftWrites,n);
                memcpy(page,saved,4);memcpy(mem[0]+0x3d01,page,4);
                ftCount=0;frame();compareFT=0;
                if(end){REQUIRE(mem[0][0x3000]==1);break;}
                if(n!=ftCount || memcmp(ref,ftWrites,n)){
                    printf("FTC divergence %s tick %d %d/%d\n",path,steps,n,ftCount);
                    REQUIRE(0);
                }
                REQUIRE(mem[0][0x3000]==2);
                if(audioT>maxFrame)maxFrame=audioT;
                if(steps<=32){
                    counts[steps-1]=(byte)n;
                    memcpy(opening[steps-1],ref,n);
                    cpu.DE.W=0;
                    REQUIRE(api(33,0)==0 && RdZ80(cpu.HL.W+2)==3 && cpu.DE.W);
                    unsigned row=cpu.HL.W;
                    REQUIRE(RdZ80(row+8)==mem[0][0x3061] && RdZ80(row+9)==mem[0][0x3062]);
                    REQUIRE(RdZ80(row+10)==mem[0][0x3063] && RdZ80(row+11)==mem[0][0x3064]);
                    for(int ch=0;ch<3;ch++){
                        REQUIRE(api(31,ch)==0);
                        unsigned event=cpu.HL.W,m=RdZ80(event+4)&127;
                        REQUIRE(m<=19);
                        for(int j=0;j<m;j++){
                            unsigned ofs=RdZ80(event+25+2*j)+256*RdZ80(event+26+2*j);
                            REQUIRE(ofs<read24(0x300a));
                            REQUIRE(card[834*512+ofs]==RdZ80(event+6+j));
                        }
                    }
                }
            }
            if(predicted!=steps-1)printf("FTC duration %u actual %d %s\n",predicted,steps-1,path);
            REQUIRE(predicted==steps-1);
            REQUIRE(api(1,0)==0);
            frame();
            for(int t=0;t<32 && t<steps-1;t++){
                ftCount=0;compareFT=1;frame();compareFT=0;
                REQUIRE(ftCount==counts[t] && !memcmp(ftWrites,opening[t],ftCount));
            }
            REQUIRE(api(2,0)==0);
            total+=steps-1;songs++;
        }
        fclose(list);REQUIRE(songs);
        printf("FTC reference %d files %d frames / replay / rows OK, peak IRQ + pump %d T\n",songs,total,maxFrame);
        memset(card,0,sizeof card);disk(argv[1]);
    }
    if(getenv("PULSE_FTC_TEST")){
        memset(card,0,sizeof card);disk(getenv("PULSE_FTC_TEST"));
        memcpy(card+833*512+8,"FTC",3);
        REQUIRE(api(6,0)==0);
        byte *ft=card+834*512;
        const int badFields[]={0x45,0x46,0x4b,0x52,0x92,0xd4};
        for(int k=0;k<6;k++){
            int off=badFields[k];byte la=ft[off],ha=ft[off+1];
            if(k==0)ft[off]=0;
            else ft[off]=ft[off+1]=255;
            REQUIRE(api(5,0)==3);
            ft[off]=la;ft[off+1]=ha;
        }
        REQUIRE(api(5,0)==0);
        REQUIRE(api(1,0)==0);
        int steps=0,sound=0,shapes=r13[0];
        while(mem[0][0x3000]==2 && steps++<50000){
            frame();
            sound+=!!(ayreg[0][8]|ayreg[0][9]|ayreg[0][10]);
            if(steps==20){
                REQUIRE(api(3,0)==0);
                int writes=ay;
                frame();REQUIRE(writes==ay);
                REQUIRE(api(4,0)==0);
            }
        }
        printf("FTC frames %d sound %d shapes %d\n",steps,sound,r13[0]-shapes);
        REQUIRE(steps>20 && sound && api(0,0)==1);
        cpu.DE.W=0; REQUIRE(api(35,0)==0 && cpu.DE.W==1);
        for(int c=0;c<3;c++)REQUIRE(ayreg[0][8+c]==0);
        REQUIRE(api(1,0)==0);
        for(int n=0;n<40;n++)frame();
        REQUIRE(api(2,0)==0);
        memset(card,0,sizeof card);disk(argv[1]);
    }
    if(getenv("PULSE_PT2_TEST")){
        memset(card,0,sizeof card);disk(getenv("PULSE_PT2_TEST"));
        card[833*512+10]='2';
        REQUIRE(api(6,0)==0 && api(5,0)==0 && api(1,0)==0);
        REQUIRE(api(34,0)==0 && RdZ80(cpu.HL.W)==3);
        int predicted=read24(cpu.HL.W+6);
        int steps=0,notes=0,rows=0;unsigned serial=0;
        while(mem[0][0x3000]==2 && steps++<50000){
            frame();
            cpu.DE.W=serial;
            REQUIRE(!api(33,0));
            if(serial!=cpu.DE.W){
                serial=cpu.DE.W;rows++;
                for(int ch=0;ch<3;ch++)notes+=RdZ80(cpu.HL.W+8+ch*32+4)<96;
            }
        }
        printf("PT2 predicted %d steps %d rows %d notes %d\n",predicted,steps,rows,notes);
        REQUIRE(notes && rows && predicted==steps-1);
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
    if(getenv("PULSE_PT2_TEST")){
        // Тот же PT2 запускаем через файловый список после настоящего старта.
        memset(card,0,sizeof card);disk(getenv("PULSE_PT2_TEST"));
        card[833*512+10]='2';
    }
    // Real boot via WC, with the distributed multi-sector INI in TRACKS.
    {
        byte *dir=card+833*512,*sub=dir+98*512,*file=dir+178*512;
        memcpy(sub+64,"PULSE   INI",11);sub[90]=180;
        memcpy(sub+96,dir,32);memcpy(sub+96,"PULSE   SPG",11);
        mem[0xf7][0x1ffc]=0x41;
        memcpy(mem[0xf7]+0x1000,"1:\\TRACKS\\\xff",11);
        FILE *ini=fopen("assets/PULSE.INI","rb");REQUIRE(ini);
        int size=(int)fread(file,1,4096,ini);fclose(ini);
        REQUIRE(size>512 && size<=4096);
        int parts=(size+511)/512;
        for(int j=0;j<parts;j++)put32(card+33*512+720+4*j,j+1==parts?0xfffffff:181+j);
        put32(sub+92,size);
    }
    page[0]=254; page[1]=5; cpu.PC.W=0x8000;
    for(int i=0;i<5000000 && !(cpu.IFF&IFF_HALT);i++)ExecZ80(&cpu,1);
    REQUIRE(cpu.IFF&IFF_HALT);
    cpu.IFF&=~IFF_HALT;
    REQUIRE(mem[0][symbol("build/pulse.sym","ThemeCurrent")]==3);
    REQUIRE(mem[0][symbol("build/pulse.sym","ThemeCount")]==4);
    for(int i=0;i<84;i++)REQUIRE(bootSat[i*6+1]==(i>=82?0x40:0));
    puts("MENU cursor S2 after T1 / two LEAP markers OK");
    for(int n=0;n<4;n++)for(int j=0;j<128;j+=2){
        byte *q=mem[2]+0x1000+256*n+j;
        REQUIRE(!((q[0]+256*q[1])&0x9ce7));
    }
    memset(mem[0xf7],0,16384);
    memset(card,0,sizeof card);
    disk(getenv("PULSE_PT2_TEST")?getenv("PULSE_PT2_TEST"):argv[1]);
    if(getenv("PULSE_PT2_TEST"))card[833*512+10]='2';
    checkVideo=1;
    frame();
    REQUIRE(front==18 && !memcmp(mem[front]+256+66,"GS:   1.05a",11));
    REQUIRE(!memcmp(mem[front]+2*256+72,"4096 KB",7));
    for(int x=84;x<88;x++) REQUIRE(mem[front][256+x]==32);
    for(int row=1;row<=3;row++)
        for(int x=65;x<89;x++)
            REQUIRE((mem[front][row*256+128+x]&0xf0)==(mem[front][256+128+50]&0xf0));
    REQUIRE(!memcmp(mem[front]+3*256+66,"Chip: TS",8));
    REQUIRE(front==18 && sat[37]==0x24 && sat[43]==0x24 && sat[38]==0 && sat[44]==64 && sat[36]==6 && sat[42]==6);
    if(getenv("PULSE_PT2_TEST")){
        press(0xf2);press(0x5a);
        REQUIRE(api(0,0)==2 && !api(34,0));
        int length=read24(cpu.HL.W+6);
        unsigned note=symbol("build/view.sym","FirstNoteAt")&16383;
        unsigned bar=(symbol("build/view.sym","ProgressAt")&16383)+128;
        unsigned ink=symbol("build/view.sym","InkProgress");
        unsigned width=symbol("build/view.sym","ProgressWidth");
        int visible=0,filled=0;
        for(int k=0;k<length/2;k++){
            call(0x4003,0);frame();
            for(int ch=0;ch<3;ch++){
                byte value=mem[front][note+ch*20];
                visible+=value>='A' && value<='G';
            }
        }
        for(int x=0;x<width;x++)filled+=mem[front][bar+x]==ink;
        printf("PT2 Song %.30s, clock %.11s, notes visible %d, progress %d/%u\n",
            mem[front]+6*256+7,mem[front]+3*256+52,visible,filled,width);
        REQUIRE(visible && abs(2*filled-(int)width)<=2);
        REQUIRE(!memcmp(mem[front]+6*256+7,card+834*512+101,30));
        return 0;
    }
    FILE *art=fopen("assets/logo.4bpp","rb");REQUIRE(art);
    byte *logoMap=mem[4]+symbol("build/view.sym","LogoMap")-0x4000;
    for(int y=0;y<24;y++){
        byte row[64];REQUIRE(fread(row,1,64,art)==64);
        for(int x=0;x<64;x++){
            byte pair=x>=1 && x<54?row[x+10]:0;
            REQUIRE(mem[8][y*256+x]==((logoMap[pair>>4]<<4)|logoMap[pair&15]));
        }
    }
    fclose(art);
    byte *buttons=mem[0x1b]+symbol("build/view.sym","Tr_Frames")-0x8000;
    for(int i=0;i<12;i++)for(int y=0;y<16;y++){
        byte *actual=mem[8]+y*256+64+i*8;
        REQUIRE(!memcmp(actual,buttons+(16*i+y)*8,8));
        if(y==2 || y==3 || y==12 || y==13)
            for(int x=1;x<7;x++) REQUIRE(actual[x]==(i>=6 && i<11?0xaa:0x11));
    }
    unsigned edgesEntry=symbol("build/view.sym","ScopeEdges");
    const int counts[]={0,6,12,4,4};
    for(int i=1;i<=5;i++){
        int mode=i%5, before=frameTransfers;
        call(edgesEntry,mode);
        REQUIRE(frameTransfers==before+1 && frameSprites==counts[mode]);
        byte *row=mem[0x20]+23*256;
        REQUIRE(!memcmp(row+128,mem[0x20]+16*256+((mode==1||mode==2)?64:0),64));
        REQUIRE(!memcmp(row,row+64,64));
        REQUIRE(memcmp(row+3*256,row+3*256+64,64));
        call(edgesEntry,mode);
        REQUIRE(frameTransfers==before+1);
    }
    puts("Scope borders / transparency / cached SFILE / hide OK");
    {
        int entry=symbol("build/view.sym","TrackNumbers");
        int addr=symbol("build/view.sym","OrderValueAt")-0xc000;
        byte saved[2560]; memcpy(saved,mem[3],sizeof saved);
        cpu.IX.W=0xc000;cpu.IY.W=0xc040;
        byte *buf=mem[page[3]];
        // TrackNumbers normally runs with PAGE_VIEW_LUT in window 2.
        unsigned lut=symbol("build/view.sym","Hex_T")-0x8000;
        byte original[512];memcpy(original,mem[2]+lut,512);
        memcpy(mem[2]+lut,mem[0x1b]+lut,512);
        unsigned pat=symbol("build/view.sym","PatternValueAt")-0xc000;
        unsigned speed=symbol("build/view.sym","SpeedValueAt")-0xc000;
        for(int n=0;n<=255;n++){
            buf[8]=n?n-1:0;buf[65]=n;
            buf[8+symbol("build/view.sym","C_PATTERN")]=n;
            buf[8+symbol("build/view.sym","C_SPEED")]=n;
            buf[addr+5]=buf[pat+2]=buf[speed+2]='!';
            call(entry,0);
            char expect[16];sprintf(expect,"%02X/%02X",n?n:1,n);
            REQUIRE(!memcmp(buf+addr,expect,5) && buf[addr+5]=='!');
            REQUIRE(!memcmp(buf+pat,expect+3,2) && buf[pat+2]=='!');
            REQUIRE(!memcmp(buf+speed,expect+3,2) && buf[speed+2]=='!');
        }
        memcpy(mem[2]+lut,original,512);
        memcpy(mem[3],saved,sizeof saved);
        puts("Order XX/XX / pattern and speed 00..FF OK");
    }
    clockTest();
    testBandStates();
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
    REQUIRE(copies==2);
    for(int k=0;k<10;k++){call(0x4003,0);frame();}
    REQUIRE(flips==initial && videoWrites==0 && syncCopies==copies);
    press(0xf2);
    REQUIRE(front==16 && mem[front][10*256+193]==0xc0);
    videoWrites=0;
    press(0xf2);
    REQUIRE(front==18 && mem[front][11*256+193]==0xc0 && mem[front][9*256+193]==0x0f);
    REQUIRE(mem[front][10*256+128+84]==0x08); // extension
    REQUIRE(mem[front][10*256+128+66]==0x08); // unselected file
    REQUIRE(videoWrites==47 && syncCopies==copies+2);
    printf("Flip in IM1 / idle 0 / cursor %d video writes OK\n",videoWrites);
    press(0xf5);press(0xf5);
    REQUIRE(api(0,0)==0 && cpu.BC.B.l==49);
    for(int i=0;i<6;i++) REQUIRE(sat[6*i]==16 && sat[6*i+1]==0x22 &&
        sat[6*i+2]==108+i*16 && sat[6*i+4]==16+2*i);
    mem[0][0x3d11]=31;mem[0][0x3d12]=2;mem[0][0x3d20]++;
    call(0x4003,0);frame();REQUIRE(sat[10]==30);
    mem[0][0x3d11]=19;mem[0][0x3d21]++;
    call(0x4003,0);frame();REQUIRE(sat[10]==18);
    click(48,2);frame();REQUIRE(sat[34]==38);
    click(48,2);frame();REQUIRE(sat[34]==26);
    puts("Transport / original bevel / press and release OK");
    // Fail only SD2. A new mount of SD1 must restore the list and port.
    byte absent[]={0xb7,0xc8,0x3e,0xe1,0xb7,0xc9};
    memcpy(port+17,absent,sizeof absent);
    click(67,7);click(68,10);
    REQUIRE(port[32]==0 && !mem[0][0x3015] && api(9,0)==3);
    REQUIRE(!memcmp(mem[front]+(symbol("build/view.sym","ErrorAt")&16383),"SD init $E1",11));
    memcpy(port,stub,sizeof stub);
    puts("MENU failed SD2 / restored SD1 OK");
    click(67,7);REQUIRE(menuEdges==1);
    REQUIRE(!memcmp(mem[front]+9*256+67,"SD 1",4) && !memcmp(mem[front]+10*256+67,"SD 2",4));
    click(68,10);REQUIRE(mem[0][0x3015]==1);
    press(0x23);press(0xf5);press(0x5a);REQUIRE(!mem[0][0x3015]);
    click(79,7);REQUIRE(mem[0][0x3016]==1 && !memcmp(mem[front]+9*256+66,"tracks",6));
    REQUIRE(!memcmp(mem[front]+10*256+66,"tune",4));
    press(0x2b);REQUIRE(mem[0][0x3016]==2 && !mem[0][0x3017]);
    REQUIRE(!memcmp(mem[front]+10*256+66,"demo",4));
    click(79,7);REQUIRE(!mem[0][0x3016]);
    REQUIRE(mem[front][9*256+128+66]==0xc0 && !memcmp(mem[front]+9*256+66,"tracks",6)); // folder
    REQUIRE(!memcmp(mem[front]+11*256+66,"demo",4) && !memcmp(mem[front]+11*256+84,"mod",3));
    REQUIRE(!memcmp(mem[front]+5*256+66,"SD1:/",5));
    {
        byte *data=card+834*512;
        byte speed=data[100];data[100]=0;press(0xf2);
        press(0x5a);
        printf("Load diagnostic: %.45s\n",mem[front]+(symbol("build/view.sym","ErrorAt")&16383));
        REQUIRE(!memcmp(mem[front]+(symbol("build/view.sym","ErrorAt")&16383),"PT3 header  Size $",18));
        data[100]=speed;
    }
    click(67,9); click(67,9);
    REQUIRE(!memcmp(mem[front]+5*256+66,"SD1:/tracks/",12));
    press(0xf2);press(0x5a);
    REQUIRE(api(0,0)==2);
    {
        int io=reads;
        unsigned beforeUp=read24(0x3068);
        click(66,9);
        REQUIRE(!memcmp(mem[front]+5*256+66,"SD1:/tracks/",12));
        mem[0][0x3d23]++;
        click(66,9);
        REQUIRE(!memcmp(mem[front]+5*256+66,"SD1:/ ",6));
        REQUIRE(api(0,0)==2 && read24(0x3068)==beforeUp+2 && reads>io);
        REQUIRE(api(9,0)==3);
        puts("Parent / double click while playing AY OK");
    }
    diskInject=1;
    byte oldI=cpu.I;
    click(67,9);
    diskInject=0;
    REQUIRE(diskFrames==2 && api(0,0)==2 && (cpu.IFF&IFF_IM1) && cpu.I==oldI);
    REQUIRE(!memcmp(mem[front]+5*256+66,"SD1:/tracks/",12));
    press(0x66);
    REQUIRE(!memcmp(mem[front]+5*256+66,"SD1:/ ",6) && api(0,0)==2);
    puts("FAT32 / IM1 in driver + SD read / AY playing OK");
    press(0x76);
    click(67,9);
    REQUIRE(!memcmp(mem[front]+5*256+66,"SD1:/tracks/",12));
    click(67,5);
    REQUIRE(!memcmp(mem[front]+5*256+66,"SD1:/ ",6));
    puts("MENU drive / filter / outside / Esc OK");
    press(0x44);
    REQUIRE(!memcmp(mem[front]+12*256+3,"Themes",6));
    REQUIRE(!memcmp(mem[front]+12*256+35,"Hotkeys",7));
    REQUIRE(!memcmp(mem[front]+21*256+3,"Supported formats",17));
    static const char *formats[]={
        "AY/YM  PT1 PT2 PT3 FTC STC", "       ASC AS0 STP SQT PSC",
        "       PSM FXM VTX YM PSG", "GS     MOD", "RP-GS  XM S3M", "RP-AY  SNDH    "
    };
    for(int i=0;i<6;i++)
        REQUIRE(!memcmp(mem[front]+(22+i)*256+3,formats[i],strlen(formats[i])));
    REQUIRE(!memcmp(mem[front]+27*256+42,"Setup / close",13));
    REQUIRE(!memcmp(mem[front]+8*256+3,"PULSE 0.1.0-beta.1",18));
    REQUIRE(!memcmp(mem[front]+8*256+31,"Orion / Digital Reality \x7f 2026",30));
    REQUIRE(!memcmp(mem[front]+11*256+66,"demo",4));
    press(0x76);
    click(83,34);
    REQUIRE(!memcmp(mem[front]+12*256+3,"Themes",6));
    click(4,16);
    const byte darkText[]={0,0,8,0x21,0x10,0x42,0x18,0x63,8,0};
    REQUIRE(!memcmp(themeCram+64,darkText,sizeof darkText));
    REQUIRE(mem[front][16*256+3]=='*');
    press(0x44);
    REQUIRE(!memcmp(mem[front]+11*256+66,"demo",4));
    puts("Setup / themes / hotkeys OK");
    press(0xf2);
    // Вызываем только вход экрана. В очередь PS/2 кладём Enter, затем Space.
    press(0x5a);
    REQUIRE(api(0,0)==2 && cpu.BC.B.h==1);
    frame();
    REQUIRE(api(34,0)==0);
    track=mem[0]+cpu.HL.W;
    estimate=track[6]+256*track[7]+65536*track[8];
    // Один IM1 и настоящий FrameWork за период. Не использовать frame():
    // он отдельно вызывает PlayerPump, маскируя пропуски основного цикла.
    if(getenv("PULSE_LOCAL_COST")){
        unsigned work=symbol("build/pulse.sym","FrameWork");
        for(int mode=1;mode>=0;mode--){
            mem[4][symbol("build/view.sym","AyDeckMode")-0x4000]=mode;
            unsigned peakCost=0,total=0;
            for(int i=0;i<402;i++){
                inFrame=1;call(0x38,0);inFrame=0;
                unsigned cost=cycles+46;
                call(work,0);
                cost+=cycles;
                // Keep RasterActive set during the view's AY snapshot.
                for(int j=0;dma[0x23]|dma[0x24];j++){
                    REQUIRE(j<8);
                    inFrame=1;call(0x38,0);inFrame=0;
                    cost+=cycles+13;
                }
                if(i<2)continue;
                total+=cost;
                if(cost>peakCost)peakCost=cost;
            }
            printf("Frame mode %d avg %u peak %u T (no WAIT)\n",mode,total/400,peakCost);
        }
        return 0;
    }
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
        pc.render=symbol("build/view.sym","Render");
        pc.deck=symbol("build/view.sym","DrawDeck");
        pc.levels=symbol("build/view.sym","DrawLevels");
        pc.timeline=symbol("build/view.sym","DrawTimeline");
        pc.menu=symbol("build/view.sym","DrawMenu");
        pc.font=symbol("build/pulse.sym","Ayfx_FontBlock");
        pc.pack=symbol("build/pulse.sym","PT3Pack");
        pc.outputEnd=symbol("build/pulse.sym","PT3Output.sent");
        unsigned waveMax=0,waveSum=0,waveFrames=0;
        if(rpRun && getenv("PULSE_SCOPE_TEST")){
            if(getenv("PULSE_FULL_SCOPE")){
                mem[4][symbol("build/view.sym","DeckMode")-0x4000]=0;
                mem[4][symbol("build/view.sym","DeckDirty")-0x4000]=1;
            }
            cardRun=rpRun;
            mem[0][0x3011]=3;
            mem[0][0x300f]=mem[0][0x3010]=3;
            mem[0x19][symbol("build/pulse.sym","ScopePhase")-0x4000]=0;
        }
        unsigned viewWorst=0,viewOver=0,viewTick=0,steady=0,steadyTick=0;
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
        // One disjoint breakdown per tick. No extra instructions on the Z80.
        const char *path=getenv("PULSE_TIMING_LOG");
        FILE *budget=path?fopen(path,"w"):NULL;
        REQUIRE(!path||budget);
        if(budget)fprintf(budget,"tick total send snapshot frameIRQ raster play publish prepare events deck mix bars meters timeline menu font scope other\n");
        traceMoves=getenv("PULSE_LDIR")!=NULL;
        measuring=1;
        for(unsigned t=start;t<estimate;t++){
            AyLog out={0};
            captureCost=opcodes=0;
            REQUIRE(mem[0][ready]);memset(&stamp,0,sizeof stamp);
            trace=&out;traceReg=reg;traceChip=chip;
            inFrame=1;interrupts();inFrame=0;trace=NULL;
            unsigned irq=cycles;
            REQUIRE(fwrite(mem[0]+0x3100,64,6,journal)==6);
            REQUIRE(!memcmp(&out,viewTrace+t,sizeof out));
            if(cardRun)cardRun(3000);
            call(work,0);
            if(t==494 && cardRun && getenv("PULSE_SCREEN")){
                // Кадр Tracker со шрифтами RP-AY до переключения буферов.
                int back=front^2, wave=back==16?0x40:0x4c;
                FILE *shot=fopen("build/tracker-video.bin","wb"); REQUIRE(shot);
                fwrite(mem[back],256,36,shot);
                for(int k=0;k<2;k++){
                    fwrite(mem[wave+2*k]+24*256+512*k,256,2,shot);
                    fwrite(mem[wave+2*k+1],1,2048,shot);
                }
                fwrite(mem[8],1,16384,shot);
                fwrite(sat,1,sizeof sat,shot);
                fclose(shot);
            }
            verifyBass(&out,t);
            if(cardRun && mem[0][0x35ff]){
                unsigned w=stamp.waveEnd-stamp.wave;
                if(w>waveMax)waveMax=w;
                waveSum+=w;waveFrames++;
            }
            unsigned cost=irq+cycles+13+4+17+12;
            REQUIRE(stamp.end>stamp.draw && stamp.draw>stamp.spectrum && stamp.tail>stamp.view);
            if(budget){
                // Keep IRQ and main-loop clocks separate: run() resets cycles.
                unsigned send=stamp.sent-stamp.send, snapshot=stamp.outputEnd-stamp.sent;
                unsigned play=stamp.publish-stamp.play, publish=stamp.pack-stamp.publish;
                unsigned part[]={
                    send,snapshot,stamp.frameIRQ-send-snapshot+13,irq-stamp.frameIRQ,
                    play,publish,stamp.view-play-publish,
                    stamp.render-stamp.view,stamp.levels-stamp.render,
                    stamp.draw-stamp.spectrum,stamp.end-stamp.draw,
                    stamp.spectrum-stamp.levels+stamp.timeline-stamp.end,
                    stamp.menu-stamp.timeline,stamp.wave-stamp.menu,
                    stamp.fontCost,stamp.waveEnd-stamp.wave-stamp.fontCost,
                    stamp.tail-stamp.waveEnd+cycles-stamp.tail+4+17+12
                };
                unsigned check=0;
                fprintf(budget,"%u %u",t,cost);
                for(unsigned k=0;k<sizeof part/sizeof *part;k++){
                    REQUIRE(part[k]<=cost);
                    check+=part[k];fprintf(budget," %u",part[k]);
                }
                REQUIRE(check==cost);
                fputc('\n',budget);
            }
            unsigned viewCost=stamp.tail-stamp.view;
            if(viewCost>viewWorst){viewWorst=viewCost;viewTick=t;}
            viewOver+=viewCost>30000;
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
            if(t>=start+10 && cost>steady){steady=cost;steadyTick=t;}
            over7+=cost>140000;over14+=cost>280000;
        }
        printf("VIEW dispatch peak=%u tick=%u over30k=%u\n",viewWorst,viewTick,viewOver);
        printf("SPECTRUM min=%u mean=%.1f mix=%.1f draw=%.1f max=%u tick=%u\n",low,
            (double)sum/(estimate-start),(double)sumMix/(estimate-start),(double)sumDraw/(estimate-start),peakSpec,peakTick);
        if(cardRun){
            REQUIRE(waveFrames+2==estimate-start);
            printf("SCOPE T frames=%u avg=%u peak=%u\n",waveFrames,waveSum/waveFrames,waveMax);
        }
        printf("BASS checks=%u missing=%u\n",lowChecks,lowMiss);
        REQUIRE(!lowMiss);
        fclose(journal);
        if(budget)fclose(budget);
        if(traceMoves)for(unsigned p=0;p<65536;p++)if(ldirHits[p])
            printf("LDIR %04X calls=%u bytes=%u T=%u\n",p,ldirHits[p],ldirBytes[p],21*ldirBytes[p]-5*ldirHits[p]);
        unsigned skipped=mem[0][late]+256*mem[0][late+1];
        printf("STEADY excluding first ten frames: max=%u tick=%u\n",steady,steadyTick);
        printf("TIMING ticks=%u worst=%u tick=%u over140k=%u over280k=%u late=%u (no WAIT)\n",estimate-start,worst,when,over7,over14,skipped);
        REQUIRE(!skipped && !over14);
        return 0;
    }
    int maxT=0,maxAudio=0,maxView=0,maxMenu=0,maxRun=0;long long sumView=0;
    printf("FRAME channels=%d\n",track[0]);
    scopeCost();
    int playingFlips=flips;
    byte fileReference[36][52];
    unsigned stableFrames=0;

    // Укороченный прогон для треков короче 30 с. Основной тест проверяет
    // также управление и события после 1500-го тика на длинном модуле.
    unsigned viewTicks=getenv("PULSE_BENCH") && estimate<1504?estimate-3:1500;
    REQUIRE(viewTicks && viewTicks<=1500);
    byte levels[60]={0};
    byte *states=mem[4]+symbol("build/view.sym","BandState")-0x4000+2;
    byte previousBands[60];
    unsigned decayChecks=0, highFrames=0,noiseFrames=0, highBars=0;
    unsigned peakFrames=0;
    for(unsigned i=0;i<viewTicks;i++){
        AyLog shown={0};
        unsigned tickBefore=read24(0x3068);
        if(viewTrace || getenv("PULSE_PITCH")){trace=&shown;traceReg=reg;traceChip=chip;}
        memcpy(previousBands,levels,60);
        frame();int sound=audioT;
        trace=NULL;
        if(viewTrace){
            trace=NULL;
            REQUIRE(tickBefore==i+2 && tickBefore<1502);
            REQUIRE(!memcmp(&shown,viewTrace+tickBefore,sizeof shown));
        }
        if(i==600||i==680){
            int h=mem[0][0x3d1e];
            mem[0][0x3d60+h*2]=i==600?0x23:0x76;
            mem[0][0x3d61+h*2]=0;
            mem[0][0x3d1e]=(h+1)&15;
        }
        byte fxMask=i==450?0x21:0;
        mem[0][0x301c]=fxMask;
        call(0x4003,0);int view=cycles;
        if((i==450 || i==451) && track[0]==6){
            for(int c=0;c<6;c++) REQUIRE(mem[front^2][13*256+128+11+c*10]==((fxMask>>c&1)?0x1b:0x12));
        }
        for(int col=0;col<60;col++) levels[col]=states[col];
        if(getenv("PULSE_PITCH")){
            int high=0,noise=0;
            for(int c=0;c<2;c++)for(int j=0;j<3;j++){
                byte *r=shown.val[c];
                if(!(r[8+j]&31))continue;
                int p=r[2*j]+256*(r[2*j+1]&15);
                if(!(r[7]&(1<<j)) && p>=14 && p<=26)high=1;
                if(!(r[7]&(8<<j)))noise=1;
            }
            highFrames+=high;noiseFrames+=noise;
            for(int b=56;b<60;b++)if(levels[b]){highBars++;break;}
        }
        for(int b=0;b<60;b++){
            if(previousBands[b]>levels[b]){
                REQUIRE(previousBands[b]-levels[b]==1);
                decayChecks++;
            }
        }
        // Compare codes and attributes after each flip before opening the menu.
        if(i>=10 && i<600){
            for(int row=0;row<36;row++)for(int part=0;part<2;part++){
                byte *ref=fileReference[row]+part*26;
                byte *current=mem[front]+row*256+part*128+64;
                if(i==10)memcpy(ref,current,26);
                else REQUIRE(!memcmp(ref,current,26));
            }
            stableFrames++;
        }
        if(i==600)REQUIRE(menuEdges==1);
        if(i==680)REQUIRE(menuEdges==0);
        if(i==600 || i==680)for(int row=6;row<=8;row++){
            byte *map=mem[0x20]+256*row;
            REQUIRE(!memcmp(map+192,map+7*256+menuEdges*26,26));
            REQUIRE(memcmp(map+7*256,map+7*256+52,26));
        }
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
    for(int x=2;x<62;x++)REQUIRE(mem[front][35*256+x]<=32);
    printf("AY frames displayed %d / %u\n",flips-playingFlips,viewTicks);
    REQUIRE(flips-playingFlips+1>=viewTicks);
    if(getenv("PULSE_PITCH"))printf("Pitch high=%u noise=%u bars=%u decay=%u frames=%u\n",highFrames,noiseFrames,highBars,decayChecks,viewTicks);
    printf("Spectrum full scale %u / %u frames\n",peakFrames,viewTicks);
    printf("VIEW peak=%d (with menu %d) mean=%lld\n",maxRun,maxView,sumView/viewTicks);
    if(getenv("PULSE_BENCH")){REQUIRE(maxView<=30000);return 0;}
    REQUIRE(!memcmp(mem[front]+5*256+1,"Song: tune.pt3",14));
    REQUIRE(!memcmp(mem[front]+6*256+1,"Info: ",6));
    REQUIRE(!api(34,0));
    const char *songName=(const char *)mem[0]+cpu.IX.W;
    while(*songName==' ')songName++;
    size_t len=strlen(songName);
    while(len && songName[len-1]==' ')len--;
    REQUIRE(!memcmp(mem[front]+6*256+7,songName,len));
    printf("PT3 Info %.54s\n",mem[front]+6*256+7);
    REQUIRE(!memcmp(mem[front]+3*256+52,"00:30/",6));
    const byte *panelAttrs=mem[front]+8*256+128;
    // T1 covers the entire face, including the half-cell margins of the header.
    for(int y=0;y<5;y++) for(int x=0;x<90;x++)
        if(!((y==1 && x>=27 && x<63)||(y==3 && x>=52 && x<63)))
        REQUIRE((mem[front][y*256+128+x]&0xf0)==0x10);
    for(int y=6;y<=8;y++) for(int x=64;x<90;x++)
        REQUIRE((mem[front][y*256+128+x]&0xf0)==0x10);
    REQUIRE((panelAttrs[10]&0xf0)==0x00 && (mem[front][5*256+128+66]&0xf0)==0x00);
    REQUIRE(panelAttrs[1]==mem[front][5*256+128+1]);
    REQUIRE(panelAttrs[10]==mem[front][5*256+128+9]);
    REQUIRE(panelAttrs[10]==panelAttrs[256+10] && panelAttrs[10]==panelAttrs[512+10]);
    REQUIRE(panelAttrs[10]==mem[front][3*256+128+52] && panelAttrs[10]!=panelAttrs[3]);
    REQUIRE(!memcmp(mem[front]+34*256+66,"1-3/3",5));
    printf("File panel stable for %u frames before menu\n",stableFrames);
    printf("FRAME drive menu peak=%d T\n",maxMenu);
    printf("FRAME 1500 ticks Z80 peaks combined=%d audio=%d view=%d (no DMA waits)\n",maxT,maxAudio,maxView);
    if(getenv("PULSE_SCREEN")){
        FILE *screen=fopen("build/files.scr","wb");REQUIRE(screen);
        fwrite(mem[front],256,36,screen);fclose(screen);
    }
    REQUIRE(mem[front][1*256+27]==0x1c && mem[front][1*256+156]==0x1b && mem[front][1*256+189]==0x12);
    REQUIRE(!memcmp(mem[front]+8*256+1,"Order: ",7));
    for(int y=14;y<24;y++)for(int x=1;x<=62;x++)
        REQUIRE((mem[front][y*256+128+x]&0xf0)==0x00);
    for(int y=24;y<28;y++)for(int x=3;x<63;x++)
        REQUIRE(mem[front][y*256+128+x]==0x08);
    for(int y=9;y<=32;y++)for(int x=65;x<87;x++){
        byte paper=mem[front][y*256+128+x]&0xf0;
        REQUIRE(paper==0x00 || paper==0xc0);
    }
    for(int x=8;x<=58;x+=10)REQUIRE(mem[front][23*256+128+x]==mem[front][23*256+128+x+3]);
    REQUIRE(mem[front][23*256+129]==mem[front][14*256+129] && mem[front][23*256+129]==0x06 && mem[front][14*256+1] && mem[front][14*256+4]);
    REQUIRE(!memcmp(mem[front]+3*256+54,":",1));
    REQUIRE(sat[10]==30);
    // Статический резерв осциллографа в Tracker остаётся пустым.
    for(int y=24;y<=27;y++)for(int x=2;x<62;x++)REQUIRE(mem[front][256*y+x]==0);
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
    for(int y=31;y<=34;y++)for(int x=1;x<=62;x+=61){
        REQUIRE(mem[front][256*y+x]==' ');
        REQUIRE((mem[front][256*y+128+x]&0xf0)==0x00);
    }
    for(int x=2;x<62;x++)for(int y=31;y<=34;y++){
        byte glyph=mem[front][y*256+x];
        REQUIRE(glyph==' ' || (glyph>=0xb0 && glyph<=0xd3));
        REQUIRE((mem[front][y*256+128+x]&0xf0)==0x00);
        lit+=glyph!=' ';
    }
    REQUIRE(lit>0);
    printf("Spectrum peak pixels %d, lit cells %d\n",detachedPeak,lit);
    for(int c=0;c<6;c++){
        int x=3+c*10;
        byte *meter=mem[front]+28*256+x;
        byte *flags=mem[front]+13*256+x;
        REQUIRE(flags[1]=='A'+c%3 && flags[2]==(c<3?' ':'2'));
        for(int j=0;j<10;j++)REQUIRE((meter[j]==0x1d)==(j>=1&&j<=8));
        REQUIRE(flags[5]==0xd4 && flags[6]==0xd5 && flags[7]==0xd6 && flags[8]==0xd7);
    }
    puts("Tracker 6: VU and flags aligned with all six wave cells OK");
    puts("TENF: hardware FX mask independent of R7 and volume OK");
    // Both channels retain the old data in RowFront. Only updated cells
    // may enter the scrolling history, even when the two chips drift apart.
    byte *live=mem[0]+symbol("build/pulse.sym","RowFront");
    for(int half=0;half<2;half++){
        // Между подменами IM1 может опубликовать настоящий снимок.
        // Тестовая строка всегда должна отличаться от уже показанной.
        live[0]=mem[4][symbol("build/view.sym","DeckSerial")-0x4000]+1;
        live[3]=half?56:7;
        for(int c=0;c<6;c++){
            byte *cell=live+8+32*c;
            cell[2]=c<3?0x12:0x34;
            cell[4]=0;cell[5]=cell[6]=cell[7]=cell[11]=255;
        }
        call(0x4003,0);frame();
        byte *line=mem[front]+23*256;
        REQUIRE(!memcmp(line+1,half?"34":"12",2));
        for(int c=0;c<6;c++)
            REQUIRE(!memcmp(line+4+10*c,c/3==half?"C-1 ....":"... ....",8));
    }
    puts("Tracker asynchronous chip rows OK");
    click(20,17);
    REQUIRE(mem[front][13*256+1]==0 && mem[front][22*256+1]==0);
    for(int c=0;c<6;c++){
        int x=2+(c%3)*20;
        byte *meter=mem[front]+(c<3?20:29)*256+x;
        byte *flags=mem[front]+(c<3?13:22)*256+x;
        for(int j=0;j<20;j++)REQUIRE((meter[j]==0x1d)==(j>=2&&j<17));
        REQUIRE(flags[3]=='A'+c%3 && flags[4]==(c<3?' ':'2'));
        REQUIRE(flags[13]==0xd4 && flags[14]==0xd5 && flags[15]==0xd6 && flags[16]==0xd7);
    }
    for(int row=13;row<=22;row+=9)for(int x=1;x<=62;x++){
        REQUIRE((mem[front][row*256+128+x]&0xf0)==0x10);
        if(x%20!=5 && x%20!=6 && (x%20<15 || x%20>18))REQUIRE(!mem[front][row*256+x]);
    }
    for(int y=14;y<=19;y++)for(int x=2;x<62;x++)
        REQUIRE(mem[front][256*y+128+x]==0x08 && mem[front][256*(y+9)+128+x]==0x08);
    puts("Scope 6: channel names and TENF, no title strips or octave labels OK");
    // В Scope обе области волн также пусты.
    for(int y=14;y<=19;y++)for(int x=2;x<62;x++)REQUIRE(mem[front][256*y+x]==0);
    for(int y=23;y<=28;y++)for(int x=2;x<62;x++)REQUIRE(mem[front][256*y+x]==0);
    click(78,1);
    REQUIRE(mem[front][22*256+15]==0xd4);
    click(86,1);
    click(20,25);
    REQUIRE(mem[front][14*256+163]==mem[front][23*256+163] && mem[front][23*256+129]==mem[front][14*256+129] && mem[front][23*256+129]==0x06);
    puts("ROW progress bar / time / position / sprites OK");
    if(getenv("PULSE_PROFILE")){
        unsigned work=symbol("build/pulse.sym","FrameWork");
        REQUIRE(!borderCount);
        queueKey(0x32);call(work,0);REQUIRE(!borderLast);
        int peaks[16]={0},totalPeak=0;
        for(int t=0;t<250;t++){
            memset(blockT,0,sizeof blockT);
            inFrame=1;interrupts();inFrame=0;int cost=cycles;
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
    REQUIRE(page[1]==4 && sat[1]==0x22 && sat[37]==0x24);
    REQUIRE(api(30,1)==5 && api(30,0)==0);
    int ticks=mem[0][0x3068];
    call(dispatch,0);frame();
    REQUIRE(mem[0][0x3068]==(byte)(ticks+1));
    press(0x0d);call(dispatch,0);frame();
    REQUIRE(page[1]==4 && api(0,0)==2 && api(9,0)==3);
    puts("Tab leaves player active / AY IM1 / catalog OK");
    int startReads=reads;
    ticks=mem[0][0x3068];
    press(0x44);
    REQUIRE(!memcmp(mem[front]+14*256+5,"Violet",6));
    REQUIRE(mem[0][symbol("build/pulse.sym","ScopeValid")]==0);
    press(0xf5);press(0x5a);
    REQUIRE(themeCram[66]==0x10 && themeCram[67]==0x42);
    click(5,14);
    REQUIRE(themeCram[66]==0x10 && themeCram[67]==0x21);
    press(0x76);
    REQUIRE(reads==startReads && mem[0][0x3068]==(byte)(ticks+5) && api(0,0)==2);
    puts("Setup / Dark - Slate - Violet / AY ticks / no disk reads OK");
    press(0x29);
    REQUIRE(api(0,0)==3);
    // Мышь: клик Resume, затем Stop.
    mem[0][0x3d11]=35;mem[0][0x3d12]=2;mem[0][0x3d20]++;mem[0][0x3d21]++;
    call(0x4003,0);frame();REQUIRE(api(0,0)==2);
    mem[0][0x3d11]=39;mem[0][0x3d12]=2;mem[0][0x3d20]++;mem[0][0x3d21]++;
    call(0x4003,0);frame();REQUIRE(api(0,0)==1);
    mem[0][0x3d11]=31;mem[0][0x3d12]=2;mem[0][0x3d20]++;
    call(0x4003,0);frame();
    REQUIRE(sat[10]==30);
    for(int y=31;y<=34;y++)for(int x=2;x<62;x++)REQUIRE(mem[front][256*y+x]==' ');
    mem[0][0x3d11]=35;mem[0][0x3d12]=2;mem[0][0x3d21]++;
    call(0x4003,0);frame();
    REQUIRE(api(0,0)==1 && sat[10]==18);
    puts("View / keys / mouse / release outside OK");
    click(44,2);
    finishTrackerLoad();
    REQUIRE(mem[0][0x3017]==2);
    click(44,2); // Last MOD -> skip directory -> first PT3.
    REQUIRE(mem[0][0x3017]==1 && api(0,0)==2 && cpu.BC.B.h==1);
    click(28,2); // First PT3 -> last MOD.
    finishTrackerLoad();
    REQUIRE(mem[0][0x3017]==2 && api(9,0)==3);
    click(28,2);
    REQUIRE(mem[0][0x3017]==1 && api(0,0)==2 && cpu.BC.B.h==1);
    click(40,2);
    REQUIRE(api(0,0)==1);
    puts("Transport skip track / folder boundary OK");
    call(0x4003,0);frame();
    REQUIRE(api(0,0)==1 && mem[0][0x3017]==1); // manual stop
    press(0x5a);
    REQUIRE(api(0,0)==2);
    mem[0][symbol("build/pulse.sym","PT3EndPending")]=1;
    frame();REQUIRE(api(0,0)==1);
    call(0x4003,0);frame();
    finishTrackerLoad();
    REQUIRE(mem[0][0x3017]==2);
    click(40,2);
    click(28,2);click(40,2);
    puts("Auto next / natural AY end only OK");
    {
        // Visible prefix contains the directory and one PT3, no MOD.
        unsigned visible=symbol("build/view.sym","Visible");
        WrZ80(visible,2);
        press(0x5a);
        REQUIRE(api(0,0)==2);
        mem[0][symbol("build/pulse.sym","PT3EndPending")]=1;
        frame();REQUIRE(api(0,0)==1);
        call(0x4003,0);frame();
        REQUIRE(mem[0][0x3017]==1 && api(0,0)==2);
        click(40,2);
        WrZ80(visible,1);
        click(44,2);REQUIRE(api(0,0)==1);
        WrZ80(visible,3);
        puts("Auto wrap / single track / directory only OK");
    }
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
            REQUIRE(mem[front][13*256+6+c*20]=='A'+c);
            REQUIRE(!memcmp(mem[front]+13*256+16+c*20,"\xd4\xd5\xd6\xd7",4));
            for(int x=0;x<20;x++)REQUIRE(!mem[front][14*256+3+c*20+x]);
        }
        printf("PT3 columns %.62s\n",mem[front]+23*256+1);
        REQUIRE(!memcmp(mem[front]+23*256+4,"A-1 F83F",8));
        REQUIRE(!memcmp(mem[front]+23*256+24,"... 3F..",8));
        REQUIRE(!memcmp(mem[front]+23*256+44,"... VF3.",8));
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
        REQUIRE(!memcmp(mem[front]+23*256+8,"W8WF",4));
        REQUIRE(!memcmp(mem[front]+23*256+28,".F0.",4));
        REQUIRE(!memcmp(mem[front]+23*256+48,"0F..",4));
        puts("AY columns sample/ornament W, zero and empty OK");
        click(40,2);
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
    REQUIRE(mem[front][32*256+193]==0xc0);
    mem[0][0x3d11]=87;mem[0][0x3d12]=32;mem[0][0x3d20]++;mem[0][0x3d21]++;
    call(0x4003,0);frame();
    REQUIRE(!memcmp(mem[front]+9*256+66,"tune",4) && mem[front][32*256+193]==0xc0);
    REQUIRE(mem[front][9*256+87]==24 && mem[front][9*256+88]==25);
    REQUIRE(mem[front][32*256+87]==26 && mem[front][32*256+88]==27);
    REQUIRE(mem[front][31*256+87]==30 && mem[front][31*256+88]==31);
    click(87,9); REQUIRE(mem[front][31*256+193]==0xc0);
    click(88,32); REQUIRE(mem[front][32*256+193]==0xc0);
    memset(root+3*32,0,13*32);put32(card+33*512+8,0xfffffff);
    press(0xec);REQUIRE(api(9,0)==3 && mem[front][32*256+193]==0x00);
    puts("FT2 scroll / 31 entries / short directory redraw OK");
    mem[0x23][0]=0xa5;REQUIRE(api(5,1)==0);REQUIRE(mem[0x23][0]==0xa5);
    REQUIRE(seen==modlen && !stream);
    REQUIRE(api(1,0)==0&&playing);
    REQUIRE(!api(19,1)&&cpu.BC.B.h==36&&RdZ80(cpu.HL.W+2)==4);
    cpu.DE.W=31;REQUIRE(!api(19,2)&&RdZ80(cpu.HL.W+2)==mod[920]);
    cpu.DE.W=0x3c00;cpu.BC.W=0;
    REQUIRE(!api(19,3)&&cpu.BC.B.h==20&&RdZ80(cpu.HL.W+1)==14);
    for(int j=0;j<16;j++)REQUIRE(RdZ80(cpu.HL.W+4+j)==mod[16380+j]);
    cpu.DE.W=0x4000;REQUIRE(api(19,3)==3&&!cpu.BC.B.h);
    REQUIRE(!modCheck(0x67) && !modCheck(0x68));
    REQUIRE(!api(14,0)&&cpu.BC.W==60&&cpu.DE.W==0x067d);
    REQUIRE(!modCheck(0x63) && !modCheck(0x64));
    cpu.DE.W=0;REQUIRE(!api(19,4)&&cpu.BC.B.h==30);
    REQUIRE(RdZ80(cpu.HL.W+6)==48&&RdZ80(cpu.HL.W+7)==64&&RdZ80(cpu.HL.W+12)==127);
    classicFault=1;cpu.DE.W=0;REQUIRE(modCheck(0x64)==6&&!cpu.BC.B.h);classicFault=0;
    ready=1;capBytes=1;
    gsScreen();
    puts("Classic MOD / live channels / split row / timeout OK");
    REQUIRE(api(3,0)==0&&!playing);
    REQUIRE(api(4,0)==0&&playing);
    REQUIRE(api(2,0)==0&&!playing);
    int lengths[]={16384,65536,2700001};
    for(int i=0;i<3;i++){
        modlen=lengths[i];
        byte *dir=card+833*512;
        int count=(modlen+511)/512;
        put32(dir+60,modlen);dir[58]=127;
        mod[952]=i==2?127:14;
        memcpy(dir+125*512,mod,modlen);
        for(int j=0;j<count;j++)put32(card+33*512+4*(127+j),j==count-1?0xfffffff:128+j);
        REQUIRE(api(6,0)==0);
        REQUIRE(api(5,1)==0 && seen==modlen && !stream);
        cpu.DE.W=0x3f00;cpu.BC.W=0;
        if(!i){REQUIRE(api(19,3)==3);}
        else{
            REQUIRE(!api(19,3)&&RdZ80(cpu.HL.W+1)==mod[952]);
            for(int j=0;j<16;j++)REQUIRE(RdZ80(cpu.HL.W+4+j)==mod[1084+mod[952]*1024+1008+j]);
        }
        REQUIRE(mem[0x23][0]==0xa5);
        printf("Single buffer / %d bytes OK\n",modlen);
    }
    // A missing PLAY acknowledgement must time out before any position query.
    blockedGS=0x31;REQUIRE(api(1,0)==6);
    REQUIRE(RdZ80(symbol("build/view.sym","GSTimeoutCmd"))==0x31);
    blockedGS=0;pagesBusy=0;available=0;
    puts("Boot / screen / GS exact stream / timeout OK");
    if(argc>3){
        HMODULE dll=trackerDll(argv[2]);REQUIRE(dll);
        int (*init)(const char*)=(void*)GetProcAddress(dll,"tgs_init");
        gsMix=(void*)GetProcAddress(dll,"tgs_mix");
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
            if(k && getenv("PULSE_TEST_32CH"))dir[(start-2)*512+95]=15;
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
        bank(0,"build/core.bin");bank(4,"build/view.bin");bank(0x1b,"build/view_lut.bin");bank(0x1d,"build/spectrum.bin");bank(0x15,"build/fatwork.bin");
        memcpy(port,stub,sizeof stub);
        fxreply=3;
        ResetZ80(&cpu);page[0]=254;page[1]=5;cpu.PC.W=0x8000;
        for(int i=0;i<5000000 && !(cpu.IFF&IFF_HALT);i++)ExecZ80(&cpu,1);
        REQUIRE(cpu.IFF&IFF_HALT);cpu.IFF&=~IFF_HALT;
        checkVideo=1;frame();
        REQUIRE(api(0,0)==0 && cpu.BC.B.l==127);
        REQUIRE(api(38,0)==0 && cpu.BC.B.h==3 && mem[0][0x30e5]==3);
        REQUIRE(!memcmp(mem[front]+256+66,"GS:   Trinity",13));
        REQUIRE(!memcmp(mem[front]+3*256+66,"Chip: TS+FX",11));
        REQUIRE(!memcmp(mem[front]+11*256+84,"xm ",3));
        REQUIRE(!memcmp(mem[front]+2*256+66,"RAM:  ",6));
        REQUIRE(!memcmp(mem[front]+2*256+72,"8192 KB",7));
        const unsigned char *attrs=mem[front]+256+128;
        REQUIRE(attrs[66]==attrs[256+66] && attrs[66]==attrs[512+66]);
        REQUIRE(attrs[72]==attrs[256+72] && attrs[72]==attrs[512+72] && attrs[72]==attrs[512+76]);
        REQUIRE(read24(cpu.HL.W)>=read24(cpu.DE.W) && read24(cpu.HL.W)>0);
        press(0x23);
        REQUIRE(!memcmp(mem[front]+11*256+67,"Trinity SD",10));
        click(68,11);
        REQUIRE(mem[0][0x3015]==2 && api(9,0)==(argc>5?5:3));
        press(0x23);click(68,9);REQUIRE(mem[0][0x3015]==0);
        puts("MENU Trinity SD / EVA OK");
        REQUIRE(!memcmp(mem[front]+8*256+1,"Order:   --/--",14));
        REQUIRE(!memcmp(mem[front]+9*256+1,"Pattern: --",11));
        REQUIRE(!memcmp(mem[front]+10*256+1,"Speed:   --",11));
        REQUIRE(!mem[front][13*256+4]);
        if(getenv("PULSE_SCREEN")){
            FILE *idle=fopen("build/stopped.scr","wb");REQUIRE(idle);
            fwrite(mem[front],256,36,idle);fclose(idle);
        }
        if(getenv("PULSE_SCREEN")){
            press(0xf2); // Skip tracks/ and select tune.pt3.
            press(0x5a);
            REQUIRE(api(0,0)==2 && cpu.BC.B.h==1);
            for(int t=0;t<1500;t++){frame();call(0x4003,0);}
            frame();
            FILE *screen=fopen("build/trinity.scr","wb");REQUIRE(screen);
            fwrite(mem[front],256,36,screen);fclose(screen);
            press(0x1b);
            REQUIRE(!mem[front][13*256+1]);
            press(0x2c);
            REQUIRE(mem[front][13*256+4]=='A');
            press(0x76);
        }
        REQUIRE(api(25,0)==0 && cpu.BC.B.h==80);
        REQUIRE(memcmp(mem[front]+34*256+2,"MASTER %",8));
        click(14,34);
        REQUIRE(api(25,0)==0 && cpu.BC.B.h==80);
        REQUIRE(api(26,81)==0);
        REQUIRE(api(25,0)==0 && cpu.BC.B.h==81);
        REQUIRE(api(13,1)==3);
        dir[125*512]^=1;
        REQUIRE(api(5,1)==3);
        dir[125*512]^=1;
        mem[0x23][0]=0xa5;REQUIRE(api(5,1)==0);REQUIRE(mem[0x23][0]==0xa5);
        REQUIRE(api(1,0)==0 && api(14,0)==0);
        click(16,34);
        REQUIRE(api(25,0)==0 && cpu.BC.B.h==81);
        REQUIRE(api(26,80)==0);
        REQUIRE(api(25,0)==0 && cpu.BC.B.h==80 && api(0,0)==2);
        cpu.DE.W=0;REQUIRE(api(19,4)==0 && RdZ80(cpu.HL.W+1)==1);
        REQUIRE(api(14,0)==0);
        REQUIRE(!memcmp(mem[front]+9*256+1,"Position:",9));
        for(int x=46;x<52;x++) REQUIRE(mem[front][10*256+x]<=32);
        puts("Live master while XM playing OK");
        gsScreen();
        gsAudio("XM");
        printf("GS order %d row %d speed %d bpm %d\n",cpu.BC.B.h,cpu.BC.B.l,cpu.DE.B.h,cpu.DE.B.l);
        REQUIRE(api(3,0)==0 && api(4,0)==0 && api(2,0)==0);
        int r=reads;
        int total=argc>5?5:3;
        REQUIRE(api(6,2)==0 && api(9,0)==total);
        REQUIRE(api(7,2)==0 && api(9,0)==2 && api(7,0)==0 && api(9,0)==total);
        if(argc>5)for(int k=0;k<2;k++){
            REQUIRE(api(5,3+k)==0 && api(1,0)==0);
            gsScreen();
            gsAudio(k?"S3M":"MOD");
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
