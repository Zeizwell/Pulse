; На входе снимок Pulse_AY. За один проход суммируем энергию обоих AY.
; DE — защёлкнутые формы огибающих обоих AY. R6 и шумовые биты R7 не участвуют.
SpectrumAY
    ld (BandShapes),de
    ld a,(PlayState)
    cp PS_PLAYING
    ret nz
    push hl
    ld de,AyTicks-AyData
    add hl,de
    ld a,(BandTick)
    ld c,a
    ld a,(hl)
    ld (BandTick),a
    cp c
    jr z,.same
    ; Все каналы и столбцы относятся к одному опубликованному тику.
    pop hl
    ld e,(hl)
    ld bc,AyRegs-AyData
    add hl,bc
    push hl
    pop iy
    ; Одна подмена страницы на весь тик, в том числе в TurboSound.
    SETPAGE2 PAGE_SPECTRUM
    push de
    ld a,(BandShapes)
    call SpectrumChip
    pop de
    dec e
    jr z,.ready
    ld de,14
    add iy,de
    ld a,(BandShapes+1)
    call SpectrumChip
.ready
    RESTPAGE2
    jp SpectrumDraw
.same
    pop hl
    ret

; IY -> R0, A = форма огибающей. Окно 2 = PAGE_SPECTRUM.
SpectrumChip
    ; Разворачиваем три канала. IY остаётся на R0, IX не нужен.
    push af
    dup 3,voice
    bit voice,(iy+7)
    jr nz,2F
    ld a,(iy+8+voice)
    and 31
    jr z,2F
    cp 16
    jr c,1F
    ld a,16                     ; тон под огибающей
1
    ld b,a
    ld a,(iy+2*voice+1)
    and 15
    ld h,a
    ld l,(iy+2*voice)
    call SpectrumPeriod
2
    edup
    pop af

    ; Общая огибающая на чип считается один раз. Пила 8/C — P*16,
    ; треугольник A/E — P*32 в единицах периода тона. Без циклической
    ; формы нет отдельной частоты. Не подставляем старый тон из R0..5.
    and 11
    cp 8
    ld b,17
    jr z,.env
    cp 10
    ret nz
    inc b
.env
    ld a,(iy+8)
    or (iy+9)
    or (iy+10)
    bit 4,a
    ret z
    ld a,(iy+12)
    or a
    ret nz                      ; ниже диапазона
    ld a,(iy+11)
    or a
    ret z
    ld l,a
    ld h,0
    dup 4
    add hl,hl
    edup
    ld a,b
    cp 18
    jr nz,SpectrumPeriod
    bit 3,h                     ; треугольник ниже шкалы после удвоения
    ret nz
    add hl,hl

; HL — период тона (или эквивалент огибающей), B — номер набора.
; Входы за шкалой отсекаются. По краям есть защитные байты.
SpectrumPeriod
    ld a,h
    add a,high ToneCentre
    ld h,a
    ld a,(hl)
    cp BandCount
    ret nc
    add a,BandX-1
    ld e,a
    ld d,high BandInput
    set 4,h                     ; ToneFraction
    ld a,b
    add a,a
    add a,a
    add a,a
    or (hl)
    ld c,a
    ; Пока HL указывает в банк периодов, забираем позицию обертона.
    set 5,h                     ; ToneSecond для пилы
    ld a,b
    cp 17
    jr z,.harmonic
    res 4,h                     ; ToneThird для меандра и треугольника
.harmonic
    ld b,(hl)
    ld l,c
    ld h,high BandWeight0
    dup 4
    ld a,(de)
    add a,(hl)
    ld (de),a
    inc e
    inc h
    edup
    ld a,b
    cp BandCount
    ret nc
    add a,BandX
    ld e,a
    ld a,(de)
    add a,(hl)                  ; BandOvertone, тот же индекс
    ld (de),a
    ret
    assert BandOvertone == BandWeight0+4*256
    assert ToneCentre == ViewLutBase && ToneFraction == (ToneCentre | (1<<12))
    assert ToneThird == (ToneCentre | (1<<13)) && ToneSecond == (ToneThird | (1<<12))

 ; Пик держим 10 тиков, затем один шаг на каждые два тика.
BandHoldTicks equ 10
BandDropTicks equ 2
SpectrumDraw
    ld a,BandX+BandCount
    ld de,BandStart+3*TextStride
SpectrumWidth
    ld (.end+1),a
    assert BandCount % 6 == 0
.group
    dup 6
    ; Пустая полоса с нулевым пиком не требует записи в экран.
    ld l,e
    ld h,high BandInput
    ld a,(hl)
    or a
    jr nz,1F
    inc h
    cp (hl)
    jr z,9F
    ; Нет входа. Столбик убывает, пик заведомо выше нового уровня.
    inc h
    ld c,(hl)
    cp c
    jr z,2F
    ld a,c
    dec a
    ld (hl),a
2
    ld b,a
    jp 4F
1
    ld (hl),0
    ld l,a
    ld h,high BandScale
    ld a,(hl)
    ld l,e
    ld h,high BandState
    ; B = новая высота, C = прежняя. Атака сразу, спад на пиксель.
    ld c,(hl)
    cp c
    jp nc,3F
    ld a,c
    dec a
3
    ld (hl),a
    ld b,a
    dec h
    cp (hl)
    jp c,4F
    ; Повторный удар той же высоты заново запускает удержание.
    ld (hl),a
    ld h,high BandDelay
    ld (hl),BandHoldTicks+BandDropTicks
    cp c
    jr z,9F
    jr 6F
4
    ld h,high BandDelay
    dec (hl)
    jr nz,5F
    ld (hl),BandDropTicks
    ld h,high BandPeak
    dec (hl)
    ld a,(hl)
    jr 6F
5
    cp c
    jr z,9F
    ld h,high BandPeak
    ld a,(hl)
6
    ; A = пик. Выбираем сразу четыре готовых знака по паре (A,B).
    ld l,a
    ld h,high BandTileLo
    ld a,(hl)
    add a,b
    inc h
    ld h,(hl)
    ld l,a
    push de
    dup 3
    ld a,(hl)
    ld (de),a
    inc h
    dec d
    edup
    ld a,(hl)
    ld (de),a
    pop de
9
    inc e
    edup
    ld a,e
.end
    cp BandX+BandCount
    jp c,.group
    ret

SpectrumClear
    xor a
    ld hl,BandInput
    ld de,BandInput+1
    ld bc,BandDelay+BandInputSize-BandInput-1
    ld (hl),a
    ldir
    ld a,#ff
    ld (BandTick),a
    ld de,BandWellStart
    ld hl,BandColors
    dup 4
    ld b,PatternWidth
    ld c,(hl)
    call Spaces
    inc hl
    inc d
    ld e,PatternX
    edup
    ret
    include "src/view/spectrum_tables.inc"
