    module PSC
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
    ld hl,(Length32)
    ld de,88
    or a
    sbc hl,de
    jp c,Invalid
    ld a,(End+73)
    cp 3
    jp c,Invalid
    ld hl,(End+71)
    ld de,76
    sbc hl,de
    jp c,Invalid
    ld hl,(Length32)
    ld de,End
    add hl,de
    ld (Limit),hl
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

    ld a,3
    ld (TrackData+T_CHANNELS),a
    ld a,(End+73)
    ld (TrackData+T_SPEED),a
    ld hl,(End+71)
    ld de,End
    add hl,de
    jp c,Reject
    ld ix,TrackData+T_LIST
    ld b,0
.order
    ld de,4
    add hl,de
    jp c,Reject
    ld de,(Limit)
    or a
    sbc hl,de
    jr c,.ok
    jp nz,Reject
.ok
    add hl,de
    dec hl
    dec hl
    dec hl
    ld a,(hl)
    or a
    jp z,Reject
    inc a
    jr z,.end
    inc b
    jp z,Reject
    dec hl
    ld a,(hl)
    ld (ix),a
    inc ix
    push hl
    ld hl,Seen
    ld e,a
    ld d,0
    add hl,de
    bit 0,(hl)
    jr nz,.seen
    set 0,(hl)
    ld hl,TrackData+T_PATTERNS
    inc (hl)
.seen
    pop hl
    ld de,8
    add hl,de
    jr .order
.end
    ld a,b
    or a
    jp z,Reject
    ld (TrackData+T_ORDERS),a
    inc hl
    ld e,(hl)
    inc hl
    ld d,(hl)
    ld hl,(End+71)
    ex de,hl
    or a
    sbc hl,de
    jp c,Reject
    ld a,l
    and 7
    jp nz,Reject
    dup 3
    srl h
    rr l
    edup
    ld a,h
    or a
    jp nz,Reject
    ld a,l
    cp b
    jp nc,Reject
    ld (TrackData+T_LOOP),a
    ld a,1
    ld (Scanning),a
    call Reset
.scan
    call PSC_Tick
    jr .scan
Seen ds 256
NextOrder
    ld hl,CurrentOrder
    inc (hl)
    ld e,(hl)
    ld d,0
    ld hl,TrackData+T_LIST
    add hl,de
    ld a,(hl)
    ld (Pattern),a
    ld a,#ff
    ld (Row),a
    ld a,(Scanning)
    or a
    ret z
    ld a,(TrackData+T_LOOP)
    cp e
    ret nz
    ld hl,TrackData+T_TICKS
    ld de,TrackData+T_LOOP_TICKS
    ld bc,3
    ldir
    ret
ScanStep
    ld a,(PSC_L41A2)
    or a
    ret nz
    ld a,3
    ld (PSC_L41A2),a
    ld hl,PSC_L41AA
    ld (PSC_L41A8),hl
    ld a,(Speed)
    cp 3
    jp c,Reject
    ld e,a
    ld d,0
    ld hl,(TrackData+T_TICKS)
    add hl,de
    ld (TrackData+T_TICKS),hl
    ret nc
    ld hl,TrackData+T_TICKS+2
    inc (hl)
    ld a,(hl)
    cp 4
    jp nc,Reject
    ret
Done
    ld sp,(SavedSP)
    xor a
    ld (Scanning),a
Metadata
    ld a,1
    ld (AyChips),a
    ld a,(End+73)
    ld (AySpeed),a
    ld a,(TrackData+T_ORDERS)
    ld (AyLength),a
    ld a,#3f
    ld (AyFlags),a
    ld hl,End+25
    ld de,AyTitle
    ld b,20
    call AYText
    ld hl,End+49
    ld de,AyAuthor
    ld b,20
    jp AYText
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
    ld (Finished),a
    ld hl,(TrackData+T_TICKS)
    ld (Left),hl
    ld a,(TrackData+T_TICKS+2)
    ld (Left+2),a
    SETPAGE2 PAGE_PSC
    ld hl,PSC_Init+#4000
    ld de,PSC_Init
    ld bc,EngineEnd-PSC_Init
    ldir
    RESTPAGE2
    call Reset
    jp Success
Left ds 3
Reset
    ld a,#ff
    ld (CurrentOrder),a
    jp PSC_Init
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
    call Output
    jp PSC_Tick
.send
    ld hl,PSC_L4C9D
    ld de,AyRegs
    ld bc,14
    ldir
    ld a,(AyRegs+13)
    cp #ff
    jr z,.write
    ld (AyShapes),a
.write
    call Output
    dup 3,n
    ld a,(AyRegs+8+n)
    ld (AyNotes+n*2+1),a
    edup
    ld a,(Changed)
    or a
    jp z,.same
    dup 3,n
    ld a,(Pending+n*CELL_SIZE+C_NOTE)
    cp #ff
    jr z,$+10
    cp #fe
    jr nz,$+3
    inc a
    ld (AyNotes+n*2),a
    edup
    ; Публикуем строку только после канала C.
    ld hl,Pending
    ld de,RowData+R_CELLS
    ld bc,3*CELL_SIZE
    ldir
    ld a,(Speed)
    ld (AySpeed),a
    ld a,(CurrentOrder)
    ld (AyOrder),a
    ld a,(Pattern)
    ld (AyPattern),a
    ld a,(Row)
    ld (AyRow),a
    ld hl,(RowSerial)
    inc hl
    ld (RowSerial),hl
    ld (RowData+R_SERIAL),hl
    CoreCopyWords AYEventsNext,AyEvents,3*AyEventSize
.same
    ld a,(Changed)
    ld (RowData+R_UPDATED),a
    call AYLevels
    CoreCopyWords RowData,RowFront,RowSize
    ld hl,(RowData+R_TIME)
    ld (AyTicks),hl
    ld hl,(RowData+R_TIME+2)
    ld (AyTicks+2),hl
    xor a
    ld (Changed),a
    ld hl,(Left)
    ld a,h
    or l
    jr nz,.dec
    ld hl,Left+2
    dec (hl)
    ld hl,0
.dec
    dec hl
    ld (Left),hl
    ld a,(Left+2)
    or h
    or l
    jp nz,PSC_Tick
    inc a
    ld (Finished),a
    ret
