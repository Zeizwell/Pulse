; Pro Tracker 1. Декодирование A/B/C за три тика до смены строки.
    module PT1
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
    ld de,101
    or a
    sbc hl,de
    jp c,Invalid
    ld a,(End)
    cp 3
    jp c,Invalid
    ld a,(End+1)
    or a
    jp z,Invalid
    ld b,a
    ld a,(End+2)
    cp b
    jp nc,Invalid
    ld a,b
    dec a
    ld e,a
    ld d,0
    sbc hl,de
    jp c,Invalid
    ld hl,End+99
    add hl,de
    inc hl
    ld a,(hl)
    inc a
    jp nz,Invalid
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
    ld a,(End)
    ld (TrackData+T_SPEED),a
    ld a,(End+2)
    ld (TrackData+T_LOOP),a
    ld a,(End+1)
    ld (TrackData+T_ORDERS),a
    ld b,a
    ld hl,End+99
    ld de,TrackData+T_LIST
.order
    ld a,(hl)
    cp 43
    jp nc,Invalid
    push bc
    push hl
    push de
    ld c,a
    ld b,0
    ld hl,Seen
    add hl,bc
    bit 0,(hl)
    jr nz,.known
    set 0,(hl)
    ld hl,TrackData+T_PATTERNS
    inc (hl)
.known
    ld hl,(End+67)
    dup 6
    add hl,bc
    jp c,Invalid
    edup
    ld de,5
    add hl,de
    jp c,Invalid
    ld de,(Length32)
    or a
    sbc hl,de
    jp nc,Invalid
    pop de
    pop hl
    pop bc
    ld a,(hl)
    ld (de),a
    inc hl
    inc de
    djnz .order
    ld a,1
    ld (Scanning),a
    call Reset
.scan
    ld a,(Speed)
    cp 3
    jp c,Reject
    ld (Delta),a
    ld a,3
    ld (PT1_L4608),a
    call PT1_L4607
    call PT1_L4607
    call PT1_L4607
    ld a,(Delta)
    ld e,a
    ld d,0
    ld hl,(TrackData+T_TICKS)
    add hl,de
    ld (TrackData+T_TICKS),hl
    jr nc,.scan
    ld hl,TrackData+T_TICKS+2
    inc (hl)
    ld a,(hl)
    cp 4
    jp nc,Reject
    jr .scan
Seen ds 43,0
Delta db 0
Done
    ld sp,(SavedSP)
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
    ld hl,End+69
    ld de,AyTitle
    ld b,30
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
    call Reset
    jp Success
Left ds 3
Reset
    xor a
    ld (PT1_L46E0),a
    ld (PT1_L467A),a
    ld (PT1_L469C),a
    ld (PT1_L46BE),a
    dec a
    ld (CurrentOrder),a
    jp PT1_Init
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
    call PT1_L45E2
    jp PT1_Tick
.send
    ld hl,PT1_L4354
    ld de,AyRegs
    ld bc,14
    ldir
    ld a,(AyRegs+13)
    or a
    jr z,.empty
    ld (AyShapes),a
    jr .write
.empty
    dec a
    ld (AyRegs+13),a
.write
    call PT1_L45E2
    dup 3,n
    ld a,(AyRegs+8+n)
    ld (AyNotes+n*2+1),a
    ld a,(PT1_L430C+11*n+7)
    cp #ff
    jr z,$+5
    ld a,(PT1_L430C+11*n+10)
    ld (AyNotes+n*2),a
    edup
    ld a,(Changed)
    or a
    jr z,.same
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
    jp nz,PT1_Tick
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
; Wild Player / PT1 / Pulse. Generated from the reference listing.
PT1_Init:
    ld hl,End
    jp PT1_L4362
PT1_Tick:
    call PT1_L4607
    jp PT1_L44CA
PT1_L410C:
    db #c6,#86,#56,#97,#70,#97,#32,#98,#c6,#86,#94,#98
    db #f6,#98,#58,#99,#ba,#99,#1c,#9a,#7e,#9a,#e0,#9a
