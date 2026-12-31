; AY без RP. В каждой паре строк два глифа столбца лежат подряд.
LocalStride equ 4096+WideStep
LocalTop equ #c000
LocalMid equ LocalTop+LocalStride
LocalBot equ LocalMid+LocalStride
NoiseRange equ (32-WideStep+1)*16
    assert NoiseRange+31 < 256
    assert LocalStride == 4116
    assert TrackerBands == 2

LocalScope
    push ix
    push iy
    ld hl,AyRegs
    ld de,LocalRegs
    ld bc,28
    di
    ldir
    ; R13 может быть #ff на тиках без перезапуска огибающей.
    ld hl,(AyShapes)
    ld a,l
    ld (LocalRegs+13),a
    ld a,h
    ld (LocalRegs+27),a
    ei
    ; Один указатель на чип для всех каналов и обеих половин глифа.
    ld hl,NoisePhase
    ld de,LocalRegs+6
    call LocalNoiseStep
    inc hl
    ld de,LocalRegs+14+6
    call LocalNoiseStep
    ld a,(ScopeWanted)
    cp FontTracker6
    ld a,WideStep
    jr nz,.wide
    ld a,ChannelStep
.wide
    ld (LocalWidth),a
    SETPAGE3 PAGE_MEANDR
    ld a,(ScopeBase)
    inc a
    SETPAGE2 a
    ld iy,LocalRegs
    call LocalGroup
    ld a,(ScopeWanted)
    cp FontScope6
    jr nz,.done
    call LocalNextPage
    ld iy,LocalRegs+14
    call LocalGroup
.done
    RESTPAGE2
    RESTPAGE3
    pop iy
    pop ix
    ret

; Шаг R6 в шестнадцатых долях столбца, 13 позиций для окна в 20 глифов.
LocalNoiseStep
    ld a,(de)
    and 31
    jr nz,.period
    inc a
.period
    neg
    add a,32
    add a,(hl)
    cp NoiseRange
    jr c,.save
    sub NoiseRange
.save
    ld (hl),a
    and #f0
    ld (de),a
    ret

LocalNextPage
    ld a,(SV_PAGES+2)
    add a,WavePageStep
    SWAPPAGE2 a
    ret

LocalGroup
    ld hl,LocalUpper
    ld de,LocalTop
    call LocalPass
    call LocalNextPage
    ld hl,LocalLower
    ld de,LocalBot
LocalPass
    ld (LocalTable),hl
    ld (LocalEdge),de
    ld hl,ScopeGlyphAt
    ld (LocalEnd),hl
    call LocalChip
    ld a,(ScopeWanted)
    cp FontTracker6
    ret nz
    push iy
    ld iy,LocalRegs+14
    call LocalChip
    pop iy
    ret

    macro LocalTone ch
    bit 4,(iy+8+ch)
    jr z,1F
    ld a,(iy+13)
    and 11
    cp 8
    jr z,2F
    cp 10
    jr nz,1F
2   call LocalEnvelope
    jr 4F
1
    ld l,(iy+2*ch)
    ld h,(iy+2*ch+1)
    ld a,h
    and 15
    ld h,a
    ld a,(iy+8+ch)
    and 15
    bit ch+3,(iy+7)
    jr z,3F
    bit ch,(iy+7)
    jr z,5F
    xor a
5   ld de,LocalStride
    set 7,h
    set 6,h
    call LocalChannel
    jr 4F
3   ld c,a
    ld a,PAGE_NOISE
    bit ch,(iy+7)
    jr nz,6F
    ld a,h
    srl a
    add a,PAGE_NOISE+1
6   call LocalNoiseCopy
4
    endm
LocalChip
    LocalTone 0
    LocalTone 1
    LocalTone 2
    ret

; #f100 — длина в байтах, #f200/#f300 — адрес одного периода.
; Пила 8/C и треугольник A/E. У треугольника период вдвое длиннее.
LocalEnvHalf equ 36*16
    assert LocalBot+LocalStride <= #f100
    assert #f400+4*LocalEnvHalf <= #10000
    assert ChannelStep > 8 && WideStep > 8
LocalEnvelope
    ld de,0
    ld l,(iy+11)
    ld h,(iy+12)
    cp 8
    jr z,.index
    ld de,2*LocalEnvHalf
    add hl,hl
    jr c,.max
.index
    ld a,h
    or a
    jr z,.lookup
.max
    ld l,255
.lookup
    ld h,#f1
    ld c,(hl)
    ld b,0
    inc h
    ld a,(hl)
    inc h
    ld h,(hl)
    ld l,a
    add hl,de
    ld a,(LocalEdge+1)
    cp high LocalTop
    jr z,.copy
    ld de,LocalEnvHalf
    add hl,de
.copy
    ld de,(LocalEnd)
    push de
    push bc
    ldir
    ; Повторить уже записанный период до края канала, включая хвост.
    pop bc
    ld a,(LocalWidth)
    ld l,a
    ld h,0
    dup 4
    add hl,hl
    edup
    sbc hl,bc
    ld b,h
    ld c,l
    pop hl
    ldir
    ld (LocalEnd),de
    ret

; A = страница из 16 готовых волн RP, C = громкость.
; Каждый уровень: 512 байт верха и 512 низа. 16 байт на столбец.
LocalNoiseCopy
    ld (LocalNoiseDMA+5),a
    ld a,c
    add a,a
    add a,a
    ld h,a
    ld a,(LocalEdge+1)
    cp high LocalTop
    jr z,.copy
    set 1,h
