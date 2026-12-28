; Страница вида хранит только показанные строки. Портов AY здесь нет.
SelectTracker
    ld a,1
    jr SetDeck
SelectScope
    xor a
SetDeck
    ld (DeckMode),a
    ld a,1
    ld (DeckDirty),a
    ld (HeaderDirty),a
    xor a
    ret

; Клик по паттерну или волнам. Горячие клавиши T и S выбирают вид явно.
ToggleDeck
    ld a,(DeckMode)
    xor 1
    jr SetDeck

; Координаты волн RP рисует DrawScopes. Здесь только названия
; каналов и доступные уровни из SDK. Шрифт и регистры чипа не трогаем.
DrawDeck
    ld a,(PlayState)
    ld hl,DeckState
    cp (hl)
    jr z,.check
    ld b,(hl)
    ld (hl),a
    ; Переходы play/pause сохраняют историю. При первом старте нужны заголовки.
    cp PS_PAUSED
    jr z,.check
    cp PS_PLAYING
    jr nz,.reset
    ld a,b
    cp PS_PAUSED
    jr z,.check
.reset
    ld a,1
    ld (DeckDirty),a
.check
    ld a,(DeckDirty)
    or a
    ret z
    xor a
    ld (DeckDirty),a
    ld (DeckSerial),a
    ld (DeckSerial+1),a
    ld hl,MeterCache
    ld de,MeterCache+1
    ld bc,11
    ld (hl),#ff
    ldir
    call SpectrumClear
    ld hl,HeaderRect
    call Pulse_Rect
    xor a
    ld c,a
    call Pulse_Fill
    ld hl,DeckRect
    call Pulse_Rect
    xor a
    ld c,AttrWave
    call Pulse_Fill
    ld a,(PlayState)
    cp PS_PLAYING
    jr c,.empty
    cp PS_LOADING
    jr z,.empty
    ld a,(Format)
    cp FMT_MOD
    jr c,.ay
    cp FMT_PT2
    jr c,.empty
.ay
    ; Ширина колонок задаётся модулем, в том числе для обычного PT3 на TS.
    call Pulse_Track
    or a
    jr nz,.empty
    ld de,T_CHANNELS
    add hl,de
    ld a,(hl)
    cp 6
    jr z,.channels
    cp 3
    jr z,.channels
.empty
    xor a
    jp ScopeEdges
.channels
    ld (DeckChannels),a
    call ScopeMode
    call ScopeEdges
    call ChannelSurface
    call ChannelNames
    ld a,(DeckMode)
    or a
    ret z
    jp TrackerInit

; Заголовок заполняется только при смене раскладки. В двойном Scope
; слева остаётся имя, справа от него стоят флаги микшера.
ChannelSurface
    ld hl,TextBase+TrackerHeaderY*TextStride+TextAttr+PatternX
    ld a,(DeckMode)
    or a
    jr nz,.fill
    ld hl,TextBase+(ScopeSingleY-1)*TextStride+TextAttr+PatternX
    ld a,(DeckChannels)
    cp 6
    jr nz,.fill
    ld h,high (TextBase+DeckY*TextStride)
    call .fill
    ld hl,TextBase+ScopeSecondY*TextStride+TextAttr+PatternX
.fill
    ld b,PatternWidth
    ld a,InkChannelName
.loop
    ld (hl),a
    inc l
    djnz .loop
    ret

ChannelNames
    ld a,(DeckMode)
    or a
    jr z,.scope
    ld a,(DeckChannels)
    cp 6
    ld de,TextBase+TrackerHeaderY*TextStride+TrackerWaveX+WideNamePad
    ld c,WideStep
    jr nz,.first
    ld e,NarrowNameX
    ld c,ChannelStep
    call .first
    jr .second
.scope
    ld c,WideStep
    ld a,(DeckChannels)
    cp 6
    ld de,TextBase+(ScopeSingleY-1)*TextStride+ScopeWaveX+WideNamePad
    jr nz,.first
    ld de,TextBase+DeckY*TextStride+ScopeWaveX+WideNamePad
    call .first
    ld de,TextBase+ScopeSecondY*TextStride+ScopeWaveX+WideNamePad