PT1_L412C equ $+8
    db #42,#9b,#c6,#86,#04,#9c,#c6,#86,#78,#9c,#b8,#9c
    db #f8,#9c,#38,#9d,#78,#9d,#b8,#9d,#f8,#9d,#38,#9e
    db #78,#9e,#b8,#9e,#f8,#9e,#38,#9f,#78,#9f,#c6,#86
PT1_L414C equ $+4
    db #c6,#86,#b8,#9f,#f8,#0e,#10,#0e,#60,#0d,#80,#0c
    db #d8,#0b,#28,#0b,#88,#0a,#f0,#09,#60,#09,#e0,#08
    db #58,#08,#e0,#07,#7c,#07,#08,#07,#b0,#06,#40,#06
    db #ec,#05,#94,#05,#44,#05,#f8,#04,#b0,#04,#70,#04
    db #2c,#04,#fd,#03,#be,#03,#84,#03,#58,#03,#20,#03
    db #f6,#02,#ca,#02,#a2,#02,#7c,#02,#58,#02,#38,#02
    db #16,#02,#f8,#01,#df,#01,#c2,#01,#ac,#01,#90,#01
    db #7b,#01,#65,#01,#51,#01,#3e,#01,#2c,#01,#1c,#01
    db #0b,#01,#fc,#00,#ef,#00,#e1,#00,#d6,#00,#c8,#00
    db #bd,#00,#b2,#00,#a8,#00,#9f,#00,#96,#00,#8e,#00
    db #85,#00,#7e,#00,#77,#00,#70,#00,#6b,#00,#64,#00
    db #5e,#00,#59,#00,#54,#00,#4f,#00,#4b,#00,#47,#00
    db #42,#00,#3f,#00,#3b,#00,#38,#00,#35,#00,#32,#00
    db #2f,#00,#2c,#00,#2a,#00,#27,#00,#25,#00,#23,#00
    db #21,#00,#1f,#00,#1d,#00,#1c,#00,#1a,#00,#19,#00
    db #17,#00,#16,#00,#15,#00,#13,#00,#12,#00,#11,#00
PT1_L420C equ $+4
    db #10,#00,#0f,#00,#00,#00,#00,#00,#00,#00,#00,#00
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
    db #00,#00,#00,#00,#01,#01,#01,#01,#01,#01,#01,#01
    db #00,#00,#00,#00,#01,#01,#01,#01,#01,#01,#01,#01
    db #02,#02,#02,#02,#00,#00,#00,#01,#01,#01,#01,#01
    db #02,#02,#02,#02,#02,#03,#03,#03,#00,#00,#01,#01
    db #01,#01,#02,#02,#02,#02,#03,#03,#03,#03,#04,#04
    db #00,#00,#01,#01,#01,#02,#02,#02,#03,#03,#03,#04
    db #04,#04,#05,#05,#00,#00,#01,#01,#02,#02,#02,#03
    db #03,#04,#04,#04,#05,#05,#06,#06,#00,#00,#01,#01
    db #02,#02,#03,#03,#04,#04,#05,#05,#06,#06,#07,#07
    db #00,#01,#01,#02,#02,#03,#03,#04,#04,#05,#05,#06
    db #06,#07,#07,#08,#00,#01,#01,#02,#02,#03,#04,#04
    db #05,#05,#06,#07,#07,#08,#08,#09,#00,#01,#01,#02
    db #03,#03,#04,#05,#05,#06,#07,#07,#08,#09,#09,#0a
    db #00,#01,#01,#02,#03,#04,#04,#05,#06,#07,#07,#08
PT1_L42CC equ $+4
    db #09,#0a,#0a,#0b,#00,#01,#02,#02,#03,#04,#05,#06
    db #06,#07,#08,#09,#0a,#0a,#0b,#0c,#00,#01,#02,#03
    db #03,#04,#05,#06,#07,#08,#09,#0a,#0a,#0b,#0c,#0d
    db #00,#01,#02,#03,#04,#05,#06,#07,#07,#08,#09,#0a
