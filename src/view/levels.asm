; Вход через Pulse_AY. Показываем установку R8..R10, а не амплитуду
; аналогового сигнала. При аппаратной огибающей вместо уровня горит E.
DrawLevels
    ld a,(PlayState)
    cp PS_PLAYING
    jr z,.snapshot
    cp PS_PAUSED
    ret nz
.snapshot
    call Pulse_AY
    or a
    ret nz
    ld (LiveRow),ix
    ld a,(hl)
    or a
    ret z
    push hl
    push af
    FRAME_MARK ProfSpectrum
    ; На кадре открытия/закрытия меню приоритет у строки трекера и DMA
    ; подложки. Уже нарисованные полосы остаются до следующего тика.
    ld a,(MenuCopy)
    or a
    call z,SpectrumAY
    FRAME_MARK ProfLevels
    pop af
    pop hl
    ld (MeterChips),a
    ld bc,AyRegs-AyData+7
    add hl,bc
    push hl
    pop ix
    ld a,(DeckMode)
    or a
    jr z,.wide
    ld a,(DeckChannels)
    cp 6
    jr nz,.wide
    ld a,ChannelStep
    jr .step
.wide
    ld a,WideStep
.step
    ld (MeterStep),a
    ld iy,MeterCache
    ld de,MeterAt
    ld a,(DeckMode)
    or a
    jr nz,.first
    ld d,high (TextBase+ScopeFirstMeterY*TextStride)
.first
    call MeterThree
    ld a,(DeckChannels)
    cp 6
    ret nz
    ld a,(MeterChips)
    cp 2
    ret c
    ld bc,14
    add ix,bc
    ld a,(DeckMode)
    or a
    jr nz,MeterThree
    ld de,ScopeMeterAt
MeterThree
    ld h,(ix+0)
    ld b,3
.loop
    push bc
    push de
    ; Ключ кэша: R8..10 в битах 0..4, шум в бите 5, тон в бите 6.
    ld a,(ix+1)
    and 31
    ld l,a
    ld a,h
    and 1
    rrca
    rrca
    ld c,a
    ld a,h
    and 8
    rlca
    rlca
    or c
    or l
    cp (iy+0)
    jp z,.unchanged
    ; Постоянные знаки пишем при первой отрисовке канала. В обычном
    ; кадре меняем только атрибуты, которые видны после переключения.
    bit 7,(iy+0)
    call nz,MeterInit
    ld (iy+0),a
    ; Код R8..R10 индексирует начало 8/15 атрибутов, включая E.
    push hl
    ld h,high MeterNarrow
    ld b,8
    ld a,(MeterStep)
    cp ChannelStep
    jr z,.bar
    inc h
    ld b,15
.bar
    ld l,(hl)
    ld h,high MeterAttr
    set 7,e
    ld a,b
    ld c,b
    cp 8
    jr z,.short
    dup 7
    ldi
    edup
.short
    dup 8
    ldi
    edup
    pop hl
    pop de
    push de
    ld a,(DeckMode)
    or a
    jr z,.above
    ld d,high ScopeMeterAt
    jr .flags
.above
    ld a,d
    sub ScopeFlagOffset
    ld d,a
    ld a,e
    add a,10
    ld e,a
.flags
    set 7,e
    ld c,InkFlagOff
    ld b,InkFlagOn
    ld a,c
    bit 0,h
    jr nz,.tone
    ld a,b
.tone
    ld (de),a
    inc e
    inc e
    ld a,c
    bit 4,l
    jr z,.env
    ld a,b
.env
    ld (de),a
    inc e
    inc e
    ld a,c
    bit 3,h
    jr nz,.noise
    ld a,b
.noise
    ld (de),a
.unchanged
    inc iy
    pop de
    ld a,(MeterStep)
    add a,e
    ld e,a
    srl h
    inc ix
    pop bc
    dec b
    jp nz,.loop
    dec ix
    dec ix
    dec ix
    ret

MeterInit
    push af
    push de
    ld a,(MeterStep)
    cp ChannelStep
    ld b,8
    jr z,.bar
    ld b,15
.bar
    ld a,GLYPH_LEVEL
.fill
    ld (de),a
    inc e
    djnz .fill
    pop de
    push de
    ld a,(DeckMode)
    or a
    jr z,.scope
    ld d,high ScopeMeterAt
    jr .flags
.scope
    ld a,d
    sub ScopeFlagOffset
    ld d,a
    ld a,e
    add a,ChannelStep
    ld e,a
.flags
    ld a,'T'
    ld (de),a
    inc e
    inc e
    ld a,'E'
    ld (de),a
    inc e
    inc e
    ld a,'N'
    ld (de),a
    pop de
    pop af
    ret
