; PAGE_VIEW_LUT. Query replies are shared, copy before the next request.
GSInfo
    ld a,(Format)
    cp FMT_SNDH
    jr nz,.gs
    ld a,Q_SNDH_INFO
    call Pulse_Query
    or a
    ret nz
    ld de,InfoValueAt
    ld b,InfoWidth
    ld c,AttrTrackValue
    jp ShortStr
.gs
    cp FMT_MOD
    ret c
    cp FMT_S3M+1
    ret nc
    ld de,0
    ld bc,0
    ld a,1
    call Pulse_Query
    or a
    ret nz
    ld a,b
    cp 36
    ret nz
    inc hl
    ld a,(Format)
    cp (hl)
    ret nz
    inc hl
    ld a,(hl)
    dec a
    cp 32
    ret nc
    inc a
    ld (GSChannels),a
    inc hl
    ld de,GSOrders
    ld bc,4
    ldir
    ld de,InfoBuffer
    ld bc,28
    ldir
    xor a
    ld (de),a
    ld hl,InfoBuffer
    call InfoSkip
    ld de,InfoValueAt
    ld b,28
    ld c,AttrTrackValue
    call ShortStr
    ld de,InfoAt+36
    ld hl,.ch
    ld c,AttrTrackLabel
    call PutStr
    ld a,(GSChannels)
    ld c,AttrTrackValue
    call TwoDigits
    ld hl,.ins
    ld c,AttrTrackLabel
    call PutStr
    ld hl,(GSInstruments)
    ld c,AttrTrackValue
    jp GSCount
.ch db "Ch: ",0
.ins db "  Instr: ",0

GSOrderCount
    ld a,(GSChannels)
    or a
    jr z,.empty
    ld hl,(GSOrders)
    ld a,h
    or l
    jr z,.empty
GSCount
    ld a,h
    or a
    jr z,.low
    push hl
    call HexPair
    pop hl
.low
    ld a,l
    jp HexPair
GSOrderCount.empty
    ld hl,IdleHex
    jp PutStr

GSDetails
    ld a,(GSChannels)
    or a
    ret z
    xor a
    ld (GSFirst),a
    ld (GSInstrument),a
    ld a,PatternX
    ld (GSColumn),a
.group
    ld a,(GSFirst)
    ld e,a
    ld d,0
    ld bc,0
    ld a,4
    call Pulse_Query
    or a
    ret nz
    ld a,(GSFirst)
    cp 24
    ld a,30
    jr nz,.size
    ld a,22
.size
    cp b
    ret nz
    sub 6
    ld de,6
    add hl,de
    ld de,GSVoices
    ld c,a
    ld b,0
    ldir
    ld hl,(GSLastPosition)
    ld e,h
    ld d,l
    ld a,(GSFirst)
    ld c,a
    ld b,0
    ld a,3
    call Pulse_Query
    or a
    jr nz,.noRow
    ld a,(Format)
    cp FMT_MOD
    ld a,20
    jr z,.length
    ld a,64
.length
    cp b
    jr z,.row
.noRow
    ld hl,GSBlankRow
.row
    push hl
    pop ix
    ld iy,GSVoices
    ld a,(GSColumn)
    ld e,a
    ld d,high DeckAt
    ld c,AttrTrackLabel
    ld hl,.tracker
    ld a,(DeckMode)
    or a
    jr nz,.label
    ld hl,.meters
.label
    call PutStr
    ld a,(GSFirst)
    or a
    call z,GSPattern
    ld bc,4
    add ix,bc
    ld a,12
    ld (GSLeft),a
    ld d,high PatternAt
.line
    ld a,(GSColumn)
    ld e,a
    ld c,AttrTrackLabel
    ld hl,GSFirst
    inc (hl)
    ld a,(hl)
    call TwoDigits
    inc e
    ld c,AttrTrackValue
    ld l,(iy+0)
    ld h,high Note_T
    dup 3
    ld a,(hl)
    call PutCh
    inc h
    edup
    inc e
    ld a,(iy+1)
    call HexPair
    inc e
    ld a,(Format)
    cp FMT_MOD
    jr nz,.five
    ld a,(ix+0)
    and #f0
    ld b,a
    ld a,(ix+2)
    rrca
    rrca
    rrca
    rrca
    and #0f
    or b
    ld b,a
    ld a,(ix+2)
    and #0f
    ld h,a
    ld l,(ix+3)
    push hl
    ld hl,4
    jr .event
.five
    ld b,(ix+1)
    ld h,(ix+3)
    ld l,(ix+4)
    push hl
    ld hl,5
.event
    push de
    ex de,hl
    add ix,de
    pop de
    ld a,(GSInstrument)
    or a
    jr nz,.mode
    ld a,b
    ld (GSInstrument),a
.mode
    ld a,(DeckMode)
    or a
    jr z,.bar
    ld a,b
    call HexPair
    inc e
    pop hl
    push hl
    ld a,h
    call HexPair
    pop hl
    ld a,l
    call HexPair
    jr .next
.bar
    pop hl
    ld a,(iy+1)
    srl a
    srl a
    srl a
    ld b,8
.segment
    ld c,InkRemaining
    or a
    jr z,.paint
    dec a
    ld c,InkProgress
.paint
    push af
    ld a,GLYPH_PROGRESS
    call PutCh
    pop af
    djnz .segment
.next
    inc iy
    inc iy
    inc d
    ld a,(GSChannels)
    ld hl,GSFirst
    cp (hl)
    jp z,GSName
    ld hl,GSLeft
    dec (hl)
    jp nz,.line
    ld a,(GSColumn)
    add a,21
    ld (GSColumn),a
    jp .group
.tracker db "Ch Key Lv In FX  ",0
.meters db "Ch Key Lv Level   ",0

GSPattern
    push de
    ld de,PatternLabelAt+16
    ld hl,.pat
    ld c,AttrTrackLabel
    call PutStr
    ld c,AttrTrackValue
    ld a,(ix+1)
    call HexPair
    pop de
    ret
.pat db "Pattern: ",0

GSName
    ld a,(GSInstrument)
    or a
    ret z
    ld e,a
    ld d,0
    ld bc,0
    ld a,2
    call Pulse_Query
    or a
    ret nz
    ld a,b
    cp 31
    ret c
    inc hl
    inc hl
    ld de,InfoBuffer
    ld bc,28
    ldir
    xor a
    ld (de),a
    ld de,TextBase+28*TextStride+PatternX
    ld c,AttrTrackLabel
    ld hl,.label
    call PutStr
    ld c,AttrTrackValue
    ld a,(GSInstrument)
    call HexPair
    inc e
    push de
    ld b,28
    call Spaces
    pop de
    ld hl,InfoBuffer
    jp PutStr
.label db "Instr: ",0
GSChannels db 0
GSOrders dw 0
GSInstruments dw 0
GSVoices ds 24
GSBlankRow ds 64,0
GSFirst db 0
GSColumn db 0
GSLeft db 0
GSInstrument db 0
