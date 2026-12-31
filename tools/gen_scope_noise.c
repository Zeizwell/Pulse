// From Pulse in a VS developer shell:
// cl /O2 /std:c11 /I../Trinity/engine tools/gen_scope_noise.c ../Trinity/engine/ay_scope.c /Fo:build/ /Fe:build/gen_scope_noise.exe
// build\gen_scope_noise.exe
#include <stdio.h>
#include "ay_scope.h"

enum { W=256, HALF=W*2, HEIGHT=28 };

// Use the real FONT renderer twice, carrying the noise state and tone phase.
// R6=1 keeps all 8 sub-samples per pixel. Pulse varies the offset with R6.
static int strip(uint8_t *y, int kind, int volume) {
    ay_scope_t s;
    unsigned half=kind ? kind*4 : 4;
    ay_scope_config_t cfg={W/2,HEIGHT,half,half,AY_SCOPE_FONT,0};
    uint8_t r[14]={0};
    r[6]=1;
    r[7]=kind ? 0 : 1;
    r[8]=volume;
    uint32_t state=0xffff;
    for(int x=0;x<W;x+=W/2){
        cfg.lead=x;
        if(!ay_scope_init(&s,&cfg))return 0;
        state=ay_scope_noise_frame(&s,r[6],state);
        if(!ay_scope_render(&s,r,0,NULL,y+x,W/2))return 0;
    }
    return 1;
}

int main(void) {
    static uint8_t pages[9][16384];
    for(int kind=0;kind<9;kind++)for(int v=0;v<16;v++){
        uint8_t y[W];
        if(!strip(y,kind,v))return 1;
        // RP font_band: join previous Y to current Y at the new X.
        // The local font keeps both glyphs of each column together.
        uint8_t *dst=pages[kind]+v*2*HALF;
        int prev=y[0]+2;
        for(int x=0;x<W;x++){
            int next=y[x]+2, lo=prev<next?prev:next, hi=prev>next?prev:next;
            if(hi>=32)return 1;
            for(int j=lo;j<=hi;j++)
                dst[(j/16)*HALF+(x/8)*16+j%16]|=128u>>(x%8);
            prev=next;
        }
    }
    FILE *out=fopen("assets/noisy_tone.bin","wb");
    if(!out)return 1;
    int ok=fwrite(pages,1,sizeof pages,out)==sizeof pages;
    return fclose(out)!=0 || !ok;
}
