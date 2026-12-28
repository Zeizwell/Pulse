// Single-chip AY plugins use the same reference harness. Reference images
// live outside the project. A record is a LE16 length + UTF16-LE path.
static void checkAYText(word addr,const byte *src,int size){
    byte expected[64]={0};
    int used=0;
    for(int i=0;i<size && src[i];i++){
        byte c=src[i];
        if(c<32 || c==127)c=32;
        if(used || c!=32)expected[used++]=c;
    }
    while(used && expected[used-1]==32)expected[--used]=0;
    for(int i=0;i<=used;i++)REQUIRE(RdZ80(addr+i)==expected[i]);
}

static void checkAYMetadata(const byte *song,int n,const char *ext){
    const byte *title=NULL,*author=NULL;
    int len=0;
    if(!strcmp(ext,"PSC")){
        title=song+25;author=song+49;len=20;
    }else if(!strcmp(ext,"PT1")){
        title=song+69;len=30;
    }else if(!strcmp(ext,"STP")){
        if(n>=63 && song[1]+256*song[2]>=63 && !memcmp(song+10,"KSA SOFTWARE COMPILATION OF ",28)){
            title=song+38;len=25;
        }
    }else if(!strcmp(ext,"ASC") || !strcmp(ext,"AS0")){
        int h=!strcmp(ext,"ASC")?9:8;
        int pos=h+song[h-1];
        if(n>=pos+63 && !memcmp(song+pos,"ASM COMPILATION OF ",19)){
            title=song+pos+19;len=44;
            if(!memcmp(title+20," BY ",4)){author=title+24;len=20;}
        }
    }else return;
    checkAYText(cpu.IX.W,title,len);
    checkAYText(cpu.BC.W,author,author?20:0);
}