BeginLog
    push hl
    push iy
    pop hl
    ld de,-(Pending)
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
    ld iy,Pending
    ld b,3
.loop
    ld a,(CurrentOrder)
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
Capture
    push de
    ld a,(Scanning)
    or a
    jr z,.log
    push hl
    ld de,End
    or a
    sbc hl,de
    jp c,Reject
    add hl,de
    ld de,(Limit)
    sbc hl,de
    jp nc,Reject
    pop hl
    jr .exit
.log
    push bc
    push iy
    pop bc
    push hl
    ld hl,-(Pending)
    add hl,bc
    add hl,hl
    ld de,AYEventsNext
    add hl,de
    ld (LogPtr),hl
    pop hl
    call Log
    ld a,(hl)
    cp #57
    jr c,.note
    cp #67
    jr nc,.ctrl
    sub #57
    ld (iy+C_VOLUME),a
    jr .done
.ctrl
    cp #7c
    jr nz,.instrument
    ld a,#fe
.note
    ld (iy+C_NOTE),a
    call LogNote
    jr .done
.instrument
    cp #80
    jr c,.done
    cp #c0
    jr nc,.done
    cp #a0
    jr nc,.orn
    and 31
    ld (iy+C_INSTR),a
    jr .done
.orn
    and 31
    ld (iy+C_ORN),a
.done
    pop bc
.exit
    pop de
    ret
PSC_DecodeA_Capture:
    ld sp,ix
    ld iy,Pending+0*CELL_SIZE
    call Capture
    ld a,(hl)
    inc hl
    cp #7c
    jp PSC_DecodeA_Continue
PSC_DecodeB_Capture:
    ld sp,ix
    ld iy,Pending+1*CELL_SIZE
    call Capture
    ld a,(hl)
    inc hl
    cp #7c
    jp PSC_DecodeB_Continue
PSC_DecodeC_Capture:
    ld sp,ix
    ld iy,Pending+2*CELL_SIZE
    call Capture
    ld a,(hl)
    inc hl
    cp #7c
    jp PSC_DecodeC_Continue
; Wild Player / PSC / Pulse. Generated from the reference listing.
PSC_Init:
    ld hl,End
    jp PSC_L4120
PSC_Tick:
    jp PSC_L4194
    db #50,#53,#43,#20,#56,#31,#2e,#32,#30,#20,#50,#4c
    db #41,#59,#45,#52,#20,#42,#59,#20,#4b,#56,#41
PSC_L4120:
    ld (PSC_L41B3),hl
    ex de,hl
    ld hl,#004c
    add hl,de
    ld (PSC_L4253),hl
    ld (PSC_L435C),hl
    ld (PSC_L4441),hl
    dec hl
    dec hl
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    add hl,de
    ld (PSC_L4268),hl
    ld (PSC_L4370),hl
    ld (PSC_L4456),hl
    ld a,#18
    ld (PSC_L44CD),a
    ld hl,#0000
    ld (PSC_L4A30),hl
    ld (PSC_L44E3),hl
    ld (PSC_L45A1),hl
    xor a
    ld (PSC_L465F),a
    ld (PSC_L467A),a
    ld (PSC_L4789),a
    ld (PSC_L489E),a
    inc a
    ld (PSC_L41AB),a
    ld a,#03
    ld (PSC_L41A2),a
    push de
    pop ix
    ld a,(ix+73)
    ld (Speed),a
    ld l,(ix+71)
    ld h,(ix+72)
    add hl,de
    ld (PSC_NextOrderPtr),hl
    ld hl,PSC_L4C9D
    ld b,#0d
    xor a
PSC_L4181:
    ld (hl),a
    inc hl
    djnz PSC_L4181
    ld hl,PSC_L41AA
    ld (PSC_L41A8),hl
    ld ix,#0000
    add ix,sp
    ret
PSC_L4194:
    ld ix,#0000
    add ix,sp
    ld bc,#3e18
    xor a
    ld (PSC_L4CA4),a
PSC_L41A2 equ $+1
    ld a,#00
    dec a
    ld (PSC_L41A2),a
PSC_L41A8 equ $+1
    jp #0000
PSC_L41AA:
PSC_L41AB equ $+1
    ld a,#00
    dec a
    ld (PSC_L41AB),a
    jr nz,PSC_L41E3
PSC_L41B3 equ $+1
    ld de,#0000
PSC_NextOrderPtr equ $+1
    ld sp,#0000
PSC_L41B8:
    pop af
    cp #ff
    jr nz,PSC_L41C2
    ld a,(Scanning)
    or a
    jp nz,Done
    ld a,(TrackData+T_LOOP)
    dec a
    ld (CurrentOrder),a
    pop hl
    add hl,de
    ld sp,hl
    jr PSC_L41B8
PSC_L41C2:
    pop hl
    add hl,de
    ld (PSC_L41EF),hl
    pop hl
    add hl,de
    ld (PSC_L42FA),hl
    pop hl
    add hl,de
    ld (PSC_NextOrderPtr),sp
    ld (PSC_L43DD),hl
    ld (PSC_L41AB),a
    ld sp,ix
    call NextOrder
    ld a,#01
    ld (PSC_L41E4),a
    ld (PSC_L42EF),a
    ld (PSC_L43D2),a
PSC_L41E3:
    ld sp,ix
    ld hl,Row
    inc (hl)
    call OpenRow
PSC_L41E4 equ $+1
    ld a,#00
    ld bc,#0000
    dec a
    ld (PSC_L41E4),a
    jr nz,PSC_L4207
PSC_L41EF equ $+1
    ld hl,#0000
PSC_DecodeA:
    jp PSC_DecodeA_Capture
    nop
PSC_DecodeA_Continue:
    jr c,PSC_L421E
    cp #a0
    jr c,PSC_L4211
    cp #c0
    jr c,PSC_L4260
    sub #bf
    ld (PSC_L41E4),a
    ld (PSC_L41EF),hl
PSC_L4207:
    ld hl,PSC_L42EE
    ld (PSC_L4A30),bc
    jp PSC_L44B8
PSC_L4211:
    cp #7e
    jr nc,PSC_L424B
    cp #7d
    jr z,PSC_L423C
    ld b,#04
    jp PSC_DecodeA
PSC_L421E:
    cp #67
    jr nc,PSC_L4275
    cp #57
    jr c,PSC_L4241
    sub #57
    jr nz,PSC_L422C
    ld a,#0f
