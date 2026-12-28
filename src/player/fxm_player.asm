    module FXM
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
    ld de,14
    or a
    sbc hl,de
    jp c,Invalid
    ld hl,(End)
    ld de,#5846
    sbc hl,de
    jp nz,Invalid
    ld hl,(End+2)
    ld de,#4d53
    sbc hl,de
    jp nz,Invalid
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
    call FXM_Init
    ld hl,(FXM_ChannelA)
    call Scan
    ld hl,(FXM_ChannelB)
    call Scan
    ld hl,(FXM_ChannelC)
    call Scan
    ld a,1
    ld (TrackData+T_SPEED),a
    ; FXSM has independent streams. Group ticks into virtual patterns.
    ld hl,(TrackData+T_TICKS)
    ld a,(TrackData+T_TICKS+2)
    or a
    jr nz,.large
    ld a,h
    cp #ff
    jr c,.normal
    or a
    jr .halve
.normal
    xor a
    ld (LongTrack),a
    jr .short
.large
    scf
.halve
    ld a,1
    ld (LongTrack),a
    rr h
    rr l
    jr nc,.short
    inc hl
.short
    dec hl
    inc h
    jp z,Reject
    ld a,h
    ld (TrackData+T_PATTERNS),a
    ld (TrackData+T_ORDERS),a
    ld b,a
    ld hl,TrackData+T_LIST
    xor a
.list
    ld (hl),a
    inc a
    inc hl
    djnz .list
    jp Done

Elapsed ds 3
LongTrack db 0
HalfOrder db 0
Speed db 1
; Mirror the channel stack with tagged call and repeat frames.
Scan
    ld ix,Frames
    ld de,0
    ld (Elapsed),de
    xor a
    ld (Elapsed+2),a
    ld c,0
.note
    ld b,0
.next
    djnz .read
    jp Reject
.read
    call Byte
    cp #80
    jr nc,.command
    call Byte
    ld e,a
    ld d,0
    or a
    jr nz,.add
    inc d
.add
    push hl
    ld hl,(Elapsed)
    add hl,de
    ld (Elapsed),hl
    jr nc,.short
    ld hl,Elapsed+2
    inc (hl)
    ld a,(hl)
    cp 2
    jp nc,Reject
.short
    pop hl
    jr .note
.command
    cp #80
    jr z,.jump
    cp #81
    jr z,.call
    cp #82
    jr z,.loop
    cp #83
    jp z,.end
    cp #89
    jp z,.return
    cp #8f
    jp nc,Reject
    cp #8a
    jr z,.next
    cp #8b
    jr z,.next
    cp #86
    jr z,.two
    cp #87
    jr z,.two
    cp #8c
    jr nz,.one
.two
    call Byte
.one
    call Byte
    jr .next
.jump
    call Target
    ex de,hl
    ld a,c
    or a
    jp nz,.next
    sbc hl,de
    add hl,de
    ; A forward jump can skip an intro or share another stream.
    jp nc,.next
    ld a,(Elapsed+2)
    ld hl,TrackData+T_TICKS+2
    cp (hl)
    ret c
    ld hl,(Elapsed)
    jr nz,.save
    ld de,(TrackData+T_TICKS)
    sbc hl,de
    ret c
    add hl,de
.save
    ld (TrackData+T_TICKS),hl
    ld a,(Elapsed+2)
    ld (TrackData+T_TICKS+2),a
    ret
.call
    call Target
    xor a
    jr .push
.loop
    call Byte
    ld (ix+3),a
    ld d,h
    ld e,l
    ld a,1
.push
    ld (ix),l
    ld (ix+1),h
    ld (ix+2),a
    ex de,hl
    ld de,4
    add ix,de
    inc c
    ld a,c
    cp 10
    jp nc,Reject
    jp .next
.end
    ld a,1
    call .check
    dec (ix-1)
    jr z,.pop
    call .restore
    jp .next
.return
    xor a
    call .check
    call .restore
.pop
    dec c
    ld de,-4
    add ix,de
    jp .next
.restore
    ld l,(ix-4)
    ld h,(ix-3)
    ret
.check
    cp (ix-2)
    jp nz,Reject
    ld a,c
    or a
    ret nz
    jp Reject
Target
    call Byte
    ld e,a
    call Byte
    ld d,a
    push hl
    ld hl,(FXM_L437C)
    add hl,de
    ex de,hl
    pop hl
    ret
