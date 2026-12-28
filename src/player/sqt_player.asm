; SQ-Tracker. AY API v3. Один поток либо два модуля SQT! в 02TS.
; Движок выводит регистры в разном порядке и может несколько раз
; перезаписать R13. Буферизуем пары (регистр, значение) без объединения.
    module SQT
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
    ld a,LoadSQT
    ld (LoadStage),a
    ld hl,(Length32)
    ld (First.Size),hl
    ld de,27
    or a
    sbc hl,de
    jp c,Invalid
    ld hl,End
    ld (First.Base),hl
    ld de,(Length32)
    add hl,de
    ld de,-16
    add hl,de
    push hl
    pop ix
    ld a,(ix+12)
    cp '0'
    jr nz,.one
    ld a,(ix+13)
    cp '2'
    jr nz,.one
    ld a,(ix+14)
    cp 'T'
    jr nz,.one
    ld a,(ix+15)
    cp 'S'
    jr nz,.one
    call Tag
    jp nz,Invalid
    ld l,(ix+4)
    ld h,(ix+5)
    ld (First.Size),hl
    ld de,End
    add hl,de
    jp c,Invalid
    ld (Second.Base),hl
    ld de,6
    add ix,de
    call Tag
    jp nz,Invalid
    ld e,(ix+4)
    ld d,(ix+5)
    ld (Second.Size),de
    ld hl,(First.Size)
    add hl,de
    jp c,Invalid
    ld de,16
    add hl,de
    jp c,Invalid
    ld de,(Length32)
    or a
    sbc hl,de
    jp nz,Invalid
    ld a,2
    jr .require
.one
    ld a,1
.require
    ld (Chips),a
    ld b,0
    call Pulse_RequireAY
    ret nz
    call First.Validate
    ret nz
    ld a,(Chips)
    dec a
    jp nz,Second.Validate
Success
    xor a
    ret
Tag
    ld a,(ix)
    cp 'S'
    ret nz
    ld a,(ix+1)
    cp 'Q'
    ret nz
    ld a,(ix+2)
    cp 'T'
    ret nz
    ld a,(ix+3)
    cp '!'
    ret
Invalid
    ld a,ERR_FORMAT
    or a
    ret
Chips db 1
Scanning db 0
SavedSP dw 0
Changed db 0
Primed db 0

; CHECK и INIT могут выйти из вложенной проверки. При ошибке вернуть
; стек вызывающей стороны. В IM1 исполняются уже проверенные потоки.
Reject
    ld sp,(SavedSP)
    jp Invalid

Init
    ld (SavedSP),sp
    ld a,1
    ld (Scanning),a
    call First.Relocate
    ld a,(Chips)
    dec a
    call nz,Second.Relocate
    ld hl,TrackData
    ld de,TrackData+1
    ld bc,T_LIST+255-1
    ld (hl),0
    ldir
    ld a,50
    ld (TrackData+T_HZ),a
    ld a,TRACK_ESTIMATE
    ld (TrackData+T_FLAGS),a
    ld hl,ScanSeen
    ld de,ScanSeen+1
    ld bc,255
    ld (hl),0
    ldir
    ld a,(Chips)
    ld b,a
    add a,a
    add a,b
    ld (TrackData+T_CHANNELS),a
    ld a,(First.Total)
    ld (TrackData+T_ORDERS),a
    ld b,a
    ld de,TrackData+T_LIST
    ld hl,(First.Orders)
    push hl
    ld a,(First.LoopIndex)
    ld (TrackData+T_LOOP),a
.list
    ld a,(hl)
    and #7f
    ld (de),a
    inc de
    push hl
    push de
    ld hl,ScanSeen
    ld e,a
    ld d,0
    add hl,de
    bit 0,(hl)
    jr nz,.seen
    inc (hl)
    ld hl,TrackData+T_PATTERNS
    inc (hl)
