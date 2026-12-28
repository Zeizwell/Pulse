 ; LH5, MSB first. The input ends before the 8K circular dictionary.
Bit
    ld a,(Buffer)
    add a,a
    jr nz,.ready
    push hl
    push de
    ld hl,(Input)
    ld de,(Limit)
    or a
    sbc hl,de
    jp nc,Bad
    add hl,de
    ld a,(hl)
    inc hl
    ld (Input),hl
    pop de
    pop hl
    scf
    rla
.ready
    ld (Buffer),a
    ret
Bits
    ld hl,0
More
    call Bit
    adc hl,hl
    djnz More
    ret

; Each depth has a count and a pointer to its symbols in canonical order.
Decode
    ld hl,0
    ld b,16
    ld e,(ix)
    ld d,(ix+1)
    ld a,d
    inc a
    jr z,.found
.loop
    call Bit
    adc hl,hl
    or a
    sbc hl,de
    jr c,.hit
    ld de,4
    add ix,de
    ld e,(ix)
    ld d,(ix+1)
    djnz .loop
    jp Bad
.hit
    add hl,de
.found
    add hl,hl
    ld e,(ix+2)
    ld d,(ix+3)
    add hl,de
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    ret

; IX points at the table, HL is the number of lengths.
Build
    ld (Entries),hl
    ld de,68
    push ix
    pop iy
    add iy,de
    ld a,1
.depth
    ld (Depth),a
    ld (ix),0
    ld (ix+1),0
    push iy
    pop de
    ld (ix+2),e
    ld (ix+3),d
    ld hl,Lengths
    ld bc,(Entries)
    ld de,0
.scan
    ld a,(Depth)
    cp (hl)
    jr nz,.skip
    ld (iy),e
    ld (iy+1),d
    inc iy
    inc iy
    inc (ix)
    jr nz,.skip
    inc (ix+1)
.skip
    inc hl
    inc de
    dec bc
    ld a,b
    or c
    jr nz,.scan
    ld de,4
    add ix,de
    ld a,(Depth)
    inc a
    cp 17
    jr nz,.depth
    ret
Single
    call Bits
    ld (ix),255
    ld (ix+1),255
    ld (ix+4),l
    ld (ix+5),h
    push ix
    pop hl
    ld de,4
    add hl,de
    ld (ix+2),l
    ld (ix+3),h
    ret

AuxTable
    ld ix,Aux
    ld c,b
    call Bits
    ld b,c
    ld a,l
    or a
    jp z,Single
    cp 20
    jp nc,Bad
    ld (Entries),hl
    ld iy,Lengths
    ld c,l
.next
    ld b,3
    call Bits
    ld a,l
    cp 7
    jr nz,.put
.extend
    call Bit
    jr nc,.done
    inc l
    bit 4,l
    jr z,.extend
    ld a,l
    cp 17
    jp nc,Bad
    jr .extend
.done
    ld a,l
.put
    ld (iy),a
    inc iy
    dec c
    ld a,(Width)
    cp 5
    jr nz,.continue
    ld a,(Entries)
    sub c
    cp 3
    jr nz,.continue
    ld b,2
    call Bits
.skip
    ld a,l
    or a
    jr z,.continue
    ld a,c
    or a
    jp z,Bad
    ld (iy),0
    inc iy
    dec c
    dec l
    jr .skip
.continue
    ld a,c
    or a
    jr nz,.next
    ld hl,(Entries)
    jp Build

CodeTable
    ld ix,Codes
    ld b,9
    call Bits
    ld b,9
    ld a,h
    or l
    jp z,Single
    ld de,511
    or a
    sbc hl,de
    jp nc,Bad
    add hl,de
    ld (Entries),hl
    ld (Remain),hl
    ld iy,Lengths
.next
    ld ix,Aux
    call Decode
    ld a,l
    cp 3
    jr c,.zeros
    sub 2
    cp 17
    jp nc,Bad
    ld (iy),a
    inc iy
    ld hl,(Remain)
    dec hl
    jr .test
.zeros
    or a
    ld hl,1
    jr z,.run
    ld b,4
    ld de,3
    dec a
    jr z,.extra
    ld b,9
    ld de,20
.extra
    call Bits
    add hl,de
.run
    ex de,hl
    ld hl,(Remain)
    or a
    sbc hl,de
    jp c,Bad
.fill
    ld (iy),0
    inc iy
    dec de
    ld a,d
    or e
    jr nz,.fill