Byte
    push de
    ld de,End+6
    or a
    sbc hl,de
    jp c,Reject
    add hl,de
    ld de,(Limit)
    or a
    sbc hl,de
    jp nc,Reject
    add hl,de
    pop de
    ld a,(hl)
    inc hl
    ret
Frames ds 40,0
Done
    ld sp,(SavedSP)
    xor a
    ld (Scanning),a
Metadata
    ld a,1
    ld (AyChips),a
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
    SETPAGE2 PAGE_FXM
    ld hl,FXM_Init+#4000
    ld de,FXM_Init
    ld bc,EngineEnd-FXM_Init
    ldir
    RESTPAGE2
    call Reset
    jp Success
Left ds 3
Reset
    xor a
    ld (CurrentOrder),a
    ld (Pattern),a
    ld (Row),a
    ld (HalfOrder),a
    jp FXM_Init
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
    ret
.send
    call OpenRow
    ld a,1
    ld (Changed),a
    call FXM_Tick
    ld hl,FXM_L418E
    ld de,AyRegs
    ld bc,14
    ldir
    ld a,(AyRegs+13)
    cp #ff
    jr z,.write
    ld (AyShapes),a
.write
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
    ld hl,Row
    inc (hl)
    jr nz,.same
    ld a,(LongTrack)
    ld hl,HalfOrder
    inc (hl)
    and (hl)
    jr nz,.same
    ld hl,CurrentOrder
    inc (hl)
    ld a,(hl)
    ld (Pattern),a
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
MusicSP dw 0
FXM_Dispatch:
    and #7f
    cp 15
    jp nc,FXM_L4474
    ld (FXM_L41A0),hl
    jp FXM_CommandIndex
FXM_Decode_Capture:
    ld (MusicSP),sp
    ld sp,(FXM_L419E)
    push de
    push iy
    ld iy,Pending
    ld de,CELL_SIZE
    ld a,ixl
    cp low FXM_ChannelA
    jr z,.log
    add iy,de
    cp low FXM_ChannelB
    jr z,.log
    add iy,de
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
    cp #80
    jr nc,.exit
    or a
    jr nz,.pitch
    ld a,#fe
    jr .publish
.pitch
    add a,(ix+15)
    dec a
.publish
    ld (iy+C_NOTE),a
    call LogNote
.exit
    pop bc
    pop iy
    pop de
    ld sp,(MusicSP)
    ld a,(hl)
    inc hl
    call FXM_SaveCursor
    jp FXM_Decode_Continue
; Wild Player / FXM / Pulse. Generated from the reference listing.
FXM_Init:
    jp FXM_L4109
    db #c3,#81,#c0
FXM_Tick:
    jp FXM_L42EC
FXM_L4109:
    ld de,(End+4)
    ld hl,End+6
    or a
    sbc hl,de
    ld (FXM_L437C),hl
    ld (FXM_L43D0),hl
    ld (FXM_L452B),hl
    ld (FXM_L4540),hl
    ld (FXM_L4588),hl
    ds 3,0
    ld (FXM_L45B2),hl
    ex de,hl

    ld hl,(End+6)
    add hl,de
    ld (FXM_ChannelA),hl
    ld hl,(End+8)
    add hl,de
    ld (FXM_ChannelB),hl
    ld hl,(End+10)
    add hl,de
    ld (FXM_ChannelC),hl
    ld a,#01
    ld (FXM_L420A),a
    ld (FXM_L421E),a
    ld (FXM_L4232),a
    ld a,#08
    ld (FXM_L420B),a
    ld (FXM_L421F),a
    ld (FXM_L4233),a
    ld hl,Stacks+48
    ld de,48
    ld (FXM_L41A2),hl
    add hl,de
    ld (FXM_L41A4),hl
    add hl,de
    ld (FXM_L41A6),hl
    ld hl,#0000
    ld (FXM_L4216),hl
    ld (FXM_L422A),hl
    ld (FXM_L423E),hl
    ld (FXM_L4218),hl
    ld (FXM_L422C),hl
    ld (FXM_L4240),hl
    xor a
    ld (FXM_L419C),a
    nop
    ret
    db #f3,#3e,#ff,#16,#07,#cd,#43,#c2,#cd,#2d,#c2,#fb
FXM_L418E equ $+1
    db #c9,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