PSC_L422C:
    ld (PSC_L4A63),a
    ld a,#10
    jr z,PSC_L4234
    xor a
PSC_L4234:
    ld (PSC_L4A68),a
    set 6,b
    jp PSC_DecodeA
PSC_L423C:
    set 3,c
    jp PSC_DecodeA
PSC_L4241:
    ld (PSC_L4A4E),a
    set 7,b
    set 6,b
    jp PSC_DecodeA
PSC_L424B:
    sub #80
    add a,a
    exx
    ld l,a
    ld h,#00
PSC_L4253 equ $+1
    ld de,#0000
    add hl,de
    ld sp,hl
    pop hl
    add hl,de
    ld (PSC_L4A53),hl
    exx
    jp PSC_DecodeA
PSC_L4260:
    sub #a0
    add a,a
    exx
    ld l,a
    ld h,#00
PSC_L4268 equ $+1
    ld de,#0000
    add hl,de
    ld sp,hl
    pop hl
    add hl,de
    ld (PSC_L4A59),hl
    exx
    jp PSC_DecodeA
PSC_L4275:
    sub #6b
    jr z,PSC_L428F
    dec a
    jr z,PSC_L4293
    dec a
    jr z,PSC_L42A2
    dec a
    jr z,PSC_L42AC
    dec a
    jr z,PSC_L42B4
    dec a
    jr z,PSC_L42BA
    dec a
    jr z,PSC_L42C4
    inc hl
    jp PSC_DecodeA
PSC_L428F:
    ld a,#18
    jr PSC_L4295
PSC_L4293:
    ld a,#3e
PSC_L4295:
    ld (PSC_L4A74),a
    set 5,b
    ld a,(hl)
    ld (PSC_L4A71),a
    inc hl
    jp PSC_DecodeA
PSC_L42A2:
    set 4,b
    ld a,(hl)
    inc hl
    ld (PSC_L4AA3),a
    jp PSC_DecodeA
PSC_L42AC:
    ld a,(hl)
    inc hl
    ld (Speed),a
    jp PSC_DecodeA
PSC_L42B4:
    set 1,b
    inc hl
    jp PSC_DecodeA
PSC_L42BA:
    set 3,b
    ld a,(hl)
    inc hl
    ld (PSC_L4AC0),a
    jp PSC_DecodeA
PSC_L42C4:
    set 0,c
    inc hl
    jp PSC_DecodeA
PSC_L42CA:
    ld a,(hl)
    inc hl
    ld (PSC_L465F),a
    jr PSC_DecodeB
PSC_L42D1:
    cp #7a
    jp c,PSC_L437C
    jr nz,PSC_L42CA
    ld a,(hl)
    ld (PSC_L44D6),a
    inc hl
    ld a,(hl)
    ld (PSC_L44D0),a
    inc hl
    ld a,(hl)
    ld (PSC_L44D1),a
    inc hl
    ld a,#3e
    ld (PSC_L44CD),a
    jr PSC_DecodeB
PSC_L42EE:
PSC_L42EF equ $+1
    ld a,#00
    ld bc,#0000
    dec a
    ld (PSC_L42EF),a
    jr nz,PSC_L4312
PSC_L42FA equ $+1
    ld hl,#0000
PSC_DecodeB:
    jp PSC_DecodeB_Capture
    nop
PSC_DecodeB_Continue:
    jr c,PSC_L4329
    cp #a0
    jr c,PSC_L431C
    cp #c0
    jr c,PSC_L4368
    sub #bf
    ld (PSC_L42EF),a
    ld (PSC_L42FA),hl
PSC_L4312:
    ld hl,PSC_L43D1
    ld (PSC_L44E3),bc
    jp PSC_L44B8
PSC_L431C:
    cp #7e
    jr nc,PSC_L4354
    cp #7d
    jr z,PSC_L4347
    ld b,#04
    jp PSC_DecodeB
PSC_L4329:
    cp #67
    jr nc,PSC_L42D1
    cp #57
    jr c,PSC_L434B
    sub #57
    jr nz,PSC_L4337
    ld a,#0f
PSC_L4337:
    ld (PSC_L4516),a
    ld a,#10
    jr z,PSC_L433F
    xor a
PSC_L433F:
    ld (PSC_L451B),a
    set 6,b
    jp PSC_DecodeB
PSC_L4347:
    set 3,c
    jr PSC_DecodeB
PSC_L434B:
    ld (PSC_L4501),a
    set 7,b
    set 6,b
    jr PSC_DecodeB
PSC_L4354:
    sub #80
    add a,a
    exx
    ld l,a
    ld h,#00
PSC_L435C equ $+1
    ld de,#0000
    add hl,de
    ld sp,hl
    pop hl
    add hl,de
    ld (PSC_L4506),hl
    exx
    jr PSC_DecodeB
PSC_L4368:
    sub #a0
    add a,a
    exx
    ld l,a
    ld h,#00
PSC_L4370 equ $+1
    ld de,#0000
    add hl,de
    ld sp,hl
    pop hl
    add hl,de
    ld (PSC_L450C),hl
    exx
    jr PSC_DecodeB
PSC_L437C:
    sub #6b
    jr z,PSC_L4396
    dec a
    jr z,PSC_L439A
    dec a
    jr z,PSC_L43A9
    dec a
    jr z,PSC_L43B3
    dec a
    jr z,PSC_L43BB
    dec a
    jr z,PSC_L43C1
    dec a
    jr z,PSC_L43CB
    inc hl
    jp PSC_DecodeB
PSC_L4396:
    ld a,#18
    jr PSC_L439C
PSC_L439A:
    ld a,#3e
PSC_L439C:
    ld (PSC_L4527),a
    set 5,b
    ld a,(hl)
    ld (PSC_L4524),a
    inc hl
    jp PSC_DecodeB
PSC_L43A9:
    set 4,b
    ld a,(hl)
    inc hl
    ld (PSC_L4556),a
    jp PSC_DecodeB
PSC_L43B3:
    ld a,(hl)
    inc hl
    ld (Speed),a
    jp PSC_DecodeB
PSC_L43BB:
    set 1,b
    inc hl
    jp PSC_DecodeB
PSC_L43C1:
    set 3,b
    ld a,(hl)
    inc hl
    ld (PSC_L4573),a
    jp PSC_DecodeB
