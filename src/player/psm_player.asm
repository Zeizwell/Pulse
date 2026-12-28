    module PSM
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
    ld de,16
    or a
    sbc hl,de
    jp c,Invalid
    ld hl,(Length32)
    ld de,End
    add hl,de
    jp c,Invalid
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
    ; Четыре смещения от начала модуля.
    ld ix,End
    ld b,4
.table
    ld l,(ix)
    ld h,(ix+1)
    ld de,8
    or a
    sbc hl,de
    jp c,Reject
    add hl,de
    ld de,(Length32)
    or a
    sbc hl,de
    jp nc,Reject
    inc ix
    inc ix
    djnz .table
    ld hl,(End)
    ld de,End
    add hl,de
    ld ix,TrackData+T_LIST
    ld b,0
.order
    inc hl
    ld de,(Limit)
    or a
    sbc hl,de
    jp nc,Reject
    add hl,de
    dec hl
    ld a,(hl)
    cp #ff
    jr z,.end
    ld (ix),a
    inc ix
    inc b
    jp m,Reject
    push hl
    ld e,a
    ld d,0
    ld hl,Seen
    add hl,de
    bit 0,(hl)
    jr nz,.seen
    set 0,(hl)
    ld hl,TrackData+T_PATTERNS
    inc (hl)
.seen
    ; В движке индекс таблицы паттернов восьмибитный.
    add a,a
    add a,a
    add a,a
    sub e
    ld e,a
    ld hl,(End+6)
    add hl,de
    ld de,7
    add hl,de
    ld de,(Length32)
    or a
    sbc hl,de
    jr c,.ok
    jp nz,Reject
.ok
    pop hl
    inc hl
    inc hl
    jr .order
.end
    ld a,b
    or a
    jp z,Reject
    ld (TrackData+T_ORDERS),a
    inc hl
    ld a,(hl)
    cp #ff
    jr nz,.loop
    xor a
.loop
    cp b
    jp nc,Reject
    ld (TrackData+T_LOOP),a
    ld a,1
    ld (Scanning),a
    call Reset
    ld a,(Speed)
    ld (TrackData+T_SPEED),a
.scan
    call CountRow
    call PSM_L4302
    jr .scan
CountRow
    ld a,(Speed)
    or a
    jp z,Reject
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
Done
    ld sp,(SavedSP)
    xor a
    ld (Scanning),a
Metadata
    ld a,1
    ld (AyChips),a
    ld a,(TrackData+T_SPEED)
    ld (AySpeed),a
    ld a,(TrackData+T_ORDERS)
    ld (AyLength),a
    ld a,#3f
    ld (AyFlags),a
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

    ld (Started),a
    ld (Finished),a
    ld hl,(TrackData+T_TICKS)
    ld (Left),hl
    ld a,(TrackData+T_TICKS+2)
    ld (Left+2),a
    SETPAGE2 PAGE_PSM
    ld hl,PSM_Init+#4000
    ld de,PSM_Init
    ld bc,EngineEnd-PSM_Init
    ldir
    RESTPAGE2
    call Reset
    jp Success
Left ds 3
Reset
    ld a,#ff
    ld (CurrentOrder),a
    jp PSM_Init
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
    jp Output
.send
    call PSM_Tick
    ld hl,PSM_L4489
    ld de,AyRegs
    ld bc,14
    ldir
    ld a,(AyRegs+13)
    or a
    jr nz,.shape
    dec a
    ld (AyRegs+13),a
    jr .write
.shape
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
    ; Все три канала декодированы.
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
    ret nz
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
PSM_Decode_Capture:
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
    jr .decode
.log
    ld iy,Pending
    ld a,ixl
    cp low PSM_L4497
    jr z,.channel
    ld de,CELL_SIZE
    add iy,de
    cp low (PSM_L4497+18)
    jr z,.channel
    add iy,de
.channel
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
    jr c,.relative
    jr nz,.sample
    ld a,NOTE_RELEASE
    ld (iy+C_NOTE),a
    call LogNote
    jr .relative
