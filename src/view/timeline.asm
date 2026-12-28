TimelineDue
    ld a,(PlayState)
    cp PS_PLAYING
    jr nz,.idle
    ; Один вызов вида после IM1. Снимок строки копируем только в DrawTimeline.
    call Pulse_Track
    or a
    jr nz,.gs
    ld a,1
    or a
    ret
.gs
    ld a,(Format)
    cp FMT_SNDH
    jr z,.poll
    ld a,(Caps)
    and CAP_TRIN_GS
    ret z
.poll
    ld a,(SV_FRAMES)
    ld hl,GSPollFrame
    sub (hl)
    cp 5
    jr c,.idle
    or a
    ret
.idle xor a
    ret

DrawTimeline
    ld a,(PlayState)
    cp PS_PLAYING
    jp c,.clear
    cp PS_LOADING
    jp z,.clear
    call Pulse_Track
    or a
    jp nz,GSProgress
    push hl
    pop iy
    ; Pulse_AY уже дал снимок этого тика. Внутри кадра не нужна вторая
    ; копия 200 байт и повторное подключение банка декодера.
    ld ix,(LiveRow)
    ld l,(ix+R_SERIAL)
    ld h,(ix+R_SERIAL+1)
    ld (LastSerial),hl
    ld a,(TimelineDirty)
    or a
    jr nz,.refresh
    call DeckRow
    call TickTime
    ld a,(LastOrder)
    cp (ix+R_CELLS+C_ORDER)
    jp nz,TrackNumbers
    ld a,(LastPattern)
    cp (ix+R_CELLS+C_PATTERN)
    jp nz,TrackNumbers
    ld a,(LastSpeed)
    cp (ix+R_CELLS+C_SPEED)
    ret z
    jp TrackNumbers
.refresh
    xor a
    ld (TimelineDirty),a
    ld a,1
    ld (TimelineVisible),a
    jr .draw
.clear
    ld a,(TimelineVisible)
    or a
    ret z
    xor a
    ld (TimelineVisible),a
    call ClearParams
    call TrackLabels
    ld de,OrderValueAt
    ld c,AttrTrackValue
    ld hl,IdleOrder
    call PutStr
    ld de,PatternValueAt
    ld hl,IdleHex
    call PutStr
    ld de,SpeedValueAt
    ld hl,IdleHex
    call PutStr
    ld de,TimeAt
    ld hl,IdleClock
    call PutStr
    xor a
    jp Progress.paint
.draw
    call DeckRow
    call TimelineClock
    call TrackLabels
    jp TrackNumbers
TimelineClock
    ld l,(ix+R_TIME)
    ld h,(ix+R_TIME+1)
    ld (LastTime),hl
    ; Ограничение 99:59 относится только к индикации.
    ld de,TimeAt
    ld c,AttrTrackValue
    ld l,(ix+R_TIME)
    ld h,(ix+R_TIME+1)
    ld a,(ix+R_TIME+2)
    call Clock
    ld a,(ClockRemainder)
    ld (ClockLeft),a
    ld a,'/'
    call PutCh
    ld l,(iy+T_TICKS)
    ld h,(iy+T_TICKS+1)
    ld a,(iy+T_TICKS+2)
    ld b,a
    or l
    or h
    ld a,b
    jr z,.unknown
    call Clock
    jr .progress
.unknown
    ld hl,UnknownTime
    call PutStr
.progress
    jp Progress
TrackNumbers
    ; В окне 2 уже подключён PAGE_VIEW_LUT. Позицию показываем с единицы.
    ld de,OrderValueAt
    ld c,AttrTrackValue
    ld a,(ix+R_CELLS+C_ORDER)
    ld (LastOrder),a
    inc a
    call HexPair
    ld a,'/'
    call PutCh
    ld a,(iy+T_ORDERS)
    call HexPair
    ld de,PatternValueAt
    ld a,(ix+R_CELLS+C_PATTERN)
    ld (LastPattern),a
    call HexPair
    ld de,SpeedValueAt
    ld a,(ix+R_CELLS+C_SPEED)
    ld (LastSpeed),a
HexPair
    ld h,high Hex_T
    jp PrintPair

TrackLabels
    ld de,ParamsAt
    ld c,AttrTrackLabel
    ld hl,OrderLabel
    call PutStr
    ld de,PatternLabelAt
    ld hl,PatternLabel
    call PutStr
    ld de,SpeedLabelAt
    ld hl,SpeedLabel
    call PutStr
    ld de,TimeLabelAt
    ld hl,TimeLabel
    jp PutStr