PSC_L43CB:
    set 0,c
    inc hl
    jp PSC_DecodeB
PSC_L43D1:
PSC_L43D2 equ $+1
    ld a,#00
    ld bc,#0000
    dec a
    ld (PSC_L43D2),a
    jr nz,PSC_L43F5
PSC_L43DD equ $+1
    ld hl,#0000
PSC_DecodeC:
    jp PSC_DecodeC_Capture
    nop
PSC_DecodeC_Continue:
    jr c,PSC_L440C
    cp #a0
    jr c,PSC_L43FF
    cp #c0
    jr c,PSC_L444E
    sub #bf
    ld (PSC_L43D2),a
    ld (PSC_L43DD),hl
PSC_L43F5:
    ld hl,PSC_L44BB
    ld (PSC_L45A1),bc
    jp PSC_L44B8
PSC_L43FF:
    cp #7e
    jr nc,PSC_L4439
    cp #7d
    jr z,PSC_L442A
    ld b,#04
    jp PSC_DecodeC
PSC_L440C:
    cp #67
    jr nc,PSC_L4463
    cp #57
    jr c,PSC_L442F
    sub #57
    jr nz,PSC_L441A
    ld a,#0f
PSC_L441A:
    ld (PSC_L45D4),a
    ld a,#10
    jr z,PSC_L4422
    xor a
PSC_L4422:
    ld (PSC_L45D9),a
    set 6,b
    jp PSC_DecodeC
PSC_L442A:
    set 3,c
    jp PSC_DecodeC
PSC_L442F:
    ld (PSC_L45BF),a
    set 7,b
    set 6,b
    jp PSC_DecodeC
PSC_L4439:
    sub #80
    add a,a
    exx
    ld l,a
    ld h,#00
PSC_L4441 equ $+1
    ld de,#0000
    add hl,de
    ld sp,hl
    pop hl
    add hl,de
    ld (PSC_L45C4),hl
    exx
    jp PSC_DecodeC
PSC_L444E:
    sub #a0
    add a,a
    exx
    ld l,a
    ld h,#00
PSC_L4456 equ $+1
    ld de,#0000
    add hl,de
    ld sp,hl
    pop hl
    add hl,de
    ld (PSC_L45CA),hl
    exx
    jp PSC_DecodeC
PSC_L4463:
    sub #6b
    jr z,PSC_L447D
    dec a
    jr z,PSC_L4481
    dec a
    jr z,PSC_L4490
    dec a
    jr z,PSC_L449A
    dec a
    jr z,PSC_L44A2
    dec a
    jr z,PSC_L44A8
    dec a
    jr z,PSC_L44B2
    inc hl
    jp PSC_DecodeC
PSC_L447D:
    ld a,#18
    jr PSC_L4483
PSC_L4481:
    ld a,#3e
PSC_L4483:
    ld (PSC_L45E5),a
    set 5,b
    ld a,(hl)
    ld (PSC_L45E2),a
    inc hl
    jp PSC_DecodeC
PSC_L4490:
    set 4,b
    ld a,(hl)
    inc hl
    ld (PSC_L4614),a
    jp PSC_DecodeC
PSC_L449A:
    ld a,(hl)
    inc hl
    ld (Speed),a
    jp PSC_DecodeC
PSC_L44A2:
    set 1,b
    inc hl
    jp PSC_DecodeC
PSC_L44A8:
    set 3,b
    ld a,(hl)
    inc hl
    ld (PSC_L4631),a
    jp PSC_DecodeC
PSC_L44B2:
    set 0,c
    inc hl
    jp PSC_DecodeA
PSC_L44B8:
    ld (PSC_L41A8),hl
PSC_L44BB:
    ld sp,ix
    ld a,(Scanning)
    or a
    jp nz,ScanStep
    ld a,(PSC_L41A2)
    or a
    jp nz,PSC_L4675
    ld a,1
    ld (Changed),a
Speed equ $+1
    ld a,#03
    ld (PSC_L41A2),a
    ld hl,PSC_L41AA
    ld (PSC_L41A8),hl
PSC_L44CD:
    jr PSC_L44E2
PSC_L44D0 equ $+1
PSC_L44D1 equ $+2
    ld hl,#0000
    ld (PSC_L4CA8),hl
PSC_L44D6 equ $+1
    ld a,#00
    ld (PSC_L4C9C),a
    ld (PSC_L4CAA),a
    ld a,#18
    ld (PSC_L44CD),a
PSC_L44E2:
PSC_L44E3 equ $+1
    ld bc,#0000
    ld a,(PSC_L4789)
    or c
    ld c,a
    rl b
    jr nc,PSC_L4511
    ld c,#06
    ld hl,#0000
    ld (PSC_L47DF),hl
    ld (PSC_L47ED),hl
    xor a
    ld (PSC_L4791),a
    ld (PSC_L481A),a
PSC_L4501 equ $+1
    ld a,#00
    ld (PSC_L478A),a
PSC_L4506 equ $+1
    ld hl,#0000
    ld (PSC_L47DC),hl
PSC_L450C equ $+1
    ld hl,#0000
    ld (PSC_L4798),hl
PSC_L4511:
    rl b
    jr nc,PSC_L451F
PSC_L4516 equ $+1
    ld a,#00
    ld (PSC_L4828),a
PSC_L451B equ $+1
    ld a,#00
    ld (PSC_L484B),a
PSC_L451F:
    rl b
    jr nc,PSC_L4539
PSC_L4524 equ $+1
    ld l,#00
    ld h,#00
PSC_L4527:
    jr PSC_L452F
    ld h,#ff
    ld a,l
    cpl
    ld l,a
    inc hl
PSC_L452F:
    ld (PSC_L47F0),hl
    ld a,#18
    ld (PSC_L47F3),a
    set 4,c
PSC_L4539:
    rl b
    jr nc,PSC_L456E
    ld a,(PSC_L478A)
    add a,a
    ld l,a
    ld h,#00
    ld de,PSC_L4AF0
    add hl,de
    ld sp,hl
    pop de
    ld hl,(PSC_L4C9F)
    or a
    sbc hl,de
    ld (PSC_L47ED),hl
    ld e,#30