PT1_L42FC equ $+4
    db #0b,#0c,#0d,#0e,#00,#01,#02,#03,#04,#05,#06,#07
PT1_L430C equ $+8
PT1_L430D equ $+9
PT1_L430F equ $+11
    db #08,#09,#0a,#0b,#0c,#0d,#0e,#0f,#bc,#99,#20,#1f
PT1_L4310:
PT1_L4312 equ $+2
PT1_L4313 equ $+3
PT1_L4314 equ $+4
PT1_L4316 equ $+6
PT1_L4317 equ $+7
PT1_L431A equ $+10
PT1_L431B equ $+11
    db #78,#9c,#03,#00,#fc,#81,#01,#5a,#99,#20,#18,#38
PT1_L431D equ $+1
PT1_L431E equ $+2
PT1_L431F equ $+3
PT1_L4321 equ $+5
PT1_L4322 equ $+6
PT1_L4325 equ $+9
PT1_L4326 equ $+10
    db #9d,#03,#00,#cc,#81,#35,#5a,#99,#20,#18,#78,#9c
PT1_L4328:
PT1_L4329 equ $+1
PT1_L432A equ $+2
PT1_L432C equ $+4
PT1_ChannelA equ $+5
    db #03,#00,#cc,#81,#3a,#bc,#99,#20,#1f,#78,#9c,#00
PT1_L4334:
PT1_L4335 equ $+1
PT1_L4338 equ $+4
PT1_L4339 equ $+5
PT1_ChannelB equ $+6
    db #00,#fc,#81,#01,#00,#00,#5a,#99,#20,#18,#38,#9d
PT1_L4341 equ $+1
PT1_L4342 equ $+2
PT1_L4345 equ $+5
PT1_L4346 equ $+6
PT1_ChannelC equ $+7
    db #00,#00,#cc,#81,#35,#01,#01,#5a,#99,#20,#18,#78
PT1_L434E equ $+2
PT1_L434F equ $+3
PT1_L4352 equ $+6
PT1_L4353 equ $+7
PT1_L4354 equ $+8
PT1_L4355 equ $+9
PT1_L4356 equ $+10
    db #9c,#00,#00,#cc,#81,#3a,#03,#03,#0c,#0e,#70,#00
PT1_L4358:
PT1_L435A equ $+2
PT1_L435B equ $+3
PT1_L435C equ $+4
PT1_L435D equ $+5
PT1_L435E equ $+6
PT1_L435F equ $+7
PT1_L4361 equ $+9
    db #85,#00,#00,#00,#0f,#0c,#0c,#00,#00,#00
PT1_L4362:
    ld (PT1_L440F),hl
    ld (PT1_L43F2),hl
    ld (PT1_L443F),hl
    push hl
    ld a,(hl)
    ld (Speed),a
    ld (PT1_L4608),a
    inc hl
    inc hl
    ld a,(hl)
    pop hl
    push af
    push hl
    ld de,#0003
    add hl,de
    ld (PT1_L43E3),hl
    ld de,#0020
    add hl,de
    ld (PT1_L4400),hl
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    ld bc,#001e
    add hl,bc
    ld (PT1_NextOrderPtr),hl
    pop hl
    add hl,de
    ld (PT1_L4432),hl
    ld hl,PT1_L4354
    ld de,PT1_L4355
    ld bc,#000d
    ld (hl),b
    ldir
    ld hl,PT1_L430C
    ld de,PT1_L430D
    ld bc,#0047
    ld (hl),b
    ldir
    ld a,#ff
    ld (PT1_L4334),a
    ld (PT1_L4341),a
    ld (PT1_L434E),a
    ld (PT1_L4313),a
    ld (PT1_L431E),a
    ld (PT1_L4329),a
    ld hl,PT1_L42FC
    ld (PT1_L4335),hl
    ld (PT1_L4342),hl
    ld (PT1_L434F),hl
    pop af
    ld hl,(PT1_NextOrderPtr)
    add a,l
    ld l,a
    adc a,h
    sub l
    ld h,a
    ld (PT1_L4426),hl
    call PT1_L441D

