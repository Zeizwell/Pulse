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
static Z80 cpu;
static byte mem[256][16384], page[4]={0,4,2,3};
static int capBytes,ay,reads,stream,gsdata,ready,seen,playing,available=1,handle=1;
static byte card[8192*512],mod[2700001];
static int modlen=19001;
#define REQUIRE(x) do {if(!(x)){printf("FAIL line %d: %s PC=%04x AF=%04x pages=%x,%x,%x,%x reads=%d\n",__LINE__,#x,cpu.PC.W,cpu.AF.W,page[0],page[1],page[2],page[3],reads);exit(1);}}while(0)
byte RdZ80(word a){return mem[page[a>>14]][a&16383];}
void WrZ80(word a,byte v){mem[page[a>>14]][a&16383]=v;}
void PatchZ80(Z80 *r){}
byte InZ80(word p){
    if(tgs_in && ((byte)p==0xbb || (byte)p==0xb3))return (byte)tgs_in(p);
    if((byte)p==0xbb)return available?(ready?254:126):255;
    if((byte)p==0xb3){if(capBytes){ready=--capBytes>0;return capBytes?0:64;} ready=0;return gsdata;}
    return 0;
}
void OutZ80(word p,byte v){
    if((byte)p==175 && p>=0x10af && p<=0x13af)page[(p>>8)-16]=v;
    if((p & 0xc0ff)==0x80fd)ay++;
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
        if(v==0x23){ready=1;gsdata=31;}
        if(v==0x20){ready=1;capBytes=3;} if(v==0x30){gsdata=handle;seen=0;}
        if(v==0xd1)stream=1;
        if(v==0xd2)stream=0;
        if(v==0x31||v==0x33)playing=1;
        if(v==0x32)playing=0;
    }
}
static void put32(byte *p,unsigned n){memcpy(p,&n,4);}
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
    size_t n=fread(dir+512,1,32769,f);fclose(f);REQUIRE(n>=202 && n<=32768);
    memcpy(dir,"TUNE    PT3",11);dir[11]=32;dir[26]=3;put32(dir+28,(unsigned)n);
    int count=(int)(n+511)/512;
    for(int j=0;j<count;j++)put32(fat+4*(3+j),j==count-1?0xfffffff:4+j);
    for(int j=0;j<sizeof mod;j++)mod[j]=(j*73+j/16384)&255;
    memcpy(dir+32,"DEMO    MOD",11);dir[43]=32;dir[58]=80;put32(dir+60,modlen);
    memcpy(dir+78*512,mod,modlen);
    memcpy(dir+64,"TRACKS     ",11);dir[75]=16;dir[90]=120;put32(fat+480,0xfffffff);
    byte *sub=dir+118*512;
    memcpy(sub,".          ",11);sub[11]=16;sub[26]=120;
    memcpy(sub+32,"..         ",11);sub[43]=16;
    memcpy(sub+64,dir,32);
    for(int j=0;j<38;j++)put32(fat+4*(80+j),j==37?0xfffffff:81+j);
}
static void bank(int n,const char*name){
    FILE*f=fopen(name,"rb");REQUIRE(f);REQUIRE(fread(mem[n],1,16384,f)>0);fclose(f);
}
static void run(void){
    int i;
    for(i=0;i<160000000&&cpu.PC.W!=0x3e00;i++)ExecZ80(&cpu,1);
    REQUIRE(i<160000000 && cpu.SP.W==0x4000);
    for(i=0;i<4;i++)REQUIRE(page[i]==mem[0][0x3d01+i]);
    REQUIRE(page[0]==0&&page[1]==4&&page[2]==2&&page[3]==3);
}
static int call(int addr,int a){
    cpu.AF.B.h=a;cpu.SP.W=0x3ffe;WrZ80(0x3ffe,0);WrZ80(0x3fff,0x3e);
    cpu.PC.W=addr;run();return cpu.AF.B.h;
}
static int api(int i,int a){return call(0x3800+i*3,a);}
static void frame(void){call(0x38,0);}
int main(int argc,char **argv){
    if(argc<2){puts("run.bat path-to-test.pt3");return 2;}
    disk(argv[1]);
    bank(0,"build/core.bin");bank(4,"build/view.bin");bank(2,"build/start.bin");
    bank(0x14,"drivers/fat32/build/fat32.bin");bank(0x15,"build/fatwork.bin");
    bank(0x18,"build/disk.bin");bank(0x19,"build/player.bin");
    byte *port=mem[0x15]+0x3900;
    byte stub[]={8,57,10,57,8,57,8,57,0xaf,0xc9,0xd3,0xfa,0xaf,0xc9};
    memcpy(port,stub,sizeof stub);
    ResetZ80(&cpu);memcpy(mem[0]+0x3d01,page,4);
    REQUIRE(api(12,0)==1);
    REQUIRE(api(0,0)==0 && api(1,0)==1);
    REQUIRE(api(6,0)==0);
    printf("FAT entries %d\n",api(9,0));
    REQUIRE(api(9,0)==3);
    REQUIRE(api(7,2)==0 && api(9,0)==2);
    REQUIRE(api(7,0)==0 && api(9,0)==3);
    puts("FAT32 root / subdirectory / parent OK");
    REQUIRE(api(13,0)==1 && api(13,1)==2);
    REQUIRE(api(5,0)==0 && api(0,0)==1);
    REQUIRE(api(1,0)==0 && api(0,0)==2);
    int before=ay;
    for(int i=0;i<100;i++)frame();
    REQUIRE(ay>before+100);
    REQUIRE(api(6,0)==7);
    REQUIRE(api(3,0)==0 && api(0,0)==3);
    before=ay;frame();REQUIRE(ay==before);
    REQUIRE(api(4,0)==0);frame();REQUIRE(ay>before);
    REQUIRE(api(2,0)==0 && api(0,0)==1);
    puts("PT3 IM1 / pause / resume / stop OK");
    // Запуск с нуля до HALT, реальный старт, детект, отрисовка и клавиатура.
    page[0]=254; page[1]=5; cpu.PC.W=0x8000;
    for(int i=0;i<5000000 && !(cpu.IFF&IFF_HALT);i++)ExecZ80(&cpu,1);
    REQUIRE(cpu.IFF&IFF_HALT);
    cpu.IFF&=~IFF_HALT;
    REQUIRE(!memcmp(mem[16]+2*256+3,"P U L S E",9));
    REQUIRE(api(0,0)==1 && cpu.BC.B.l==1);
    // Вызываем только вход экрана. В очередь PS/2 кладём Enter, затем Space.
    mem[0][0x3d60]=0x5a;mem[0][0x3d1e]=1;call(0x4003,0);
    REQUIRE(api(0,0)==2 && cpu.BC.B.h==1);
    frame();
    mem[0][0x3d62]=0x29;mem[0][0x3d1e]=2;call(0x4003,0);
    REQUIRE(api(0,0)==3);
    // Мышь: клик Resume, затем Stop.
    mem[0][0x3d11]=17;mem[0][0x3d12]=25;mem[0][0x3d20]++;
    call(0x4003,0);REQUIRE(api(0,0)==2);
    mem[0][0x3d11]=32;mem[0][0x3d20]++;
    call(0x4003,0);REQUIRE(api(0,0)==1);
    puts("View / keys / mouse -> API -> player OK");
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
        REQUIRE(tgs_in && tgs_out && init && init("build/"));
        FILE *f=fopen(argv[3],"rb");REQUIRE(f);
        byte *dir=card+833*512;
        int n=(int)fread(dir+125*512,1,512*768,f);REQUIRE(feof(f)&&n>100);fclose(f);
        memcpy(dir+32,"TUNE    XM ",11);dir[58]=127;put32(dir+60,n);
        int count=(n+511)/512;
        for(int j=0;j<count;j++)put32(card+33*512+4*(127+j),j==count-1?0xfffffff:128+j);
        bank(0,"build/core.bin");bank(4,"build/view.bin");bank(0x15,"build/fatwork.bin");
        memcpy(port,stub,sizeof stub);
        ResetZ80(&cpu);page[0]=254;page[1]=5;cpu.PC.W=0x8000;
        for(int i=0;i<5000000 && !(cpu.IFF&IFF_HALT);i++)ExecZ80(&cpu,1);
        REQUIRE(cpu.IFF&IFF_HALT);cpu.IFF&=~IFF_HALT;
        REQUIRE(api(0,0)==0 && cpu.BC.B.l==3);
        REQUIRE(api(13,1)==3);
        mem[0x23][0]=0xa5;REQUIRE(api(5,1)==0);REQUIRE(mem[0x23][0]==0xa5);
        REQUIRE(api(1,0)==0 && api(14,0)==0);
        printf("GS order %d row %d speed %d bpm %d\n",cpu.BC.B.h,cpu.BC.B.l,cpu.DE.B.h,cpu.DE.B.l);
        REQUIRE(api(3,0)==0 && api(4,0)==0 && api(2,0)==0);
        printf("Trinity DLL / detect / XM (%d bytes) / transport OK\n",n);
    }
    return 0;
}