.seen
    pop de
    pop hl
    push de
    ld de,7
    add hl,de
    pop de
    djnz .list
    pop hl
    ld de,6
    add hl,de
    ld a,(hl)
    ld (TrackData+T_SPEED),a
    call First.Scan
    ld a,(Chips)
    dec a
    call nz,Second.Scan
    xor a
    ld (Scanning),a
    ld hl,First.Duration
    ld de,TrackData+T_TICKS
    ld bc,8
    ldir
Metadata
    ld a,(Chips)
    ld (AyChips),a
    ld a,(TrackData+T_SPEED)
    ld (AySpeed),a
    ld a,(First.Total)
    ld (AyLength),a
    ld a,#3f
    ld (AyFlags),a
    ; Поле +7 содержит служебную подпись компилятора, название берёт Q_NAME из файла.
    jp Success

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
    ld (Primed),a
    call First.Reset
    ld a,(Chips)
    dec a
    call nz,Second.Reset
    jp Success

; Выход регистров предшествует всем копированиям и расчёту. На первом
; прерывании посылаем нулевой буфер. Зацикленный пакет уже не выводим.
Tick
    ld a,(First.Finished)
    or a
    jp nz,AYFinish
    call First.Output
    ld a,(Chips)
    dec a
    jr z,.published
    call Second.Output
    ld bc,#fffd
    ld a,#ff
    out (c),a
.published
    ld a,(Primed)
    or a
    jp z,.prepare
    call First.Publish
    ld a,(Chips)
    dec a
    call nz,Second.Publish
    ld a,(First.Speed)
    ld (AySpeed),a
    ld a,(First.OrderIndex)
    ld (AyOrder),a
    ld a,(First.Pattern)
    ld (AyPattern),a
    ld a,(First.Row)
    ld (AyRow),a
    ld a,(Changed)
    ld (RowData+R_UPDATED),a
    or a
    jr z,.same
    ld hl,(RowSerial)
    inc hl
    ld (RowSerial),hl
    ld (RowData+R_SERIAL),hl
    CoreCopyWords AYEventsNext,AyEvents,6*AyEventSize
.same
    call AYLevels
    CoreCopyWords RowData,RowFront,RowSize
    ld hl,(RowData+R_TIME)
    ld (AyTicks),hl
    ld hl,(RowData+R_TIME+2)
    ld (AyTicks+2),hl
.prepare
    ld a,1
    ld (Primed),a
    xor a
    ld (Changed),a
    call First.Calculate
    ld a,(Chips)
    dec a
    ret z
    jp Second.Calculate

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



    macro SQ_ENGINE part,slot,chip,bits
    module part
Base dw 0
Size dw 0
Limit dw 0
Orders dw 0
LoopPtr dw 0
LoopIndex db 0
Total db 0
Duration ds 8
OrderIndex db 0
Pattern db 0
Row db 0
Finished db 0
Regs ds 14
Packet ds 42
Cursor dw Packet

; Заголовок SQT содержит адреса от произвольной базы. Первая таблица
; лежит по +10, а указатель по +12 задаёт конец цепочки релокаций.
Validate
    ld hl,(Size)
    ld de,16
    or a
    sbc hl,de
    jp c,@SQT.Invalid
    ld ix,(Base)
    ld hl,(Base)
    ld de,(Size)
    add hl,de
    dec hl
    ld (Limit),hl
    ld l,(ix+2)
    ld h,(ix+3)
    ld de,10
    or a
    sbc hl,de
    ex de,hl
    ld l,(ix+12)
    ld h,(ix+13)
    or a
    sbc hl,de
    bit 0,l
    jp nz,@SQT.Invalid
    ld bc,14
    or a
    sbc hl,bc
    jp c,@SQT.Invalid
    add hl,bc
    ld bc,(Size)
    or a
    sbc hl,bc
    jp nc,@SQT.Invalid
    ld l,(ix+8)
    ld h,(ix+9)
    or a
    sbc hl,de
    ld bc,(Size)
    or a
    sbc hl,bc
    jp nc,@SQT.Invalid
    jp @SQT.Success