FXM_L419B equ $+2
FXM_L419C equ $+3
FXM_L419D equ $+4
FXM_L419E equ $+5
FXM_L41A0 equ $+7
FXM_L41A2 equ $+9
FXM_L41A4 equ $+11
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
FXM_L41A6 equ $+1
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
FXM_L41C8 equ $+11
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
FXM_ChannelA equ $+3
FXM_L420A equ $+5
FXM_L420B equ $+6
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
FXM_L4216 equ $+5
FXM_L4218 equ $+7
FXM_ChannelB equ $+11
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
FXM_L421E equ $+1
FXM_L421F equ $+2
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
FXM_L422A equ $+1
FXM_L422C equ $+3
FXM_ChannelC equ $+7
FXM_L4232 equ $+9
FXM_L4233 equ $+10
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
FXM_L423E equ $+9
FXM_L4240 equ $+11
    db #00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00,#00
FXM_L4244 equ $+3
    db #00,#00,#00,#bf,#0f,#dc,#0e,#07,#0e,#3d,#0d,#7f
    db #0c,#cc,#0b,#22,#0b,#82,#0a,#eb,#09,#5d,#09,#d6
    db #08,#57,#08,#df,#07,#6e,#07,#03,#07,#9f,#06,#40
    db #06,#e6,#05,#91,#05,#41,#05,#f6,#04,#ae,#04,#6b
    db #04,#2c,#04,#f0,#03,#b7,#03,#82,#03,#4f,#03,#20
    db #03,#f3,#02,#c8,#02,#a1,#02,#7b,#02,#57,#02,#36
    db #02,#16,#02,#f8,#01,#dc,#01,#c1,#01,#a8,#01,#90
    db #01,#79,#01,#64,#01,#50,#01,#3d,#01,#2c,#01,#1b
    db #01,#0b,#01,#fc,#00,#ee,#00,#e0,#00,#d4,#00,#c8
    db #00,#bd,#00,#b2,#00,#a8,#00,#9f,#00,#96,#00,#8d
    db #00,#85,#00,#7e,#00,#77,#00,#70,#00,#6a,#00,#64
    db #00,#5e,#00,#59,#00,#54,#00,#4f,#00,#4b,#00,#47
    db #00,#43,#00,#3f,#00,#3b,#00,#38,#00,#35,#00,#32
    db #00,#2f,#00,#2d,#00,#2a,#00,#28,#00,#25,#00,#23
    db #00,#21,#00
    ; Out-of-range pitches read the following 88 bytes of the C000 reference.
    db #DD,#21,#08,#C1,#2A,#A2,#C0,#3E,#01,#CD,#58
    db #C2,#22,#A2,#C0,#DD,#21,#1C,#C1,#2A,#A4,#C0
    db #3E,#02,#CD,#58,#C2,#22,#A4,#C0,#DD,#21,#30
    db #C1,#2A,#A6,#C0,#3E,#03,#CD,#58,#C2,#22,#A6
    db #C0,#3A,#33,#C1,#07,#47,#3A,#1F,#C1,#B0,#07
    db #47,#3A,#0B,#C1,#B0,#16,#07,#CD,#43,#C2,#16
    db #0D,#21,#9B,#C0,#01,#FD,#FF,#7A,#ED,#79,#06
    db #BF,#7E,#ED,#79,#2B,#15,#F2,#32,#C2,#C9,#01
FXM_L42EC:
    ld ix,FXM_ChannelA
    ld hl,(FXM_L41A2)
    ld a,#01
    call FXM_L4358
    ld (FXM_L41A2),hl
    ld ix,FXM_ChannelB
    ld hl,(FXM_L41A4)
    ld a,#02
    call FXM_L4358
    ld (FXM_L41A4),hl
    ld ix,FXM_ChannelC
    ld hl,(FXM_L41A6)
    ld a,#03
    call FXM_L4358
    ld (FXM_L41A6),hl
    ld a,(FXM_L4233)
    rlca
    ld b,a
    ld a,(FXM_L421F)
    or b
    rlca
    ld b,a
    ld a,(FXM_L420B)
    or b
    ld d,#07
    call FXM_L4343
    ld d,#0d
    ld hl,FXM_L419B
FXM_L4332:
    ld bc,#fffd
    ld a,d
    out (c),a
    ld b,#bf
    ld a,(hl)
    out (c),a
    dec hl
    dec d
    jp p,FXM_L4332
    ret
FXM_L4343:
    ld bc,FXM_L418E
    ld h,#00
    ld l,d
    add hl,bc
    ld (hl),a
    ret
FXM_L434C:
    ld (FXM_L41A0),sp
    ld hl,(FXM_L41A0)
    ld sp,(FXM_L419E)
    ret
