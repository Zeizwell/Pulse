// Дифференциальный прогон двух двоичных плееров. У исходного PTSPlay
// отдельные 64 КиБ и стек. Сравнение до границы первого цикла, без INIT.
static unsigned refT[100000],refCore[100000],refOne[100000],refTwo[100000];
static word refStart,refOut;
static int refIndex=-1;
static void ref_call(word pc){
    cpu.SP.W=0x3ffe;
    WrZ80(0x3ffe,0);WrZ80(0x3fff,0x3e);
    cpu.PC.W=pc;
    int fuel=3000000;
    unsigned cost=0,begin=0,chipIndex=0;
    word end=0;
    while(cpu.PC.W!=0x3e00 && --fuel){
        if(refIndex>=0){
            if(cpu.PC.W==refStart){
                begin=cost;
                end=RdZ80(cpu.SP.W)+256*RdZ80(cpu.SP.W+1);
            }else if(end && cpu.PC.W==end){
                (chipIndex++ ? refTwo : refOne)[refIndex]=cost-begin;
                end=0;
            }
            if(cpu.PC.W==refOut)refCore[refIndex]=cost;
        }
        cost+=1-ExecZ80(&cpu,1);
    }
    if(refIndex>=0)refT[refIndex]=cost;
    REQUIRE(fuel && cpu.SP.W==0x4000);
}

static void compare_pt3(unsigned n){
    REQUIRE(n>0 && n<100000);
    AyLog *ref=calloc(n,sizeof *ref);REQUIRE(ref);
    Z80 saved=cpu;
    byte old[4];memcpy(old,page,4);
    unsigned len=mem[0][0x300a]+256u*mem[0][0x300b];
    REQUIRE(len>=202 && len<=32768);
    memset(mem[100],0,16384);memset(mem[103],0,16384);
    bank(103,"build/pts_reference.bin");
    for(int i=0;i<4;i++)page[i]=100+i;
    for(unsigned i=0;i<len;i++)WrZ80(0x4000+i,card[834*512+i]);
    byte *footer=card+834*512+len-16;
    int pair=!memcmp(footer+12,"02TS",4);
    WrZ80(0xc00a,pair?16:32);
    ResetZ80(&cpu);
    cpu.HL.W=0x4000;
    cpu.DE.W=pair?0x4000+footer[4]+256*footer[5]:0;
    refMode=1;traceChip=traceReg=0;
    ref_call(0xc003);
    for(unsigned i=0;i<n;i++){
        if(getenv("PULSE_TIMING")){
            if(!i){
                FILE *f=fopen("build/pts_timing.bin","rb");REQUIRE(f);
                REQUIRE(fread(&refStart,2,1,f)==1 && fread(&refOut,2,1,f)==1);
                fclose(f);
            }
            refIndex=i;
        }
        trace=&ref[i];
        ref_call(0xc005);
        REQUIRE(!(RdZ80(0xc00a)&128));
    }
    refIndex=-1;
    trace=NULL;ref_call(0xc005);REQUIRE(RdZ80(0xc00a)&128);
    refMode=0;
    memcpy(page,old,4);cpu=saved;
    FILE *csv=fopen("build/ay-registers.csv","wb");REQUIRE(csv);
    fprintf(csv,"tick,chip,writer,R0,R1,R2,R3,R4,R5,R6,R7,R8,R9,R10,R11,R12,R13,R13writes\n");
    unsigned unusedR6=0,diff=0,trigger[2]={0};
    if(rpRun)rpRun(3000);
    if(n>=1502)viewTrace=calloc(getenv("PULSE_TIMING")?n:1502,sizeof *viewTrace);
    unsigned rpDiff=0;
    traceChip=chip;traceReg=reg;
    for(unsigned t=0;t<n;t++){
        AyLog actual={0};
        AyLog viaDLL={0};
        if(rpRun)rpTrace=&viaDLL;
        trace=&actual;
        frame();
        trace=NULL;
        if(rpTrace){
            collectRP(250);rpTrace=NULL;
            if(memcmp(&viaDLL,&actual,sizeof actual)){
                for(int i=0;i<2;i++)for(int r=0;r<14;r++)
                    if(viaDLL.writes[i][r]!=actual.writes[i][r] || viaDLL.val[i][r]!=actual.val[i][r]){
                        if(rpDiff++<4)printf("AY DIFF DLL tick=%u chip=%d reg=%d expected=%02x x%d received=%02x x%d\n",t,i,r,actual.val[i][r],actual.writes[i][r],viaDLL.val[i][r],viaDLL.writes[i][r]);
                    }
            }
        }
        if(viewTrace && (t<1502 || getenv("PULSE_TIMING")))viewTrace[t]=actual;
        for(int ch=0;ch<(pair?2:mem[0][0x3060]);ch++){
            trigger[ch]+=actual.writes[ch][13];
            for(int w=0;w<2;w++){
                AyLog *v=w?&actual:&ref[t];
                fprintf(csv,"%u,%d,%s",t,ch,w?"Pulse":"PTSPlay");
                for(int r=0;r<14;r++){
                    if(v->writes[ch][r])fprintf(csv,",%02X",v->val[ch][r]);else fputs(",-",csv);
                    if(r<13)REQUIRE(v->writes[ch][r]==1);
                }
                fprintf(csv,",%d\n",v->writes[ch][13]);
            }
            for(int r=0;r<14;r++){
                if(actual.val[ch][r]==ref[t].val[ch][r] && actual.writes[ch][r]==ref[t].writes[ch][r])continue;
                // Сохраняем сырые байты в CSV. В R6 на AY слышны только биты 0..4.
                if(r==6 && actual.writes[ch][r]==ref[t].writes[ch][r] &&
                   !((actual.val[ch][r]^ref[t].val[ch][r])&0x1f)){
                    unusedR6++;
                    continue;
                }
                if(diff++<8)printf("AY DIFF t=%u chip=%d R%d expected=%02X x%d got=%02X x%d\n",t,ch,r,ref[t].val[ch][r],ref[t].writes[ch][r],actual.val[ch][r],actual.writes[ch][r]);
            }
        }
    }
    fclose(csv);free(ref);
    printf("AY TRACE unused R6 differences: %u\n",unusedR6);
    printf("AY TRACE %u ticks differences=%u R13=%u/%u\n",n,diff,trigger[0],trigger[1]);
    if(rpRun)printf("AY TRACE DLL differences=%u\n",rpDiff);
    REQUIRE(!diff && !rpDiff);
    frame();REQUIRE(api(0,0)==1);
    REQUIRE(api(1,0)==0);
}