PSC_L4556 equ $+1
    ld a,#00
    bit 7,h
    ld l,a
    ld h,#00
    jr nz,PSC_L4565
    cpl
    ld l,a
    ld h,#ff
    inc hl
    ld e,#38
PSC_L4565:
    ld (PSC_L47F0),hl
    ld a,e
    ld (PSC_L47F3),a
    set 4,c
PSC_L456E:
    rl b
    jr nc,PSC_L458A
PSC_L4573 equ $+1
    ld a,#00
    ld e,#04
    bit 6,a
    jr z,PSC_L4580
    ld e,#05
    or #80
    neg
PSC_L4580:
    ld (PSC_L481A),a
    ld (PSC_L4823),a
    ld a,e
    ld (PSC_L4821),a
PSC_L458A:
    rl b
    jr nc,PSC_L4590
    ld c,#00
PSC_L4590:
    rl b
    jr nc,PSC_L4596
    res 1,c
PSC_L4596:
    ld a,c
    ld (PSC_L4789),a
    ld hl,#0000
    ld (PSC_L44E3),hl
PSC_L45A1 equ $+1
    ld bc,#0000
    ld a,(PSC_L489E)
    or c
    ld c,a
    rl b
    jr nc,PSC_L45CF
    ld c,#06
    ld hl,#0000
    ld (PSC_L4902),hl
    ld (PSC_L48F4),hl
    xor a
    ld (PSC_L48A6),a
    ld (PSC_L4930),a
PSC_L45BF equ $+1
    ld a,#00
    ld (PSC_L489F),a
PSC_L45C4 equ $+1
    ld hl,#0000
    ld (PSC_L48F1),hl
PSC_L45CA equ $+1
    ld hl,#0000
    ld (PSC_L48AD),hl
PSC_L45CF:
    rl b
    jr nc,PSC_L45DD
PSC_L45D4 equ $+1
    ld a,#00
    ld (PSC_L493E),a
PSC_L45D9 equ $+1
    ld a,#00
    ld (PSC_L4961),a
PSC_L45DD:
    rl b
    jr nc,PSC_L45F7
PSC_L45E2 equ $+1
    ld l,#00
    ld h,#00
PSC_L45E5:
    jr PSC_L45ED
    ld h,#ff
    ld a,l
    cpl
    ld l,a
    inc hl
PSC_L45ED:
    ld (PSC_L4905),hl
    ld a,#18
    ld (PSC_L4908),a
    set 4,c
PSC_L45F7:
    rl b
    jr nc,PSC_L462C
    ld a,(PSC_L489F)
    add a,a
    ld l,a
    ld h,#00
    ld de,PSC_L4AF0
    add hl,de
    ld sp,hl
    pop de
    ld hl,(PSC_L4CA1)
    or a
    sbc hl,de
    ld (PSC_L4902),hl
    ld e,#30
PSC_L4614 equ $+1
    ld a,#00
    bit 7,h
    ld l,a
    ld h,#00
    jr nz,PSC_L4623
    cpl
    ld l,a
    ld h,#ff
    inc hl
    ld e,#38
PSC_L4623:
    ld (PSC_L4905),hl
    ld a,e
    ld (PSC_L4908),a
    set 4,c
PSC_L462C:
    rl b
    jr nc,PSC_L4648
PSC_L4631 equ $+1
    ld a,#00
    ld e,#04
    bit 6,a
    jr z,PSC_L463E
    ld e,#05
    or #80
    neg
PSC_L463E:
    ld (PSC_L4930),a
    ld (PSC_L4939),a
    ld a,e
    ld (PSC_L4937),a
PSC_L4648:
    rl b
    jr nc,PSC_L464E
    ld c,#00
PSC_L464E:
    rl b
    jr nc,PSC_L4654
    res 1,c
PSC_L4654:
    ld a,c
    ld (PSC_L489E),a
    ld hl,#0000
    ld (PSC_L45A1),hl
PSC_L465F equ $+1
    ld l,#00
    ld a,(PSC_L4682)
    add a,l
    ld (PSC_L4682),a
    ld a,(PSC_L4791)
    add a,l
    ld (PSC_L4791),a
    ld a,(PSC_L48A6)
    add a,l
    ld (PSC_L48A6),a
PSC_L4675:
    xor a
    ld (PSC_L4CA5),a
PSC_L467A equ $+1
PSC_L467B equ $+2
    ld de,#0000
    bit 2,e
    jp z,PSC_L4784
PSC_L4682 equ $+1
    ld a,#00
    bit 1,e
    jp z,PSC_L46BC
PSC_L4689 equ $+1
    ld hl,#0000
    ld sp,hl
    pop bc
    add a,c
    ex af,af'
    ld a,d
    add a,b
    jp p,PSC_L4696
    sub #aa
PSC_L4696:
    ld d,a
    sub #56
    jr c,PSC_L469C
    ld d,a
PSC_L469C:
    ld a,c
    rla
    jr c,PSC_L46A3
    ld (PSC_L46AB),hl
PSC_L46A3:
    rla
    jr c,PSC_L46B2
    bit 0,e
    jr nz,PSC_L46B0
PSC_L46AB equ $+1
    ld sp,#0000
    jp PSC_L46B7
PSC_L46B0:
    res 0,e
PSC_L46B2:
    rla
    jr c,PSC_L46B7
    res 1,e
PSC_L46B7:
    ld (PSC_L4689),sp
    ex af,af'
PSC_L46BC:
    ex af,af'
    ld a,d
    ld (PSC_L467B),a
    add a,a
    ld l,a
    ld h,#00
    ld a,e
    ld de,PSC_L4AF0
    add hl,de
    ld sp,hl
    pop bc
PSC_L46CD equ $+1
    ld sp,#0000
PSC_L46D0 equ $+1
    ld de,#0000
    pop hl
    add hl,de
    ld (PSC_L46D0),hl
    add hl,bc
    bit 4,a
    jr z,PSC_L46EC
    ex de,hl
PSC_L46DE equ $+1
    ld hl,#0000
PSC_L46E1 equ $+1
    ld bc,#0000
    add hl,bc
PSC_L46E4:
    jr PSC_L46E8
    res 4,a
PSC_L46E8:
    ld (PSC_L46DE),hl
    add hl,de
PSC_L46EC:
    ld (PSC_L4C9D),hl
    pop hl
    pop de
    ld d,a
    ld a,e
    and #09
    ld (PSC_L4CA4),a
    ld b,#00
    bit 1,e
    jr z,PSC_L46FF
    inc b