Relocate
    ld ix,(Base)
    ld de,2
    push ix
    pop hl
    add hl,de
    ld (TableStart),hl
    ld de,8
    add hl,de
    ld e,(ix+2)
    ld d,(ix+3)
    or a
    sbc hl,de
    ld b,h
    ld c,l
    ld l,(ix+12)
    ld h,(ix+13)
    add hl,bc
    ld (PointersEnd),hl
    ex de,hl
    ld hl,(TableStart)
.loop
    ld a,(hl)
    add a,c
    ld (hl),a
    inc hl
    ld a,(hl)
    adc a,b
    ld (hl),a
    inc hl
    or a
    sbc hl,de
    add hl,de
    jr nz,.loop
    ld l,(ix+2)
    ld h,(ix+3)
    ld (Samples),hl
    ld l,(ix+4)
    ld h,(ix+5)
    ld (Ornaments),hl
    ld l,(ix+6)
    ld h,(ix+7)
    ld (Patterns),hl
    ld l,(ix+10)
    ld h,(ix+11)
    ld (LoopPtr),hl
    ld l,(ix+8)
    ld h,(ix+9)
    ld (Orders),hl
    ld b,0
    xor a
    ld (LoopIndex),a
.order
    ld de,(Limit)
    or a
    sbc hl,de
    jp nc,.last
    add hl,de
    ld a,(hl)
    or a
    jr z,.done
    ld de,(LoopPtr)
    or a
    sbc hl,de
    add hl,de
    jr nz,.next
    ld a,b
    ld (LoopIndex),a
.next
    ld de,7
    add hl,de
    inc b
    jr nz,.order
    jp @SQT.Reject
.last
    jp nz,@SQT.Reject
    add hl,de
    ld a,(hl)
    or a
    jp nz,@SQT.Reject
.done
    ld a,b
    or a
    jp z,@SQT.Reject
    ld (Total),a
    ret
TableStart dw 0
PointersEnd dw 0
Samples dw 0
Ornaments dw 0
Patterns dw 0
Scan
    call Reset
.scanLoop
    call DecodeRow
    ld a,(Speed)
    ld e,a
    ld d,0
    or a
    jr nz,.sum
    inc d
.sum
    ld hl,(Duration)
    add hl,de
    ld (Duration),hl
    jr nc,.check
    ld hl,Duration+2
    inc (hl)
    jp z,@SQT.Reject
.check
    call LastRow
    jr nz,.scanLoop
    ret
LastRow
    ld a,(Counter+1)
    dec a
    ret nz
    ld a,(OrderIndex)
    inc a
    ld hl,Total
    cp (hl)
    ret
Reset
    xor a
    ld (Finished),a
    ld (ForceMixer),a
    ld (Row),a
    dec a
    ld (OrderIndex),a
    ld hl,ChannelA
    ld de,ChannelA+1
    ld bc,86
    ld (hl),0
    ldir
    ld a,2
    ld (ChannelA+17),a
    dec a
    ld (ChannelB+17),a
    ld hl,Regs
    ld de,Regs+1
    ld bc,12
    ld (hl),0
    ldir
    ld hl,Packet
    ld (Cursor),hl
    ld a,#08
    ld (ChannelA),a
    ld (ChannelB),a
    ld (ChannelC),a
    ld bc,#0101
    call SetCounters
    ld hl,(Orders)
    ld ix,ChannelA
    call FetchOrder
    call Prefetch
    call Prefetch
    ld de,#073f
L4B14:
    call Store
    ld e,#00
    inc d
    ld a,d
    cp #0c
    jr nz,L4B14
    ret

; Портовый вывод вызывается в самом начале IM1. Регистр без записи
; сохраняет старое значение. R13 = #FF в снимке означает нет ретриггера.
Output
    ld bc,#fffd
    ld a,chip
    out (c),a
    ld hl,Packet
    ld de,(Cursor)
