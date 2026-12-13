    ds #38,0
    jp Interrupt
    ds #66-$,0
    retn
Interrupt
    push af
    push bc
    push de
    push hl
    push ix
    push iy
    ex af,af'
    exx
    push af
    push bc
    push de
    push hl
    ; Только активный AY. Во время INIT / MUTE переключения запрещены.
    ld a,(PlayState)
    cp PS_PLAYING
    jr nz,.input
    ld a,(Format)
    cp FMT_PT3
    jr nz,.input
    SETPAGE1 PAGE_PLAYER
    SETPAGE2 PAGE_MUSIC
    SETPAGE3 PAGE_MUSIC+1
    call Backend_Tick
    RESTPAGE3
    RESTPAGE2
    RESTPAGE1
.input
    call Read_Mouse
    call Read_Input
    pop hl
    pop de
    pop bc
    pop af
    exx
    ex af,af'
    pop iy
    pop ix
    pop hl
    pop de
    pop bc
    pop af
    ei
    reti

Core_Start
    ld bc,CACHECONF
    ld a,CACHE_WIN
    out (c),a
    xor a
    ld hl,SV_PAGES+4
    ld de,SV_PAGES+5
    ld bc,SYS_VARS+#7f-(SV_PAGES+4)
    ld (hl),a
    ldir
    im 1
    ld hl,TextDMA
    call set_ports_int
    call Spr_Pal_Set
    ld hl,180
    ld de,144
    call Init_Mouse_Sprite
    call Input_Init
    MAPPAGE 1,PAGE_VIEW
    ei
    ld hl,Backend_Detect
    call Backend_Call
    call #4000
.loop
    halt
    call #4003
    jr .loop

; Обёртка остаётся в ядре. Стек на #4000 растёт вниз.
Backend_Call
    SETPAGE1 PAGE_PLAYER
    SETPAGE2 PAGE_MUSIC
    SETPAGE3 PAGE_MUSIC+1
    call .run
    ld e,a
    RESTPAGE3
    RESTPAGE2
    RESTPAGE1
    ld a,e
    or a
    ret
.run
    jp (hl)

Check
    ld a,(Caps)
    ld c,a
    ld a,(Format)
    ld b,a
    ld a,(PlayState)
    or a
    ret
Play
    ld hl,Backend_Play
    jp Backend_Call
Stop
    ld hl,Backend_Stop
    jp Backend_Call
Pause
    ld hl,Backend_Pause
    jp Backend_Call
Resume
    ld hl,Backend_Resume
    jp Backend_Call
Version
    ld a,PULSE_VERSION
    ret
Count
    ld a,(DirCount)
    ret

PlayState db PS_EMPTY
Format db FMT_NONE
Caps db 0
Length32 dd 0
    include "src/core/files.asm"
    include "src/ts/dma.asm"
    include "src/ts/sprites.asm"
    include "src/ts/mouse.asm"
    include "src/ts/input.asm"
    include "src/ts/diskcall.asm"

    align 2
TextPalette
    dw #0000,#0008,#2110,#0110,#2108,#4210,#4318,#6318
    dw #0010,#2300,#6208,#2308,#2318,#6108,#4218,#6318
TextDMA
    db high DMASADDRL,low TextPalette,high DMASADDRH,high TextPalette,high DMASADDRX,PAGE_CORE0
    db high DMADADDRL,(PALET_NUM*32)&255,high DMADADDRH,PALET_NUM>>3,high DMADADDRX,0
    db high DMALEN,15,high DMANUM,0,high DMACTR,DMA_RAM_CRAM,#ff