PSC_L46FF:
    bit 2,e
    jr z,PSC_L4704
    dec b
PSC_L4704:
PSC_L4705 equ $+1
    ld a,#00
    dec a
    jp m,PSC_L4712
    jr nz,PSC_L470F
PSC_L470C:
    dec b
PSC_L470E equ $+1
    ld a,#00
PSC_L470F:
    ld (PSC_L4705),a
PSC_L4712:
PSC_L4713 equ $+1
    ld a,#00
    add a,b
    jp p,PSC_L4719
    xor a
PSC_L4719:
    cp #10
    jr c,PSC_L471F
    ld a,#0f
PSC_L471F:
    ld (PSC_L4713),a
    rlca
    rlca
    rlca
    rlca
    add a,h
    exx
    ld l,a
    ld h,#00
    ld de,PSC_L4B9C
    add hl,de
    ld a,(hl)
    exx
    bit 4,e
    jr nz,PSC_L4737
PSC_L4736 equ $+1
    or #00
PSC_L4737:
    ld (PSC_L4CA5),a
    bit 4,a
    jr z,PSC_L4750
    bit 3,e
    jr z,PSC_L4750
    ld a,l
    rla
    sbc a,a
    ld h,a
    ld bc,(PSC_L4CA8)
    add hl,bc
    ld (PSC_L4CA8),hl
    jr PSC_L475A
PSC_L4750:
    ex af,af'
    add a,l
    bit 3,e
    jr nz,PSC_L4759
    ld (PSC_L4CA3),a
PSC_L4759:
    ex af,af'
PSC_L475A:
    ld a,e
    rla
    jr c,PSC_L4764
    ld hl,(PSC_L46CD)
    ld (PSC_L476C),hl
PSC_L4764:
    rla
    jr c,PSC_L4773
    bit 3,d
    jr nz,PSC_L4771
PSC_L476C equ $+1
    ld sp,#0000
    jp PSC_L4778
PSC_L4771:
    res 3,d
PSC_L4773:
    rla
    jr c,PSC_L4778
    res 2,d
PSC_L4778:
    ld (PSC_L46CD),sp
    ld a,d
    ld (PSC_L467A),a
    ex af,af'
    ld (PSC_L4682),a
PSC_L4784:
    xor a
    ld (PSC_L4CA6),a
PSC_L4789 equ $+1
PSC_L478A equ $+2
    ld de,#0000
    bit 2,e
    jp z,PSC_L4899
PSC_L4791 equ $+1
    ld a,#00
    bit 1,e
    jp z,PSC_L47CB
PSC_L4798 equ $+1
    ld hl,#0000
    ld sp,hl
    pop bc
    add a,c
    ex af,af'
    ld a,d
    add a,b
    jp p,PSC_L47A5
    sub #aa
PSC_L47A5:
    ld d,a
    sub #56
    jr c,PSC_L47AB
    ld d,a
PSC_L47AB:
    ld a,c
    rla
    jr c,PSC_L47B2
    ld (PSC_L47BA),hl
PSC_L47B2:
    rla
    jr c,PSC_L47C1
    bit 0,e
    jr nz,PSC_L47BF
PSC_L47BA equ $+1
    ld sp,#0000
    jp PSC_L47C6
PSC_L47BF:
    res 0,e
PSC_L47C1:
    rla
    jr c,PSC_L47C6
    res 1,e
PSC_L47C6:
    ld (PSC_L4798),sp
    ex af,af'
PSC_L47CB:
    ex af,af'
    ld a,d
    ld (PSC_L478A),a
    add a,a
    ld l,a
    ld h,#00
    ld a,e
    ld de,PSC_L4AF0
    add hl,de
    ld sp,hl
    pop bc
PSC_L47DC equ $+1
    ld sp,#0000
PSC_L47DF equ $+1
    ld de,#0000
    pop hl
    add hl,de
    ld (PSC_L47DF),hl
    add hl,bc
    bit 4,a
    jr z,PSC_L47FB
    ex de,hl
PSC_L47ED equ $+1
    ld hl,#0000
PSC_L47F0 equ $+1
    ld bc,#0000
    add hl,bc
PSC_L47F3:
    jr PSC_L47F7
    res 4,a
PSC_L47F7:
    ld (PSC_L47ED),hl
    add hl,de
PSC_L47FB:
    ld (PSC_L4C9F),hl
    pop hl
    pop de
    ld d,a
    ld a,e
    rla
    and #12
    ld c,a
    ld a,(PSC_L4CA4)
    or c
    ld (PSC_L4CA4),a
    ld b,#00
    bit 1,e
    jr z,PSC_L4814
    inc b
PSC_L4814:
    bit 2,e
    jr z,PSC_L4819
    dec b
PSC_L4819:
PSC_L481A equ $+1
    ld a,#00
    dec a
    jp m,PSC_L4827
    jr nz,PSC_L4824
PSC_L4821:
    dec b
PSC_L4823 equ $+1
    ld a,#00
PSC_L4824:
    ld (PSC_L481A),a
PSC_L4827:
PSC_L4828 equ $+1
    ld a,#00
    add a,b
    jp p,PSC_L482E
    xor a
PSC_L482E:
    cp #10
    jr c,PSC_L4834
    ld a,#0f
PSC_L4834:
    ld (PSC_L4828),a
    rlca
    rlca
    rlca
    rlca
    add a,h
    exx
    ld l,a
    ld h,#00
    ld de,PSC_L4B9C
    add hl,de
    ld a,(hl)
    exx
    bit 4,e
    jr nz,PSC_L484C
PSC_L484B equ $+1
    or #00
PSC_L484C:
    ld (PSC_L4CA6),a
    bit 4,a
    jr z,PSC_L4865
    bit 3,e
    jr z,PSC_L4865
    ld a,l
    rla
    sbc a,a
    ld h,a
    ld bc,(PSC_L4CA8)
    add hl,bc
    ld (PSC_L4CA8),hl
    jr PSC_L486F
PSC_L4865:
    ex af,af'
    add a,l
    bit 3,e
    jr nz,PSC_L486E
    ld (PSC_L4CA3),a
PSC_L486E:
    ex af,af'