.send
    ld a,l
    cp e
    ret z
    ld b,#ff
    ld a,(hl)
    out (c),a
    inc hl
    ld b,#bf
    ld a,(hl)
    out (c),a
    inc hl
    jr .send
Publish
    ld hl,Regs
    ld de,AyRegs+slot*14
    dup 14
    ldi
    edup
    ld a,(Regs+13)
    cp #ff
    jr z,.notes
    ld (AyShapes+slot),a
.notes
    dup 3,n
    ld a,(Regs+8+n)
    ld (AyNotes+slot*6+2*n+1),a
    ld a,(ChannelC-29*n+12)
    ld (AyNotes+slot*6+2*n),a
    edup
    ret
Calculate
    ld hl,Packet
    ld (Cursor),hl
    ld a,#ff
    ld (Regs+13),a
    ld a,(Counter)
    dec a
    jr nz,.run
    call LastRow
    jr nz,.run
    ld a,1
    ld (Finished),a
    ret
.run
    ld hl,Counter
    dec (hl)
    jp nz,Render
    call DecodeRow
    jp Render
DecodeRow
    ld hl,Counter
    ld a,(Row)
    inc a
    ld (Row),a
Speed equ $+1
    ld (hl),#00
    inc hl
    dec (hl)
    ld a,(hl)
    or a
    call z,LoadOrder
    cp #04
    call c,Prefetch
    ld a,(@SQT.Scanning)
    or a
    jr nz,.silent
    ld a,(@SQT.Changed)
    or bits
    ld (@SQT.Changed),a
.silent
    ld iy,RowData+R_CELLS+(slot*3+2)*CELL_SIZE
    ld ix,ChannelA
    ld c,#24
    call Channel
    ld iy,RowData+R_CELLS+(slot*3+1)*CELL_SIZE
    ld ix,ChannelB
    ld c,#12
    call Channel
    ld iy,RowData+R_CELLS+(slot*3+0)*CELL_SIZE
    ld ix,ChannelC
    ld c,#09
    call Channel
    ret
Render:
    xor a
    ld l,a
    ld h,a
    ld (Mixer),hl
    ld ix,ChannelA
    call Synthesize
    call Synthesize
    call Synthesize
Mixer equ $+1
    ld bc,#0000
    ld a,b
    rla
    rla
    rla
    or c
    cpl
ForceMixer equ $+1
    or #00
    ld e,a
    ld d,#07
Store:
    push af
    ld a,(@SQT.Scanning)
    or a
    jr nz,.skip
    push hl
    ld hl,(Cursor)
    ld (hl),d
    inc hl
    ld (hl),e
    inc hl
    ld (Cursor),hl
    push de
    ld hl,Regs
    ld a,e
    ld e,d
    ld d,0
    add hl,de
    ld (hl),a
    pop de
    pop hl
.skip
    pop af
    ret
Prefetch:
NextOrderPtr equ $+1
    ld hl,#bc87
Target equ $+2
    ld ix,ChannelA
FetchOrder:
    ld a,(hl)
    or a
    jr nz,L4B88
    ld hl,(LoopPtr)
L4B88:
    ld b,(hl)
    rl b
    res 5,(ix+0)
    jr nc,L4B95
    set 5,(ix+0)
L4B95:
    inc hl
    ld a,(hl)
    and #0f
    ld (ix+26),a
    ld a,(hl)
    and #f0
    rra
    rra
    rra
    rra
    cp #09
    jr c,L4BAA
    sub #09
    cpl
L4BAA:
    ld (ix+24),a
    inc hl
    ld (NextOrderPtr),hl
    ld l,b
    ld h,#00
    ld de,(Patterns)
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc de
    ld (ix+22),e
    ld (ix+23),d
    ld de,#001d
    add ix,de
    ld (Target),ix
    ret