.second
    ld h,'2'
    jr .write
.first
    ld h,' '
.write
    ld l,'A'
    ld b,3
.next
    ld a,l
    ld (de),a
    inc e
    ld a,h
    ld (de),a
    set 7,e
    ld a,InkChannelName
    ld (de),a
    dec e
    ld (de),a
    res 7,e
    ld a,e
    add a,c
    ld e,a
    inc l
    djnz .next
    ret

; Атрибуты истории и пробелы между полями неизменны до смены вида.
TrackerInit
    ld de,PatternAt+TextAttr
    ld a,PatternRows
.tint
    ld hl,HistoryColors
    ld bc,PatternWidth
    ldir
    inc d
    ld e,TextAttr+PatternX
    dec a
    jr nz,.tint
    ; Пробелы между нотами и инструментами также уезжают вверх при DMA.
    ld hl,CurrentAt
    ld de,CurrentAt+1
    ld (hl),' '
    ld bc,PatternWidth-1
    ldir
    ret

; Источник и приёмник — скрытая страница. TS DMA копирует от младших
; адресов к старшим, поэтому при сдвиге вверх будущие строки не затёрты.
; 32 слова × 9 строк, шаг 256. Атрибуты и каталог вне области переноса.
TrackerShift
    db #1a,0,#1b,PatternY+1,#1c,0
    db #1d,0,#1e,PatternY,#1f,0
    db #26,ShiftWords-1,#28,HistoryRows-1,#27,#31,#ff

; IX — снимок GetRow. Неизменившаяся строка не трогает экран.
DeckRow
    ld a,(DeckMode)
    or a
    ret z
    ld hl,(DeckSerial)
    ld de,(LastSerial)
    or a
    sbc hl,de
    ret z
    ld (DeckSerial),de
    push ix
    ld a,(BackPage)
    ld (TrackerShift+5),a
    ld (TrackerShift+11),a
    ld hl,TrackerShift
    call set_ports
    call dma_wait
    ld de,CurrentAt
    ld h,high Hex_T
    ; При раздельном ходе 02TS номер берём у чипа, начавшего строку.
    ld a,(ix+R_UPDATED)
    and 7
    ld l,(ix+R_CELLS+C_ROW)
    jr nz,.number
    ld l,(ix+R_CELLS+3*CELL_SIZE+C_ROW)
.number
    ld a,(hl)
    ld (de),a
    inc e
    inc h
    ld a,(hl)
    ld (de),a
    ld a,(DeckChannels)
    ld b,a
    cp 3
    ld c,ChannelStep-7
    jr nz,.count
    ld c,WideStep-7
.count
    ld de,FirstNoteAt
    ; Снимок хранит последние команды каждого канала. В историю попадают
    ; только события этого тика. A' держит маску, IM1 сохраняет оба AF.
    ld a,(ix+R_UPDATED)
    ex af,af'
.loop
    ex af,af'
    rrca
    jr nc,.empty
    ex af,af'
    ld h,high Note_T
    ld l,(ix+R_CELLS+C_NOTE)
    ld a,(hl)
    ld (de),a
    inc e
    inc h
    ld a,(hl)
    ld (de),a
    inc e
    inc h
    ld a,(hl)
    ld (de),a
    inc e
    inc e
    ld h,high Sym_T
    ld l,(ix+R_CELLS+C_INSTR)
    ld a,(hl)
    ld (de),a
    inc e
    ld l,(ix+R_CELLS+C_ENV)
    ld a,(hl)
    ld (de),a
    inc e
    ld l,(ix+R_CELLS+C_ORN)
    ld a,(hl)
    ld (de),a
    inc e
    inc h                       ; Vol_T
    ld l,(ix+R_CELLS+C_VOLUME)
    ld a,(hl)
    ld (de),a
.advance
    ld a,e
    add a,c
    ld e,a
    push de
    ld de,CELL_SIZE
    add ix,de
    pop de
    djnz .loop
    pop ix
    ret
.empty
    ex af,af'
    ld a,'.'
    dup 7,i
    if i == 3
    inc e                       ; пробел между нотой и полями уже на месте
    endif
    ld (de),a
    if i < 6
    inc e
    endif
    edup
    jr .advance
