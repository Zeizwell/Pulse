; Один снимок для всех видов. Сначала копия при DI, дальнейшая работа с ней в main.
ReadAY
    ld a,(Format)
    call IsAY
    ld a,ERR_DEVICE
    ret nz
    di
    ld hl,AyData
    ld de,Reply
    ld bc,AyDataSize
    ldir
    ld de,(AyShapes)
    ld ix,RowFront
    ei
    ld hl,Reply
    ld b,AyDataSize
    xor a
    ret
AYPosition
    call ReadAY
    ld a,(Reply+7)
    and 1
    ld a,ERR_DEVICE
    ret z
    ld a,(Reply+1)
    ld b,a
    ld a,(Reply+3)
    ld c,a
    ld a,(Reply+4)
    ld d,a
    ld e,0
    xor a
    ret
AYQuery
    ld a,(Request)
    cp Q_NAME
    jr nz,.info
    ld hl,AyTitle
    ld a,(hl)
    or a
    jr nz,.title
    ld hl,Title
.title
    push hl
    ld b,0
.next
    ld a,(hl)
    or a
    jr z,.done
    inc hl
    inc b
    ld a,b
    cp 63
    jr c,.next
.done
    pop hl
    xor a
    ret
.info
    cp Q_INFO
    jr z,.read
    cp Q_LEVELS
    jr z,.read
    ld a,ERR_DEVICE
    or a
    ret
.read
    ld hl,AY_QUERY
    call AYCall
    ld hl,Reply
    ld b,AyDataSize
    ret
ResetAY
    xor a
    ld hl,AyEvents
    ld de,AyEvents+1
    ld bc,6*AyEventSize-1
    ld (hl),a
    ldir
    ld hl,AyEvents+EventNote
    ld de,AyEventSize
    ld b,6
.init
    ld (hl),#ff
    add hl,de
    djnz .init
    ld hl,AyData
    ld de,AyData+1
    ld bc,AyShapes+2-AyData-1
    ld (hl),a
    ldir
    ld (AyTitle),a
    ld hl,AyNotes
    ld b,6
.clear
    ld (hl),#ff
    inc hl
    inc hl
    djnz .clear
    ret
