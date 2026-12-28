 ; Level 0 LHA archive. Read the YM header directly from the LH5 stream.
YMHeader equ #9e00
HeaderPtr dw 0
TailStart dw 0
TailMagic db "End!"
Fields db 0
DataBytes dd 0
Method db "-lh5-"
Magic db "LeOnArD!"

YMCheck
    ld hl,YMHeader-End
    ld de,(Length32)
    or a
    sbc hl,de
    jp c,TooLarge
    ex de,hl
    ld de,24
    sbc hl,de
    jp c,Invalid
    ld a,(End+20)
    or a
    jp nz,Invalid
    ld hl,End+2
    ld de,Method
    ld b,5
    call CompareBytes
    jp nz,Invalid
    ld a,1
    jp Pulse_RequireAY

CompareBytes
    ld a,(de)
    cp (hl)
    ret nz
    inc hl
    inc de
    djnz CompareBytes
    ret

YMInit
    ld a,(End)
    cp 22
    jp c,Bad
    ld hl,End+2
    ld e,a
    ld d,0
    add hl,de
    push hl
    ld de,(End+9)
    ld a,d
    or e
    jp nz,Bad
    ld de,(End+7)
    ld a,d
    or e
    jp z,Bad
    add hl,de
    jp c,Bad
    ld de,(Limit)
    push hl
    or a
    sbc hl,de
    jp c,.ok
    jp nz,Bad
.ok
    pop hl
    ld (Limit),hl
    ld hl,YMHeader
    ld (HeaderPtr),hl
    ld hl,0
    ld (LoopFrame),hl
    ld a,50
    ld (Rate),a
    ld a,3
    ld (Fields),a
    pop hl
    jp Unpack

; Entered from Emit with the source pointer saved on the stack.
YMByte
    bit 5,h
    jr z,.header
    ; Extra data after the song is legal only following an exact End!.
    push de
    push hl
    ld de,4
    add hl,de
    jr nc,.skip
    ld de,TailMagic
    add hl,de
    cp (hl)
    jp nz,Bad
.skip
    pop hl
    pop de
    inc hl
    ld (HeaderPtr),hl
    ld a,h
    or l
    jp z,Ready
    pop hl
    ret
.header
    ld (hl),a
    inc hl
    ld (HeaderPtr),hl
    ld a,h
    cp #a0
    jp nc,Bad
    cp high YMHeader
    jr nz,.text
    ld a,l
    cp 4
    jr c,.return
    jr z,.signature
    cp 35
    jr c,.return
.text
    dec hl
    ld a,(hl)
    inc hl
    or a
    jr nz,.return
    ld a,(Fields)
    dec a
    ld (Fields),a
    jp z,YM5
    cp 2
    jr nz,.return
    ld (Author),hl
.return
    pop hl
    ret
.signature
    ld hl,(YMHeader)
    ld de,#4d59
    or a
    sbc hl,de
    jp nz,Bad
    ld hl,(YMHeader+2)
    ld a,h
    cp '!'
    jr nz,.loopVariant
    ld a,l
    cp '5'
    jr z,.return
    cp '6'
    jr z,.return
    cp '3'
    jp nz,Bad
    ld de,4
    jr .plain
.loopVariant
    cp 'b'
    jp nz,Bad
    ld a,l
    cp '3'
    jp nz,Bad
    ld de,8 ; skip trailing YM3b loop index
.plain
    push bc
    ld hl,DataBytes+3
    ld (hl),0
    ld (Title),hl
    ld (Author),hl
    ld hl,(End+11)
    or a
    sbc hl,de
    ld (DataBytes),hl
    ld hl,(End+13)
    ld de,0
    sbc hl,de
    ld (DataBytes+2),hl
    jp YMDescribe

YM5
    push bc
    ld de,YMHeader
    or a
    sbc hl,de
    push hl
    ld hl,YMHeader+4
    ld de,Magic
    ld b,8
    call CompareBytes
    jp nz,Bad
    ; 16 interleaved register planes, no digidrums or extra header.
    ld hl,(YMHeader+12)
    ld de,(YMHeader+16)
    ld a,h
    or l
    or d
    or e
    ld hl,(YMHeader+20)
    or h
    or l
    ld hl,(YMHeader+28)
    or h
    or l
    ld hl,(YMHeader+32)
    or h
    or l
    ld hl,(YMHeader+18)
    or l
    jp nz,Bad
    dec h
    jp nz,Bad
    ld a,(YMHeader+26)
    or a
    jp nz,Bad
    ld a,(YMHeader+27)
    dec a
    cp 50
    jp nc,Bad
    inc a
    ld (Rate),a
    ld hl,YMHeader+34
    ld (Title),hl
    ld hl,(YMHeader+30)
    ld a,h
    ld h,l
    ld l,a
    ld (LoopFrame),hl
    ld hl,(YMHeader+14)
    ld a,h
    ld h,l
    ld l,a
    ld d,h
    ld e,l
    xor a
    dup 4
    add hl,hl
    rla
    edup
    ; Compare the archive size with header + 16 planes.
    ld b,a
    ld a,(End+14)
    or a
    jp nz,Bad
    ld a,b
    pop bc
    push hl
    push af
    add hl,bc
    adc a,0
    ld b,a
    push de
    ex de,hl
    ld hl,(End+11)
    or a
    sbc hl,de
    ld a,(End+13)
    sbc a,b
    jp nz,Bad
    pop de
    ld a,h
    cp 8
    jp nc,Bad
    or a
    jr nz,.extra
    ld a,l
    cp 7
    jr c,.normal
.extra
    ld a,d
    cp 15
    jp nc,Bad
    ld hl,#fffc
    or a
    sbc hl,de
    sbc hl,de
    ld (TailStart),hl
.normal
    pop af
    pop hl
    or a
    sbc hl,de
    sbc a,0
    or a
    sbc hl,de
    sbc a,0
    ld (DataBytes),hl
    ld (DataBytes+2),a
    ; DataBytes+3 is zero on plugin load.
YMDescribe
    ld hl,DataBytes
    call Describe
    ld hl,0
    ld (HeaderPtr),hl
    pop bc
    pop hl
    ret