FXM_L4358:
    ld (FXM_L419E),sp
    ld sp,hl
    ld (FXM_L419D),a
    dec (ix+2)
    jp z,FXM_L4474
FXM_L4366:
    dec (ix+6)
    jr nz,FXM_L43A8
FXM_L436B:
    ld l,(ix+4)
    ld h,(ix+5)
    ld a,(hl)
    cp #80
    jr nz,FXM_L4389
    inc hl
    ld e,(hl)
    inc hl
    ld d,(hl)
    push hl
FXM_L437C equ $+1
    ld hl,#0000
    add hl,de
    ex de,hl
    pop hl
    ld (ix+4),e
    ld (ix+5),d
    jr FXM_L436B
FXM_L4389:
    cp #1e
    jr c,FXM_L4399
    sub #32
    ld (ix+9),a
    ld (ix+6),#01
    inc hl
    jr FXM_L43A2
FXM_L4399:
    ld (ix+9),a
    inc hl
    ld a,(hl)
    ld (ix+6),a
    inc hl
FXM_L43A2:
    ld (ix+4),l
    ld (ix+5),h
FXM_L43A8:
    ld a,(ix+7)
    or (ix+8)
    jp z,FXM_L4437
    bit 2,(ix+14)
    jp nz,FXM_L4437
    ld l,(ix+12)
    ld h,(ix+13)
    ld a,h
    or l
    jp z,FXM_L4437
FXM_L43BE:
    ld a,(hl)
    inc hl
    ld (ix+12),l
    ld (ix+13),h
    cp #80
    jr nz,FXM_L43D6
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    push de
FXM_L43D0 equ $+1
    ld de,#0000
    add hl,de
    pop de
    jr FXM_L43BE
FXM_L43D6:
    cp #82
    jp nz,FXM_L43E2
    set 3,(ix+14)
    jp FXM_L43BE
FXM_L43E2:
    cp #83
    jp nz,FXM_L43EE
    res 3,(ix+14)
    jp FXM_L43BE
FXM_L43EE:
    cp #84
    jp nz,FXM_L43FE
    ld a,#09
    xor (ix+3)
    ld (ix+3),a
    jp FXM_L43BE
FXM_L43FE:
    bit 3,(ix+14)
    jp z,FXM_L4420
    add a,(ix+18)
    ld (ix+18),a
    dec a
    add a,a
    ld e,a
    ld d,#00
    ld hl,FXM_L4244
    add hl,de
    ld a,(hl)
    ld (ix+7),a
    inc hl
    ld a,(hl)
    ld (ix+8),a
    jp FXM_L4437
FXM_L4420:
    ld e,a
    ld d,#00
    ld l,(ix+7)
    ld h,(ix+8)
    and #80
    jp z,FXM_L4430
    ld d,#ff
FXM_L4430:
    add hl,de
    ld (ix+7),l
    ld (ix+8),h
FXM_L4437:
    ld a,(FXM_L419C)
    ld d,#06
    call FXM_L4343
    res 2,(ix+14)
    ld a,(FXM_L419D)
    add a,#07
    ld d,a
    ld a,(ix+7)
    or (ix+8)
    jr z,FXM_L4454
    ld a,(ix+9)
FXM_L4454:
    call FXM_L4343
    ld a,(FXM_L419D)
    dec a
    add a,a
    ld d,a
    ld a,(ix+7)
    call FXM_L4343
    inc d
    ld a,(ix+8)
    call FXM_L4343
    jp FXM_L434C
FXM_SaveCursor:
    ld (ix+0),l
    ld (ix+1),h
    ret
FXM_L4474:
    ld l,(ix+0)
    ld h,(ix+1)
FXM_Decode:
    jp FXM_Decode_Capture
    nop
    nop
FXM_Decode_Continue:
    bit 7,a
    jp nz,FXM_Command
    ld (FXM_L41A0),hl
    or a
    jr z,FXM_L44A5
    add a,(ix+15)
    ld (ix+18),a
    res 3,(ix+14)
    dec a
    add a,a
    ld e,a
    ld d,#00
    ld hl,FXM_L4244
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)
    ld hl,(FXM_L41A0)
    jr FXM_L44A8
FXM_L44A5:
    ld de,#0000
