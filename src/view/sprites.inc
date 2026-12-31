; Блок SFILE в RAM вида. Размеры в тайлах минус один, сдвиг на бит.
    align 2
Tr_SAT
    dup TR_COUNT, i
    db TR_Y,#22,TR_X+i*TR_STEP,2,0,TR_PALETTE<<4
    edup
Tr_LogoSAT
    db LOGO_Y,#24,LOGO_X,14,0,LOGO_PALETTE<<4
    db LOGO_Y,#24,LOGO_X+64,14,8,LOGO_PALETTE<<4
Tr_EndSAT
    assert Tr_EndSAT-Tr_SAT == (TR_COUNT+2)*6
Tr_Dma
    db #1a,low (Tr_SAT-ViewBase),#1b,high (Tr_SAT-ViewBase),#1c,PAGE_VIEW
    db #1d,0,#1e,0,#1f,0,#26,(Tr_EndSAT-Tr_SAT)/2-1,#28,0,#27,#85,#ff
LogoMap
    db 0,4,9,6,10,10,11,15,15,7,3,11,14,13,11,15
Tr_Logo
    ; Keep the original pixels left-aligned beside the controls.
    dup LogoHeight,line
    ds LogoPadLeft,0
    incbin "assets/logo.4bpp",line*LogoRowBytes+LogoWordX/2,LogoWordBytes
    org $-LogoWordBytes
    dup LogoWordBytes
    db ({b LogoMap+({b $}>>4)}<<4)|{b LogoMap+({b $}&15)}
    edup
    ds LogoPadRight,0
    edup
    assert $-Tr_Logo == 128*24/2
