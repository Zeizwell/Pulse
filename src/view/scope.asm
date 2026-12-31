; Z только для Scope с двумя тройками каналов.
WaveTwoRows
    ld a,(DeckMode)
    or a
    ret nz
    ld a,(DeckChannels)
    cp 6
    ret

; Вход: окно 3 = скрытый текст. Запрос/приём волны выполняет ядро.
; В стабильном кадре после приёма шрифтов нет копий или растеризации.
DrawScopes
    call CanScope
    ld a,0                      ; non-AY: present text on every raster line
    call z,ScopeMode
    call Pulse_Fonts
    or a
    ret z
    jp WaveLayout
ScopeMode
    ld a,(DeckMode)
    or a
    ld b,FontTracker3
    jr nz,.channels
    ld b,FontScope3
.channels
    ld a,(DeckChannels)
    cp 6
    jr nz,.start
    inc b
.start
    ld a,b
    ret
WaveLayout
    ld c,a
    ld hl,WaveCache
    ld a,(BackPage)
    cp PAGE_TEXT
    ld a,PAGE_WAVE_A
    jr z,.side
    inc hl
    ld a,PAGE_WAVE_B
.side
    ld (WavePage),a
    ld a,(AY_FX_Mask)
    or a
    jr nz,.key
    set 7,c
.key
    ld a,(hl)
    ld (hl),c
    xor c
    ld (WaveRebuild),a
    ld de,WaveSelection-WaveCache
    add hl,de
    ld a,(Selection)
    jr nz,.changed
    cp (hl)
    ret z
.changed
    ld (hl),a
    ld d,TrackerWaveY
    ld e,TrackerBands
    ld a,c
    bit 7,c
    jr z,.rp
    and #7f
    ld hl,WaveWide
    cp FontScope3
    jr c,.setup
    ld hl,WaveFull
    ld d,LocalSingleY
    jr z,.setup
    ld d,LocalUpperY
    ld e,TrackerBands*2
    jr .setup
.rp
    ld hl,WaveWide
    cp FontTracker3
    jr z,.setup
    ld hl,WaveNarrow
    cp FontTracker6
    jr z,.setup
    ld hl,WaveFull
    ld d,ScopeSingleY
    ld e,ScopeBands
    cp FontScope3
    jr z,.setup
    ld d,ScopeUpperY
.setup
    ld a,h
    and #3f
    ld (WaveDMA+3),a
    ld a,e
    ld (WaveCount),a
    ld a,d
.loop
    ld (WaveRow),a
    ld a,(WaveRebuild)
    or a
    call nz,WaveInit
    ; При движении курсора меняются только цвета списка.
    ld a,(WavePage)
    SETPAGE2 a
    ld a,(WaveRow)
    add a,high ViewLutBase
    ld d,a
    ld a,(WaveRebuild)
    or a
    call nz,WaveLocalCodes
    ld a,d
    add a,high (TextBase-ViewLutBase)
    ld h,a
    ld l,FileAttrX
    ld e,l
    ld bc,FilePairCells
    dup FilePanelW
    ldi
    edup
    inc h
    inc d
    ld l,FileAttrX
    ld e,l
    dup FilePanelW
    ldi
    edup
    RESTPAGE2
    ld hl,WavePage
    inc (hl)
    inc (hl)
    ld hl,WaveCount
    dec (hl)
    ret z
    ld a,(WaveRow)
    add a,WavePairRows
    cp LocalUpperY+TrackerWaveH
    jr nz,.meter
    ld a,(AY_FX_Mask)
    or a
    ld a,LocalUpperY+TrackerWaveH
    jp nz,.loop
    ld a,LocalLowerY
    jp .loop
.meter
    cp ScopeFirstMeterY
    jp nz,.loop
    ; Только в Scope 6 между тройками стоят шкалы и вторая шапка.
    call WaveTwoRows
    ld a,ScopeFirstMeterY
    jp nz,.loop
    ld a,ScopeLowerY
    jp .loop

; PUSH заполняет оба глифа столбца подряд. Для RP остаётся порядок SDK.
WaveLocalCodes
    ld a,(AY_FX_Mask)
    or a
    ret nz
    ld a,(DeckMode)
    or a
    ld e,TrackerWaveX
    jr nz,.start
    ld e,ScopeWaveX
.start
    ld b,WaveColumns
    ld a,FontFirst
.col
    ld (de),a
    inc a
    inc d
    ld (de),a
    inc a
    dec d
    inc e
    djnz .col
    ret

; При смене раскладки/каталога подготовить две текстовые строки.
; Кодировка файла произвольна, поэтому копируем его глифы в #00..#33.
WaveInit
    ; По 13 слов из двух строк скрытого экрана в один линейный буфер.
    ld a,(WaveRow)
    ld (WaveCodeDMA+3),a
    ld a,(BackPage)
    ld (WaveCodeDMA+5),a
    ld hl,WaveCodeDMA
    call set_ports
    ; DMA переносит сразу обе строки одним линейным блоком.
    ld a,(WaveRow)
    ld (WaveDMA+9),a
    ld a,(WavePage)
    ld (WaveDMA+11),a
    ld hl,WaveDMA
    call set_ports
    call dma_wait
    SETPAGE2 PAGE_FONT
    ld a,(WavePage)
    inc a
    SETPAGE3 a
    ld ix,WaveCodes
    ld de,ViewWindow3
    ld bc,FilePairCells*GlyphBytes
.glyph
    ld l,(ix+0)
    inc ix
    ld h,0
    add hl,hl
    add hl,hl
    add hl,hl
    set 7,h
    dup GlyphBytes
    ldi
    edup
    jp pe,.glyph
    RESTPAGE3
    RESTPAGE2
    ret

    assert low WaveWide == 0 && low WaveNarrow == 0 && low WaveFull == 0
    assert ((FilePanelX | FilePanelW | WaveCodes) & 1) == 0
    assert WaveCodes+FilePairCells <= ViewLutBase
WaveCodeDMA
    db #1a,FilePanelX,#1b,0,#1c,0
    db #1d,low WaveCodes,#1e,high (WaveCodes-ViewBase),#1f,PAGE_VIEW
    db #26,FilePanelW/2-1,#28,WavePairRows-1,#27,#21,#ff ; RAM, шаг 256 у источника
WaveDMA
    db #1a,0,#1b,0,#1c,PAGE_VIEW_LUT
    db #1d,0,#1e,0,#1f,0
    db #26,255,#28,0,#27,#01,#ff