.sample
    cp #70
    jr nc,.orn
    sub #61
    ld (iy+C_INSTR),a
    jr .relative
.orn
    cp #90
    jr nc,.volume
    sub #70
    ld (iy+C_ORN),a
    jr .relative
.volume
    jr z,.relative
    cp #a0
    jr nc,.relative
    sub #90
    add a,a
    add a,a
    ld (iy+C_VOLUME),a
.relative
    pop bc
.decode
    ld a,(hl)
    inc hl
    ld de,PSM_Decode
    jp PSM_Decode_Continue

; Wild Player / PSM. Синтез и вывод разделены для снимка регистров.
; Wild Player / PSM / Pulse. Generated from the reference listing.
PSM_Init:
PSM_L4101 equ $+1
    ld hl,End
    jp PSM_L4444
PSM_Tick:
PSM_L4107 equ $+1
    ld a,#ff
    and a
    jp z,PSM_L447D
PSM_L410D equ $+1
    ld a,#00
    dec a
    call z,PSM_L4302
    ld (PSM_L410D),a
    xor a
    ld (PSM_L4490),a
    ld a,#02
    ld (PSM_L41F9),a
    ld ix,PSM_L4497
PSM_L4122:
    ld e,(ix+7)
PSM_L4126 equ $+1
    ld d,#00
PSM_L4128 equ $+1
    ld hl,#0000
    add hl,de
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)
    ld hl,(PSM_L4101)
    add hl,de
    push hl
    ld e,(ix+8)
    ld d,#00
    inc hl
    inc hl
    ld a,e
    and #60
    ld a,e
    jr z,PSM_L4145
    ld hl,PSM_L4126
    xor a
PSM_L4145:
    and #1f
    ld e,a
    add hl,de
    ld a,(ix+4)
    and #7f
    add a,(hl)
    cp #60
    jr c,PSM_L415A
    and #80
    ld a,#5f
    jr z,PSM_L415A
    xor a
PSM_L415A:
    add a,a
    ld e,a
    ld hl,PSM_L44D4
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)
    ld c,(ix+5)
    ld b,#00
PSM_L4169 equ $+1
    ld hl,#0000
    add hl,bc
    add hl,bc
    ld c,(hl)
    inc hl
    ld b,(hl)
    ld hl,(PSM_L4101)
    add hl,bc
    push hl
    push de
    ld a,(ix+6)
    ld d,#00
    inc hl
    inc hl
    ld e,a
    add a,a
    add a,e
    ld e,a
    add hl,de
    ld c,(hl)
    inc hl
    ld b,(hl)
    inc hl
    ld e,(hl)
    ld a,b
    and #07
    bit 2,b
    jr z,PSM_L4190
    or #f8
PSM_L4190:
    ld d,a
    ld l,(ix+11)
    ld h,(ix+12)
    add hl,de
    ld (ix+11),l
    ld (ix+12),h
    pop de
    add hl,de
    ld a,h
    cp #10
    jr c,PSM_L41AF
    and #80
    ld hl,#0fff
    jr z,PSM_L41AF
    ld hl,#0000
PSM_L41AF:
    push hl
    ld a,c
    and #0f
    bit 6,(ix+8)
    jr z,PSM_L41BB
    or #10
PSM_L41BB:
    add a,(ix+9)
    sub #0f
    jr c,PSM_L41C8
    bit 7,(ix+6)
    jr z,PSM_L41C9
PSM_L41C8:
    xor a
PSM_L41C9:
    ld d,a
    ld hl,PSM_L448F
    ld a,c
    and #90
    bit 7,(ix+6)
    jr z,PSM_L41D8
    or #80
PSM_L41D8:
    ld e,a
    and #80
    jr nz,PSM_L41E8
    ld a,d
    and a
    jr z,PSM_L41E8
    ld a,b
    and #f8
    rrca
    rrca
    rrca
    ld (hl),a
