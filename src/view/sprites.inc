; Блок SFILE в RAM вида. Размеры в тайлах минус один, сдвиг на бит.
    align 2
Tr_SAT
    dup TR_COUNT, i
    db TR_Y,#22,TR_X+i*TR_STEP,2,0,TR_PALETTE<<4
    edup
Tr_LogoSAT
    db LOGO_Y,#24,LOGO_X,14,0,(TR_PALETTE+1)<<4
    db LOGO_Y,#24,LOGO_X+64,14,8,(TR_PALETTE+1)<<4
; После логотипа свободны строки 24..63. Бит 0 байта размера X = X8.
EdgeTile equ 3*64
DriveTile equ EdgeTile+12
FilterTile equ DriveTile+5
PressedOffset equ 12
Tr_PathSAT
    dup 2,i
    db 32,#22,low (FileX*4+i*48),11,EdgeTile+i*6,TR_PALETTE<<4
    edup
Tr_DriveSAT
    db 47,#22,low (DriveX*4),9,DriveTile,TR_PALETTE<<4
Tr_FilterSAT
    db 47,#22,low (FilterX*4),13,FilterTile,TR_PALETTE<<4
Tr_EndSAT
    assert Tr_EndSAT-Tr_SAT == (TR_COUNT+6)*6
Tr_Dma
    db #1a,low (Tr_SAT-#4000),#1b,high (Tr_SAT-#4000),#1c,PAGE_VIEW
    db #1d,0,#1e,0,#1f,0,#26,(Tr_EndSAT-Tr_SAT)/2-1,#28,0,#27,#85,#ff
Tr_ColorsDMA
    db #1a,low (Tr_Colors-#4000),#1b,high (Tr_Colors-#4000),#1c,PAGE_VIEW
    db #1d,low (TR_PALETTE*32),#1e,high (TR_PALETTE*32),#1f,0,#26,31,#28,0,#27,#84,#ff
    align 2
Tr_Colors
    ThemeButtons
    ThemeLogo
    assert $-Tr_Colors == 64
Tr_Logo
    incbin "docs/Pulse-TS/logo.4bpp"
    assert $-Tr_Logo == 128*24/2
Tr_Frames
    incbin "docs/Pulse-TS/buttons.4bpp"
    assert $-Tr_Frames == TR_COUNT*2*16*16/2
