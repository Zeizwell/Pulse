; ASC Sound Master 0.x/1.x. AY API v3, один чип. End = начало неизменённого модуля.
; CHECK проверяет заголовок, INIT проходит потоки без синтеза и портов.
; PLAY сбрасывает самоменяющиеся операнды, TICK отдаёт прошлый пакет.
    module ASC
    AY_ENTRY AY_CHECK,Check
    AY_ENTRY AY_PLAY,Play
    AY_ENTRY AY_TICK,Tick
    AY_ENTRY AY_STOP,AYSilence
    AY_ENTRY AY_QUERY,ReadAY
    AY_ENTRY AY_RESUME,Success
    AY_ENTRY AY_INIT,Init
    AY_ENTRY AY_GET_ROW,CopyRow
    AY_ENTRY AY_PREPARE,Success


Check
    ld a,LoadASC
    ld (LoadStage),a
    ld hl,(Length32)
    ld de,9
    or a
    sbc hl,de
    jp c,Invalid
    ld a,(End)
    or a
    jp z,Invalid
    ld (SavedSP),sp
    ; В AS0 отсутствует байт петли. Смещения считаются от исходного End.
    ld hl,End
    ld de,Header
    ld bc,264
    ld a,9
    ld (HeaderSize),a
    ld a,(NewFormat)
    cp FMT_AS0
    jr nz,.copy
    ld a,8
    ld (HeaderSize),a
    ldi
    xor a
    ld (de),a
    inc de
    dec bc
.copy
    ldir
    ld a,(Header+8)
    ld b,a
    ld a,(Header+1)
    cp b
    jp nc,Invalid
    ld hl,(Length32)
    ld d,0
    ld e,b
    or a
    sbc hl,de
    jp c,Invalid
    ld a,(HeaderSize)
    ld e,a
    ld d,0
    sbc hl,de
    jp c,Invalid
    ld hl,Header+9
.order
    ld a,(hl)
    cp 43
    jp nc,Invalid
    inc hl
    djnz .order
    ld ix,Header+2
    ld b,3
.table
    ld l,(ix)
    ld h,(ix+1)
    ; Три таблицы могут быть расположены в любом порядке.
    ld a,(Header+8)
    ld e,a
    ld d,0
    push hl
    or a
    sbc hl,de
    jp c,Reject
    ld a,(HeaderSize)
    ld e,a
    ld d,0
    sbc hl,de
    jp c,Reject
    pop hl
    ld de,63
    ld a,b
    cp 3
    jr nz,.range
    ld e,5
.range
    add hl,de
    jp c,Invalid
    ld de,(Length32)
    or a
    sbc hl,de
    jp nc,Invalid
    inc ix
    inc ix
    djnz .table
    ld a,1
    ld b,0
    jp Pulse_RequireAY
Invalid
    ld a,ERR_FORMAT
    or a
    ret
Success
    xor a
    ret
SavedSP dw 0
Scanning db 0
Started db 0
CurrentOrder db 0
Pattern db 0
Row db 0
Changed db 0
Limit dw 0
Reject
    ld sp,(SavedSP)
    jp Invalid

Init
    ld (SavedSP),sp
    ld hl,TrackData
    ld de,TrackData+1
    ld bc,T_LIST+255-1
    ld (hl),0
    ldir
    ld hl,(Length32)
    ld de,End
    add hl,de
    dec hl
    ld (Limit),hl
    ld a,(Header+1)
    ld (TrackData+T_LOOP),a
    ld a,3
    ld (TrackData+T_CHANNELS),a
    ld a,(Header+8)
    ld (TrackData+T_ORDERS),a
    ld b,a
    ld de,TrackData+T_LIST
    ld hl,Header+9
    xor a
    ld ix,ScanSeen
    dup 43,n
    ld (ix+n),a
    edup
.list
    ld a,(hl)
    ld (de),a
    inc de
    inc hl
    push hl
    ld l,a
    ld h,0
    push de
    ld de,ScanSeen
    add hl,de
    pop de
    bit 0,(hl)
    jr nz,.known
    inc (hl)
    ld hl,TrackData+T_PATTERNS
    inc (hl)
