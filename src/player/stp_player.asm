; Sound Tracker Pro. AY API v3. Декодер распределяет A, B и C по трём
; прерываниям. Снимок строки открываем после C, когда готовы все три.
; Данные сразу после End. INIT один раз переводит смещения в адреса.
    module STP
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
    ld a,LoadSTP
    ld (LoadStage),a
    ld hl,(Length32)
    ld de,44
    or a
    sbc hl,de
    jp c,Invalid
    ld a,(End)
    cp 3
    jp c,Invalid
    ld ix,End+1
    ld de,10
    ld b,4
.table
    ld l,(ix)
    ld h,(ix+1)
    push hl
    or a
    sbc hl,de
    pop de
    jp c,Invalid
    inc ix
    inc ix
    djnz .table
    ld hl,(Length32)
    or a
    sbc hl,de
    jp c,Invalid
    ld de,30
    sbc hl,de
    jp c,Invalid
    ld hl,(End+1)
    ld de,End
    add hl,de
    ld (ListStart),hl
    ld a,(hl)
    or a
    jr z,Invalid
    ld c,a
    ld b,0
    inc hl
    inc hl
    add hl,bc
    add hl,bc
    ld bc,(End+3)
    ex de,hl
    add hl,bc
    ld (Patterns),hl
    or a
    sbc hl,de
    jr c,Invalid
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
ListStart dw 0
Patterns dw 0
Limit dw 0
CurrentOrder db 0
Pattern db 0
Row db 0
Changed db 0
Scanning db 0
Started db 0
Finished db 0
SavedSP dw 0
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
    ld a,50
    ld (TrackData+T_HZ),a
    ld a,TRACK_ESTIMATE
    ld (TrackData+T_FLAGS),a
    ld hl,ScanSeen
    ld de,ScanSeen+1
    ld bc,255
    ld (hl),0
    ldir
    ld a,3
    ld (TrackData+T_CHANNELS),a
    ld a,(End)
    ld (TrackData+T_SPEED),a
    ld hl,(ListStart)
    ld b,(hl)
    ld a,b
    ld (TrackData+T_ORDERS),a
    inc hl
    ld a,(hl)
    cp b
    jr c,.loopOk
    xor a
.loopOk
    ld (TrackData+T_LOOP),a
    inc hl
    ld de,TrackData+T_LIST
.order
    ld a,(hl)
    inc hl
    inc hl
    ld c,0
.div6
    sub 6
    jr c,.number
    inc c
    jr .div6
.number
    add a,6
    jp nz,Reject
    ld a,c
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
    djnz .order
    ; Число указателей вычисляется из размера файла. В старых STP
    ; счётчик по +9 бывает нулевым. Не изменяем память за модулем.
    ld hl,(Length32)
    ld de,End
    add hl,de
    ld (Limit),hl
    ld de,(Patterns)
    or a
    sbc hl,de
    jp c,Reject
    srl h
    rr l
    ld b,h
    ld c,l
    ld hl,End
.relocate
    push hl
    ld a,(de)
    inc de
    add a,l
    ld l,a
    ld a,(de)
    adc a,h
    ld (de),a
    dec de
    ld a,l
    ld (de),a
    inc de
    inc de
    pop hl
    dec bc
    ld a,b
    or c
    jr nz,.relocate
    ; Синтезатор изменяет собственные команды. Чистый образ нужен
    ; для повторного PLAY и восстановления после прохода INIT.
    ld hl,End
    ld de,PeriodTail
    ld bc,64
    ldir
    ; В эталоне INIT израсходовал счётчик указателей по +9.
    xor a
    ld (PeriodTail+9),a
    ld hl,Reset
    ld de,Snapshot
    ld bc,EngineEnd-Reset
    ldir
    ld a,1
    ld (Scanning),a
    call Reset
.scan
    call Calculate
    ld a,(Finished)
    or a
    jr nz,.done
    ld hl,(TrackData+T_TICKS)
    inc hl
    ld (TrackData+T_TICKS),hl
    ld a,h
    or l
    jr nz,.scan
    ld hl,TrackData+T_TICKS+2
    inc (hl)
    ld a,(hl)
    cp 4
    jp nc,Reject
    jr .scan
.done
    xor a
    ld (Scanning),a
Metadata
    ld a,1
    ld (AyChips),a
    ld a,(End)
    ld (AySpeed),a
    ld a,(TrackData+T_ORDERS)
    ld (AyLength),a
    ld a,#3f
    ld (AyFlags),a
    ld hl,End+10
    ld de,(ListStart)
    jp AYStpTitle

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
    ld hl,Snapshot
    ld de,Reset
    ld bc,EngineEnd-Reset
    ldir
    call Reset
    jp Success