LoadOrder:
    ld hl,OrderIndex
    inc (hl)
    xor a
    ld (Row),a
    ld a,(OrderIndex)
    ld e,a
    ld d,0
    ld l,e
    ld h,d
    add hl,hl
    add hl,hl
    add hl,hl
    or a
    sbc hl,de
    ld de,(Orders)
    add hl,de
    ld a,(hl)
    and #7f
    ld (Pattern),a
    ld a,(OrderIndex)
    ld hl,LoopIndex
    cp (hl)
    jr nz,.transfer
    ld hl,(Duration)
    ld (Duration+4),hl
    ld hl,(Duration+2)
    ld (Duration+6),hl
.transfer
    ld a,(L4FC1)
    ld (L4FB2),a
    ld a,(L4FDE)
    ld (L4FCF),a
    ld a,(L4FFB)
    ld (L4FEC),a
    ld hl,(L4FBD)
    dec hl
    ld b,(hl)
    inc hl
    ld (L4FB9),hl
    ld hl,(L4FDA)
    ld (L4FD6),hl
    ld hl,(L4FF7)
    ld (L4FF3),hl
    ld hl,(L4FBF)
    ld (L4FBB),hl
    ld hl,(L4FDC)
    ld (L4FD8),hl
    ld hl,(L4FF9)
    ld (L4FF5),hl
    ld hl,(NextOrderPtr)
    ld c,(hl)
    inc hl
    ld (NextOrderPtr),hl
    ld hl,ChannelA
    ld (Target),hl
    ld a,#03
    ld d,#00
L4C18:
    res 4,(hl)
    bit 5,(hl)
    jr z,L4C20
    set 4,(hl)
L4C20:
    ld e,#15
    add hl,de
    ld (hl),d
    ld e,#08
    add hl,de
    dec a
    jr nz,L4C18
SetCounters:
    ld (Counter),bc
    ld a,c
SetTempo:
    ld (Speed),a
    ld a,b
    ret
Channel:

    ld a,(@SQT.Scanning)
    or a
    jr nz,.step
    push bc
    ld a,(OrderIndex)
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
    call @SQT.BeginLog
    pop bc
.step
    ld a,(ix+21)
    or a
    jr z,L4C44
    dec (ix+21)
    bit 7,(ix+0)
    jr nz,L4C81
    ret
L4C44:
    ld e,(ix+18)
    ld d,(ix+19)
    set 6,(ix+0)
    res 7,(ix+0)
Stream:
    call Capture
    inc de
    bit 7,a
Stream_Continue:
    jr z,CheckNote
    ld (ix+18),e
    ld (ix+19),d
    ld b,a
    bit 6,a
    jr z,L4C6F
    dec de
    ld (ix+27),e
    ld (ix+28),d
L4C6A:
    and #1f
    jp Sample
L4C6F:
    bit 5,a
    jr nz,L4C94
    and #0f
    bit 4,b
    jr z,L4C7B
    neg
L4C7B:
    add a,(ix+12)
    ld (ix+12),a
L4C81:
    ld e,(ix+27)
    ld d,(ix+28)
    res 6,(ix+0)
Decode:
    call Capture
    bit 7,a
Decode_Continue:
    jr nz,L4C6A
    inc de
    jp Arguments
L4C94:
    and #0f
    ld (ix+21),a
    bit 4,b
    ret z
    or a
    jr z,L4C81
    set 7,(ix+0)
    jr L4C81
CheckNote:
    cp #60
    jp c,Note
    sub #60
    cp #0f
    jr c,L4CC1
    ld hl,ForceMixer
    ld b,a
    ld a,(hl)
    or c
    ld (hl),a
    set 3,(ix+0)
    ld a,b
    sub #0f
    jp z,L4D6C
L4CC1:
    dec a
    ex de,hl
    ld c,(hl)
    inc hl
    bit 6,(ix+0)
    jr z,L4CD5
    ld (ix+18),l
    ld (ix+19),h
    res 6,(ix+0)