.known
    pop hl
    djnz .list
    ld a,(End)
    ld (TrackData+T_SPEED),a
    ld a,50
    ld (TrackData+T_HZ),a
    ld a,1
    ld (Scanning),a

    call Reset
; На проходе считаем по строкам, включая изменения скорости F4.
.scan
    call DecodeRow
    ld a,(Speed)
    ld e,a
    ld d,0
    or a
    jr nz,.count
    inc d
.count
    ld hl,(TrackData+T_TICKS)
    add hl,de
    ld (TrackData+T_TICKS),hl
    jr nc,.next
    ld hl,TrackData+T_TICKS+2
    inc (hl)
    jp z,Reject
.next
    call Active
    jr nz,.scan
    ld a,(CurrentOrder)
    inc a
    ld hl,Header+8
    cp (hl)
    jr z,.done
    ld hl,Header+1
    cp (hl)
    jr nz,.scan
    ld hl,TrackData+T_TICKS
    ld de,TrackData+T_LOOP_TICKS
    dup 4
    ldi
    edup
    jr .scan
.done
    xor a
    ld (Scanning),a
    ld a,TRACK_ESTIMATE
    ld (TrackData+T_FLAGS),a
Metadata
    ld a,1
    ld (AyChips),a
    ld a,(End)
    ld (AySpeed),a
    ld a,(Header+8)
    ld (AyLength),a
    ld a,#3f
    ld (AyFlags),a
    ld hl,End
    ld a,(HeaderSize)
    ld e,a
    ld d,0
    add hl,de
    ld a,(Header+8)
    ld e,a
    add hl,de
    ld de,(Limit)
    ld c,63
    call AYHasRoom
    jp c,Success
    ld de,.signature
    ld b,19
    call AYMatch
    jp nz,Success
    push hl
    ld de,20
    add hl,de
    ld de,.by
    ld b,4
    call AYMatch
    jr nz,.single
    ld de,AyAuthor
    ld b,20
    call AYText
    ld b,20
    jr .title
.single
    ld b,44
.title
    pop hl
    ld de,AyTitle
    jp AYText
.signature db "ASM COMPILATION OF "
.by db " BY "

Play
    call ResetAY
    call Metadata
    call ResetRows
    CoreCopyWords RowData,RowFront,RowSize
    xor a
    ld (AyFxActive),a
    ld (EndCount),a
    ld (EndCount+1),a
    ld (Changed),a


    ld (Started),a
    call Reset
    jp Success
Tick
    ld a,(Started)
    cp 2
    jp z,AYFinish
    ld bc,#fffd
    ld a,#ff
    out (c),a
    ld a,(Regs+13)
    push af
    call Output
    pop af
    ld (AyRegs+13),a
    cp #ff
    jr z,.noShape
    ld (AyShapes),a
.noShape
    ld a,(Started)
    or a
    jr nz,.publish
    inc a
    ld (Started),a
    jp Calculate
.publish
    ld hl,Regs
    ld de,AyRegs
    dup 13
    ldi
    edup
    dup 3,n
    ld a,(Regs+8+n)
    ld (AyNotes+n*2+1),a
    or a
    ld a,NO_FIELD
    jr z,$+5
    ld a,(ChannelA+33*n+2)
    ld (AyNotes+n*2),a
    edup
    ld a,(Speed)
    ld (AySpeed),a
    ld a,(CurrentOrder)
    ld (AyOrder),a
    ld a,(Pattern)
    ld (AyPattern),a
    ld a,(Row)
    ld (AyRow),a
    ld a,(Changed)
    ld (RowData+R_UPDATED),a
    or a
    jr z,.same
    ld hl,(RowSerial)
    inc hl
    ld (RowSerial),hl
    ld (RowData+R_SERIAL),hl
    CoreCopyWords AYEventsNext,AyEvents,3*AyEventSize
.same
    call AYLevels
    CoreCopyWords RowData,RowFront,RowSize
    ld hl,(RowData+R_TIME)
    ld (AyTicks),hl
    ld hl,(RowData+R_TIME+2)
    ld (AyTicks+2),hl
.prepare

    xor a
    ld (Changed),a
    ld a,(Counter)
    dec a
    jp nz,Calculate
    call Active
    jp nz,Calculate
    ld a,(CurrentOrder)
    inc a
    ld hl,Header+8
    cp (hl)
    jp nz,Calculate
    ld a,2
    ld (Started),a
    ret