.copy
    ld a,h
    ld (LocalNoiseDMA+3),a
    ld a,(iy+6)
    ld (LocalNoiseDMA+1),a
    ld a,(SV_PAGES+2)
    ld (LocalNoiseDMA+11),a
    ld hl,(LocalEnd)
    ld a,l
    ld (LocalNoiseDMA+7),a
    ld a,h
    and #3f
    ld (LocalNoiseDMA+9),a
    ld a,(LocalWidth)
    cp WideStep
    ld de,WideStep*16
    ld a,WideStep*8-1
    jr z,.send
    ld de,ChannelStep*16
    ld a,ChannelStep*8-1
.send
    ld (LocalNoiseDMA+13),a
    add hl,de
    ld (LocalEnd),hl
    ld hl,LocalNoiseDMA
    call set_ports
    jp dma_wait
LocalNoiseDMA
    db #1a,0,#1b,0,#1c,0, #1d,0,#1e,0,#1f,0
    db #26,0,#28,0,#27,DMA_RAM,#ff

; HL = верхняя полка, DE = шаг плоскости, A = громкость.
LocalChannel
    push de
    add a,a
    ld e,a
    ld d,0
    ld ix,(LocalTable)
    add ix,de
    ld e,(ix+0)
    ld d,(ix+1)
    ld (.run+1),de
    ld a,(LocalWidth)
    ld c,a
    ld b,0
    add hl,bc
    dec hl
    pop de
    ld a,(LocalEdge+1)
    cp high LocalTop
    jr z,.top
    add hl,de
    add hl,de
    push hl
    or a
    sbc hl,de
    jr .mid
.top
    push hl
    add hl,de
.mid
    ld a,c
    ex de,hl
    ld h,b
    ld l,c
    dup 4
    add hl,hl
    edup
    ld bc,(LocalEnd)
    add hl,bc
    ld (LocalEnd),hl
    ex de,hl
    pop bc
    exx
    ld b,a
    ld de,0
    di
    ld (LocalRestore+1),sp
    ld sp,(LocalEnd)
.run
    jp 0
LocalRestore
    ld sp,0
    exx
    ei
    ret

; PUSH кладёт D ниже на экране, E выше. В альтернативном DE всегда нули.
; Верх пишется от середины к полке, низ от пустых строк к середине.
    macro LocalHalf vol,upper
1
    if vol == 0
    dup 7+upper
    push de
    edup
    if upper == 0
    ld e,#ff
    push de
    inc e
    endif
    else
    if upper == 0 && vol < 14
    dup (15-vol)/2
    push de
    edup
    endif
    exx
    ld a,(bc)
    dec bc
    if upper
    ld d,(hl)
    dec hl
    ld e,d
    if vol > 1
    dup vol/2
    push de
    edup
    endif
    if vol & 1
    ld e,a
    else
    ld d,a
    ld e,0
    endif
    push de             ; верхняя полка
    exx
    if vol < 14
    dup (15-vol)/2
    push de
    edup
    endif
    else
    if vol & 1
    ld d,a
    ld e,(hl)
    push de             ; нижняя полка
    ld d,e
    else
    ld d,0
    ld e,a
    push de
    ld d,(hl)
    ld e,d
    endif
    dec hl
    if vol > 1
    dup vol/2
    push de             ; середина меандра
    edup
    endif
    exx
    endif
    endif
    djnz 1B
    jp LocalRestore
    endm

LocalUpper
    dw LocalUpper0,LocalUpper1,LocalUpper2,LocalUpper3,LocalUpper4,LocalUpper5,LocalUpper6,LocalUpper7,LocalUpper8,LocalUpper9,LocalUpper10,LocalUpper11,LocalUpper12,LocalUpper13,LocalUpper14,LocalUpper15
LocalUpper0: LocalHalf 0,1
LocalUpper1: LocalHalf 1,1
LocalUpper2: LocalHalf 2,1
LocalUpper3: LocalHalf 3,1
LocalUpper4: LocalHalf 4,1
LocalUpper5: LocalHalf 5,1
LocalUpper6: LocalHalf 6,1
LocalUpper7: LocalHalf 7,1
LocalUpper8: LocalHalf 8,1
LocalUpper9: LocalHalf 9,1
LocalUpper10: LocalHalf 10,1
LocalUpper11: LocalHalf 11,1
LocalUpper12: LocalHalf 12,1
LocalUpper13: LocalHalf 13,1
LocalUpper14: LocalHalf 14,1
LocalUpper15: LocalHalf 15,1

LocalLower
    dw LocalLower0,LocalLower1,LocalLower2,LocalLower3,LocalLower4,LocalLower5,LocalLower6,LocalLower7,LocalLower8,LocalLower9,LocalLower10,LocalLower11,LocalLower12,LocalLower13,LocalLower14,LocalLower15
LocalLower0: LocalHalf 0,0
LocalLower1: LocalHalf 1,0
LocalLower2: LocalHalf 2,0
LocalLower3: LocalHalf 3,0
LocalLower4: LocalHalf 4,0
LocalLower5: LocalHalf 5,0
LocalLower6: LocalHalf 6,0
LocalLower7: LocalHalf 7,0
LocalLower8: LocalHalf 8,0
LocalLower9: LocalHalf 9,0
LocalLower10: LocalHalf 10,0
LocalLower11: LocalHalf 11,0
LocalLower12: LocalHalf 12,0
LocalLower13: LocalHalf 13,0
LocalLower14: LocalHalf 14,0
LocalLower15: LocalHalf 15,0

LocalWidth db 0
LocalTable dw 0
LocalEdge dw 0
LocalEnd dw 0
LocalRegs defs 28
NoisePhase defs 2,0