PSC_L486F:
    ld a,e
    rla
    jr c,PSC_L4879
    ld hl,(PSC_L47DC)
    ld (PSC_L4881),hl
PSC_L4879:
    rla
    jr c,PSC_L4888
    bit 3,d
    jr nz,PSC_L4886
PSC_L4881 equ $+1
    ld sp,#0000
    jp PSC_L488D
PSC_L4886:
    res 3,d
PSC_L4888:
    rla
    jr c,PSC_L488D
    res 2,d
PSC_L488D:
    ld (PSC_L47DC),sp
    ld a,d
    ld (PSC_L4789),a
    ex af,af'
    ld (PSC_L4791),a
PSC_L4899:
    xor a
    ld (PSC_L4CA7),a
PSC_L489E equ $+1
PSC_L489F equ $+2
    ld de,#0000
    bit 2,e
    jp z,PSC_L49AF
PSC_L48A6 equ $+1
    ld a,#00
    bit 1,e
    jp z,PSC_L48E0
PSC_L48AD equ $+1
    ld hl,#0000
    ld sp,hl
    pop bc
    add a,c
    ex af,af'
    ld a,d
    add a,b
    jp p,PSC_L48BA
    sub #aa
PSC_L48BA:
    ld d,a
    sub #56
    jr c,PSC_L48C0
    ld d,a
PSC_L48C0:
    ld a,c
    rla
    jr c,PSC_L48C7
    ld (PSC_L48CF),hl
PSC_L48C7:
    rla
    jr c,PSC_L48D6
    bit 0,e
    jr nz,PSC_L48D4
PSC_L48CF equ $+1
    ld sp,#0000
    jp PSC_L48DB
PSC_L48D4:
    res 0,e
PSC_L48D6:
    rla
    jr c,PSC_L48DB
    res 1,e
PSC_L48DB:
    ld (PSC_L48AD),sp
    ex af,af'
PSC_L48E0:
    ex af,af'
    ld a,d
    ld (PSC_L489F),a
    add a,a
    ld l,a
    ld h,#00
    ld a,e
    ld de,PSC_L4AF0
    add hl,de
    ld sp,hl
    pop bc
PSC_L48F1 equ $+1
    ld sp,#0000
PSC_L48F4 equ $+1
    ld de,#0000
    pop hl
    add hl,de
    ld (PSC_L48F4),hl
    add hl,bc
    bit 4,a
    jr z,PSC_L4910
    ex de,hl
PSC_L4902 equ $+1
    ld hl,#0000
PSC_L4905 equ $+1
    ld bc,#0000
    add hl,bc
PSC_L4908:
    jr PSC_L490C
    res 4,a
PSC_L490C:
    ld (PSC_L4902),hl
    add hl,de
PSC_L4910:
    ld (PSC_L4CA1),hl
    pop hl
    pop de
    ld d,a
    ld a,e
    rla
    rla
    and #24
    ld c,a
    ld a,(PSC_L4CA4)
    or c
    ld (PSC_L4CA4),a
    ld b,#00
    bit 1,e
    jr z,PSC_L492A
    inc b
PSC_L492A:
    bit 2,e
    jr z,PSC_L492F
    dec b
PSC_L492F:
PSC_L4930 equ $+1
    ld a,#00
    dec a
    jp m,PSC_L493D
    jr nz,PSC_L493A
PSC_L4937:
    dec b
PSC_L4939 equ $+1
    ld a,#00
PSC_L493A:
    ld (PSC_L4930),a
PSC_L493D:
PSC_L493E equ $+1
    ld a,#00
    add a,b
    jp p,PSC_L4944
    xor a
PSC_L4944:
    cp #10
    jr c,PSC_L494A
    ld a,#0f
PSC_L494A:
    ld (PSC_L493E),a
    rlca
    rlca
    rlca
    rlca
    add a,h
    exx
    ld l,a
    ld h,#00
    ld de,PSC_L4B9C
    add hl,de
    ld a,(hl)
    exx
    bit 4,e
    jr nz,PSC_L4962
PSC_L4961 equ $+1
    or #00
PSC_L4962:
    ld (PSC_L4CA7),a
    bit 4,a
    jr z,PSC_L497B
    bit 3,e
    jr z,PSC_L497B
    ld a,l
    rla
    sbc a,a
    ld h,a
    ld bc,(PSC_L4CA8)
    add hl,bc
    ld (PSC_L4CA8),hl
    jr PSC_L4985
PSC_L497B:
    ex af,af'
    add a,l
    bit 3,e
    jr nz,PSC_L4984
    ld (PSC_L4CA3),a
PSC_L4984:
    ex af,af'
PSC_L4985:
    ld a,e
    rla
    jr c,PSC_L498F
    ld hl,(PSC_L48F1)
    ld (PSC_L4997),hl
PSC_L498F:
    rla
    jr c,PSC_L499E
    bit 3,d
    jr nz,PSC_L499C
PSC_L4997 equ $+1
    ld sp,#0000
    jp PSC_L49A3
PSC_L499C:
    res 3,d
PSC_L499E:
    rla
    jr c,PSC_L49A3
    res 2,d
PSC_L49A3:
    ld (PSC_L48F1),sp
    ld a,d
    ld (PSC_L489E),a
    ex af,af'
    ld (PSC_L48A6),a
    jp PSC_L49AF
Output:
    ld de,#ffbf
    ld c,#fd
    ld a,(PSC_L4CAA)
    cp #ff
    ld hl,PSC_L4CA9
    ld a,#0c
    jr z,PSC_L49C9
    inc hl
    inc a
    ld b,d
    out (c),a
    ld b,e
    db #ed,#ab
    dec a
PSC_L49C9:
    ld b,d
    out (c),a
    ld b,e
    db #ed,#ab
    dec a
    ld b,d
    out (c),a
    ld b,e
    db #ed,#ab
    dec a
    ld b,d
    out (c),a
    ld b,e
    db #ed,#ab
    dec a
    ld b,d
    out (c),a
    ld b,e
    db #ed,#ab
    dec a
    ld b,d
    out (c),a
    ld b,e
    db #ed,#ab
    dec a
    ld b,d
    out (c),a
    ld b,e
    db #ed,#ab
    dec a
    ld b,d
    out (c),a
    ld b,e
    db #ed,#ab
    dec a
    ld b,d
    out (c),a
    ld b,e
    db #ed,#ab
    dec a
    ld b,d
    out (c),a
    ld b,e
    db #ed,#ab
    dec a
    ld b,d
    out (c),a
    ld b,e
    db #ed,#ab
    dec a
    ld b,d
    out (c),a
    ld b,e
    db #ed,#ab
    dec a
    ld b,d
    out (c),a
    ld b,e
    db #ed,#ab
    dec a
    ld b,d
    out (c),a
    ld b,e
    db #ed,#ab
    ld a,#ff
    ld (PSC_L4CAA),a
    ret