Active
    ld a,(ChannelA)
    ld hl,ChannelB
    or (hl)
    ld hl,ChannelC
    or (hl)
    and 1
    ret
BeginLog
    push hl
    push iy
    pop hl
    ld de,-(RowData+R_CELLS)
    add hl,de
    add hl,hl
    ld de,AYEventsNext
    add hl,de
    ld (LogPtr),hl
    ex de,hl
    ld hl,AyTicks
    dup 4
    ldi
    edup
    xor a
    ld (de),a
    inc de
    dec a
    ld (de),a
    pop hl
    ret
LogPtr dw 0
LogNote
    ld c,a
    ld a,(Scanning)
    or a
    ret nz
    push hl
    ld hl,(LogPtr)
    ld a,EventNote
    add a,l
    ld l,a
    ld (hl),c
    pop hl
    ret
Log
    push hl
    push bc
    ex de,hl
    ld hl,(LogPtr)
    ld a,l
    add a,EventCount
    ld l,a
    ld a,(hl)
    cp 19
    jr nc,.full
    inc (hl)
    ld b,a
    add a,l
    add a,EventCodes-EventCount
    ld l,a
    ld a,(de)
    ld (hl),a
    ld a,b
    add a,l
    add a,EventOffsets-EventCodes
    ld l,a
    ld (hl),e
    inc l
    ld a,d
    sub high End
    ld (hl),a
    jr .done
.full
    set 7,(hl)
.done
    pop bc
    pop hl
    ret


; Декодер хранит указатели в IX, а IY адресует только ячейку API.
; Проверка DE и длины строки выполняется на предварительном проходе.
ReadCode
    ld a,(Scanning)
    or a
    jr z,.record
    push hl
    ld hl,(Limit)
    or a
    sbc hl,de
    jp c,Reject
    ld hl,End
    or a
    sbc hl,de
    jp nc,Reject
    pop hl
    jp .read
.record
    ex de,hl
    call Log
    ex de,hl
    ld a,(de)
    cp #56
    jr c,.note
    cp #5f
    jr nz,.other
    ld a,NOTE_RELEASE
.note
    ld (iy+C_NOTE),a
    call LogNote
    jr .read
.other
    cp #60
    jr c,.read
    cp #a0
    jr nc,.instrument
    and 63
    ld c,a
    ld b,FX_SKIP
    call AddEffect
    jr .read
.instrument
    cp #c0
    jr nc,.orn
    and 31
    ld (iy+C_INSTR),a
    jr .read
.orn
    cp #e0
    jr nc,.vol
    and 31
    ld (iy+C_ORN),a
    jr .read
.vol
    cp #f0
    jr nc,.shape
    and 15
    jr z,.read
    ld (iy+C_VOLUME),a
    ld (iy+C_ENV),15
    jr .read
.shape
    cp #f9
    jr z,.porta
    cp #f8
    jr c,.parameter
    and 15
    bit 0,a
    jr nz,.read
    ld (iy+C_ENV),a
    jr .read
.parameter
    ld b,FX_NOISE
    cp #f0
    jr z,.arg
    cp #f4
    jr c,.read
    ld b,FX_SPEED
    jr z,.arg
    ld b,FX_SLIDE
    cp #f7
    jr c,.arg
.porta
    ld b,FX_PORTAMENTO
.arg
    inc de
    ld a,(de)
    dec de
    ld c,a
    call AddEffect
.read
    ld a,(de)
    inc de
    cp #60
    ret

; B = нормализованный эффект, C = байт параметра. Полный опкод
; и его смещение доступны отдельно в журнале AY.
AddEffect
    ld a,(iy+C_FXCOUNT)
    cp FX_COUNT
    jr nc,.full
    inc (iy+C_FXCOUNT)
    add a,a
    add a,a
    add a,C_FX
    push iy
    pop hl
    add a,l
    ld l,a
    jr nc,.store
    inc h
.store
    ld (hl),b
    inc hl
    ld (hl),c
    inc hl
    ld (hl),0
    inc hl
    ld (hl),0
    ret
.full
    set 0,(iy+C_FLAGS)
    ret