Tick
    ld a,(Finished)
    or a
    jp nz,AYFinish
    ld bc,#fffd
    ld a,#ff
    out (c),a
    ld a,(Started)
    or a
    jr nz,.send
    inc a
    ld (Started),a
    ld a,12
    out (c),a
    ld b,#bf
    xor a
    out (c),a
    call Output
    jp Calculate
.send
    call Output
    ld hl,Tones
    ld de,AyRegs
    dup 6
    ldi
    edup
    ld hl,(Mixer)
    ld a,h
    ld (de),a
    inc de
    ld a,l
    ld (de),a
    inc de
    ld hl,Volumes
    dup 3
    ldi
    edup
    ld a,(EnvLow)
    ld (AyRegs+11),a
    ld a,(Shape)
    or a
    jr nz,.env
    dec a
    jr .store
.env
    ld (AyShapes),a
.store
    ld (AyRegs+13),a
    dup 3,n
    ld a,(Volumes+n)
    ld (AyNotes+n*2+1),a
    ld a,(Notes+n)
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
    jp Calculate

; В STP R13=0 в буфере означает отсутствие команды. При повторной
; форме посылаются и R13, и R11. IX содержит шум и маски микшера.
Output
    ld ix,(Mixer)
    ld hl,L4994
    ld de,#ffbf
    ld bc,#fffd
    ld a,#0d
    out (c),a
Shape equ $+1
    ld a,#00
    or a
    jr z,L4E7D
    ld b,e
    out (c),a
    ld a,#0b
    ld b,d
    out (c),a
    ld b,e
EnvLow equ $+1
    ld a,#00
    out (c),a
    ld b,d
L4E7D:
    ld a,#0a
    out (c),a
    ld b,e
    outd
    dec a
    ld b,d
    out (c),a
    ld b,e
    outd
    dec a
    ld b,d
    out (c),a
    ld b,e
    outd
    dec a
    ld b,d
    out (c),a
    ld b,e
    ld a,ixl
    out (c),a
    ld a,#06
    ld b,d
    out (c),a
    ld b,e
    ld a,ixh
    out (c),a
    ld a,#05
    ld b,d
    out (c),a
    ld b,e
    outd
    dec a
    ld b,d
    out (c),a
    ld b,e
    outd
    dec a
    ld b,d
    out (c),a
    ld b,e
    outd
    dec a
    ld b,d
    out (c),a
    ld b,e
    outd
    dec a
    ld b,d
    out (c),a
    ld b,e
    outd
    dec a
    ld b,d
    out (c),a
    ld b,e
    outd
    ret
Mixer dw #003f
Notes db #ff,#ff,#ff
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



; Вызывается только на границе строки, до декодирования канала A.
OpenRow
    ld a,(Scanning)
    or a
    ret nz
    ld iy,RowData+R_CELLS
    ld b,3
.loop
    ld a,(Order)
    ld (iy+C_ORDER),a
    ld a,(Row)
    ld (iy+C_ROW),a
    ld a,(Pattern)
    ld (iy+C_PATTERN),a
    ld a,(Speed)
    ld (iy+C_SPEED),a
    ld (iy+C_NOTE),NO_FIELD
    ld (iy+C_INSTR),NO_FIELD
    ld (iy+C_ORN),NO_FIELD
    ld (iy+C_VOLUME),NO_FIELD
    ld (iy+C_ENV),NO_FIELD
    ld (iy+C_FLAGS),0
    ld (iy+C_FXCOUNT),0
    push bc
    call BeginLog
    pop bc
    ld de,CELL_SIZE
    add iy,de
    djnz .loop
    ret
; HL указывает на опкод, IY на ячейку. BC и DE нужны движку.
ReadCode
    push bc
    push de
    ld a,(Scanning)
    or a
    jr z,.capture
    ld de,(Limit)
    or a
    sbc hl,de
    jp nc,Reject
    add hl,de
    ld de,Blank
    or a
    sbc hl,de
    jp c,Reject
    add hl,de
    jr .done
.capture
    call Log
    ld a,(hl)
    cp #61
    jr nc,.sample
    dec a
    ld (iy+C_NOTE),a
    call LogNote
    jr .done
.sample
    cp #70
    jr nc,.orn
    and 15
    ld (iy+C_INSTR),a
    jr .done
