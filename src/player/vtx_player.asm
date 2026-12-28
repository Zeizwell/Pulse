    module VTX
    AY_ENTRY AY_CHECK,Check
    AY_ENTRY AY_PLAY,Play
    AY_ENTRY AY_TICK,Tick
    AY_ENTRY AY_STOP,AYSilence
    AY_ENTRY AY_QUERY,ReadAY
    AY_ENTRY AY_RESUME,Success
    AY_ENTRY AY_INIT,Init
    AY_ENTRY AY_GET_ROW,CopyRow
    AY_ENTRY AY_PREPARE,Success

DataPage equ PAGE_AY+2
Check
    ld a,(NewFormat)
    cp FMT_PSG
    jp z,PSGCheck
    ; The source must end before the LH5 dictionary.
    ld hl,#a000-End
    ld de,(Length32)
    or a
    sbc hl,de
    jp c,TooLarge
    ex de,hl
    ld de,18
    or a
    sbc hl,de
    jr c,Invalid
    ld a,(NewFormat)
    cp FMT_YM
    jp z,YMCheck
    ld hl,(End)
    ld de,#7961
    or a
    sbc hl,de
    jr z,.rate
    ld hl,(End)
    ld de,#6d79
    or a
    sbc hl,de
    jr z,.rate
    ld hl,(End)
    ld de,#5941
    or a
    sbc hl,de
    jr z,.rate
    ld hl,(End)
    ld de,#4d59
    or a
    sbc hl,de
    jr nz,Invalid
.rate
    ld a,(End+9)
    ld (Rate),a
    dec a
    cp 50
    jr nc,Invalid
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
    ld (Limit),hl
    ld hl,0
    ld (HeaderPtr),hl
    ld a,(NewFormat)
    cp FMT_YM
    jp z,YMInit
    cp FMT_PSG
    jp z,PSGInit
    ld hl,(End+3)
    ld (LoopFrame),hl
    ld hl,End+10
    ld d,2
    ld a,(End)
    bit 5,a
    jr z,.old
    inc hl
    inc hl
    ld d,5
.old
    push de
    call Describe
    ld (Title),hl
    jp Strings

Describe
    push hl
    ld de,Left
    ld bc,3
    ldir
    ld a,(hl)
    or a
    jp nz,Bad
    ld a,(Left+2)
    cp 14
    jr nc,.tooLarge
    ; Divide unpacked byte count by 14 register streams.
    xor a
    ld de,0
    ld b,24
.div
    ld hl,Left
    sla (hl)
    inc hl
    rl (hl)
    inc hl
    rl (hl)
    rla
    cp 14
    jr c,.skip
    sub 14
.skip
    ccf
    rl e
    rl d
    djnz .div
    or a
    jp nz,Bad
    ld a,d
    or e
    jp z,Bad
    ; ceil(frames/256) must fit in one byte.
    ld hl,65280
    or a
    sbc hl,de
    jr nc,Fits
.tooLarge
    ld sp,(SavedSP)
TooLarge
    ld a,ERR_SIZE
    or a
    ret
Fits
    call SetFrames
    pop hl
    ld de,Left
    ld bc,3
    ldir
    inc hl
    ld bc,(Left)
    ld a,b
    or c
    ret nz
    ld a,(Left+2)
    dec a
    ld (Left+2),a
    ret
SetFrames
    ld (Frames),de
    ld (TrackData+T_TICKS),de
    ld hl,(LoopFrame)
    or a
    sbc hl,de
    jr nc,.noLoop
    add hl,de
    ld (TrackData+T_LOOP_TICKS),hl
    ld a,h
    ld (TrackData+T_LOOP),a
.noLoop
    dec de
    inc d
    ld a,d
    ld (TrackData+T_ORDERS),a
    ld (TrackData+T_PATTERNS),a
    ld b,a
    ld hl,TrackData+T_LIST
    xor a
.list
    ld (hl),a
    inc hl
    inc a
    djnz .list
    ld a,(Rate)
    ld (TrackData+T_HZ),a
    ld a,3
    ld (TrackData+T_CHANNELS),a
    ld a,1
    ld (TrackData+T_SPEED),a
    ret