PT1_L43E3 equ $+1
    ld hl,End+3
    ld de,PT1_L410C
    ld a,#10
PT1_L43EA:
    ld c,(hl)
    inc hl
    ld b,(hl)
    inc hl
    push hl
    ld l,c
    ld h,b
PT1_L43F2 equ $+1
    ld bc,End
    add hl,bc
    ex de,hl
    ld (hl),e
    inc hl
    ld (hl),d
    inc hl
    ex de,hl
    pop hl
    dec a
    jr nz,PT1_L43EA
PT1_L4400 equ $+1
    ld hl,End+35
    ld de,PT1_L412C
    ld a,#10
PT1_L4407:
    ld c,(hl)
    inc hl
    ld b,(hl)
    inc hl
    push hl
    ld h,b
    ld l,c
PT1_L440F equ $+1
    ld bc,End
    add hl,bc
    ex de,hl
    ld (hl),e
    inc hl
    ld (hl),d
    inc hl
    ex de,hl
    pop hl
    dec a
    jr nz,PT1_L4407
    ret
PT1_L441D:
PT1_NextOrderPtr equ $+1
    ld hl,End+103
    ld a,(hl)
    add a,a
    jp nc,PT1_L442A
    ld a,(Scanning)
    or a
    jp nz,Done
PT1_L4426 equ $+1
    ld hl,End+99
    ld a,(hl)
    add a,a
PT1_L442A:
    push hl
    ld a,(hl)
    ld (Pattern),a
    ld hl,CurrentOrder
    inc (hl)
    ld a,(Scanning)
    or a
    jr z,.skip
    ld a,(End+2)
    cp (hl)
    jr nz,.skip
    ld hl,(TrackData+T_TICKS)
    ld (TrackData+T_LOOP_TICKS),hl
    ld a,(TrackData+T_TICKS+2)
    ld (TrackData+T_LOOP_TICKS+2),a
.skip
    ld a,#ff
    ld (Row),a
    pop hl
    ld a,(hl)
    add a,a
    inc hl
    ld (PT1_NextOrderPtr),hl
    ld c,a
    add a,a
    add a,c
PT1_L4432 equ $+1
    ld hl,End+159
    add a,l
    ld l,a
    adc a,h
    sub l
    ld h,a
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    ex de,hl
PT1_L443F equ $+1
    ld bc,End
    add hl,bc
    ld (PT1_L462D),hl
    ex de,hl
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    ex de,hl
    add hl,bc
    ld (PT1_L464B),hl
    ex de,hl
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    ex de,hl
    add hl,bc
    ld (PT1_L466B),hl
    ret
PT1_L445A:
PT1_L445B equ $+1
    ld hl,PT1_L42CC
    add a,l
    ld l,a
    adc a,h
    sub l
    ld h,a
    ld a,(hl)
PT1_L4464 equ $+1
    or #00
    ret
PT1_L4466:
PT1_L4467 equ $+1
    ld a,#02
    ld (PT1_L44AB),a
PT1_L446D equ $+2
    ld ix,#995a
    ld d,#00
    ld e,a
    add a,a
    add a,e
    ld e,a
    add ix,de
    ld a,(ix+1)
    bit 7,a
    ld c,#10
    jp nz,PT1_L4482
    ld c,d
PT1_L4482:
    bit 6,a
    ld b,#02
    jp nz,PT1_L448A
    ld b,d
PT1_L448A:
    and #1f
    ld h,a
    ld a,(ix+0)
    ld e,a
    and #f0
    rrca
    rrca
    rrca
    rrca
    ld d,a
    ld a,e
    and #0f
    ld l,a
    ld e,(ix+2)
    bit 5,(ix+1)
    ret z
    set 7,d
    ret
