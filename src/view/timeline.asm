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
    ld a,(Caps)
    and CAP_TRIN_GS
    ret z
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
    jr c,.clear
    cp PS_LOADING
    jr z,.clear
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
    ld hl,ParamsAt
    call ClearField
    ld de,ParamsAt
    ld c,AttrTrackLabel
    ld hl,IdleFields
    call PutStr
    ld de,TimeAt
    ld c,AttrTrackLabel
    ld hl,IdleClock
    call PutStr
    xor a
    jp Progress.paint
.draw
    call DeckRow
    ld l,(ix+R_TIME)
    ld h,(ix+R_TIME+1)
    ld (LastTime),hl
    ; Для треков от 100 минут оба таймера переходят на ЧЧ:ММ:СС.
    ld a,(iy+T_TICKS+2)
    ld l,(iy+T_TICKS)
    ld h,(iy+T_TICKS+1)
    call CheckHours
    jr nc,.long
    ld a,(ix+R_TIME+2)
    ld l,(ix+R_TIME)
    ld h,(ix+R_TIME+1)
    call CheckHours
    jr nc,.long
    ld de,LongTimeAt
    ld b,TimeAt-LongTimeAt
    ld c,AttrTrackLabel
    call Spaces
    xor a
    ld de,TimeAt
    jr .time
.long
    ld a,1
    ld de,LongTimeAt
.time
    ld (ClockHours),a
    ld c,AttrTrackValue
    ld l,(ix+R_TIME)
    ld h,(ix+R_TIME+1)
    ld a,(ix+R_TIME+2)
    call Clock
    ld a,(ClockRemainder)
    ld (ClockLeft),a
    ld hl,Estimate
    call PutStr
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
    call Progress
    ld de,ParamsAt
    ld c,AttrTrackLabel
    ld hl,OrderLabel
    call PutStr
    ld e,17
    ld hl,PatternLabel
    call PutStr
    ld e,32
    ld hl,SpeedLabel
    call PutStr
TrackNumbers
    ld de,ParamsAt+7
    ld c,AttrTrackValue
    ld a,(ix+R_CELLS+C_ORDER)
    ld (LastOrder),a
    inc a
    call TwoOrThree
    ld a,'/'
    call PutCh
    ld a,(iy+T_ORDERS)
    call TwoOrThree
    ld e,26
    ld c,AttrTrackValue
    ld a,(ix+R_CELLS+C_PATTERN)
    ld (LastPattern),a
    call TwoOrThree
    ld a,' '
    call PutCh
    ld e,39
    ld c,AttrTrackValue
    ld a,(ix+R_CELLS+C_SPEED)
    ld (LastSpeed),a
    call Decimal
    ; После трёхзначной скорости оставляем первый знак длинного таймера.
    ld a,low LongTimeAt
    sub e
    ld b,a
    ld c,AttrTrackLabel
    jp Spaces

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
    cp PanelWidth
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
    cp PanelWidth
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
    ; Последняя цифра прошедших секунд в двух раскладках.
    ld hl,TimeAt+4
    ld a,(ClockHours)
    or a
    jr z,.sec
    ld hl,LongTimeAt+7
.sec
    ld b,'6'                    ; секунды 00..59
    call .pair
    ret nc
    dec l
    dec l
    ld a,(ClockHours)
    or a
    jr nz,.hours
    ld b,'9'+1                  ; ММ:СС допускает 60..99 минут
    jr .pair
.hours
    call .pair
    ret nc
    dec l
    dec l
    ld b,'9'+1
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
CheckHours
    cp (ClockThreshold >> 16)
    ret nz
    ld bc,ClockThreshold & #ffff
    or a
    sbc hl,bc
    ret
Clock
    ld c,50
    call Divide
    ld (ClockRemainder),a
    ld a,b
    ld c,60
    call Divide
    push af
    ld a,(ClockHours)
    or a
    ld a,l
    jr nz,.hours
    ld c,AttrTrackValue
    jr .print
.hours
    ld a,b
    call Divide
    push af
    ld c,AttrTrackValue
    ld a,l
    call TwoDigits
    ld a,':'
    call PutCh
    pop af
.print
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
    ld l,a
    ld a,(hl)
    call PutCh
    inc h
    ld a,(hl)
    jp PutCh

; При полной отрисовке: 59 сложений с остатком в 24 битах.
; ProgressLeft — числитель до следующей закрашиваемой колонки.
Progress
    ld e,(iy+T_TICKS)
    ld d,(iy+T_TICKS+1)
    ld a,(iy+T_TICKS+2)
    ld (ProgressLeft+2),a
    or d
    or e
    jr nz,.start
    ld a,PanelWidth
    ld (ProgressX),a
    xor a
    jr .paint
.start
    ld a,(iy+T_TICKS+2)
    ld h,d
    ld l,e
    ld bc,PanelWidth*256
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
    ld b,PanelWidth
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
    ld a,(TimelineVisible)
    or a
    jr z,.query
    xor a
    ld (TimelineVisible),a
    ld hl,ParamsAt
    call ClearField
    ld hl,ProgressAt
    call ClearField
.query
    ld a,(Caps)
    and CAP_TRIN_GS
    ret z
    call Pulse_Position
    or a
    ret nz
    ld (GSLastPosition),bc
    ld (GSLastPosition+2),de
    ld de,ParamsAt
    ld hl,OrderLabel
    ld c,AttrTrackLabel
    call PutStr
    ld a,(GSLastPosition+1)
    inc a
    ld c,AttrTrackValue
    call ThreeDigits
    ld e,17
    ld hl,GSRowLabel
    ld c,AttrTrackLabel
    call PutStr
    ld a,(GSLastPosition)
    ld c,AttrTrackValue
    call ThreeDigits
    ld e,32
    ld hl,SpeedLabel
    ld c,AttrTrackLabel
    call PutStr
    ld a,(GSLastPosition+3)
    ld c,AttrTrackValue
    call ThreeDigits
    ld e,48
    ld hl,GSBpmLabel
    ld c,AttrTrackLabel
    call PutStr
    ld a,(GSLastPosition+2)
    ld c,AttrTrackValue
    jp ThreeDigits