FXM_L44A8:
    ld a,(hl)
    inc hl
    call FXM_SaveCursor
    ld (ix+2),a
    ld (ix+7),e
    ld (ix+8),d
    ld a,(ix+16)
    ld (ix+12),a
    ld a,(ix+17)
    ld (ix+13),a
    set 2,(ix+14)
    bit 1,(ix+14)
    jp nz,FXM_L4366
    bit 0,(ix+14)
    jp z,FXM_L44D8
    set 1,(ix+14)
FXM_L44D8:
    ld c,(ix+10)
    ld b,(ix+11)
    ld a,(bc)
    ld (ix+9),a
    inc bc
    ld a,(bc)
    inc bc
    ld (ix+6),a
    ld (ix+4),c
    ld (ix+5),b
    jp FXM_L4437
FXM_Command:
    jp FXM_Dispatch
    nop
    nop
FXM_CommandIndex:
    add a,a
    ld e,a
    ld d,#00
    ld hl,FXM_Handlers
    add hl,de
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    push hl
    ld hl,(FXM_L41A0)
    ret
FXM_Handlers:
    dw FXM_L4525
    dw FXM_L4539
    dw FXM_L454F
    dw FXM_L4559
    dw FXM_L456B
    dw FXM_L4576
    dw FXM_L45AB
    dw FXM_L4581
    dw FXM_L4599
    dw FXM_L45A4
    dw FXM_L45C3
    dw FXM_L45D1
    dw FXM_Callback
    dw FXM_L45F3
    dw FXM_L4603
FXM_L4525:
    push de
    ld e,(hl)
    inc hl
    ld d,(hl)
    push hl
FXM_L452B equ $+1
    ld hl,#0000
    add hl,de
    ld (ix+0),l
    ld (ix+1),h
    pop hl
    pop de
    jp FXM_L4474
FXM_L4539:
    push de
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    push hl
FXM_L4540 equ $+1
    ld hl,#0000
    add hl,de
    ld (ix+0),l
    ld (ix+1),h
    pop hl
    pop de
    push hl
    jp FXM_L4474
FXM_L454F:
    ld b,(hl)
    push bc
    inc hl
    push hl
    call FXM_SaveCursor
    jp FXM_L4474
FXM_L4559:
    pop de
    pop bc
    djnz FXM_L4560
    jp FXM_L4474
FXM_L4560:
    push bc
    push de
    ld (ix+0),e
    ld (ix+1),d
    jp FXM_L4474
FXM_L456B:
    ld a,(hl)
    inc hl
    ld (FXM_L419C),a
    call FXM_SaveCursor
    jp FXM_L4474
FXM_L4576:
    ld a,(hl)
    inc hl
    call FXM_SaveCursor
    ld (ix+3),a
    jp FXM_L4474
FXM_L4581:
    push de
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    push hl
FXM_L4588 equ $+1
    ld hl,#0000
    add hl,de
    ld (ix+10),l
    ld (ix+11),h
    pop hl
    pop de
    call FXM_SaveCursor
    jp FXM_L4474
FXM_L4599:
    ld a,(hl)
    inc hl
    call FXM_SaveCursor
    ld (ix+15),a
    jp FXM_L4474
FXM_L45A4:
    pop hl
    call FXM_SaveCursor
    jp FXM_L4474
FXM_L45AB:
    push de
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    push hl
FXM_L45B2 equ $+1
    ld hl,#0000
    add hl,de
    ld (ix+16),l
    ld (ix+17),h
    pop hl
    pop de
    call FXM_SaveCursor
    jp FXM_L4474
FXM_L45C3:
    set 0,(ix+14)
    res 1,(ix+14)
    call FXM_SaveCursor
    jp FXM_L4474
FXM_L45D1:
    res 0,(ix+14)
    res 1,(ix+14)
    call FXM_SaveCursor
    jp FXM_L4474
FXM_Callback:
    ; #8C signals an external event. Consume the pointer without executing the song.
    inc hl
    inc hl
    call FXM_SaveCursor
    jp FXM_L4474
    ds 12,0
FXM_L45F3:
    ld a,(FXM_L419C)
    add a,(hl)
    and #1f
    ld (FXM_L419C),a
    inc hl
    call FXM_SaveCursor
    jp FXM_L4474
FXM_L4603:
    ld a,(hl)
    add a,(ix+15)
    ld (ix+15),a
    inc hl
    call FXM_SaveCursor
    jp FXM_L4474
Stacks ds 144,0
EngineEnd
Pending ds 3*CELL_SIZE,0
    align 512,0
End
    assert End <= #5800
    endmodule