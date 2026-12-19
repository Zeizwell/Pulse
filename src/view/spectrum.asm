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
.elapsed
    ; 20 чередующихся полос за кадр. Каждая полоса посещается через три
    ; тика. Вход читается и очищается прямо при выводе, без общего LDIR.
    ld a,(BandPhase)
    inc a
    cp 3
    jr c,.phase
    xor a
.phase
    ld (BandPhase),a
    pop hl
    ld a,(hl)
    ld bc,AyRegs-AyData
    add hl,bc
    push hl
    pop iy
    push af
    ld a,(BandShapes)
    call SpectrumChip
    pop af
    cp 2
    jp nz,SpectrumDraw
    ld de,14
    add iy,de
    ld a,(BandShapes+1)
    call SpectrumChip
    jp SpectrumDraw
.same
    pop hl
    ret

SpectrumChip
    push iy
    push af
    ld a,(iy+7)
    ld (MixBits),a
    ld b,3
    push iy
    pop ix
.next
    ld hl,MixBits
    srl (hl)
    jr c,.advance
    ld a,(iy+8)
    and 31
    jr z,.advance
    cp 16
    jr c,.fixed
    ld a,16                     ; отдельный коэффициент тона под огибающей
.fixed
    push bc
    ld b,a
    ld a,(ix+1)
    and 15
    ld h,a
    ld l,(ix+0)
    call SpectrumPeriod
    pop bc
.advance
    inc iy
    inc ix
    inc ix
    djnz .next
    pop af
    pop iy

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
    ld a,b
    cp 18
    jr nz,.saw
    sla l
    ret c
.saw
    ld h,high ToneCoarse
    ld a,(hl)
    jr SpectrumAdd

; B — индекс формы. HL — период тона.
SpectrumPeriod
    ld a,h
    or a
    jr nz,.large
    ld h,high ToneFine
    ld a,(hl)
    cp BandCount
    ret nc
    jr SpectrumAdd
.large
    ld a,l
    and 15
    ld e,a
    ld a,l
    xor e
    or h
    rrca
    rrca
    rrca
    rrca
    ld l,a
    ld h,high ToneThreshold
    ld a,e
    cp (hl)
    ld h,high ToneCoarse
    ld a,(hl)
    jr c,SpectrumAdd
    dec a
SpectrumAdd
    ld c,a
    ; F — полная шкала. Запомнить основной тон независимо от фазы вывода.
    ; Повторный F до отрисовки той же полосы не накапливается.
    ld a,b
    cp 15
    jr nz,.partials
    ld a,c
    add a,BandX
    ld l,a
    ld h,high BandInput
    ld (hl),BandFullTone
.partials
    ; (фаза - полоса + 2) mod 3, с запасом 60 для беззнакового индекса.
    ld a,(BandPhase)
    add a,BandCount
    sub c
    ld l,a
    ld h,high BandOffset
    ld a,b
    add a,a
    add a,(hl)
    ld l,a
    ld h,high BandRows
    ld e,(hl)
    inc hl
    ld d,(hl)
    ld h,high BandInput
.sum
    ld a,(de)
    cp 255
    ret z
    add a,c
    ld l,a
    inc de
    ld a,(de)
    add a,(hl)
    ld (hl),a
    inc de
    jr .sum

; Динамика в тиках AY. При падении пик держится 10 тиков, потом ускоряется.
; E — экранная колонка и индекс во всех плоскостях состояния.
SpectrumDraw
    ld a,(BandPhase)
    add a,BandX
    ld e,a
    ld d,high (BandStart+3*TextStride)
.column
    ld l,e
    ld h,high BandInput
    ld a,(hl)
    ld (hl),0
    ld l,a
    ld h,high BandScale
    ld b,(hl)
    ld l,e
    ld h,high BandLevel
    ld a,(hl)
    sub 2                       ; спад на 2 пикселя за 3 тика
    jr c,.level
    cp b
    jr c,.level
    ld b,a
.level
    ld (hl),b
    inc h
    ld a,(hl)
    cp b
    jr c,.new
    jr z,.new
    ld c,a
    inc h
    ld a,(hl)
    add a,3
    ld (hl),a
    sub PeakHold+1
    jr c,.paint
    srl a
    srl a
    inc a
    ld h,a
    ld a,c
    sub h
    jr c,.new
    cp b
    jr c,.new
    ld c,a
    ld h,high BandPeak
    ld (hl),a
    jr .paint
.new
    ld h,high BandPeak
    ld (hl),b
    inc h
    ld (hl),0
    ld c,b
.paint
    ; Одна выборка четырёх готовых знаков. Высота выбирает страницу,
    ; пик — смещение в ней. Адресное окно 2 подключено в Render.
    ld a,high BandTiles
    add a,b
    ld h,a
    ld a,c
    add a,a
    add a,a
    ld l,a
    dup 4
    ld a,(hl)
    ld (de),a
    inc l
    dec d
    edup
    ld d,high (BandStart+3*256)
    ld a,e
    add a,3
    ld e,a
    cp BandX+BandCount
    jp c,.column
    ret

SpectrumClear
    xor a
    ld hl,BandInput
    ld de,BandInput+1
    ld bc,BandAge+BandX+BandCount-BandInput-1
    ld (hl),a
    ldir
    ld a,2
    ld (BandPhase),a
    ld a,#ff
    ld (BandTick),a
    ld de,BandStart
    ld hl,BandColors
    dup 4
    ld b,BandCount
    ld c,(hl)
    call Spaces
    inc hl
    inc d
    ld e,BandX
    edup
    ; Деления на нижней строке. Начала октав через 7,5 колонки.
    ld hl,OctaveScale
    ld c,InkOctave
    jp PutStr
OctaveScale
    db "C-1     C-2    C-3     C-4    C-5     C-6    C-7     C-8 B-8",0
    assert $-OctaveScale-1 == BandCount
    include "src/view/spectrum_tables.inc"
