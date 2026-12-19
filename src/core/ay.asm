; Диспетчер AY выполняется из окна 0. Возвращает окна вызывающей стороны.
IsAY
    cp FMT_PT3
    ret z
    cp FMT_PT2
    ret

AYCall
    SETPAGE1 PAGE_AY
    SETPAGE2 PAGE_AY+1
    SETPAGE3 PAGE_AY+2
    call .run
    ld e,a
    RESTPAGE3
    RESTPAGE2
    RESTPAGE1
    ld a,e
    or a
    ret
.run jp (hl)

; Таблица плагинов. Страница, адрес образа в окне 2, длина вместе с рабочими данными.
AYSelect
    ld a,(NewFormat)
    cp FMT_PT3
    jr z,.pt
    cp FMT_PT2
    jr z,.pt
    ld a,ERR_FORMAT
    or a
    ret
.pt ld a,PAGE_PT
    ld (ImagePage),a
    ld hl,#8000
    ld (ImageStart),hl
    ld hl,PT.End-#4000
    ld (ImageSize),hl
    xor a
    ret
AYPrepare
    call AYSelect
    ret nz
    ; В сумме <= 48 КиБ. Не округлять модуль до сектора.
    ld hl,(Length32+2)
    ld a,h
    or l
    jr nz,.bad
    ld hl,(Length32)
    ld a,h
    or l
    jr z,.bad
    ld de,(ImageSize)
    add hl,de
    jr c,.bad
    ld de,#c000
    or a
    sbc hl,de
    jr c,.ok
    jr z,.ok
.bad ld a,ERR_SIZE
    or a
    ret
.ok call ResetAY
    xor a
    ld (TrackData+T_CHANNELS),a
    ld hl,(ImageSize)
    ld (AySize),hl
    ld de,#4000
    add hl,de
    ld (AyModule),hl
    SETPAGE1 PAGE_AY
    ld a,(ImagePage)
    SETPAGE2 a
    ld hl,(ImageStart)
    ld de,#4000
    ld bc,(ImageSize)
    ldir
    RESTPAGE2
    RESTPAGE1
    xor a
    ret

AYLoad
    ld hl,AY_CHECK
    call AYCall
    ret nz
    ld hl,AY_INIT
    jp AYCall

; FAT32 пишет сектора сразу за плагином. Образ кратен 512.
AYRead
    xor a
    ld (PlayState),a
    ld (Format),a
    call AYPrepare
    ret nz
    ld hl,(Length32)
    dec hl
    ld a,h
    srl a
    inc a
    ld (Sectors),a
    ld a,PAGE_AY
    ld (ReadPage),a
    ld hl,(ImageSize)
    set 7,h
    set 6,h
.loop
    ld a,(ReadPage)
    SETPAGE3 a
    ld a,h
    neg
    srl a
    ld b,a
    ld a,(Sectors)
    cp b
    jr nc,.fit
    ld b,a
.fit
    sub b
    ld (Sectors),a
    ld ix,DK_READ
    call Disk_Call
    ld d,a
    sbc a,a
    ld e,a
    RESTPAGE3
    ld a,e
    or a
    jp nz,DiskError
    ld a,(Sectors)
    or a
    jr z,.done
    ld a,d
    or a
    jp nz,DiskError
    ld hl,ReadPage
    inc (hl)
    ld hl,#c000
    jr .loop
.done
    call AYLoad
    ret nz
    ld a,(NewFormat)
    ld (Format),a
    ld a,PS_READY
    ld (PlayState),a
    xor a
    ret
