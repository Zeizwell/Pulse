    ds #38,0
    jp Interrupt
    ds #66-$,0
    retn
Interrupt
    push af
    push bc
    ld a,(RasterActive)
    or a
    jp nz,RasterIRQ
    ; Сохранить цвет прерванного блока при переходе через границу кадра.
    ld a,(BorderColor)
    push af
    ld a,ProfAY
    call BorderMark
    ; Output AY before variable-length video and input work.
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
    call IsAY
    jr nz,.input
    SETPAGE1 PAGE_AY
    SETPAGE2 PAGE_AY+1
    SETPAGE3 PAGE_AY+2
    call AY_TICK
    ld a,(DirIO)
    or a
    call nz,DirectoryPump
    RESTPAGE3
    RESTPAGE2
    RESTPAGE1
.input
    FRAME_MARK ProfInput
    ld a,(PendingPage)
    or a
    jr z,.noFlip
    ld hl,(RasterPending)
    ld (RasterFront),hl
    ld (Scr_Show_Pg),a
    ld bc,VPAGE
    out (c),a
    xor 2
    ld (BackPage),a
    xor a
    ld (PendingPage),a
.noFlip
    call RasterArm
    ld a,(ThemePending)
    or a
    call nz,ThemeCommit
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
    pop af
    call BorderMark
    pop bc
    pop af
    ei
    reti

; Already inside IRQ with AY banks mapped. Both PT formats use the same queue.
DirectoryPump
    ld a,(PlayState)
    cp PS_PLAYING
    ret nz
    ld a,(Format)
    cp FMT_PT3
    jp z,PT3PrepareLocked
    cp FMT_PT2
    ret nz
    jp PT3PrepareLocked

; TS-Conf BORDER принимает полный индекс CRAM. В простое цвет фона текста.
BorderMark
    push bc
    ld b,a
    ld a,(ProfileEnabled)
    or a
    jr z,.off
    ld a,b
    ld (BorderColor),a
    or PALET_NUM*16
    ld bc,BORDER
    out (c),a
.off
    pop bc
    ret

Present
    ld (PendingPage),a
    ret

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
    xor a
    ld bc,VSINTL
    out (c),a
    inc b
    out (c),a
    ld a,2
    ld bc,HSINT
    out (c),a
    ld a,PAGE_TEXT_B
    ld (BackPage),a
    call Font2_Init
    ld hl,180
    ld de,144
    call Init_Mouse_Sprite
    call Input_Init
    MAPPAGE 1,PAGE_VIEW
    call ThemeLoad
    di
    ld hl,TextDMA
    call set_ports_int
    call Spr_Pal_Set
    ld hl,Tr_ColorsDMA
    call set_ports_int
    ei
    ld hl,Backend_Detect
    call Backend_Call
    call #4000
.loop
    ld a,(SV_FRAMES)
    ld b,a
.waitFrame
    halt
    ld a,(SV_FRAMES)
    cp b
    jr z,.waitFrame
    call FrameWork
    jr .loop
FrameWork
    FRAME_MARK ProfPump
    call PlayerPump
    FRAME_MARK ProfEvents
    call ViewDispatch
    FRAME_MARK ProfPump
    call PlayerPump
    FRAME_MARK ProfIdle
    ret

    include "src/core/raster.asm"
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
    ld a,(PlayState)
    cp PS_LOADING
    jp z,CancelLoad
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
    ld a,(Source)
    cp 2
    ld hl,(DirTotal)
    jr nz,.count
    ld a,(DirCount)
    ld l,a
    ld h,0
.count
    ld a,h
    or a
    ld a,l
    ret z
    ld a,255
    ret

    include "src/core/views.asm"
    include "src/core/ayquery.asm"
Probe
    ld a,(PlayState)
    or a
    ld a,ERR_BUSY
    ret nz
    xor a
    ld (DirCount),a
    ld hl,0
    ld (DirTotal),hl
    ld (Source),a
    ld hl,Backend_Detect
    call Backend_Call
    xor a
    ret
GetCards
    ld hl,Cards
    xor a
    ret

    include "src/core/events.asm"
    include "src/core/row.asm"
    define PT_RESIDENT
    include "src/player/pt_player.asm"
    undefine PT_RESIDENT
    include "src/core/ay.asm"
    include "src/core/files.asm"
    include "src/core/native.asm"
    include "src/ts/dma.asm"
    include "src/ts/screen.asm"
    include "src/ts/text.asm"
    include "src/ts/prim.asm"
    include "src/ts/fields.asm"
    include "src/ts/sprites.asm"
    include "src/ts/mouse.asm"
    include "src/ts/input.asm"
    include "src/ts/diskcall.asm"

    align 2
TextPalette
    ThemeText
    assert $-TextPalette == 32
TextDMA
    db high DMASADDRL,low TextPalette,high DMASADDRH,high TextPalette,high DMASADDRX,PAGE_CORE0
    db high DMADADDRL,(PALET_NUM*32)&255,high DMADADDRH,PALET_NUM>>3,high DMADADDRX,0
    db high DMALEN,15,high DMANUM,0,high DMACTR,DMA_RAM_CRAM,#ff

    align 2
Tr_Colors
    ThemeButtons
    ThemeLogo
    assert $-Tr_Colors == 64
Tr_ColorsDMA
    db #1a,low Tr_Colors,#1b,high Tr_Colors,#1c,PAGE_CORE0
    db #1d,low (11*32),#1e,high (11*32),#1f,0,#26,31,#28,0,#27,#84,#ff
; Slots are on the startup page. DMA sees physical RAM regardless of paging.
ThemeSelect
    ld hl,ThemeCount
    ld b,(hl)
    cp b
    jr nc,.query
    ld (ThemeCurrent),a
    add a,high (ThemeSlots-#8000)
    ld (ThemePending),a
.query
    ld hl,ThemeNames
    ld a,(ThemeCurrent)
    ret
ThemeCommit
    ld (ThemeDMA+3),a
    xor a
    ld (ThemePending),a
    ld hl,ThemeDMA
    jp set_ports_int
    assert PALET_NUM == 13 && SPR_PAL == 14
ThemeDMA
    db #1a,0,#1b,0,#1c,PAGE_CORE2
    db #1d,low (11*32),#1e,high (11*32),#1f,0
    db #26,63,#28,0,#27,DMA_RAM_CRAM,#ff
ThemeProgram db 0,"PULSE.SPG",0
ThemeDir db #10,"PULSE",0
ThemeFile db 0,"PULSE.INI",0
