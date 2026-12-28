// Optional local STC corpus. No module data or reference ROM is included.
static void stReference(int addr,int bankNo,int slot){
    // Before a sample is selected the old binary uses pointer 0.
    // Give it a private zero page instead of interpreting Pulse code as audio.
    page[0]=0xd3;
    page[3]=(byte)bankNo;
    chip=(byte)slot;
    cpu.SP.W=0x3ffe;WrZ80(0x3ffe,0);WrZ80(0x3fff,0x3e);
    cpu.PC.W=addr;
    for(int i=0;i<100000 && cpu.PC.W!=0x3e00;i++)ExecZ80(&cpu,1);
    REQUIRE(cpu.PC.W==0x3e00 && cpu.SP.W==0x4000);
    page[0]=0;page[3]=3;chip=0;
}
static void checkSoundTracker(const char *listPath,const char *basePT){
    memset(mem[0xd3],0,16384);
    FILE *list=fopen(listPath,"rb");REQUIRE(list);
    unsigned short size;
    int muted=0;int files=0,ok=0,ts=0,total=0,errors=0,peakT=0;
    int limit=getenv("PULSE_STC_LIMIT")?atoi(getenv("PULSE_STC_LIMIT")):0;
    unsigned char *song=card+834*512;
    memset(card,0,sizeof card);disk(basePT);
    memcpy(card+833*512+8,"STC",3);
    for(int i=0;i<32;i++)put32(card+33*512+(3+i)*4,4+i);
    put32(card+33*512+35*4,0xfffffff);
    while(fread(&size,2,1,list)){
        wchar_t path[1024];REQUIRE(size<1024&&fread(path,2,size,list)==size);path[size]=0;
        FILE *music=_wfopen(path,L"rb");REQUIRE(music);
        int n=(int)fread(song,1,15301,music);fclose(music);
        REQUIRE(n>=27&&n<=15300);
        files++;put32(card+833*512+28,n);
        int dual=!memcmp(song+n-4,"02TS",4);
        if(dual){
            // Simulate a single AY in the capability snapshot. Probe requires idle.
            byte caps=mem[0][0x3002];
            mem[0][0x3002]=(caps&~48)|16;
            REQUIRE(api(6,0)==0 && api(5,0)==9);
            mem[0][0x3002]=caps;
        }
        chips=2;
        REQUIRE(api(6,0)==0);
        int rc=api(5,0);
        if(rc){if(files-ok<=12)printf("STC reject %d code %d stage %d\n",files,rc,mem[0][0x30ed]);continue;}
        ok++;ts+=dual;
        REQUIRE(api(34,0)==0 && RdZ80(cpu.HL.W)==3+3*dual);
        unsigned duration=read24(cpu.HL.W+6);
        REQUIRE(duration && duration<1000000);
        if(limit<0)continue;
        REQUIRE(api(1,0)==0);
        for(int slot=0;slot<=dual;slot++){
            int first=dual?song[n-12]+256*song[n-11]:n;
            int len=slot?n-16-first:first;
            bank(0xd0+slot,getenv("PULSE_STC_REF"));
            memcpy(mem[0xd0+slot]+1084,song+(slot?first:0),len);
            stReference(0xc000,0xd0+slot,slot);
        }
        frame();
        unsigned ticks=duration;
        if(limit && ticks>limit)ticks=limit;
        for(unsigned t=0;t<ticks;t++){
            byte ref[64];int count;
            compareFT=2;ftCount=0;
            for(int slot=0;slot<=dual;slot++)stReference(0xc006,0xd0+slot,slot);
            count=ftCount;memcpy(ref,ftWrites,count);
            ftCount=0;frame();compareFT=0;
            if(audioT>peakT)peakT=audioT;
            // The original uses stale C for a stopped A. Count differences
            // separately only for A mixer bits while both DACs are silent.
            for(int k=0;k<count && k<ftCount;k+=2){
                int slot=ref[k]>>4;
                if((ref[k]&15)==7 && !mem[0xd0+slot][0xa9] && mem[0xd0+slot][0x8b]==255 && !mem[0][0x3078+14*slot+8]){
                    if((ref[k+1]^ftWrites[k+1])&9)muted++;
                    ref[k+1]=(ref[k+1]&~9)|(ftWrites[k+1]&9);}
            }
            if(count!=ftCount || memcmp(ref,ftWrites,count)){
                int j=0;while(j<count&&j<ftCount&&ref[j]==ftWrites[j])j++;
                if(++errors<=10)printf("STC mismatch file %d tick %u reg %d ref %d got %d\n",files,t,ref[j&~1],ref[j],ftWrites[j]);
                break;
            }
            total++;
            if(t==0){
                cpu.DE.W=0;
                REQUIRE(api(33,0)==0 && cpu.DE.W==read24(cpu.HL.W)%65536 && RdZ80(cpu.HL.W+2)==3+3*dual);
                REQUIRE(RdZ80(cpu.HL.W+8)==0 && RdZ80(cpu.HL.W+10)==0);
            }
        }
        if(!errors && ticks==duration){
            frame();REQUIRE(api(0,0)==1);
            cpu.DE.W=0;REQUIRE(api(35,0)==0 && cpu.DE.W==1);
        }
        REQUIRE(api(2,0)==0);
    }
    fclose(list);
    printf("STC muted A mixer differences %d\n",muted);
    printf("STC %d/%d loaded, TS %d, compared %d ticks, mismatches %d, peak %d T\n",ok,files,ts,total,errors,peakT);
    REQUIRE(ok && !errors);
    memset(card,0,sizeof card);disk(basePT);
}