PT1_L44A7:
PT1_L44A8 equ $+1
    ld hl,#9c78
PT1_L44AB equ $+1
    ld bc,#0002
    add hl,bc
    ld a,(hl)
PT1_L44B0 equ $+1
    add a,#3a
    ld hl,PT1_L414C
    add a,a
    add a,l
    ld l,a
    adc a,h
    sub l
    ld h,a
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    bit 7,d
    jr z,PT1_L44C6
    res 7,d
    add hl,de
    ret
PT1_L44C6:
    and a
    sbc hl,de
    ret
PT1_L44CA:
    ld ix,PT1_L430C
    ld a,(PT1_L4313)
    inc a
    jr z,PT1_L451D
    dec a
    ld (PT1_L4464),a
    ld hl,(PT1_L430C)
    ld (PT1_L446D),hl
    ld hl,(PT1_L4310)
    ld (PT1_L44A8),hl
    ld hl,(PT1_L4314)
    ld (PT1_L445B),hl
    ld a,(PT1_L4316)
    ld (PT1_L44B0),a
    ld a,(PT1_L4312)
    ld (PT1_L4467),a
    inc a
    ld (PT1_L4312),a
    cp (ix+2)
    jp nz,PT1_L4506
    ld a,(PT1_L430F)
    ld (PT1_L4312),a
PT1_L4506:
    call PT1_L4466
    ld a,c
    rrca
    rrc b
    or b
    ld (PT1_L435B),a
    dec c
    jp p,PT1_L4519
    ld a,h
    ld (PT1_L435A),a
PT1_L4519:
    ld a,l
    call PT1_L445A
PT1_L451D:
    ld (PT1_L435C),a
    call PT1_L44A7
    ld (PT1_L4354),hl
    ld ix,PT1_L4317
    ld a,(PT1_L431E)
    inc a
    jr z,PT1_L4579
    dec a
    ld (PT1_L4464),a
    ld hl,(PT1_L4317)
    ld (PT1_L446D),hl
    ld hl,(PT1_L431B)
    ld (PT1_L44A8),hl
    ld hl,(PT1_L431F)
    ld (PT1_L445B),hl
    ld a,(PT1_L4321)
    ld (PT1_L44B0),a
    ld a,(PT1_L431D)
    ld (PT1_L4467),a
    inc a
    ld (PT1_L431D),a
    cp (ix+2)
    jp nz,PT1_L4562
    ld a,(PT1_L431A)
    ld (PT1_L431D),a
PT1_L4562:
    call PT1_L4466
    ld a,(PT1_L435B)
    or c
    or b
    ld (PT1_L435B),a
    dec c
    jp p,PT1_L4575
    ld a,h
    ld (PT1_L435A),a
PT1_L4575:
    ld a,l
    call PT1_L445A
PT1_L4579:
    ld (PT1_L435D),a
    call PT1_L44A7
    ld (PT1_L4356),hl
    ld ix,PT1_L4322
    ld a,(PT1_L4329)
    inc a
    jr z,PT1_L45D9
    dec a
    ld (PT1_L4464),a
    ld hl,(PT1_L4322)
    ld (PT1_L446D),hl
    ld hl,(PT1_L4326)
    ld (PT1_L44A8),hl
    ld hl,(PT1_L432A)
    ld (PT1_L445B),hl
    ld a,(PT1_L432C)
    ld (PT1_L44B0),a
    ld a,(PT1_L4328)
    ld (PT1_L4467),a
    inc a
    ld (PT1_L4328),a
    cp (ix+2)
    jp nz,PT1_L45BE
    ld a,(PT1_L4325)
    ld (PT1_L4328),a
PT1_L45BE:
    call PT1_L4466
    ld a,(PT1_L435B)
    rlc c
    rlc b
    or c
    or b
    ld (PT1_L435B),a
    dec c
    jp p,PT1_L45D5
    ld a,h
    ld (PT1_L435A),a
PT1_L45D5:
    ld a,l
    call PT1_L445A