PSM_L41E8:
    ld a,(PSM_L41F9)
    xor #03
    ld b,a
    ld a,e
    rrca
PSM_L41F0:
    rrca
    djnz PSM_L41F0
    inc hl
    or (hl)
    ld (hl),a
    ld a,d
    inc hl
PSM_L41F9 equ $+1
    ld de,#0000
    add hl,de
    ld (hl),a
    ld hl,PSM_L4489
    add hl,de
    add hl,de
    pop de
    ld (hl),e
    inc hl
    ld (hl),d
    pop hl
    ld a,(ix+6)
    ld e,a
    and #1f
    ld c,a
    ld b,(hl)
    ld a,b
    and #1f
    inc c
    cp c
    jr nc,PSM_L4251
    inc hl
    ld d,(hl)
    ld a,d
    and #e0
    ld a,d
    jr nz,PSM_L4222
    set 7,e
    jr PSM_L4251
PSM_L4222:
    and #1f
    ld c,a
    dec (ix+13)
    jr nz,PSM_L4251
    ld a,d
    rlca
    rlca
    rlca
    and #07
    ld (ix+13),a
    ld a,b
    rlca
    rlca
    and #03
    ld d,a
    bit 5,b
    ld a,(ix+9)
    jr z,PSM_L4247
    inc d
    sub d
    jr nc,PSM_L424E
    xor a
    jr PSM_L424E
PSM_L4247:
    add a,d
    cp #10
    jr c,PSM_L424E
    ld a,#0f
PSM_L424E:
    ld (ix+9),a
PSM_L4251:
    ld a,c
    xor e
    and #1f
    xor e
    ld (ix+6),a
    pop hl
    ld a,(ix+8)
    ld e,a
    and #1f
    cp (hl)
    inc a
    jr c,PSM_L426C
    inc hl
    ld a,(hl)
    and a
    jp m,PSM_L426C
    set 5,e
PSM_L426C:
    xor e
    and #1f
    xor e
    ld (ix+8),a
    ld de,#0012
    add ix,de
    ld hl,PSM_L41F9
    dec (hl)
    jp p,PSM_L4122
    ret
Output
PSM_L427F:
    ld hl,PSM_L4496
    ld a,(hl)
    and a
    ld a,#0d
    jr nz,PSM_L428A
    dec a
    dec hl
PSM_L428A:
    ld c,#fd
    ld de,#ffbf
PSM_L428F:
    ld b,d
    out (c),a
    ld b,e
    db #ed,#ab
    dec a
    jp p,PSM_L428F
    xor a
    ld (PSM_L4496),a
    ret
PSM_L429E:
    ld a,(Scanning)
    or a
    jr z,.play
    ld a,(PSM_NextOrder)
    ld hl,TrackData+T_ORDERS
    cp (hl)
    jp nc,Done
.play
    call NextOrder
PSM_NextOrder equ $+1
    ld a,#00
    ld c,a
    add a,a
    ld e,a
    ld d,#00
PSM_OrderList equ $+1
    ld hl,#0000
    add hl,de
    ld a,(hl)
    ld b,a
    inc a
    jr z,PSM_L42B2
    ld a,c
    inc a
    jr PSM_L42C1
PSM_L42B2:
    inc hl
    ld a,(hl)
    cp #ff
    jr nz,PSM_L42BC
    xor a
    ld (PSM_L4107),a
PSM_L42BC:
    ld (PSM_NextOrder),a
    jr PSM_L429E
PSM_L42C1:
    ld (PSM_NextOrder),a
    inc hl
    ld a,(hl)
    add a,#30
    ld (PSM_L43AD),a
    ld a,b
    add a,a
    add a,a
    add a,a
    sub b
    ld e,a
PSM_L42D2 equ $+1
    ld hl,#0000
    add hl,de
    ld a,(hl)
    ld (Speed),a
    ld b,#03
    ld ix,PSM_L44BB
