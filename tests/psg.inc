static void checkPSG(const char *paths,const char *pt){
    FILE *list=fopen(paths,"rb");REQUIRE(list);
    memset(card,0,sizeof card);disk(pt);
    byte *dir=card+833*512,*song=dir+512;
    memcpy(dir+8,"PSG",3);
    for(int i=3;i<963;i++)put32(card+33*512+4*i,i+1);
    put32(card+33*512+4*963,0xfffffff);
    unsigned short len;
    unsigned files=0,large=0,total=0,full=0;
    while(fread(&len,2,1,list)){
        wchar_t path[1024];REQUIRE(len<1024&&fread(path,2,len,list)==len);path[len]=0;
        FILE *f=_wfopen(path,L"rb");REQUIRE(f);
        unsigned n=(unsigned)fread(song,1,491521,f);fclose(f);
        put32(dir+28,n);
        REQUIRE(!api(6,0));
        int rc=api(5,0);
        if(n>491520){REQUIRE(rc==4);large++;continue;}
        if(rc)printf("PSG file %u size %u rc %d\n",files+1,n,rc);
        REQUIRE(!rc&&!api(34,0));
        for(unsigned off=0;off<65536 && off+32<=n;off=off?off+16384:16368){
            cpu.HL.W=off;cpu.BC.B.h=32;
            REQUIRE(!api(32,0)&&cpu.BC.B.h==32);
            for(unsigned j=0;j<32;j++)REQUIRE(RdZ80(cpu.HL.W+j)==song[off+j]);
        }
        unsigned frames=song[16]<16;
        for(unsigned i=16;i<n;){
            unsigned cmd=song[i++];
            if(cmd==253)break;
            if(cmd==255)frames++;
            else if(cmd==254)frames+=4*song[i++];
            else i++;
        }
        REQUIRE(!api(34,0)&&read24(cpu.HL.W+6)==frames);
        REQUIRE(!api(1,0));
        unsigned limit=64;
        if(n>262144 || (!full && n>65536))limit=frames;
        if(getenv("PULSE_DUMP_LIMIT"))limit=strtoul(getenv("PULSE_DUMP_LIMIT"),NULL,10);
        if(!limit||limit>frames)limit=frames;
        unsigned i=16,time=0;
        for(unsigned t=1;t<=limit;t++){
            ftCount=0;compareFT=1;frame();compareFT=0;
            int k=0;
            while(i<n && time<=t){
                unsigned cmd=song[i++];
                if(cmd==253){i=n;break;}
                if(cmd==255){time++;continue;}
                unsigned v=song[i++];
                if(cmd==254){time+=4*v;continue;}
                if(!time)time=1;
                if(cmd>=14)continue;
                REQUIRE(time==t&&k+2<=ftCount&&ftWrites[k]==cmd&&ftWrites[k+1]==v);
                k+=2;
            }
            REQUIRE(k==ftCount);
            if(t==1){cpu.DE.W=0;REQUIRE(!api(33,0)&&cpu.DE.W==1&&RdZ80(cpu.HL.W+2)==3);}
        }
        if(limit==frames){
            frame();cpu.DE.W=0;REQUIRE(!api(35,0)&&cpu.DE.W==1);full++;
        }
        total+=limit;files++;
    }
    fclose(list);
    REQUIRE(!api(6,0));
    put32(dir+28,18);song[16]=255;song[17]=8;
    REQUIRE(api(5,0)==3);
    song[17]=254;REQUIRE(api(5,0)==3);
    // The long contiguous PSG chain overlaps the menu and INI fixtures.
    memset(card,0,sizeof card);disk(pt);
    printf("PSG %u files, %u large, %u ticks, %u complete\n",files,large,total,full);
}