; Ядро ASC, адаптация локального листинга. Операнды с equ $+1 изменяются на месте.
Reset:
    xor a
    ld hl,ChannelA
    ld de,ChannelA+1
    ld bc,#0062
    ld (hl),a
    ldir
    ; До команды A0..BF/C0..DF нулевая петля вместо чтения кода из #0000.
    ld hl,EmptyStep
    dup 3,n
    ld (ChannelA+33*n+21),hl
    ld (ChannelA+33*n+27),hl
    edup
    ld (NextOrder),a
    ld (ChannelA+17),a
    ld (ChannelB+17),a
    ld (ChannelC+17),a
    inc a
    ld (Counter),a
    ld bc,End
    ld de,Header
    ld a,(de)
    inc de
    ld (Speed),a
    ld a,(de)
    inc de
    ld (Loop),a
    call ReadPtr
    ld (PatternBase),hl
    call ReadPtr
    ld (SampleBase),hl
    call ReadPtr
    ld (OrnBase),hl
    ld a,(de)
    inc de
    ld (Total),a
    ld (Orders),de
    xor a
    ld hl,Regs+0
    ld de,Regs+1
    ld bc,#000d
    ld (hl),a
    ldir
    dec a
    ld (Regs+7),a
    ld (Regs+13),a
    ret
EmptyStep db #c0,0,0
ChannelA ds 33
ChannelB ds 33
ChannelC ds 33
Regs ds 14
ChannelIndex db 0
Counter db 1
Calculate:
    ld hl,Counter
    dec (hl)
    jr nz,Synthesize
Speed equ $+1
    ld (hl),#06
    call DecodeRow
    jr Synthesize
DecodeRow
    call Active
    call z,LoadOrder
    ld a,(Row)
    inc a
    ld (Row),a
    ld a,7
    ld (Changed),a
    ld iy,RowData+R_CELLS+0*CELL_SIZE
    ld ix,ChannelA
    call Channel
    ld iy,RowData+R_CELLS+1*CELL_SIZE
    ld ix,ChannelB
    call Channel
    ld iy,RowData+R_CELLS+2*CELL_SIZE
    ld ix,ChannelC
    call Channel
    ret
Synthesize:
    xor a
    ld ix,ChannelA
    call Render
    ld a,#01
    ld ix,ChannelB
    call Render
    ld a,#02
    ld ix,ChannelC
    call Render
    ld a,(ChannelC+1)
    rlca
    ld b,a
    ld a,(ChannelB+1)
    or b
    rlca
    ld b,a
    ld a,(ChannelA+1)
    or b
    ld e,#07
    call StoreReg
    ret
; #ff в R13 пропускает запись. Повтор той же формы сохраняет ретриггер.
Output:
    ld hl,Regs+13
    ld de,#ffbf
    ld c,#fd
    ld a,(hl)
    inc a
    ld a,#0d
    jr nz,SendReg
    dec a
    dec hl
SendReg:
    ld b,a
    inc a
    and #09
    or (hl)
    ld a,b
    jr nz,SendByte
    dec a
    dec hl
    ld b,d
    out (c),a
    ld b,e
    outi
    inc a
SendByte:
    ld b,d
    out (c),a
    ld b,e
    db #ed,#ab
    dec a
    jp p,SendReg
    ld (Regs+13),a
    ret
StoreReg:
    push hl
    push de
    ld hl,Regs+0
    ld d,#00
    add hl,de
    ld (hl),a
    pop de
    pop hl
    ret
ReadPtr:
    ex de,hl
ReadOffset:
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    ex de,hl
    add hl,bc
    ret
LoadOrder:
Orders equ $+1
    ld hl,#0000
NextOrder equ $+1
    ld de,#0000
    add hl,de
    ld a,e
    ld (CurrentOrder),a
    inc a
Total equ $+1
    cp #01
    jr c,OrderReady
Loop equ $+1
    ld a,#00
OrderReady:
    ld (NextOrder),a
    ld a,#ff
    ld (Row),a
    ld a,(hl)
    ld (Pattern),a
    add a,a
    add a,(hl)
    add a,a
    ld h,d
    ld l,a
