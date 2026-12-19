    ds #38,0
    jp Interrupt
    ds #66-$,0
    retn
Interrupt
    push af
    push bc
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
    RESTPAGE3
    RESTPAGE2
    RESTPAGE1
.input
    FRAME_MARK ProfInput
    ld a,(PendingPage)
    or a
    jr z,.noFlip
    ld (Scr_Show_Pg),a
    ld bc,VPAGE
    out (c),a
    xor 2
    ld (BackPage),a
    xor a
    ld (PendingPage),a
.noFlip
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
    ld a,PAGE_TEXT_B
    ld (BackPage),a
    call Font2_Init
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
    call FrameWork
    jr .loop
FrameWork
    FRAME_MARK ProfPump
    call PlayerPump
    FRAME_MARK ProfEvents
    call ScopePump
    call ViewDispatch
    FRAME_MARK ProfPump
    call PlayerPump
    FRAME_MARK ProfIdle
    ret

; Только основной цикл. На других картах и при остановке нет трафика.
ScopePump
    ld a,(PlayState)
    cp PS_PLAYING
    jr nz,.off
    ld a,(Format)
    call IsAY
    jr nz,.off
    ld a,(AY_FX_Mask)
    or a
    jr z,.off
    ld a,(AyChips)
    cp 2
    jr z,.pump
    ld a,(AY_FX_Mask)
    and 1
    jr z,.off
.pump
    SETPAGE1 PAGE_PLAYER
    call Backend_Scope
    RESTPAGE1
    ret
.off
    xor a
    ld (ScopeValid),a
    ret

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
    ld a,(DirCount)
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