.test
    ld (Remain),hl
    ld a,h
    or l
    jr nz,.next
    ld ix,Codes
    ld hl,(Entries)
    jp Build

Unpack
    ld (Input),hl
    ld a,#80
    ld (Buffer),a
    ld hl,#a000
    ld (History),hl
    ld de,#a001
    ld bc,#1fff
    ld (hl),32
    ldir
    ld hl,#c000
    ld (Dest),hl
    SWAPPAGE 3,DataPage
    ld hl,Starts
    ld (StartPtr),hl
    ld hl,0
    ld (PlaneLeft),hl
.block
    ld b,16
    call Bits
    ld a,h
    or l
    jp z,Bad
    ld (Tokens),hl
    ld a,5
    ld (Width),a
    ld b,a
    call AuxTable
    call CodeTable
    ld a,4
    ld (Width),a
    ld b,a
    call AuxTable
.token
    ld ix,Codes
    call Decode
    ld a,h
    or a
    jr nz,.match
    ld a,l
    call Emit
    jr .next
.match
    dec a
    jp nz,Bad
    ld a,l
    cp 254
    jp nc,Bad
    add a,3
    push af
    ld ix,Aux
    call Decode
    ld a,l
    cp 14
    jp nc,Bad
    cp 2
    jr c,.distance
    dec a
    ld b,a
    ld hl,1
    call More
.distance
    inc hl
    ex de,hl
    ld hl,(History)
    or a
    sbc hl,de
    set 5,h
    pop af
    ld b,a
.copy
    ld a,(hl)
    inc hl
    res 6,h
    set 5,h
    call Emit
    djnz .copy
.next
    ld hl,(Tokens)
    dec hl
    ld (Tokens),hl
    ld a,h
    or l
    jp nz,.token
    jp .block

Emit
    push hl
    ld hl,(History)
    ld (hl),a
    inc hl
    res 6,h
    set 5,h
    ld (History),hl
    ld hl,(HeaderPtr)
    bit 7,h
    jp nz,YMByte
    ; Keep register planes as (additional frames, value) pairs.
    ; A run never crosses a plane or page boundary.
    push de
    ld e,a
    ld hl,(PlaneLeft)
    ld a,h
    or l
    jr nz,.inside
    ld hl,(StartPtr)
    push hl
    pop ix
    ld hl,(Dest)
    ld (ix),l
    ld (ix+1),h
    ld a,(SV_PAGES+3)
    ld (ix+2),a
    ld hl,(StartPtr)
    inc hl
    inc hl
    inc hl
    inc hl
    ld (StartPtr),hl
    ld hl,(Frames)
    dec hl
    ld (PlaneLeft),hl
    ld hl,(Dest)
    jr .new
.inside
    dec hl
    ld (PlaneLeft),hl
    ld hl,(Dest)
    ld a,h
    cp #c0
    jr nz,.compare
    ld a,l
    or a
    jr z,.new
.compare
    dec hl
    ld a,e
    cp (hl)
    jr nz,.different
    dec hl
    ld a,(hl)
    cp 255
    jr z,.full
    inc (hl)
    jr .same
.full
    inc hl
.different
    inc hl
.new
    ld (hl),0
    inc hl
    ld (hl),e
    inc hl
    ld (Dest),hl
    ld a,h
    or l
    jr nz,.same
    ld a,(SV_PAGES+3)
    inc a
    cp PAGE_WAVE_A
    jp nc,Describe.tooLarge
    push bc
    SWAPPAGE 3,a
    pop bc
    ld hl,#c000
    ld (Dest),hl
.same
    pop de
    ld hl,(Left)
    dec hl
    ld (Left),hl
    ld a,h
    or l
    jr nz,.more
    ld hl,Left+2
    ld a,(hl)
    or a
    jr z,.finished
    dec (hl)
.more
    pop hl
    ret
.finished
    ld hl,(TailStart)
    ld a,h
    or a
    jp z,Ready
    ld (HeaderPtr),hl
    pop hl
    ret

Input dw 0
Buffer db 0
Width db 0
Entries dw 0
Depth db 0
Remain dw 0
Tokens dw 0
History dw 0
Dest dw 0
Lengths ds 510,0
Aux ds 68+38,0
 ; Reloaded on every AYPrepare. PSG never uses the LH5 symbol table.
Codes
    include "src/player/psg.inc"
    assert $-Codes <= 68+1020
    ds Codes+68+1020-$,0