; В обычном кадре двигаем два счётчика. Стоимость не зависит от длины.
; Пропущенные тики после дискового ввода синхронизируем по R_TIME.
TickTime
    ld l,(ix+R_TIME)
    ld h,(ix+R_TIME+1)
    ld de,(LastTime)
    ld (LastTime),hl
    or a
    sbc hl,de
    ld a,h
    or l
    ret z
    ld a,h
    or a
    jp nz,DrawTimeline.draw
    ld a,l
    cp 50
    jp nc,DrawTimeline.draw
    ld c,l
    ld hl,ClockLeft
    add a,(hl)
    ld (hl),a
    cp 50
    call nc,ClockAdvance
    ld a,(ProgressX)
    cp ProgressWidth
    ret nc
    ld h,high TickAdvance
    ld l,c
    ld e,(hl)
    inc h
    ld d,(hl)
    ld hl,(ProgressLeft)
    or a
    sbc hl,de
    ld (ProgressLeft),hl
    ld a,(ProgressLeft+2)
    sbc a,0
    ld (ProgressLeft+2),a
    jr c,.pixel
    or h
    or l
    ret nz
.pixel
    ; За один тик может загореться несколько знаков у коротких треков.
    ld a,(ProgressX)
    cp ProgressWidth
    ret nc
    add a,(low ProgressAt)+TextAttr
    ld e,a
    ld d,high ProgressAt
    ld a,InkProgress
    ld (de),a
    ld hl,ProgressX
    inc (hl)
    ld hl,(ProgressLeft)
    ld a,(ProgressLeft+2)
    or h
    or l
    jr z,.exact
    ld e,(iy+T_TICKS)
    ld d,(iy+T_TICKS+1)
    add hl,de
    ld (ProgressLeft),hl
    ld a,(ProgressLeft+2)
    adc a,(iy+T_TICKS+2)
    ld (ProgressLeft+2),a
    jr nc,.pixel
    or h
    or l
    jr z,.pixel
    ret
.exact
    ld l,(iy+T_TICKS)
    ld h,(iy+T_TICKS+1)
    ld (ProgressLeft),hl
    ld a,(iy+T_TICKS+2)
    ld (ProgressLeft+2),a
    ret

ClockRemainder db 0
ClockAdvance
    sub 50
    ld (ClockLeft),a
    ld hl,TimeAt+ClockWidth-1
    ld b,'6'                    ; секунды 00..59
    call .pair
    ret nc
    dec l
    dec l
    ld b,'9'+1
    call .pair
    ret nc
    ; Перенос из 99:59. Прогресс по-прежнему считаем по полному времени.
    ld hl,TimeAt
    ld (hl),'9'
    inc l
    ld (hl),'9'
    inc l
    inc l
    ld (hl),'5'
    inc l
    ld (hl),'9'
    ret
.pair
    inc (hl)
    ld a,(hl)
    cp '9'+1
    ccf
    ret nc
    ld (hl),'0'
    dec l
    inc (hl)
    ld a,(hl)
    cp b
    ccf
    ret nc
    ld (hl),'0'
    scf
    ret

; 24-bit ticks at 50 Hz. Divide A:HL by C, retain remainder in A.
Divide
    push de
    ld d,a
    xor a
    ld b,24
.loop
    add hl,hl
    rl d
    rla
    cp c
    jr c,.next
    sub c
    inc l
.next
    djnz .loop
    ld b,d
    pop de
    ret

Clock
    ld c,50
    call Divide
    ld (ClockRemainder),a
    ld a,b
    ld c,60
    call Divide
    ; HL = минуты, A = секунды после деления на 60.
    ld c,AttrTrackValue
    ld b,a
    ld a,h
    or a
    jr nz,.limit
    ld a,l
    cp 100
    jr c,.minutes
.limit
    ld l,99
    ld b,59
.minutes
    ld a,b
    push af
    ld a,l
    call TwoDigits
    ld a,':'
    call PutCh
    pop af
    jp TwoDigits

Decimal
    cp 10
    jr nc,TwoOrThree
    add a,'0'
    jp PutCh
TwoOrThree
    cp 100
    jr c,TwoDigits
ThreeDigits
    ld b,'0'-1
.h inc b
    sub 100
    jr nc,.h
    add a,100
    push af
    ld a,b
    call PutCh
    pop af
TwoDigits
    ld h,high DecTens
PrintPair
    ld l,a
    ld a,(hl)
    call PutCh
    inc h
    ld a,(hl)
    jp PutCh

; При полной отрисовке: ProgressWidth сложений с остатком в 24 битах.
; ProgressLeft — числитель до следующей закрашиваемой колонки.
Progress
    ld e,(iy+T_TICKS)
    ld d,(iy+T_TICKS+1)
    ld a,(iy+T_TICKS+2)
    ld (ProgressLeft+2),a
    or d
    or e
    jr nz,.start
    ld a,ProgressWidth
    ld (ProgressX),a
    xor a
    jr .paint