Strings
    ld de,(Limit)
    ex de,hl
    or a
    sbc hl,de
    ld b,h
    ld c,l
    ex de,hl
    pop de
    xor a
    cpir
    jp nz,Bad
    ld (Author),hl
.next
    ld a,b
    or c
    jp z,Bad
    dec d
    jp z,Unpack
    xor a
    cpir
    jr z,.next
Bad
    ld sp,(SavedSP)
    jp Invalid
Ready
    ld sp,(SavedSP)
Metadata
    ld hl,(Title)
    ld de,AyTitle
    ld b,63
    call AYText
    ld hl,(Author)
    ld de,AyAuthor
    ld b,32
    call AYText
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
    ld hl,0
    ld (EndCount),hl
    ld (Position),hl
    ld a,(Format)
    cp FMT_PSG
    jp z,PSGReset
    ld hl,Starts
    ld de,Cursors
    ld bc,14*4
    ldir
    ld a,(Rate)
    ld b,a
    ld a,50
    sub b
    ld (Phase),a
    jp Success

Tick
    ld hl,(Position)
    ld de,(Frames)
    or a
    sbc hl,de
    jp z,AYFinish
    add hl,de
    ld a,(Phase)
    ld b,a
    ld a,(Rate)
    add a,b
    ld (Phase),a
    sub 50
    jp c,Success
    ld (Phase),a
    ld a,h
    ld (AyOrder),a
    ld (AyPattern),a
    ld a,l
    ld (AyRow),a
    ld bc,#fffd
    ld a,#ff
    out (c),a
    ld a,(Format)
    cp FMT_PSG
    jp z,PSGTick
    xor a
    ld (Register),a
    ld ix,AyRegs
    ld iy,Cursors
.next
    ld a,(iy+3)
    or a
    jr nz,.repeat
    ld a,(iy+2)
    SWAPPAGE 3,a
    ld l,(iy)
    ld h,(iy+1)
    ld a,(hl)
    ld (iy+3),a
    inc hl
    ld a,(hl)
    ld (ix),a
    inc hl
    bit 7,h
    jr nz,.save
    ld h,#c0
    inc (iy+2)
.save
    ld (iy),l
    ld (iy+1),h
    jr .output
.repeat
    dec (iy+3)
.output
    ld a,(Register)
    cp 13
    jr nz,.write
    ld a,(ix)
    cp #ff
    jr z,TickRows
    ld (AyShapes),a
    ld a,13
.write
    ld bc,#fffd
    out (c),a
    ld b,#bf
    ld d,(ix)
    out (c),d
    inc ix
    ld de,4
    add iy,de
    inc a
    ld (Register),a
    cp 14
    jr nz,.next
TickRows
    ld hl,(Position)
    dup 3,n
    ld a,(AyRegs+8+n)
    ld (AyNotes+n*2+1),a
    ld a,h
    ld (RowData+R_CELLS+n*CELL_SIZE+C_ORDER),a
    ld (RowData+R_CELLS+n*CELL_SIZE+C_PATTERN),a
    ld a,l
    ld (RowData+R_CELLS+n*CELL_SIZE+C_ROW),a
    ld a,1
    ld (RowData+R_CELLS+n*CELL_SIZE+C_SPEED),a
    edup
    inc hl
    ld (Position),hl
    ld (AyTicks),hl
    ld (RowSerial),hl
    ld (RowData+R_SERIAL),hl
    ld a,7
    ld (RowData+R_UPDATED),a
    call AYLevels
    CoreCopyWords RowData,RowFront,RowSize
    jp Success

SavedSP dw 0
Limit dw 0
Left ds 3,0
Frames dw 0
Position dw 0
Title dw 0
Author dw 0
Phase db 0
Register db 0
; For each register: address, page, additional frames in the current run.
Starts ds 14*4,0
Cursors ds 14*4,0
PlaneLeft dw 0
StartPtr dw 0
Rate db 0
LoopFrame dw 0
    include "src/player/ym.inc"
    include "src/player/lh5.inc"
    align 512,0
End
    assert End <= #6000
    endmodule