PT1_L45D9:
    ld (PT1_L435E),a
    call PT1_L44A7
    ld (PT1_L4358),hl
    ret
PT1_L45E2:
    ld hl,PT1_L4361
    ld de,#ffbf
    ld c,#fd
    xor a
    or (hl)
    ld a,#0d
    jr nz,PT1_L45F5
    sub #03
    dec hl
    dec hl
    dec hl
PT1_L45F5:
    ld b,d
    out (c),a
    ld b,e
    db #ed,#ab
    dec a
    jp p,PT1_L45F5
    xor a
    ld (PT1_L435B),a
    ld (PT1_L4361),a
    ret
PT1_L4607:
PT1_L4608 equ $+1
    ld a,#04
    dec a
    ld (PT1_L4608),a
    jp z,PT1_L465A
    dec a
    jp z,PT1_L463C
    dec a
    ret nz
    ld hl,Row
    inc (hl)
    call OpenRow
    ld iy,Pending
    ld ix,PT1_ChannelA
    dec (ix+11)
    ret p
    ld a,(PT1_L4339)
    ld (PT1_L4338),a
    ld hl,(PT1_L462D)
    ld a,(Scanning)
    or a
    jr z,.read
    ld de,End
    sbc hl,de
    jp c,Reject
    add hl,de
    ld de,(Limit)
    or a
    sbc hl,de
    jp nc,Reject
    add hl,de
.read
    ld a,(hl)
    inc a
    jr nz,.ready
    call PT1_L441D
    xor a
    ld (Row),a
    call OpenRow
    ld iy,Pending
.ready
PT1_L462D equ $+1
    ld hl,#887c
    ld de,#6070
    call PT1_Decode
    ld (PT1_L462D),hl
    ld (PT1_L467A),a
    ret
PT1_L463C:
    ld iy,Pending+CELL_SIZE
    ld ix,PT1_ChannelB
    dec (ix+11)
    ret p
    ld a,(PT1_L4346)
    ld (PT1_L4345),a
PT1_L464B equ $+1
    ld hl,#88d3
    ld de,#6070
    call PT1_Decode
    ld (PT1_L464B),hl
    ld (PT1_L469C),a
    ret
PT1_L465A:
    ld iy,Pending+2*CELL_SIZE
    ld ix,PT1_ChannelC
    dec (ix+11)
    jp p,PT1_L4679
    ld a,(PT1_L4353)
    ld (PT1_L4352),a
PT1_L466B equ $+1
    ld hl,#8900
    ld de,#6070
    call PT1_Decode
    ld (PT1_L466B),hl
    ld (PT1_L46BE),a
PT1_L4679:
    ld a,1
    ld (Changed),a
PT1_L467A equ $+1
    ld a,#00
    and a
    jp z,PT1_L469B
    ld hl,PT1_ChannelA
    ld de,PT1_L430C
    ldi
    ldi
    ldi
    ldi
    ldi
    ldi
    ldi
    ldi
    ldi
    ldi
    ldi
PT1_L469B:
PT1_L469C equ $+1
    ld a,#00
    and a
    jp z,PT1_L46BD
    ld hl,PT1_ChannelB
    ld de,PT1_L4317
    ldi
    ldi
    ldi
    ldi
    ldi
    ldi
    ldi
    ldi
    ldi
    ldi
    ldi
PT1_L46BD:
PT1_L46BE equ $+1
    ld a,#00
    and a
    jp z,PT1_L46DF
    ld hl,PT1_ChannelC
    ld de,PT1_L4322
    ldi
    ldi
    ldi
    ldi
    ldi
    ldi
    ldi
    ldi
    ldi
    ldi
    ldi
PT1_L46DF:
PT1_L46E0 equ $+1
    ld a,#00
    ld (PT1_L4361),a
PT1_L46E5 equ $+1
PT1_L46E6 equ $+2
    ld hl,#0000
    ld (PT1_L435F),hl
