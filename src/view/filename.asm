; A = тип записи (0 каталог). Имя в HL. Расширение файла — у правого края.
DrawFilename
    push af
    ld e,FileX
    ld b,FileWidth
    ld a,32
.pad
    ld (de),a
    inc e
    djnz .pad
    pop af
    or a
    jr z,.plain
    push hl
    ld b,255
.scan
    ld a,(hl)
    or a
    jr z,.end
    inc hl
    djnz .scan
.end
    ld a,255
    sub b
    cp 4
    jr c,.noext
    sub 3
    ld e,a
    dec hl
    dec hl
    dec hl
    ld a,(hl)
    cp '.'
    jr z,.suffix
    dec e
    jr z,.noext
    dec hl
    ld a,(hl)
    cp '.'
    jr nz,.noext
.suffix
    ld a,e
    push af
    inc hl
    ld e,FileX+FileWidth-3
    ld b,3
    call .copy
    pop af
    pop hl
    cp FileWidth-5
    jr c,.width
    ld a,FileWidth-5
.width
    ld b,a
    jr .name
.noext
    pop hl
.plain
    ld b,FileWidth-1
.name
    ld e,FileX+1
.copy
    ld a,(hl)
    or a
    ret z
    ld (de),a
    inc hl
    inc e
    djnz .copy
    ret