L4CD5:
    cp #08
    jr c,L4CEA
    set 0,(ix+0)
    ld l,c
    ld e,a
    ld d,#0d
    call Store
    ld d,#0b
    ld e,l
    jp Store
L4CEA:
    cp #06
    jr nc,L4D3D
    bit 4,(ix+0)
    ret z
    or a
    jr nz,L4CFD
    ld a,c
L4CF7:
    and #0f
    ld (ix+11),a
    ret
L4CFD:
    dec a
    jr nz,L4D06
    ld a,c
    add a,(ix+11)
    jr L4CF7
L4D06:
    dec a
    jr nz,L4D14
    ld a,c
    ld (L4FB2),a
    ld (L4FCF),a
    ld (L4FEC),a
    ret
L4D14:
    dec a
    jr nz,L4D28
    ld b,#03
    ld de,#001d
    ld hl,L4FB2
L4D1F:
    ld a,(hl)
    add a,c
    and #0f
    ld (hl),a
    add hl,de
    djnz L4D1F
    ret
L4D28:
    ld hl,Counter
    dec a
    jr nz,L4D39
    ld a,c
L4D2F:
    and #1f
    jr nz,L4D35
    ld a,#20
L4D35:
    ld (hl),a
    jp SetTempo
L4D39:
    ld a,(hl)
    add a,c
    jr L4D2F
L4D3D:
    sub #06
    ld b,#00
    ld a,c
    ld c,b
    jr nz,L4D48
    dec b
    neg
L4D48:
    set 2,(ix+0)
    ld (ix+13),c
    ld (ix+14),c
    ld (ix+15),a
    ld (ix+16),b
    ret
Note:
    ld (iy+C_NOTE),a
    ld (ix+12),a
    dec de
    ld (ix+27),e
    ld (ix+28),d
    inc de
    call Arguments
    bit 6,(ix+0)
    ret z
L4D6C:
    ld (ix+18),e
    ld (ix+19),d
    ret
Arguments:
    ld a,(de)
    inc de
    bit 7,a
    jr z,L4D95
    ld b,a
    rra
    and #1f
    call nz,Sample
    bit 6,b
    ret z
    ld a,(de)
    and #f0
    rr b
    rra
    rra
    rra
    srl a
    call nz,Ornament
    ld a,(de)
    inc de
    and #0f
    ret z
L4D95:
    jp L4CC1
Sample:
    ld (iy+C_INSTR),a
    push bc
    add a,a
    ld c,a
    ld b,#00
    ld a,(ix+0)
    and #f0
    ld (ix+0),a
    ld hl,(Samples)
    add hl,bc
    ld c,(hl)
    inc hl
    ld b,(hl)
    push ix
    pop hl
    inc hl
    ld (hl),c
    inc hl
    ld (hl),b
    inc bc
    inc bc
    inc hl
    ld (hl),c
    inc hl
    ld (hl),b
    inc hl
    ld (hl),#20
    inc hl
    ld (L4DD5),hl
    pop bc
    ld hl,ForceMixer
    ld a,(hl)
    or c
    xor c
    ld (hl),a
    ret
Ornament:
    ld (iy+C_ORN),a
    add a,a
    ld c,a
    ld b,#00
    ld hl,(Ornaments)
    add hl,bc
    ld c,(hl)
    inc hl
    ld b,(hl)
L4DD5 equ $+1
    ld hl,#0000
    ld (hl),c
    inc hl
    ld (hl),b
    inc hl
    inc bc
    inc bc
    ld (hl),c
    inc hl
    ld (hl),b
    inc hl
    ld (hl),#20
    set 1,(ix+0)
    ret
L4DE8:
    ld hl,Mixer
    rl (hl)
    inc hl
    rl (hl)
    ld a,(ix+17)
    add a,#08
    ld d,a
    call Store
    jp NextChannel