Speed equ $+1
    ld a,#06
    ld (PT1_L4608),a
    xor a
    ld (PT1_L467A),a
    ld (PT1_L469C),a
    ld (PT1_L46BE),a
    ld (PT1_L46E0),a
    ret
PT1_Decode:
    push de
    ld a,(Scanning)
    or a
    jr z,.capture
    ld de,End
    or a
    sbc hl,de
    jp c,Reject
    add hl,de
    ld de,(Limit)
    or a
    sbc hl,de
    jp nc,Reject
    add hl,de
    jr .next
.capture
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
    cp #60
    jr c,.note
    cp #70
    jr nc,.orn
    and 15
    ld (iy+C_INSTR),a
    jr .end
.orn
    cp #80
    jr c,.setOrn
    jr nz,.other
    ld a,NOTE_RELEASE
.note
    ld (iy+C_NOTE),a
    call LogNote
    jr .end
.setOrn
    and 15
    ld (iy+C_ORN),a
    jr .end
.other
    cp #90
    jr nc,.vol
    sub #81
    jr nz,.env
    ld a,15
.env
    ld (iy+C_ENV),a
    jr .end
.vol
    sub #a1
    cp 16
    jr nc,.end
    add a,a
    add a,a
    ld (iy+C_VOLUME),a
.end
    pop bc
.next
    pop de
    ld a,(hl)
    inc hl
    cp d
PT1_Decode_Continue:
    jp c,PT1_Note
    cp e
    jp c,PT1_Sample
    cp #80
    jp c,PT1_Ornament
    jp z,PT1_L477E
    cp #90
    jp c,PT1_L4785
    jp z,PT1_L47A5
    cp #a1
    jp c,PT1_L47A7
    cp #b1
    jp c,PT1_L47AF
    sub #b1
    ld (ix+11),a
    ld (ix+12),a
    jp PT1_Decode
PT1_Note:
    ld (ix+10),a
    ld (ix+6),#00
    ld a,(ix+7)
    cp #10
    jp z,PT1_L473C
    xor a
PT1_L473C:
    ld (ix+7),a
    ld a,#ff
    ret
PT1_Sample:
    sub #60
    ld bc,PT1_L410C
    add a,a
    add a,c
    ld c,a
    adc a,b
    sub c
    ld b,a
    ld a,(bc)
    inc bc
    ex af,af'
    ld a,(bc)
    ld b,a
    ex af,af'
    ld c,a
    ld a,(bc)
    ld (ix+2),a
    inc bc
    ld a,(bc)
    ld (ix+3),a
    inc bc
    ld (ix+0),c
    ld (ix+1),b
    jp PT1_Decode
PT1_Ornament:
    sub #70
    ld bc,PT1_L412C
    add a,a
    add a,c
    ld c,a
    adc a,b
    sub c
    ld b,a
    ld a,(bc)
    ld (ix+4),a
    inc bc
    ld a,(bc)
    ld (ix+5),a
    jp PT1_Decode
PT1_L477E:
    ld (ix+7),#ff
    ld a,#ff
    ret
PT1_L4785:
    sub #81
    jp nz,PT1_L4791
    xor a
    ld (ix+7),a
    jp PT1_Decode
PT1_L4791:
    ld (ix+7),#10
    ld (PT1_L46E0),a
    ld a,(hl)
    ld (PT1_L46E5),a
    inc hl
    ld a,(hl)
    ld (PT1_L46E6),a
    inc hl
    jp PT1_Decode
PT1_L47A5:
    xor a
    ret
PT1_L47A7:
    sub #91
    ld (Speed),a
    jp PT1_Decode
PT1_L47AF:
    sub #a1
    add a,a
    add a,a
    add a,a
    add a,a
    ld bc,PT1_L420C
    add a,c
    ld c,a
    adc a,b
    sub c
    ld b,a
    ld (ix+8),c
    ld (ix+9),b
    jp PT1_Decode
Pending ds 3*CELL_SIZE,0
    align 256,0
End
    assert End <= #5800
    endmodule