PatternBase equ $+1
    ld bc,#0000
    add hl,bc
    call ReadOffset
    ld (ChannelA+19),hl
    call ReadPtr
    ld (ChannelB+19),hl
    call ReadPtr
    ld (ChannelC+19),hl
    ld hl,ChannelA
    set 0,(hl)
    ld hl,ChannelB
    set 0,(hl)
    ld hl,ChannelC
    set 0,(hl)
    xor a
    ld (ChannelA+11),a
    ld (ChannelB+11),a
    ld (ChannelC+11),a
    ret
Channel:
    ld a,(Scanning)
    or a
    jr nz,.step
    ld a,(CurrentOrder)
    ld (iy+C_ORDER),a
    ld a,(Pattern)
    ld (iy+C_PATTERN),a
    ld a,(Row)
    ld (iy+C_ROW),a
    ld a,(Speed)
    ld (iy+C_SPEED),a
    ld (iy+C_NOTE),NO_FIELD
    ld (iy+C_INSTR),NO_FIELD
    ld (iy+C_ORN),NO_FIELD
    ld (iy+C_VOLUME),NO_FIELD
    ld (iy+C_ENV),NO_FIELD
    ld (iy+C_FLAGS),0
    ld (iy+C_FXCOUNT),0
    call BeginLog
.step
    dec (ix+17)
    ret p
    res 6,(ix+0)
    res 7,(ix+0)
    ld (ix+10),#00
    ld e,(ix+19)
    ld d,(ix+20)
Decode:
    call ReadCode
    jp c,Note
    ; В коротком канале после пропусков #ff может встретиться до
    ; завершения соседей. Как и в ASC, пропустить его при разборе.
    cp #ff
    jr z,Decode
    ld hl,Decode
    push hl
    sub #f0
    jr nc,Command
    add a,#10
    jr c,SetVolume
    add a,#20
    jr c,SelectOrn
    add a,#20
    jr c,SelectSample
    add a,#40
    ld (ix+16),a
    ret
SelectSample:
SampleBase equ $+1
    ld bc,#0000
    call Lookup
    ld (ix+21),l
    ld (ix+22),h
    ret
SelectOrn:
OrnBase equ $+1
    ld bc,#0000
    call Lookup
    ld (ix+27),l
    ld (ix+28),h
    ret
Lookup:
    add a,a
    ld h,#00
    ld l,a
    add hl,bc
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    add hl,bc
    ret
SetVolume:
    res 4,(ix+0)
    ld (ix+15),a
    ret nz
    set 4,(ix+0)
    ld (ix+15),#0f
    ret
Command:
    ; Младшая тетрада F0..FE. A сохраняется для записи R13.
    ld hl,Dispatch
    ld b,0
    ld c,a
    add hl,bc
    add hl,bc
    ld c,(hl)
    inc hl
    ld h,(hl)
    ld l,c
    ld c,b
    jp (hl)
Dispatch:
    dw NoiseBase,KeepSample,KeepOrn,KeepBoth,SetSpeed,SlideDown,SlideUp,Portamento
    dw Shape,SlideTo,Shape,Ignore,Shape,Ignore,Shape
NoiseBase:
    ld a,(de)
    inc de
    ld (ix+11),a
    ret
KeepBoth:
    call KeepOrn
KeepSample:
    set 6,(ix+0)
    ret
KeepOrn:
    set 7,(ix+0)
    ret
SetSpeed:
    ld a,(de)
    inc de
    ld (Counter),a
    ld (Speed),a
    ret
SlideDown:
    ld a,(de)
    neg
L4366:
    inc de
    push de
    ld (ix+18),a
    ld e,a
    rla
    sbc a,a
    ld d,a
    ld a,#ff
    jr L43DA
SlideUp:
    ld a,(de)
    jr L4366
Portamento:
    set 6,(ix+0)
    ld c,(ix+6)
    ld b,(ix+7)
SlideTo:
    ld a,(de)
    inc de
    ld (ix+18),a
    push de
    ld a,(de)
    cp #56
    jr c,L438E
    ld a,(ix+2)
L438E:
    call Period
    push de
    ld a,(ix+2)
    call Period
    ex de,hl
    add hl,bc
    pop de
    or a
    sbc hl,de
    push hl
    jr nc,L43A7
    ex de,hl
    xor a
    ld h,a
    ld l,a
    sbc hl,de