Synthesize:
    ld l,(ix+3)
    ld h,(ix+4)
    ld bc,#fffd
    ld d,(ix+0)
    ld e,#00
    bit 3,d
    jr nz,L4DE8
    ld a,(hl)
    and #0f
    jp nz,L4E1F
    bit 0,d
    jr z,L4E25
    ld e,#10
    jp L4E25
L4E1F:
    sub (ix+11)
    jr c,L4E25
    ld e,a
L4E25:
    ld a,(ix+17)
    add a,#08
    push de
    ld d,a
    call Store
    pop de
    ld a,(hl)
    inc hl
    and #f0
    rra
    rra
    rra
    ld d,#06
    ld e,(hl)
    rl e
    bit 5,(hl)
    jr z,L4E4A
    adc a,#00
    push de
    push af
    ld e,a
    call Store
    pop af
    pop de
L4E4A:
    ld a,e
    rla
    ex de,hl
    ld hl,Mixer
    rl (hl)
    inc hl
    rla
    rl (hl)
    ex de,hl
    ld a,(hl)
    and #1f
    ld d,a
    inc hl
    ld e,(hl)
    inc hl
    push de
    ld d,#00
    dec (ix+5)
    jp nz,L4E85
    ld l,(ix+1)
    ld h,(ix+2)
    ld a,(hl)
    inc hl
    cp #20
    ld c,(hl)
    inc hl
    jr nz,L4E7D
    set 3,(ix+0)
    res 1,(ix+0)
L4E7D:
    ld b,a
    add a,a
    add a,b
    ld e,a
    add hl,de
    ld (ix+5),c
L4E85:
    ld (ix+3),l
    ld (ix+4),h
    ld a,(ix+12)
    bit 1,(ix+0)
    jr z,L4EBE
    ld l,(ix+8)
    ld h,(ix+9)
    add a,(hl)
    inc hl
    dec (ix+10)
    jp nz,L4EB8
    ex af,af'
    ld l,(ix+6)
    ld h,(ix+7)
    ld a,(hl)
    inc hl
    cp #20
    ld e,b
    jr z,L4EB2
    ld c,(hl)
    ld e,a
L4EB2:
    inc hl
    add hl,de
    ld (ix+10),c
    ex af,af'
L4EB8:
    ld (ix+8),l
    ld (ix+9),h
L4EBE:
    add a,(ix+20)
    cp #2d
    jr nc,L4ED0
    add a,a
    ld e,a
    ld hl,LowPeriods
    add hl,de
    ld d,(hl)
    inc hl
    jp L4ED5
L4ED0:
    ld e,a
    ld hl,HighPeriods
    add hl,de
    cp #60
    jr c,.table
    cp #b7
    jr nc,.header
    ; При переполнении номера ноты читаются поля одного из трёх каналов.
    sub #60
.channelIndex
    cp 29
    jr c,.field
    sub 29
    jr .channelIndex
.field
    push hl
    ld e,a
    ld hl,@SQT.PointerFields
    add hl,de
    ld e,(hl)
    pop hl
    inc e
    jr z,.table
    dec e
    jr .pointer
.header
    ; За счётчиками эталона с #c544 шёл заголовок модуля.
    cp #b9
    jr c,.table
    ld hl,(Base)
    ld bc,-#b9
    add hl,bc
    add hl,de
    cp #bb
    jr c,.table
    ld bc,(PointersEnd)
    or a
    sbc hl,bc
    add hl,bc
    jr nc,.table
    ; Восстанавливаем адрес эталона для байта таблицы указателей.
.pointer
    bit 0,e
    jr nz,.word
    dec hl
.word
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    ld a,h
    or l
    jr z,.low
    ld bc,(Base)
    or a
    sbc hl,bc
    ld bc,#c544
    add hl,bc
    bit 0,e
    jr nz,.low
    ld l,h
.low
    ld e,l
    or a
    jr PeriodReady
.table
    or a
L4ED5:
    ld e,(hl)