.start
    ld a,(iy+T_TICKS+2)
    ld h,d
    ld l,e
    ld bc,ProgressWidth*256
.add
    ld e,(ix+R_TIME)
    ld d,(ix+R_TIME+1)
    or a
    sbc hl,de
    sbc a,(ix+R_TIME+2)
    jr c,.cross
    push af
    or l
    or h
    jr z,.equal
    pop af
    jr .step
.equal
    pop af
.cross
    ld e,(iy+T_TICKS)
    ld d,(iy+T_TICKS+1)
    add hl,de
    adc a,(iy+T_TICKS+2)
    inc c
.step
    djnz .add
    ld (ProgressLeft),hl
    ld (ProgressLeft+2),a
    ld a,c
    ld (ProgressX),a
.paint
    ld de,ProgressAt
    ld b,ProgressWidth
.loop
    ld c,InkRemaining
    or a
    jr z,.empty
    dec a
    ld c,InkProgress
.empty
    push af
    ld a,GLYPH_PROGRESS
    call PutCh
    pop af
    djnz .loop
    ret

; Для GS нет оценки длины в тиках. Показываем только подтверждённые поля.
; Каждое чтение Pulse_Position идёт через API, без обращений вида к портам.
GSProgress
    ld a,(SV_FRAMES)
    ld (GSPollFrame),a
    ld a,(Format)
    cp FMT_SNDH
    jp z,SndProgress
    ld a,(TimelineDirty)
    or a
    jr z,.query
    xor a
    ld (TimelineDirty),a
    call ClearParams
.query
    ld a,(Caps)
    and CAP_TRIN_GS
    ret z
    call Pulse_Position
    or a
    ret nz
    ld (GSLastPosition),bc
    ld (GSLastPosition+2),de
    ld a,1
    ld (TimelineVisible),a
    call GSDetails
    ld de,ParamsAt
    ld hl,OrderLabel
    ld c,AttrTrackLabel
    call PutStr
    ld de,OrderValueAt
    ld a,(GSLastPosition+1)
    ld l,a
    ld h,0
    inc hl
    ld c,AttrTrackValue
    call GSCount
    ld a,'/'
    call PutCh
    call GSOrderCount
    ld de,PatternLabelAt
    ld hl,GSRowLabel
    ld c,AttrTrackLabel
    call PutStr
    ld de,PatternValueAt
    ld a,(GSLastPosition)
    ld c,AttrTrackValue
    call HexPair
    ld de,SpeedLabelAt
    ld hl,SpeedLabel
    ld c,AttrTrackLabel
    call PutStr
    ld de,SpeedValueAt
    ld a,(GSLastPosition+3)
    ld c,AttrTrackValue
    call HexPair
    ld de,TimeAt
    ld hl,GSBpmLabel
    ld c,AttrTrackLabel
    call PutStr
    ld a,(GSLastPosition+2)
    ld c,AttrTrackValue
    jp ThreeDigits

SndProgress
    ld a,Q_SNDH_STATUS
    call Pulse_Query
    or a
    ret nz
    push hl
    call ClearParams
    ld a,1
    ld (TimelineVisible),a
    ld de,ParamsAt
    ld hl,.song
    ld c,AttrTrackLabel
    call PutStr
    ld de,TimeLabelAt
    ld hl,TimeLabel
    ld c,AttrTrackLabel
    call PutStr
    pop ix
    ld de,OrderValueAt
    ld c,AttrTrackValue
    ld a,(ix+SND_SONG)
    call TwoOrThree
    ld a,'/'
    call PutCh
    ld a,(ix+SND_COUNT)
    call TwoOrThree
    ld de,PatternLabelAt
    ld hl,.load
    ld c,AttrTrackLabel
    call PutStr
    ld de,PatternValueAt
    ld l,(ix+SND_LOAD)
    ld h,(ix+SND_LOAD+1)
    call .percent
    ld hl,.peak
    ld c,AttrTrackLabel
    call PutStr
    ld l,(ix+SND_PEAK)
    ld h,(ix+SND_PEAK+1)
    call .percent
    ; Align the two 50 Hz counters with the shared clock renderer.
    push ix
    pop iy
    ld de,SND_LENGTH-T_TICKS
    add iy,de
    ld de,SND_FRAME-R_TIME
    add ix,de
    jp TimelineClock
.song db "Song",0
.load db "Load",0
.peak db "  Peak ",0
.percent
    ; 200 us is 1% of the 20 ms frame budget.
    ld bc,-200
    ld a,-1
.next
    inc a
    add hl,bc
    jr nc,.print
    cp 255
    jr nz,.next
.print
    ld c,AttrTrackValue
    call TwoOrThree
    ld a,'%'
    jp PutCh