.orn
    cp #80
    jr nc,.command
    and 15
    ld (iy+C_ORN),a
    ld (iy+C_ENV),15
    jr .done
.command
    cp #c0
    jr c,.done
    cp #d0
    jr nc,.rest
    and 15
    ld (iy+C_ENV),a
    jr .done
.rest
    cp #e0
    jr nc,.vol
    ld (iy+C_NOTE),NOTE_RELEASE
    jr .done
.vol
    cp #f1
    jr c,.done
    neg
    ld (iy+C_VOLUME),a
.done
    pop de
    pop bc
    ld a,(hl)
    inc hl
    cp #c0
    ret
; Смещения +1/+2 являются операндами команд, не внешними переменными.
Reset
    xor a
    ld (Finished),a
    ld (CurrentOrder),a
    ld (Changed),a
    ld (Pattern),a
    ld (Row),a
    ld hl,#003f
    ld (Mixer),hl
    ld hl,End
    ld (L4988),hl
    ld a,#fc
    ld (L4D34),a
    ld (L4D9E),a
    ld (L4E0B),a
    ld a,(hl)
    inc hl
    ld (Speed),a
    ld (Empty+#114),a
    call L4982
    ld a,(hl)
    ld (OrderCount),a
    inc hl
    ld a,(hl)
    ; Петля перехватывается в AdvanceOrder.
    inc hl
    ld (OrderList),hl
    call L4981
    ld (PatternTable),hl
    push hl
    call L4981
    ld (L4C3B),hl
    ld (L4B4B),hl
    ld (L4A65),hl
    call L4981
    ld (L4BDC),hl
    ld (L4AEC),hl
    ld (L4A18),hl
    pop hl
    xor a
L493E:
    ld hl,Blank
    ld c,#03
    ld (StreamA),hl
    ld (StreamB),hl
    ld (StreamC),hl
    ld h,a
    ld l,a
    ld (L4CBF),hl
    ld (L4C7B),hl
    ld (L4CB9),hl
    ld (L4C75),hl
    ld (L49A3),a
    ld (Empty+#10b),a
    dec a
    ld (Order),a
    xor a
    ld (Shape),a
    ld hl,Tones
    ld b,#0d
L496A:
    ld (hl),a
    inc hl
    djnz L496A
    ld a,c
    ld (Countdown),a
    ret
L4981:
    ex de,hl
L4982:
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    ex de,hl
L4988 equ $+1
    ld bc,#0000
    add hl,bc
    ret
Calculate:
    ld ix,(Mixer)
    xor a
    ld (Shape),a
    ld (StackPtr),sp
    ld d,#00
    exx
L49A3 equ $+2
    ld bc,#60f0
    ld hl,Countdown
    dec (hl)
    jp nz,L4A80
Speed equ $+1
    ld (hl),#00
    inc hl
    dec (hl)
    jp p,CommitRow
StreamC equ $+1
    ld hl,Empty
    or (hl)
    jp z,CommitRow
DecodeA:
    ld iy,RowData+R_CELLS+2*CELL_SIZE
    push hl
    ld hl,AYEventsNext+2*AyEventSize
    ld (LogPtr),hl
    pop hl
    call ReadCode
DecodeA_Continue:
    jr c,L49CC
    sub c
    jr nc,L49FA
    sub c
    jr nc,L4A03
    sub c
    jr nc,L4A09
    sub c
    jp L4A37
L49CC:
    sub #80
    jr nc,L4A31
    sub c
    jp nc,L4A5C
    sbc a,c
    jr nc,L4A14
    add a,b
    ld (Notes+2),a
    ld (L4E01),a
    ld (StreamC),hl
    xor a
    ld (L4E0B),a
    ld (L4DEF),a
    ld l,a
    ld h,a
    ld (L4E47),hl
    jp L4C63
L49ED:
    ld a,(hl)
    inc hl
    ld (L4E4A),a
    rla
    sbc a,a
    ld (L4E4B),a
    jp DecodeA
L49FA:
    jr z,L49ED
    dec a
    ld (L4E27),a
    jp DecodeA
L4A03:
    ld (StreamC),hl
    jp L4C63
L4A09:
    ld a,#fc
    ld (L4E0B),a
    ld (StreamC),hl
    jp L4C63
L4A14:
    add a,a
    exx
    ld e,a
L4A18 equ $+1
    ld hl,Empty
    add hl,de
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    ld a,(hl)
    add a,a
    add a,a
    ld (L4E1C),a
    inc hl
    ld a,(hl)
    add a,a
    add a,a
    ld (L4E18),a
    ld (L4E0D),hl
    exx
    jp DecodeA
L4A31:
    ld (L4C64),a
    jp DecodeA
L4A37:
    ld (L4CF1),a
    ld a,#1f
    ld (L4E33),a
    ld a,(hl)
    inc hl
    ld (L4CF6),a
    ld de,ZeroOrn
    ld (L4DF2),de
    xor a
    ld (L4DFC),a
    ld (L4E4A),a
    ld (L4E4B),a
    inc a
    ld (L4DF8),a
    jp DecodeA
L4A5C:
    add a,a
    exx
    ld e,a
    ld a,#0f
    ld (L4E33),a
L4A65 equ $+1
    ld hl,Empty
    add hl,de
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    ld a,(hl)
    ld (L4DFC),a
    inc hl
    ld a,(hl)
    ld (L4DF8),a
    inc hl
    ld (L4DF2),hl
    ld l,d
    ld h,d
    ld (L4E4A),hl
    exx
    jp DecodeA
L4A80:
    ld a,(hl)
    dec a
    jp nz,L4B73
    ld hl,L4995
    dec (hl)
    jp p,Render
StreamB equ $+1
    ld hl,Empty
    or (hl)
    jp z,Render
DecodeB:
    ld iy,RowData+R_CELLS+1*CELL_SIZE
    push hl
    ld hl,AYEventsNext+1*AyEventSize
    ld (LogPtr),hl
    pop hl
    call ReadCode
DecodeB_Continue:
    jr c,L4AA6
    sub c
    jr nc,L4ACE
    sub c
    jr nc,L4AD7
    sub c
    jr nc,L4ADD
    sub c
    jp L4B0B
L4AA6:
    sub #80
    jr nc,L4B05
    sub c
    jp nc,L4B42
    sbc a,c
    jr nc,L4AE8
    add a,b
    ld (L4C9F),a
    ld (StreamB),hl
    xor a
    ld (L4CA4),a
    ld l,a
    ld h,a
    ld (L4C75),hl
    ld a,#22
    ld (L4C77),a
    ld a,#32
    ld (L4D01),a
    jp L4B6B
L4ACE:
    jr z,L4B35
    dec a
    ld (L4C95),a
    jp DecodeB
L4AD7:
    ld (StreamB),hl
    jp L4B6B
L4ADD:
    ld a,#fc
    ld (L4CA4),a
    ld (StreamB),hl
    jp L4B6B
L4AE8:
    add a,a
    exx
    ld e,a
L4AEC equ $+1
    ld hl,Empty
    add hl,de
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    ld a,(hl)
    add a,a
    add a,a
    ld (L4C90),a
    inc hl
    ld a,(hl)
    add a,a
    add a,a
    ld (L4C86),a
    ld (L4C69),hl
    exx
    jp DecodeB
L4B05:
    ld (L4B6C),a
    jp DecodeB
L4B0B:
    ld (L4CF1),a
    ld a,#1f
    ld (L4C9A),a
    ld a,(hl)
    inc hl
    ld (L4CF6),a
    ld de,ZeroOrn
    ld (L4C6F),de
    ld a,#22
    ld (L4C7D),a
    xor a
    ld (L4C8B),a
    ld (L4C7B),a
    ld (L4C7C),a
    inc a
    ld (L4C81),a
    jp DecodeB
L4B35:
    ld a,(hl)
    inc hl
    ld (L4C7B),a
    rla
    sbc a,a
    ld (L4C7C),a
    jp DecodeB
L4B42:
    add a,a
    exx
    ld e,a
    ld a,#0f
    ld (L4C9A),a
L4B4B equ $+1
    ld hl,Empty
    add hl,de
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    ld a,(hl)
    ld (L4C8B),a
    inc hl
    ld a,(hl)
    ld (L4C81),a
    inc hl
    ld (L4C6F),hl
    ld l,d
    ld h,d
    ld (L4C7B),hl
    ld a,#22
    ld (L4C7D),a
    exx
    jp DecodeB
L4B6B:
L4B6C equ $+1
    ld a,#00
    ld (L4995),a
    jp Render
L4B73:
    dec a
    jp nz,Render
    dec hl
    dec (hl)
    jp p,Render
L4B7C:
    push bc
    push de
    ld hl,Row
    inc (hl)
    call OpenRow
    pop de
    pop bc
    xor a
StreamA equ $+1
    ld hl,Empty
    or (hl)
    jp z,AdvanceOrder
DecodeC:
    ld iy,RowData+R_CELLS+0*CELL_SIZE
    push hl
    ld hl,AYEventsNext+0*AyEventSize
    ld (LogPtr),hl
    pop hl
    call ReadCode
DecodeC_Continue:
    jr c,L4B96
    sub c
    jr nc,L4BBE
    sub c
    jr nc,L4BC7
    sub c
    jr nc,L4BCD
    sub c
    jp L4BFB
L4B96:
    sub #80
    jr nc,L4BF5
    sub c
    jp nc,L4C32
    sbc a,c
    jr nc,L4BD8
    add a,b
    ld (L4CE3),a
    ld (StreamA),hl
    xor a
    ld (L4CE8),a
    ld l,a
    ld h,a
    ld (L4CB9),hl
    ld a,#22
    ld (L4CBB),a
    ld a,#32
    ld (L4CFE),a
    jp L4C5B
L4BBE:
    jr z,L4C25
    dec a
    ld (L4CD9),a
    jp DecodeC
L4BC7:
    ld (StreamA),hl
    jp L4C5B
L4BCD:
    ld a,#fc
    ld (L4CE8),a
    ld (StreamA),hl
    jp L4C5B
L4BD8:
    add a,a
    exx
    ld e,a
L4BDC equ $+1
    ld hl,Empty
    add hl,de
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    ld a,(hl)
    add a,a
    add a,a
    ld (L4CD4),a
    inc hl
    ld a,(hl)
    add a,a
    add a,a
    ld (L4CCA),a
    ld (L4CAD),hl
    exx
    jp DecodeC
L4BF5:
    ld (L4C5C),a
    jp DecodeC
L4BFB:
    ld (L4CF1),a
    ld a,#1f
    ld (L4CDE),a
    ld a,(hl)
    inc hl
    ld (L4CF6),a
    ld de,ZeroOrn
    ld (L4CB3),de
    ld a,#22
    ld (L4CC1),a
    xor a
    ld (L4CCF),a
    ld (L4CBF),a
    ld (L4CC0),a
    inc a
    ld (L4CC5),a
    jp DecodeC
L4C25:
    ld a,(hl)
    inc hl
    ld (L4CBF),a
    rla
    sbc a,a
    ld (L4CC0),a
    jp DecodeC
L4C32:
    add a,a
    exx
    ld e,a
    ld a,#0f
    ld (L4CDE),a
L4C3B equ $+1
    ld hl,Empty
    add hl,de
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    ld a,(hl)
    ld (L4CCF),a
    inc hl
    ld a,(hl)
    ld (L4CC5),a
    inc hl
    ld (L4CB3),hl
    ld l,d
    ld h,d
    ld (L4CBF),hl
    ld a,#22
    ld (L4CC1),a
    exx
    jp DecodeC
L4C5B:
L4C5C equ $+1
    ld a,#00
    ld (L4996),a
    jp Render
L4C63:
L4C64 equ $+1
    ld a,#00
    ld (SkipC),a
CommitRow:
    ld a,(Order)
    ld (CurrentOrder),a
    ld a,7
    ld (Changed),a
L4C69 equ $+1
    ld hl,Empty
    ld (L4DA0),hl
L4C6F equ $+1
    ld hl,Empty
    ld (L4D85),hl
L4C75 equ $+1
    ld hl,Empty
L4C77:
    ld (L4DDB),hl
L4C7B equ $+1
L4C7C equ $+2
    ld hl,Empty
L4C7D:
    ld (L4DDE),hl
L4C81 equ $+1
    ld a,#00
    ld (L4D8B),a
L4C86 equ $+1
    ld a,#00
    ld (L4DAB),a
L4C8B equ $+1
    ld a,#00
    ld (L4D8F),a
L4C90 equ $+1
    ld a,#00
    ld (L4DAF),a
L4C95 equ $+1
    ld a,#00
    ld (Notes+1),a
    ld (L4DBA),a
L4C9A equ $+1
    ld a,#0f
    ld (L4DC6),a
L4C9F equ $+1
    ld a,#00
    ld (L4D94),a
L4CA4 equ $+1
    ld a,#00
    cp #01
    jr z,L4CAC
    ld (L4D9E),a
L4CAC:
L4CAD equ $+1
    ld hl,Empty
    ld (L4D36),hl
L4CB3 equ $+1
    ld hl,Empty
    ld (L4D1B),hl
L4CB9 equ $+1
    ld hl,Empty
L4CBB:
    ld (L4D67),hl
L4CBF equ $+1
L4CC0 equ $+2
    ld hl,Empty
L4CC1:
    ld (L4D6A),hl
L4CC5 equ $+1
    ld a,#00
    ld (L4D21),a
L4CCA equ $+1
    ld a,#00
    ld (L4D41),a
L4CCF equ $+1
    ld a,#00
    ld (L4D25),a
L4CD4 equ $+1
    ld a,#00
    ld (L4D45),a
L4CD9 equ $+1
    ld a,#00
    ld (L4D50),a
L4CDE equ $+1
    ld a,#0f
    ld (L4D5C),a
L4CE3 equ $+1
    ld a,#00
    ld (Notes),a
    ld (L4D2A),a
L4CE8 equ $+1
    ld a,#00
    cp #01
    jr z,L4CF0
    ld (L4D34),a
L4CF0:
L4CF1 equ $+1
    ld a,#00
    ld (Shape),a
L4CF6 equ $+1
    ld a,#00
    ld (EnvLow),a
    xor a
    ld (L4CF1),a
L4CFE:
    ld (L4D18),a
L4D01:
    ld (L4D82),a
    inc a
    ld (L4CE8),a
    ld (L4CFE),a
    ld (L4CA4),a
    ld (L4D01),a
    ld (L4CBB),a
    ld (L4C77),a
Render:
    ld a,(Scanning)
    or a
    jp nz,ScanReturn
    ; Указатель потока в адресном пространстве исходного STP.
    ld hl,(StreamC)
    ld de,#c768-End
    add hl,de
    ld (Empty+#11b),hl
L4D18 equ $+1
    ld de,#0000
L4D1B equ $+1
    ld hl,Empty
    add hl,de
    inc e
    ld a,e
L4D21 equ $+1
    cp #00
    jr nz,L4D26
L4D25 equ $+1
    ld a,#00
L4D26:
    ld (L4D18),a
L4D2A equ $+1
    ld a,#00
    add a,(hl)
    add a,a
    ld e,a
    ld hl,Periods
    add hl,de
    ld sp,hl
L4D34 equ $+1
    ld a,#00
L4D36 equ $+1
    ld hl,Empty
    inc a
    jp m,L4ED9
    ld e,a
    add hl,de
    add a,#03
L4D41 equ $+1
    cp #00
    jr nz,L4D46
L4D45 equ $+1
    ld a,#00
L4D46:
    ld (L4D34),a
    pop bc
    ld sp,hl
    pop de
    ld a,e
    and #0f
L4D50 equ $+1
    sub #00
    ld l,a
    ccf
    sbc a,a
    and l
    srl d
    jr nc,L4D5B
    or #10
L4D5B:
L4D5C equ $+1
    and #00
    ld (Volumes),a
    ld a,e
    rlca
    jr c,L4D66
    ld ixh,d
L4D66:
L4D67 equ $+1
    ld hl,Empty
L4D6A equ $+1
    ld de,#0000
    add hl,de
    ld (L4D67),hl
    add hl,bc
    pop bc
    add hl,bc
    rlca
    rlca
    rlca
    and #0f
    ld ixl,a
    ld a,h
    and #0f
    ld h,a
    ld (Tones),hl
L4D81:
L4D82 equ $+1
    ld de,#0000
L4D85 equ $+1
    ld hl,Empty
    add hl,de
    inc e
    ld a,e
L4D8B equ $+1
    cp #00
    jr nz,L4D90
L4D8F equ $+1
    ld a,#00
L4D90:
    ld (L4D82),a
L4D94 equ $+1
    ld a,#00
    add a,(hl)
    add a,a
    ld e,a
    ld hl,Periods
    add hl,de
    ld sp,hl
L4D9E equ $+1
    ld a,#00
L4DA0 equ $+1
    ld hl,Empty
    inc a
    jp m,L4EE3
    ld e,a
    add hl,de
    add a,#03
L4DAB equ $+1
    cp #00
    jr nz,L4DB0
L4DAF equ $+1
    ld a,#00
L4DB0:
    ld (L4D9E),a
    pop bc
    ld sp,hl
    pop de
    ld a,e
    and #0f
L4DBA equ $+1
    sub #00
    ld l,a
    ccf
    sbc a,a
    and l
    srl d
    jr nc,L4DC5
    or #10
L4DC5:
L4DC6 equ $+1
    and #00
    ld (L4993),a
    ld a,e
    rrca
    rrca
    rrca
    and #1e
    or ixl
    ld ixl,a
    and #10
    jr nz,L4DDA
    ld ixh,d
L4DDA:
L4DDB equ $+1
    ld hl,Empty
L4DDE equ $+1
    ld de,#0000
    add hl,de
    ld (L4DDB),hl
    add hl,bc
    pop bc
    add hl,bc
    ld a,h
    and #0f
    ld h,a
    ld (L498E),hl
L4DEE:
L4DEF equ $+1
    ld de,#0000
L4DF2 equ $+1
    ld hl,Empty
    add hl,de
    inc e
    ld a,e
L4DF8 equ $+1
    cp #00
    jr nz,L4DFD
L4DFC equ $+1
    ld a,#00
L4DFD:
    ld (L4DEF),a
L4E01 equ $+1
    ld a,#00
    add a,(hl)
    add a,a
    ld e,a
    ld hl,Periods
    add hl,de
    ld sp,hl
L4E0B equ $+1
    ld a,#00
L4E0D equ $+1
    ld hl,Empty
    inc a
    jp m,L4EF0
    ld e,a
    add hl,de
    add a,#03
L4E18 equ $+1
    cp #00
    jr nz,L4E1D
L4E1C equ $+1
    ld a,#00
L4E1D:
    ld (L4E0B),a
    pop bc
    ld sp,hl
    pop de
    ld a,e
    and #0f
L4E27 equ $+1
    sub #00
    ld l,a
    ccf
    sbc a,a
    and l
    srl d
    jr nc,L4E32
    or #10
L4E32:
L4E33 equ $+1
    and #00
    ld (L4994),a
    ld a,e
    rrca
    rrca
    and #3c
    or ixl
    ld ixl,a
    and #20
    jr nz,L4E46
    ld ixh,d
L4E46:
L4E47 equ $+1
    ld hl,Empty
L4E4A equ $+1
L4E4B equ $+2
    ld de,#0000
    add hl,de
    ld (L4E47),hl
    add hl,bc
    pop bc
    add hl,bc
    ld a,h
    and #0f
    ld h,a
    ld (L4990),hl
RestoreStack:
StackPtr equ $+1
    ld sp,#0000
    ld (Mixer),ix
    exx
    ret
ScanReturn
    exx
    ret
L4ED9:
    xor a
    ld (Volumes),a
    ld ixl,#09
    jp L4D81
L4EE3:
    xor a
    ld (L4993),a
    ld a,ixl
    or #12
    ld ixl,a
    jp L4DEE
L4EF0:
    xor a
    ld (L4994),a
    ld a,ixl
    or #24
    ld ixl,a
    jp RestoreStack
AdvanceOrder:
    ld hl,(StreamB)
    or (hl)
    jp nz,Render
    ld hl,(StreamC)
    or (hl)
    jp nz,Render
    ld b,a
Order equ $+1
    ld a,#00
    inc a
OrderCount equ $+1
    cp #00
    jr nz,L4F15
    ld a,1
    ld (Finished),a
    exx
    ret
L4F15:
    ld (Order),a
    ld c,a
OrderList equ $+1
    ld hl,Empty
    add hl,bc
    add hl,bc
    ld c,(hl)
    push af
    push bc
    push hl
    ld a,(Order)
    ld e,a
    ld d,0
    ld hl,TrackData+T_LIST
    add hl,de
    ld a,(hl)
    ld (Pattern),a
    ld a,#ff
    ld (Row),a
    pop hl
    pop bc
    pop af
    inc hl
    ld a,(hl)
PatternTable equ $+1
    ld hl,Empty
    add hl,bc
    push af
    call ReadWord
    ld (StreamA),de
    call ReadWord
    ld (StreamB),de
    call ReadWord
    ld (StreamC),de
    pop af
    add a,#60
    ld (L49A3),a
    ld (Empty+#10b),a
    ld b,a
    ld c,#f0
    jp L4B7C
ReadWord
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    ret
EngineEnd
Snapshot ds EngineEnd-Reset
Periods equ $+3
    db #cb,#d3,#c1,#f8,#0e,#10,#0e,#60,#0d,#80,#0c,#d8
    db #0b,#28,#0b,#88,#0a,#f0,#09,#60,#09,#e0,#08,#58
    db #08,#e0,#07,#7c,#07,#08,#07,#b0,#06,#40,#06,#ec
    db #05,#94,#05,#44,#05,#f8,#04,#b0,#04,#70,#04,#2c
    db #04,#f0,#03,#be,#03,#84,#03,#58,#03,#20,#03,#f6
    db #02,#ca,#02,#a2,#02,#7c,#02,#58,#02,#38,#02,#16
    db #02,#f8,#01,#df,#01,#c2,#01,#ac,#01,#90,#01,#7b
    db #01,#65,#01,#51,#01,#3e,#01,#2c,#01,#1c,#01,#0b
    db #01,#fc,#00,#ef,#00,#e1,#00,#d6,#00,#c8,#00,#bd
    db #00,#b2,#00,#a8,#00,#9f,#00,#96,#00,#8e,#00,#85
    db #00,#7e,#00,#77,#00,#70,#00,#6b,#00,#64,#00,#5e
    db #00,#59,#00,#54,#00,#4f,#00,#4b,#00,#47,#00,#42
    db #00,#3f,#00,#3b,#00,#38,#00,#35,#00,#32,#00,#2f
    db #00,#2c,#00,#2a,#00,#27,#00,#25,#00,#23,#00,#21
    db #00,#1f,#00,#1d,#00,#1c,#00,#1a,#00,#19,#00,#17
    db #00,#16,#00,#15,#00,#13,#00,#12,#00,#11,#00,#10
    db #00,#0f,#00
PeriodTail ds 64
; До первого выбора сэмпла STP читал шаги из заголовка плеера.
Empty db #21,#68,#c7,#c3,#4e,#c0,#c3,#01,#c1,#ed,#4b,#ff,#c0,#c3,#c9,#c0
    db 0,'KSA SOFTWARE COMPILATION OF "FORGIVE ME..." (C) JAM  '
    assert $-Empty == #46
ZeroOrn db 0,0,0
Blank db #70,#80,#f1,#d0,0
    db #f3,#22,#f0,#c0,#3e,#fc,#32,#9c,#c4,#32,#06,#c5,#32,#73,#c5,#7e
    db #23,#32,#14,#c1,#cd,#ea,#c0,#7e,#32,#78,#c6,#23,#7e,#32,#7c,#c6
    db #23,#22,#82,#c6,#cd,#e9,#c0,#22,#8a,#c6,#e5,#cd,#e9,#c0,#22,#a3
    db #c3,#22,#b3,#c2,#22,#cd
    ; При смене орнамента без сброса позиции индекс может выйти за Blank.
    db #c1,#cd,#e9,#c0,#22,#44,#c3,#22,#54,#c2,#22,#80,#c1,#eb,#7e,#36
    db #00,#e1,#b7,#28,#0d,#cd,#ea,#c0,#eb,#2b,#72,#2b,#73,#23,#23,#3d
    db #20,#f3
    db #21,#49,#c0,#0e,#03,#22,#e5,#c2,#22,#f5,#c1,#22,#1b,#c1,#67,#6f
    db #22,#27,#c4,#22,#e3,#c3,#22,#21,#c4,#22,#dd,#c3,#32,#0b,#c1,#3d
    db #32,#75,#c6,#af,#32,#d3,#c5,#21,#f4,#c0,#06,#0d,#77,#23,#10,#fc
    db #79,#32,#ff,#c0,#01,#fd,#ff,#3e,#0c,#ed,#79,#af,#06,#bf,#ed,#79
    db #c3,#c5,#c5,#eb,#5e,#23,#56,#23,#eb,#01,#68,#c7,#09,#c9
    ; С #c0f4 начинаются текущие регистры и счётчики движка.
    assert $-Empty == #f4
Tones:
L498E equ $+2
L4990 equ $+4
Volumes equ $+6
L4993 equ $+7
L4994 equ $+8
L4995 equ $+9
L4996 equ $+10
Countdown equ $+11
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
SkipC:
    db #00
    db #f3,#ed,#73,#c3,#c5,#16,0,#d9,#01,#f0,0,#21,#ff,#c0,#35
    db #c2,#e8,#c1,#36,0,#23,#35,#f2,#d0,#c3,#21,0,#c0,#b6,#ca,#d0
    db #c3,#7e,#23,#fe,#c0,#38,#0d,#91,#30,#38,#91,#30,#3e,#91,#30,#41
    db #91,#c3,#9f,#c1,#d6,#80,#30,#61,#91,#d2,#c4,#c1,#99,#30,#3d,#80
    db #32,#69,#c5,#22,#1b,#c1
    assert $-ZeroOrn == 256
    ; При транспозиции выше B-8 исторический движок индексировал
    ; до 32 слов сразу за таблицей. Там расположен заголовок трека.
    align 512,0
End
    assert End <= #5800
    endmodule
