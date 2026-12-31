; Таблица одного кадра: первая строка прерывания, затем (VPAGE, строка).
; VPAGE фиксируется на начале следующей строки. У 360x288 видимое поле
; начинается на строке 32, поэтому ставим прерывание строкой раньше.
; Вложенных вызовов звука, ввода и DMA в RasterIRQ нет.
RasterTop equ 32
RasterIRQ
    push hl
    ld hl,(RasterCursor)
    ld bc,VPAGE
    ld a,(hl)
    out (c),a
    inc hl
    ld a,(hl)
    inc hl
    ld b,high VSINTL
    out (c),a
    inc b
    ld a,(hl)
    out (c),a
    inc hl
    ld (RasterCursor),hl
    ld a,(hl)
    ld (RasterActive),a
    pop hl
    pop bc
    pop af
    ei
    reti

; Вызывается только из кадрового обработчика. Активная таблица меняется
; вместе с текстовым экраном, никогда посреди прохода луча.
RasterArm
    ld hl,(RasterFront)
    ld a,h
    or l
    ret z
    ld bc,VSINTL
    ld a,(hl)
    out (c),a
    inc hl
    inc b
    ld a,(hl)
    out (c),a
    inc hl
    ld (RasterCursor),hl
    ld a,(hl)
    ld (RasterActive),a
    ret

; PUSH под DI должен завершиться до первой растровой подмены шрифта.
; В начале кадра известны скрытая страница и раскладка прошлого кадра.
ScopePrepared db 0
ScopePrepare
    xor a
    ld (ScopePrepared),a
    ld a,(AY_FX_Mask)
    or a
    ret nz
    ld a,(ScopeValid)
    or a
    ret z
    call ScopePump
    ld (ScopePrepared),a
    ret

; A=раскладка 1..4 или 0 (обычный текст). Возвращает A=раскладка
; при полном ответе, иначе 0. Базовая текстовая страница не изменяется.
ScopePump
    ld (ScopeWanted),a
    xor a
    ld (ScopeValid),a
    ld hl,0
    ld (RasterPending),hl
    ld a,(ScopeWanted)
    or a
    ret z
    cp FontScope6+1
    jp nc,.off
    ld a,(PlayState)
    cp PS_PLAYING
    jp nz,.off
    ld a,(Format)
    call IsAY
    jp nz,.off
    ld a,(BackPage)
    cp PAGE_TEXT
    ld a,PAGE_WAVE_A
    jr z,.base
    ld a,PAGE_WAVE_B
.base
    ld (ScopeBase),a
    ld a,(AY_FX_Mask)
    or a
    jr nz,.rp
    ld a,(ScopePrepared)
    ld hl,ScopeWanted
    cp (hl)
    jr z,.prepared
    SETPAGE1 PAGE_PLAYER
    call LocalScope
    RESTPAGE1
.prepared
    ld a,(ScopeWanted)
    ld (ScopeValid),a
    jr .plan
.rp
    SETPAGE1 PAGE_PLAYER
    call Backend_Scope
    RESTPAGE1
    ld a,(ScopeValid)
    or a
    ret z
.plan
    ld hl,RasterA
    ld a,(BackPage)
    cp PAGE_TEXT
    jr z,.side
    ld hl,RasterB
.side
    ld a,(AY_FX_Mask)
    or a
    jr nz,.rpPlan
    ld a,(ScopeValid)
    cp FontScope3
    jr c,.ready
    ld de,Local3-RasterA
    add hl,de
    cp FontScope6
    jr nz,.ready
    ld de,Local6-Local3
    add hl,de
    jr .ready
.rpPlan
    ld a,(ScopeValid)
    cp FontScope3
    jr c,.ready
    ld de,Raster3-RasterA
    add hl,de
    cp FontScope6
    jr nz,.ready
    ld de,Raster6-Raster3
    add hl,de
.ready
    ld (RasterPending),hl
    ld a,(ScopeValid)
    ret
.off
    xor a
    ret

    macro SplitRow row
    dw RasterTop+CellHeight*(row)-1
    endm
    macro FontRows base,first,count,offset
    SplitRow first
    dup count,i
    db base+WavePageStep*(offset+i)
    SplitRow first+WavePairRows*(i+1)
    edup
    endm

    macro FontPlan base,normal
    FontRows base,TrackerWaveY,TrackerBands,0
    db normal
    dw 0
    db 0
    FontRows base,ScopeSingleY,ScopeBands,0
    db normal
    dw 0
    db 0
    FontRows base,ScopeUpperY,ScopeHalfBands,0
    db normal
    FontRows base,ScopeLowerY,ScopeHalfBands,ScopeHalfBands
    db normal
    dw 0
    db 0
    FontRows base,LocalSingleY,TrackerBands,0
    db normal
    dw 0
    db 0
    FontRows base,LocalUpperY,TrackerBands,0
    db normal
    FontRows base,LocalLowerY,TrackerBands,TrackerBands
    db normal
    dw 0
    db 0
    endm
RasterA
    FontPlan PAGE_WAVE_A,PAGE_TEXT
Raster3 equ RasterA+2+3*(TrackerBands+1)+1
Raster6 equ Raster3+2+3*(ScopeBands+1)+1
Local3 equ Raster6+2+3*(ScopeBands+2)+1
Local6 equ Local3+2+3*(TrackerBands+1)+1
RasterB
    FontPlan PAGE_WAVE_B,PAGE_TEXT_B
