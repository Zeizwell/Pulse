static void checkVTX(const char *listPath,const char *basePT,int ym){
    const char *key=ym?"PULSE_YM_CRC":"PULSE_VTX_CRC";
    FILE *hashes=getenv(key)?fopen(getenv(key),"rb"):NULL;
    REQUIRE(!getenv(key)||hashes);
    memset(mem[0xd3],0,16384);
    FILE *list=fopen(listPath,"rb");REQUIRE(list);
    unsigned short size;
    int files=0,ok=0,errors=0,total=0;

    unsigned char *song=card+834*512;
    memset(card,0,sizeof card);disk(basePT);
    memcpy(card+833*512+8,ym?"YM ":"VTX",3);
    const char *limit=getenv("PULSE_DUMP_LIMIT");
    unsigned ticks=limit?strtoul(limit,NULL,10):0;
    for(int i=0;i<40;i++)put32(card+33*512+(3+i)*4,4+i);
    put32(card+33*512+43*4,0xfffffff);
    while(fread(&size,2,1,list)){
        wchar_t path[1024];REQUIRE(size<1024&&fread(path,2,size,list)==size);path[size]=0;
        FILE *music=_wfopen(path,L"rb");REQUIRE(music);
        int capacity=20480;
        int n=(int)fread(song,1,capacity+1,music);fclose(music);
        REQUIRE(n>=27&&n<=capacity);
        files++;put32(card+833*512+28,n);

        unsigned ref=0,bytes=0,frames=0;
        if(!ym){
            memcpy(&bytes,song+(song[0]>=97?12:10),4);
            frames=bytes/14;
        }
        if(ym && hashes){
            REQUIRE(fread(&frames,4,1,hashes)==1);
            bytes=frames*14;
        }
        if(hashes)REQUIRE(fread(&ref,4,1,hashes)==1);
        chips=2;
        REQUIRE(api(6,0)==0);
        int rc=api(5,0);
        static byte raw[14*65280];
        if(rc){printf("%s reject %d code %d\n",ym?"YM":"VTX",files,rc);errors++;continue;}
        REQUIRE(api(34,0)==0);
        if(ym && !hashes){
            frames=read24(cpu.HL.W+6);bytes=frames*14;
        }
        REQUIRE(frames && bytes<=sizeof raw && read24(cpu.HL.W+6)==frames);
        unsigned pos=0;
        for(unsigned i=0;i<bytes;){
            REQUIRE(pos<29*16384);
            byte *run=&mem[0x23+pos/16384][pos%16384];
            unsigned len=1+run[0];
            REQUIRE(len<=frames-i%frames);
            memset(raw+i,run[1],len);
            pos+=2;i+=len;
        }
        if(hashes){
            unsigned h=2166136261u;
            for(unsigned i=0;i<bytes;i++)h=(h^raw[i])*16777619u;
            REQUIRE(h==ref);
        }
        unsigned hz=ym?RdZ80(cpu.HL.W+5):song[9],phase=50-hz;
        REQUIRE(api(1,0)==0);
        REQUIRE(hz && hz<=50);
        unsigned end=ticks && ticks<frames?ticks:frames;
        for(unsigned t=0;t<end;t++){
            do {
                ftCount=0;compareFT=1;frame();compareFT=0;
                phase+=hz;
                if(phase<50)REQUIRE(!ftCount);
            } while(phase<50);
            phase-=50;
            int k=0;
            for(unsigned r=0;r<14;r++){
                unsigned i=r*frames+t;
                byte val=raw[i];
                if(r==13 && val==255)continue;
                if(ftCount<k+2 || ftWrites[k]!=r || ftWrites[k+1]!=val)printf("VTX file %d tick %u reg %u expect %u got %u=%u count %d\n",files,t,r,val,ftWrites[k],ftWrites[k+1],ftCount);
                REQUIRE(ftCount>=k+2 && ftWrites[k]==r && ftWrites[k+1]==val);
                k+=2;
            }
            REQUIRE(ftCount==k);
            total++;
            if(!t){
                cpu.DE.W=0;
                REQUIRE(api(33,0)==0 && cpu.DE.W==1 && RdZ80(cpu.HL.W+2)==3);
            }
        }
        if(end==frames){
            frame();
            cpu.DE.W=0;
            REQUIRE(api(35,0)==0 && cpu.DE.W==1);
        }
        ok++;
    }
    REQUIRE(api(6,0)==0);
    put32(card+833*512+28,18);
    REQUIRE(api(5,0)==3);
    fclose(list);
    if(hashes)fclose(hashes);
    printf("%s %d/%d, errors %d, frames %d\n",ym?"YM":"VTX",ok,files,errors,total);
    REQUIRE(ok && !errors);
}
