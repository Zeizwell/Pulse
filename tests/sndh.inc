// Minimal RP-AY port model. Check the packet bytes produced by Z80, including the tail.
static byte sndTestFrame=50,sndTestVolume=9;
static int sndActive,sndN,sndIndex,sndOffset,sndSlots,sndState,sndFault;
static byte sndPacket[520],sndReply[514],sndSong;
static void sndPort(byte v){
    if(reg==0xc1){
        REQUIRE(sndN<520);
        sndPacket[sndN++]=v;
        return;
    }
    if(reg!=0xc0||v!=128)return;
    byte *p=sndPacket;
    REQUIRE(sndN==3+p[1]+256*p[2]);
    memset(sndReply,0,sizeof sndReply);sndIndex=0;
    sndReply[0]=1;
    switch(p[0]){
    case 0x80:
        REQUIRE(sndN==12);
        if(!memcmp(p+3,"SNDH",4)){
            REQUIRE(!sndSlots);
            sndOffset=0;sndSlots=1;sndReply[2]=1;
        }else{
            REQUIRE(sndSlots==1&&!memcmp(p+3,"STAT",4)&&p[7]==48);
            if(sndFault!=1)sndReply[2]=sndSlots=2;
        }
        break;
    case 0x81:
        REQUIRE(sndN>8&&p[3]==1&&p[4]+256*p[5]+65536*p[6]==sndOffset&&!p[7]);
        REQUIRE(!memcmp(p+8,card+834*512+sndOffset,sndN-8));
        sndOffset+=sndN-8;sndReply[0]=0;break;
    case 0x84:
        REQUIRE(sndSlots&&p[3]==sndSlots);
        sndSlots--;sndReply[0]=0;break;
    case 0x91:
        REQUIRE(sndN==11&&p[3]==1&&p[5]==1&&p[6]==2);
        if(p[4]==1){sndState=1;sndSong=p[7]?p[7]:1;}
        else if(p[4]==2)sndState=0;
        else {REQUIRE(p[4]==3);sndState=1+p[7];}
        break;
    case 0x82:
        REQUIRE(sndN==10&&p[3]==2&&p[8]==48&&sndSlots==2);
        sndReply[0]=sndFault==3?31:48;sndReply[2]=sndTestFrame;sndReply[6]=200;
        sndReply[10]=sndSong;sndReply[11]=3;sndReply[14]=0x10;sndReply[15]=0x27;sndReply[34]=0xab;sndReply[42]=sndTestVolume;sndReply[48]=89;sndReply[49]=77;break;
    case 0xa1:
        sndReply[0]=(byte)sprintf((char*)sndReply+2,"player: open 3 ms\nArtist - Track, song %d of 3\n",sndSong);
        if(sndFault==4){sndReply[0]=1;sndReply[1]=2;}
        break;
    case 0xa0:sndReply[0]=7;sndReply[2]=sndFault==2?3:1;sndReply[3]=25;break;
    case 0xc0:REQUIRE(!p[3]&&!sndState);break;
    default: REQUIRE(0);
    }
    sndN=0;
}