static void checkSingleAY(const char *listPath,const char *basePT,const char *ext,const char *image,int imageSize,int entry,int limit){
    REQUIRE(image);
    memset(mem[0xd3],0,16384);
    FILE *list=fopen(listPath,"rb");REQUIRE(list);
    unsigned short size;
    int files=0,ok=0,total=0,errors=0,peakT=0;

    unsigned char *song=card+834*512;
    memset(card,0,sizeof card);disk(basePT);
    memcpy(card+833*512+8,ext,3);
    for(int i=0;i<32;i++)put32(card+33*512+(3+i)*4,4+i);
    put32(card+33*512+35*4,0xfffffff);
    while(fread(&size,2,1,list)){
        wchar_t path[1024];REQUIRE(size<1024&&fread(path,2,size,list)==size);path[size]=0;
        FILE *music=_wfopen(path,L"rb");REQUIRE(music);
        int capacity=limit<0?16384:16384-imageSize;
        int n=(int)fread(song,1,capacity+1,music);fclose(music);
        REQUIRE(n>=27&&n<=capacity);
        files++;put32(card+833*512+28,n);
        int dual=imageSize==1348 && !memcmp(song+n-4,"02TS",4);
        chips=2;
        REQUIRE(api(6,0)==0);
        int rc=api(5,0);
        if(rc){if(files-ok<=12)printf("%s reject %d code %d stage %d\n",ext,files,rc,mem[0][0x30ed]);continue;}
        ok++;
        REQUIRE(api(34,0)==0 && RdZ80(cpu.HL.W)==3+dual*3);
        checkAYMetadata(song,n,ext);
        unsigned duration=read24(cpu.HL.W+6);
        if(imageSize==1172){
            int pos=song[0]+256*song[1],patterns=song[6]+256*song[7];
            int orders=0,distinct=0;
            byte seen[256]={0};
            while(pos+1<n && song[pos]!=255){
                int pattern=song[pos];
                REQUIRE(RdZ80(cpu.HL.W+16+orders)==pattern);
                distinct+=!seen[pattern];seen[pattern]=1;
                orders++;pos+=2;
            }
            REQUIRE(pos+1<n && orders==RdZ80(cpu.HL.W+1) && distinct==RdZ80(cpu.HL.W+2));
            REQUIRE(RdZ80(cpu.HL.W+4)==(song[pos+1]==255?0:song[pos+1]));
            REQUIRE(RdZ80(cpu.HL.W+3)==song[patterns+7*RdZ80(cpu.HL.W+16)]);
        }
        REQUIRE(duration && duration<1000000);
        if(limit<0)continue;
        REQUIRE(api(1,0)==0);
        REQUIRE(api(34,0)==0);
        checkAYMetadata(song,n,ext);
        bank(0xd0,image);
        int first=dual?song[n-12]+256*song[n-11]:n;
        memcpy(mem[0xd0]+imageSize,song,first);
        if(!strcmp(ext,"AS0")){
            unsigned char *p=mem[0xd0]+imageSize;
            REQUIRE(n+imageSize<16384);
            memmove(p+2,p+1,n-1);
            p[1]=0;
            for(int i=2;i<=6;i+=2)if(!++p[i])++p[i+1];
        }
        if(dual){
            REQUIRE(first>0 && first<n-16);
            bank(0xd1,image);
            memcpy(mem[0xd1]+imageSize,song+first,n-16-first);
            stReference(0xc000,0xd1,1);
        }
        if(imageSize==1896 && !song[9])mem[0xd0][imageSize+9]=(n-song[3]-256*song[4])/2;
        if(imageSize==1896)cpu.IX.W=0; // R6 is undefined before the first noise command
        // Loading a song can reuse D3. Restore the reference zero page for unset ornaments.
        if(imageSize==1297)memset(mem[0xd3],0,16384);
        stReference(0xc000,0xd0,0);
        frame();
        unsigned ticks=duration;
        if(limit && ticks>limit)ticks=limit;
        for(unsigned t=0;t<ticks;t++){
            byte ref[64];int count;
            compareFT=2;ftCount=0;
            stReference(entry,0xd0,0);
            if(dual)stReference(entry,0xd1,1);
            count=ftCount;memcpy(ref,ftWrites,count);

            ftCount=0;frame();compareFT=0;
            if(audioT>peakT)peakT=audioT;
            // PT1 computes silent tone periods from caller DE until a sample starts.
            if(imageSize==1734 && count==ftCount){
                for(int i=0;i<count;i+=2){
                    if(ref[i]>=6 || ref[i]!=ftWrites[i])continue;
                    for(int j=0;j<count;j+=2)
                        if(ref[j]==8+ref[i]/2 && !ref[j+1] && !ftWrites[j+1])
                            ref[i+1]=ftWrites[i+1];
                }
            }
            if(count!=ftCount || memcmp(ref,ftWrites,count)){
                int j=0;while(j<count&&j<ftCount&&ref[j]==ftWrites[j])j++;
                if(++errors<=10){
                    int reg=j<count?ref[j&~1]:ftWrites[j&~1];
                    printf("%s mismatch file %d tick %u reg %d ref %d got %d (%ls)\n",
                           ext,files,t,reg,j<count?ref[j]:-1,j<ftCount?ftWrites[j]:-1,path);
                }
                break;
            }
            total++;
            if(t==(imageSize==1896?song[0]+2:imageSize==2987?2:imageSize==1734?song[0]-1:0)){
                cpu.DE.W=0;
                REQUIRE(api(33,0)==0 && cpu.DE.W==read24(cpu.HL.W)%65536 && RdZ80(cpu.HL.W+2)==3+dual*3);

                REQUIRE(RdZ80(cpu.HL.W+8)==0 && RdZ80(cpu.HL.W+10)==0);
                if(imageSize==1297){
                    for(int ch=0;ch<3;ch++){
                        word cell=cpu.HL.W+8+32*ch;
                        REQUIRE(!RdZ80(cell) && !RdZ80(cell+1) && !RdZ80(cell+2) && RdZ80(cell+3)==1);
                    }
                }
                if(imageSize==1172){
                    int pattern=song[song[0]+256*song[1]];
                    int speed=song[song[6]+256*song[7]+7*pattern];
                    for(int ch=0;ch<3;ch++){
                        word cell=cpu.HL.W+8+32*ch;
                        REQUIRE(!RdZ80(cell) && RdZ80(cell+1)==pattern && !RdZ80(cell+2) && RdZ80(cell+3)==speed);
                    }
                }
            }
        }
        if(!errors && ticks==duration){
            frame();REQUIRE(api(0,0)==1);
            cpu.DE.W=0;REQUIRE(api(35,0)==0 && cpu.DE.W==1);
        }
        REQUIRE(api(2,0)==0);
    }
    fclose(list);

    printf("%s %d/%d loaded, compared %d ticks, mismatches %d, peak %d T\n",ext,ok,files,total,errors,peakT);
    REQUIRE(ok && ok==files && !errors);
    memset(card,0,sizeof card);disk(basePT);
}