PSM_L42DF:
    inc hl
    ld e,(hl)
    inc hl
    ld d,(hl)
    push hl
    ld hl,(PSM_L4101)
    add hl,de
    ld (ix+2),l
    ld (ix+3),h
    pop hl
    ld (ix+16),#00
    set 7,(ix+4)
    ld (ix+0),#01
    ld de,#ffee
    add ix,de
    djnz PSM_L42DF
PSM_L4302:
    ld hl,Row
    inc (hl)
    ld a,1
    ld (Changed),a
    call OpenRow
    ld ix,PSM_L44BB
    ld a,#03
PSM_L4308:
    ex af,af'
    dec (ix+0)
    jr nz,PSM_L4356
    ld a,(ix+1)
    ld (ix+0),a
    ld l,(ix+2)
    ld h,(ix+3)
PSM_Decode:
    jp PSM_Decode_Capture
    nop
    nop
PSM_Decode_Continue:
    push de
    cp #60
    jp c,PSM_L439F
    jp z,PSM_L4362
    cp #70
    jr c,PSM_L4368
    cp #90
    jr c,PSM_L436E
    jr z,PSM_L434F
    cp #a0
    jr c,PSM_L4378
    jr z,PSM_L437E
    cp #b1
    jr c,PSM_L4393
    cp #b8
    jp c,PSM_L441E
    cp #f9
    jr c,PSM_L4383
    jr z,PSM_L438C
    cp #fc
    jr c,PSM_L438D
    pop af
    jp PSM_L429E
PSM_L434F:
    pop de
PSM_L4350:
    ld (ix+2),l
    ld (ix+3),h
PSM_L4356:
    ld de,#ffee
    add ix,de
    ex af,af'
    dec a
    jr nz,PSM_L4308
Speed equ $+1
    ld a,#00
    ret
PSM_L4362:
    set 7,(ix+6)
    jr PSM_L434F
PSM_L4368:
    sub #61
    ld (ix+5),a
    ret
PSM_L436E:
    sub #70
    ld (ix+7),a
    ld (ix+8),#00
    ret
PSM_L4378:
    sub #90
    ld (ix+10),a
    ret
PSM_L437E:
    ld (ix+8),#a0
    ret
PSM_L4383:
    sub #b7
    ld (ix+0),a
    ld (ix+1),a
    ret
PSM_L438C:
    ret
PSM_L438D:
    sub #da
    ld (ix+7),a
    ret
PSM_L4393:
    ld (ix+7),#21
    ld (ix+14),a
    set 6,(ix+8)
    ret
PSM_L439F:
    pop de
    ld de,PSM_L4350
    push de
    ld b,a
    ld a,(ix+4)
    bit 7,a
    jr z,PSM_L43AE
PSM_L43AD equ $+1
    ld a,#00
PSM_L43AE:
    sub b
    jr nc,PSM_L43B3
    add a,#60
PSM_L43B3:
    ld (ix+4),a
    ; Ноты PSM записаны как разность с предыдущей нотой.
    push af
    ld a,(Scanning)
    or a
    jr nz,.skip
    ld a,(ix+4)
    ld (iy+C_NOTE),a
    call LogNote
.skip
    pop af
    ld a,(ix+10)
    ld (ix+9),a
    xor a
    ld (ix+6),a
    ld (ix+11),a
    ld (ix+12),a
    ld (ix+13),#01
    ld a,(ix+8)
    and #e0
    bit 7,a
    jr nz,PSM_L43D5
    and #c0
PSM_L43D5:
    ld (ix+8),a
    and #40
    ret z
    ld a,(ix+7)
    cp #21
    ret c
    ld b,(ix+15)
    ld a,(ix+14)
    cp #b1
    jr nc,PSM_L4426
    sub #a1
    ld c,a
    and #03
    add a,a
    or #08
    ld (PSM_L4496),a
    ld a,c
    and #0c
    ld c,a
    add a,a
    add a,c
    add a,(ix+4)
    cp #30
    jr c,PSM_L440B
    sub #30
    cp #30
    jr c,PSM_L440B
    sub #30
