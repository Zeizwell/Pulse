// Read-only SPI fixture. Exercise the assembled SD-ZC port, including CRC,
// independently of the faster sector callback used for the corpus.
static int spiMode, spiUnit, spiCS, spiLen, spiRead, spiSize, spiFault;
static byte spiCmd[6],spiReply[520];
static void spiWrite(byte port,byte v){
    if(port==0x77){
        REQUIRE(v==3 || v==(spiUnit?11:1));
        spiCS=v!=3;
        spiLen=spiRead=spiSize=0;
        return;
    }
    if(!spiCS || (!spiLen && v==255)) return;
    REQUIRE(spiLen<6);
    spiCmd[spiLen++]=v;
    if(spiLen<6)return;
    unsigned arg=0;
    for(int i=1;i<5;i++)arg=arg*256+spiCmd[i];
    memset(spiReply,0,sizeof spiReply);
    spiSize=1;
    switch(spiCmd[0]&63){
    case 0: REQUIRE(!arg && v==0x95);spiReply[0]=1;break;
    case 8:
        REQUIRE(arg==0x1aa && v==0x87);
        if(spiMode==1){spiReply[0]=5;break;}
        spiReply[0]=1;spiReply[3]=1;spiReply[4]=0xaa;spiSize=5;break;
    case 55:spiReply[0]=1;break;
    case 41:REQUIRE(arg==(spiMode==1?0:0x40000000));break;
    case 58:spiReply[1]=0xc0;spiSize=5;break;
    case 16:REQUIRE(spiMode==1 && arg==512);break;
    case 17:{
        if(spiMode==1){REQUIRE(!(arg&511));arg>>=9;}
        REQUIRE(arg<8192);
        spiReply[1]=255;spiReply[2]=0xfe;
        memcpy(spiReply+3,card+512*arg,512);
        unsigned short crc=0;
        for(int i=3;i<515;i++){
            crc^=spiReply[i]<<8;
            for(int k=0;k<8;k++)crc=(crc<<1)^((crc&0x8000)?0x1021:0);
        }
        spiReply[515]=crc>>8;spiReply[516]=(byte)crc^spiFault;spiSize=517;
        break;
    }
    default:REQUIRE(0);
    }
}
