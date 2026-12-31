; Вход через Pulse_AY. Показываем установку R8..R10, а не амплитуду
; аналогового сигнала. При аппаратной огибающей вместо уровня горит E.
DrawLevels
    ld a,(PlayState)
    cp PS_PLAYING
    jr z,.snapshot
    cp PS_PAUSED
    ret nz
.snapshot
    ld a,(Format)
    cp FMT_SNDH
    ret z                   ; STAT is read once by SndProgress
    call Pulse_AY
    or a
    ret nz
    ld (LiveRow),ix
DrawAYSnapshot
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
    call MeterOrigin
    ld iy,MeterCache
    call MeterThree
    ld a,(DeckChannels)
    cp 6
    ret nz
    ld a,(MeterChips)
    cp 2
    ret c
    ld bc,14
    add ix,bc
    ld bc,3
    add iy,bc
    ld a,(DeckMode)
    or a
    jr nz,MeterThree
    ld de,LowerMeterAt

; Адреса флагов и уровня вычисляются один раз на тройку.
; IX указывает на R7, IY — на три последних ключа этой тройки.
MeterThree
    push de
    call MeterFlags
    ex de,hl
    pop de
    or a
    sbc hl,de
    ld (MeterFlagDelta),hl
    ; F обновляется независимо от уровня и R7. В PT3 маска равна нулю.
    ld a,(AyFxActive)
    ld b,a
    ld a,iyl
    cp low MeterCache
    ld a,b
    jr z,.fx
    rrca
    rrca
    rrca
.fx
    and 7
    cp (iy+6)
    jr z,.cached
    ld (iy+6),a
    push de
    add hl,de
    set 7,l
    inc l
    inc l
    inc l
    ld b,3
    ld c,a
    ld a,(MeterStep)
    ld e,a
.flag
    rrc c
    ld (hl),InkFlagOff
    jr nc,.advance
    ld (hl),InkFlagOn
.advance
    ld a,l
    add a,e
    ld l,a
    djnz .flag
    pop de
.cached
    dup 3,voice
    ld l,(ix+0)
    ld h,high MeterMixer+voice
    ld a,(ix+1+voice)
    and 31
    or (hl)
    cp (iy+voice)
    jr z,2F
    push de
    bit 7,(iy+voice)
    call nz,MeterInit
    ld (iy+voice),a
    ld hl,(MeterFlagDelta)
    add hl,de
    ex de,hl
    ld l,a
    set 7,e
    ld h,high MeterTone
    dup 2
    ld a,(hl)
    ld (de),a
    inc h
    inc e
    edup
    ld a,(hl)
    ld (de),a
    pop de
    push de
    ld a,l
    and 31
    ld l,a
    ld h,high MeterNarrow
    set 7,e
    ld a,(MeterStep)
    cp ChannelStep
    jr z,1F
    inc h
1
    ld l,(hl)
    ld h,high MeterShortColors
    ld bc,WideMeterW
    cp ChannelStep
    jr z,3F
    dec h                     ; MeterLongColors
    dup WideMeterW-NarrowMeterW
    ldi
    edup
3
    dup NarrowMeterW
    ldi
    edup
    pop de
2
    ld a,(MeterStep)
    add a,e
    ld e,a
    edup
    ret

MeterInit
    push af
    push de
    ld a,(MeterStep)
    cp ChannelStep
    ld b,NarrowMeterW
    jr z,.bar
    ld b,WideMeterW
.bar
    ld a,GLYPH_LEVEL
.fill
    ld (de),a
    inc e
    djnz .fill
    pop de
    push de
    call MeterFlags
    ld a,GLYPH_TONE
    ld (de),a
    inc e
    ld a,GLYPH_ENV
    ld (de),a
    inc e
    ld a,GLYPH_NOISE
    ld (de),a
    inc e
    ld a,GLYPH_FX
    ld (de),a
    pop de
    pop af
    ret

; Начало шкал первой тройки. Вторая тройка Tracker продолжает тот же ряд.
MeterOrigin
    ld a,(DeckMode)
    or a
    ld a,(DeckChannels)
    jr z,.scope
    cp 6
    ld de,NarrowMeterAt
    ret z
    ld de,WideMeterAt
    ret
.scope
    cp 6
    ld de,UpperMeterAt
    ret z
    ld de,SingleMeterAt
    ret

; Одна формула для записи символов и обновления их атрибутов.
; DE = начало шкалы канала. Сохраняет BC, HL и оба индексных регистра.
MeterFlags
    ld a,(DeckMode)
    or a
    jr z,.scope
    ld d,FlagRowH
    ld a,(DeckChannels)
    cp 6
    ld a,e
    jr z,.narrow
    add a,WideFlagPad
    ld e,a
    ret
.narrow
    add a,NarrowFlagPad
    ld e,a
    ret
.scope
    ld a,(DeckChannels)
    cp 6
    jr z,.header
    ld d,high (TextBase+(ScopeSingleY-1)*TextStride)
    jr .wideFlag
.header
    ld a,d
    sub ScopeFlagOffset
    ld d,a
.wideFlag
    ld a,e
    add a,ScopeFlagPad
    ld e,a
    ret