L43A7:
    ex de,hl
    ld a,(ix+18)
    neg
    ld c,a
    ld b,#11
    xor a
L43B1:
    adc a,a
    adc a,c
    jr c,L43B7
    sub c
    or a
L43B7:
    rl e
    rl d
    djnz L43B1
    pop bc
    bit 7,b
    jr nz,L43CC
    ex af,af'
    xor a
    ld h,a
    ld l,a
    sbc hl,de
    ex de,hl
    ex af,af'
    neg
L43CC:
    ld l,a
    rla
    sbc a,a
    ld h,a
    add hl,bc
    ld (ix+6),l
    ld (ix+7),h
    ld a,(ix+18)
L43DA:
    ld (ix+8),e
    ld (ix+9),d
    ld (ix+10),a
    pop de
    ret
Shape:
    ld (Regs+13),a
Ignore:
    ret
Note:
    cp #56
    jr c,L43FF
    cp #5e
    jr c,L445E
    jr z,L43F9
    res 2,(ix+0)
    jr L445E
L43F9:
    set 3,(ix+0)
    jr L445E
L43FF:
    ld (ix+2),a
    ld (ix+3),a
    ld a,(ix+11)
    ld (ix+12),a
    ld a,(ix+10)
    dec a
    jp p,L4419
    xor a
    ld (ix+6),a
    ld (ix+7),a
L4419:
    bit 6,(ix+0)
    jr nz,L4441
    xor a
    ld (ix+14),a
    ld (ix+4),a
    ld (ix+5),a
    ld l,(ix+21)
    ld h,(ix+22)
    ld (ix+23),l
    ld (ix+24),h
    set 2,(ix+0)
    res 3,(ix+0)
    res 1,(ix+0)
L4441:
    bit 7,(ix+0)
    jr nz,L4453
    ld l,(ix+27)
    ld h,(ix+28)
    ld (ix+29),l
    ld (ix+30),h
L4453:
    bit 4,(ix+0)
    jr z,L445E
    ld a,(de)
    inc de
    ld (Regs+11),a
L445E:
    ld a,(ix+16)
    ld (ix+17),a
    ld (ix+19),e
    ld (ix+20),d
    ld a,(de)
    inc a
    ret nz
    res 0,(ix+0)
    ret
Render:
    ld (ChannelIndex),a
    xor a
    bit 1,(ix+0)
    jr nz,L44ED
    bit 2,(ix+0)
    jr z,L44ED
    call SampleStep
    call OrnamentStep
    bit 3,(ix+1)
    jr nz,L4494
    ld a,(ix+12)
    ld (Regs+6),a
L4494:
    ld a,(ix+3)
    cp #56
    jr c,L44A0
    rla
    sbc a,a
    cpl
    and #55
L44A0:
    call Period
    ld l,(ix+4)
    ld h,(ix+5)
    add hl,de
    ld e,(ix+6)
    ld d,(ix+7)
    add hl,de
    ld a,(ChannelIndex)
    add a,a
    ld e,a
    ld a,l
    call StoreReg
    inc e
    ld a,h
    and #0f
    call StoreReg
    ld a,(ix+10)
    or a
    jr z,L44E0
    jp m,L44CD
    dec (ix+10)
L44CD:
    ld l,(ix+6)
    ld h,(ix+7)
    ld e,(ix+8)
    ld d,(ix+9)
    add hl,de
    ld (ix+6),l
    ld (ix+7),h
L44E0:
    ld a,(ix+0)
    cpl
    and #30
    ld a,(ix+13)
    jr nz,L44ED
    or #10
L44ED:
    ld d,a
    ld a,(ChannelIndex)
    add a,#08
    ld e,a
    ld a,d
    jp StoreReg
SampleStep:
    ld l,(ix+23)
    ld h,(ix+24)
    ld d,h
    ld e,l
    ld a,(hl)
    inc hl
    ld c,(hl)
    inc hl
    ld b,(hl)
    inc hl
    cp #20
    jr c,L4530
    bit 7,a
    jr nz,L451C
L450E:
    bit 6,a
    jr nz,L4524
L4512:
    bit 5,a
    jr z,L4530
    set 1,(ix+0)
    jr L4530