PeriodReady:
    ex de,hl
    pop de
    bit 4,d
    res 4,d
    jr z,L4EE0
    add hl,de
    db #01
L4EE0:
    sbc hl,de
    bit 2,(ix+0)
    jr z,L4EFE
    ld c,(ix+13)
    ld b,(ix+14)
    add hl,bc
    ex de,hl
    ld l,(ix+15)
    ld h,(ix+16)
    add hl,bc
    ld (ix+13),l
    ld (ix+14),h
    ex de,hl
L4EFE:
    ld a,(ix+17)
    add a,a
    ld d,a
    ld e,l
    call Store
    ld a,(ix+17)
    add a,a
    inc a
    ld d,a
    ld e,h
    call Store
NextChannel:
    ld de,#001d
    add ix,de
    ret
LowPeriods:
    db #0d,#5d,#0c,#9c,#0b,#e7,#0b,#3c,#0a,#9b,#0a,#02
    db #09,#73,#08,#eb,#08,#6b,#07,#f2,#07,#80,#07,#14
    db #06,#ae,#06,#4e,#05,#f4,#05,#9e,#05,#4f,#05,#01
HighPeriods equ $+9
    db #04,#b9,#04,#75,#04,#35,#03,#f9,#03,#c0,#03,#8a
    db #03,#57,#03,#27,#02,#fa,#02,#cf,#02,#a7,#02,#81
    db #02,#5d,#02,#3b,#02,#1b,#01,#fc,#01,#e0,#01,#c5
    db #01,#ac,#01,#94,#01,#7d,#01,#68,#01,#53,#01,#40
    db #01,#2e,#01,#1d,#01,#0d,#fe,#f0,#e2,#d6,#ca,#be
    db #b4,#aa,#a0,#97,#8f,#87,#7f,#78,#71,#6b,#65,#5f
    db #5a,#55,#50,#4c,#47,#43,#40,#3c,#39,#35,#32,#30
    db #2d,#2a,#28,#26,#24,#22,#20,#1e,#1c,#1b,#19,#18
ChannelA equ $+9
    db #16,#15,#14,#13,#12,#11,#10,#0f,#0e,#00,#00,#00
L4FB2 equ $+8
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
L4FB9 equ $+3
L4FBB equ $+5
L4FBD equ $+7
L4FBF equ $+9
L4FC1 equ $+11
    db #00,#00,#02,#00,#00,#00,#00,#00,#00,#00,#00,#00
ChannelB equ $+2
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
L4FCF equ $+1
L4FD6 equ $+8
L4FD8 equ $+10
    db #00,#00,#00,#00,#00,#00,#00,#01,#00,#00,#00,#00
L4FDA:
L4FDC equ $+2
L4FDE equ $+4
ChannelC equ $+7
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
L4FEC equ $+6
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
L4FF3 equ $+1
L4FF5 equ $+3
L4FF7 equ $+5
L4FF9 equ $+7
L4FFB equ $+9
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
Counter:
    db #01,#08

Capture
    ld a,(@SQT.Scanning)
    or a
    jr z,.log
    ld hl,(Limit)
    or a
    sbc hl,de
    jp c,@SQT.Reject
    ld hl,(Base)
    or a
    sbc hl,de
    jp nc,@SQT.Reject
    ld a,(de)
    ret
.log
    push de
    ex de,hl
    call @SQT.Log
    pop de
    ld a,(de)
    ret
    endmodule
    endm
; 1 — младший байт указателя, 0 — старший, #ff — обычное поле.
PointerFields
    db #ff,1,0,1,0,#ff,1,0,1,0,#ff,#ff,#ff,#ff,#ff,#ff,#ff,#ff
    db 1,0,#ff,#ff,1,0,#ff,#ff,#ff,1,0
    SQ_ENGINE First,0,#ff,7
    SQ_ENGINE Second,1,#fe,56
    align 512,0
End
    assert End <= #5800
    endmodule