PSM_L440B:
    add a,a
    ld e,a
    ld d,#00
    push hl
    ld hl,PSM_L4534
    add hl,de
    ld a,(hl)
    pop hl
    ld (PSM_L4494),a
    xor a
    ld (PSM_L4495),a
    ret
PSM_L441E:
    ld (ix+14),a
    ld b,(hl)
    inc hl
    ld (ix+15),b
PSM_L4426:
    sub #a9
    ld (PSM_L4496),a
    ld a,b
    cp #f1
    jr c,PSM_L4436
    and #0f
    ld b,a
    xor a
    jr PSM_L4438
PSM_L4436:
    ld b,#00
PSM_L4438:
    ld (PSM_L4494),a
    ld a,b
    ld (PSM_L4495),a
    set 6,(ix+8)
    ret
PSM_L4444:
    ld b,h
    ld c,l
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    ex de,hl
    add hl,bc
    ld (PSM_OrderList),hl
    ex de,hl
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    ex de,hl
    add hl,bc
    ld (PSM_L4169),hl
    ex de,hl
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    ex de,hl
    add hl,bc
    ld (PSM_L4128),hl
    ex de,hl
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    ex de,hl
    add hl,bc
    ld (PSM_L42D2),hl
    ex de,hl
    xor a
    ld (PSM_NextOrder),a
    call PSM_L429E
    ld (PSM_L410D),a
    ld a,#ff
    ld (PSM_L4107),a
PSM_L447D:
    ld hl,PSM_L4491
    xor a
    ld (hl),a
    inc hl
    ld (hl),a
    inc hl
    ld (hl),a
    ret
PSM_L4489:
PSM_L448F equ $+6
PSM_L4490 equ $+7
PSM_L4491 equ $+8
PSM_L4494 equ $+11
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
PSM_L4495:
PSM_L4496 equ $+1
PSM_L4497 equ $+2
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
PSM_L44BB equ $+2
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
    db #00,#00,#00,#00,#00,#00,#00,#00,#09,#0b,#00,#02
PSM_L44D4 equ $+3
    db #04,#05,#07,#3d,#0d,#7f,#0c,#cb,#0b,#22,#0b,#82
    db #0a,#eb,#09,#5d,#09,#d6,#08,#57,#08,#df,#07,#6e
    db #07,#03,#07,#9f,#06,#3f,#06,#e6,#05,#91,#05,#41
    db #05,#f6,#04,#ae,#04,#6b,#04,#2c,#04,#f0,#03,#b7
    db #03,#82,#03,#4f,#03,#20,#03,#f3,#02,#c8,#02,#a1
    db #02,#7b,#02,#57,#02,#36,#02,#16,#02,#f8,#01,#dc
    db #01,#c1,#01,#a8,#01,#90,#01,#79,#01,#64,#01,#50
    db #01,#3d,#01,#2c,#01,#1b,#01,#0b,#01,#fc,#00,#ee
PSM_L4534 equ $+3
    db #00,#e0,#00,#d4,#00,#c8,#00,#bd,#00,#b2,#00,#a8
    db #00,#9f,#00,#96,#00,#8d,#00,#85,#00,#7e,#00,#77
    db #00,#70,#00,#6a,#00,#64,#00,#5e,#00,#59,#00,#54
    db #00,#4f,#00,#4b,#00,#47,#00,#43,#00,#3f,#00,#3b
    db #00,#38,#00,#35,#00,#32,#00,#2f,#00,#2d,#00,#2a
    db #00,#28,#00,#25,#00,#23,#00,#21,#00,#1f,#00,#1e
    db #00,#1c,#00,#1a,#00,#19,#00,#18,#00,#16,#00,#15
    db #00,#14,#00,#13,#00,#12,#00,#11,#00,#10,#00,#0f
    db #00,#0e,#00
EngineEnd
Pending ds 3*CELL_SIZE,0
    align 512,0
End
    assert End <= #5800
    endmodule