L451C:
    ld (ix+25),e
    ld (ix+26),d
    jr L450E
L4524:
    bit 3,(ix+0)
    jr nz,L4512
    ld l,(ix+25)
    ld h,(ix+26)
L4530:
    ld (ix+23),l
    ld (ix+24),h
    ld e,c
    ld c,a
    ld a,e
    rla
    sbc a,a
    ld d,a
    ld l,(ix+4)
    ld h,(ix+5)
    add hl,de
    ld (ix+4),l
    ld (ix+5),h
    ld a,b
    and #09
    ld (ix+1),a
    ld a,b
    and #06
    cp #02
    set 5,(ix+0)
    jr z,L4575
    res 5,(ix+0)
    jr c,L4575
    sub #05
    add a,(ix+14)
    jp p,L456E
    cp #f1
    adc a,#00
    jr L4572
L456E:
    cp #10
    adc a,#ff
L4572:
    ld (ix+14),a
L4575:
    ld a,b
    rrca
    rrca
    rrca
    rrca
    and #0f
    add a,(ix+14)
    jp p,L4583
    xor a
L4583:
    cp #10
    jr c,L4589
    ld a,#0f
L4589:
    ld d,a
    ld b,(ix+15)
L458D:
    add a,d
    djnz L458D
    and #f0
    rrca
    rrca
    rrca
    rrca
    ld (ix+13),a
    bit 5,(ix+0)
    jr z,L45EB
    bit 3,(ix+1)
    jr z,L45EB
    ld a,c
    add a,a
    add a,a
    add a,a
    sra a
    sra a
    sra a
    ld hl,Regs+11
    add a,(hl)
    ld (hl),a
    ret
OrnamentStep:
    ld l,(ix+29)
    ld h,(ix+30)
    ld d,h
    ld e,l
    ld a,(hl)
    inc hl
    ld b,(hl)
    inc hl
    cp #20
    jr c,L45DD
    bit 7,a
    jr nz,L45D5
L45C9:
    bit 6,a
    jr z,L45DD
    ld l,(ix+31)
    ld h,(ix+32)
    jr L45DD
L45D5:
    ld (ix+31),e
    ld (ix+32),d
    jr L45C9
L45DD:
    ld (ix+29),l
    ld (ix+30),h
    ld c,a
    ld a,b
    add a,(ix+3)
    ld (ix+3),a
L45EB:
    ld a,c
    and #10
    neg
    or c
    add a,(ix+12)
    and #1f
    ld (ix+12),a
    ret
Period:
    add a,a
    ld d,#00
    ld e,a
    ld hl,Periods
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)
    ret
Periods:
    db #dc,#0e,#07,#0e,#3e,#0d,#80,#0c,#cc,#0b,#22,#0b
    db #82,#0a,#ec,#09,#5c,#09,#d6,#08,#58,#08,#e0,#07
    db #6e,#07,#04,#07,#9f,#06,#40,#06,#e6,#05,#91,#05
    db #41,#05,#f6,#04,#ae,#04,#6b,#04,#2c,#04,#f0,#03
    db #b7,#03,#82,#03,#4f,#03,#20,#03,#f3,#02,#c8,#02
    db #a1,#02,#7b,#02,#57,#02,#36,#02,#16,#02,#f8,#01
    db #dc,#01,#c1,#01,#a8,#01,#90,#01,#79,#01,#64,#01
    db #50,#01,#3d,#01,#2c,#01,#1b,#01,#0b,#01,#fc,#00
    db #ee,#00,#e0,#00,#d4,#00,#c8,#00,#bd,#00,#b2,#00
    db #a8,#00,#9f,#00,#96,#00,#8d,#00,#85,#00,#7e,#00
    db #77,#00,#70,#00,#6a,#00,#64,#00,#5e,#00,#59,#00
    db #54,#00,#50,#00,#4b,#00,#47,#00,#43,#00,#3f,#00
    db #3c,#00,#38,#00,#35,#00,#32,#00,#2f,#00,#2d,#00
    db #2a,#00,#28,#00,#26,#00,#24,#00,#22,#00,#20,#00
    db #1e,#00,#1c,#00

HeaderSize db 0
Header ds 264
    align 512,0
End
    assert End <= #5800
    endmodule