PSC_L49AF:
    ld a,(PSC_L41A2)
    dec a
    jp nz,PSC_L4AED
PSC_L4A30 equ $+1
    ld bc,#0000
    ld a,(PSC_L467A)
    or c
    ld c,a
    rl b
    jr nc,PSC_L4A5E
    ld c,#06
    ld hl,#0000
    ld (PSC_L46D0),hl
    ld (PSC_L46DE),hl
    xor a
    ld (PSC_L4682),a
    ld (PSC_L4705),a
PSC_L4A4E equ $+1
    ld a,#00
    ld (PSC_L467B),a
PSC_L4A53 equ $+1
    ld hl,#0000
    ld (PSC_L46CD),hl
PSC_L4A59 equ $+1
    ld hl,#0000
    ld (PSC_L4689),hl
PSC_L4A5E:
    rl b
    jr nc,PSC_L4A6C
PSC_L4A63 equ $+1
    ld a,#00
    ld (PSC_L4713),a
PSC_L4A68 equ $+1
    ld a,#00
    ld (PSC_L4736),a
PSC_L4A6C:
    rl b
    jr nc,PSC_L4A86
PSC_L4A71 equ $+1
    ld l,#00
    ld h,#00
PSC_L4A74:
    jr PSC_L4A7C
    db #26,#ff,#7d,#2f,#6f,#23
PSC_L4A7C:
    ld (PSC_L46E1),hl
    ld a,#18
    ld (PSC_L46E4),a
    set 4,c
PSC_L4A86:
    rl b
    jr nc,PSC_L4ABB
    ld a,(PSC_L467B)
    add a,a
    ld l,a
    ld h,#00
    ld de,PSC_L4AF0
    add hl,de
    ld sp,hl
    pop de
    ld hl,(PSC_L4C9D)
    or a
    sbc hl,de
    ld (PSC_L46DE),hl
    ld e,#30
PSC_L4AA3 equ $+1
    ld a,#00
    bit 7,h
    ld l,a
    ld h,#00
    jr nz,PSC_L4AB2
    cpl
    ld l,a
    ld h,#ff
    inc hl
    ld e,#38
PSC_L4AB2:
    ld (PSC_L46E1),hl
    ld a,e
    ld (PSC_L46E4),a
    set 4,c
PSC_L4ABB:
    rl b
    jr nc,PSC_L4AD7
PSC_L4AC0 equ $+1
    ld a,#00
    ld e,#04
    bit 6,a
    jr z,PSC_L4ACD
    ld e,#05
    or #80
    neg
PSC_L4ACD:
    ld (PSC_L4705),a
    ld (PSC_L470E),a
    ld a,e
    ld (PSC_L470C),a
PSC_L4AD7:
    rl b
    jr nc,PSC_L4ADD
    ld c,#00
PSC_L4ADD:
    rl b
    jr nc,PSC_L4AE3
    res 1,c
PSC_L4AE3:
    ld a,c
    ld (PSC_L467A),a
    ld hl,#0000
    ld (PSC_L4A30),hl
PSC_L4AED:
    ld sp,ix
    ret
PSC_L4AF0:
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
PSC_L4B9C equ $+4
    db #1e,#00,#1c,#00,#00,#00,#00,#00,#00,#00,#00,#00
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
    db #00,#00,#00,#00,#01,#01,#01,#01,#01,#01,#01,#01
    db #00,#00,#00,#00,#00,#00,#01,#01,#01,#01,#01,#02
    db #02,#02,#02,#02,#00,#00,#00,#00,#01,#01,#01,#01
    db #02,#02,#02,#02,#03,#03,#03,#03,#00,#00,#00,#00
    db #01,#01,#01,#02,#02,#02,#03,#03,#03,#04,#04,#04
    db #00,#00,#00,#01,#01,#01,#02,#02,#03,#03,#03,#04
    db #04,#04,#05,#05,#00,#00,#00,#01,#01,#02,#02,#03
    db #03,#03,#04,#04,#05,#05,#06,#06,#00,#00,#01,#01
    db #02,#02,#03,#03,#04,#04,#05,#05,#06,#06,#07,#07
    db #00,#00,#01,#01,#02,#02,#03,#03,#04,#05,#05,#06
    db #06,#07,#07,#08,#00,#00,#01,#01,#02,#03,#03,#04
    db #05,#05,#06,#06,#07,#08,#08,#09,#00,#00,#01,#02
    db #02,#03,#04,#04,#05,#06,#06,#07,#08,#08,#09,#0a
    db #00,#00,#01,#02,#03,#03,#04,#05,#06,#06,#07,#08
    db #09,#09,#0a,#0b,#00,#00,#01,#02,#03,#04,#04,#05
    db #06,#07,#08,#08,#09,#0a,#0b,#0c,#00,#00,#01,#02
    db #03,#04,#05,#06,#07,#07,#08,#09,#0a,#0b,#0c,#0d
    db #00,#00,#01,#02,#03,#04,#05,#06,#07,#08,#09,#0a
    db #0b,#0c,#0d,#0e,#00,#01,#02,#03,#04,#05,#06,#07
PSC_L4C9C equ $+8
PSC_L4C9D equ $+9
PSC_L4C9F equ $+11
    db #08,#09,#0a,#0b,#0c,#0d,#0e,#0f,#00,#00,#00,#00
PSC_L4CA1 equ $+1
PSC_L4CA3 equ $+3
PSC_L4CA4 equ $+4
PSC_L4CA5 equ $+5
PSC_L4CA6 equ $+6
PSC_L4CA7 equ $+7
PSC_L4CA8 equ $+8
PSC_L4CA9 equ $+9
PSC_L4CAA equ $+10
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
EngineEnd
Pending ds 3*CELL_SIZE,0
    align 512,0
End
    assert End <= #5800
    endmodule
