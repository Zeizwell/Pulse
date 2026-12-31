; Страница PAGE_VIEW_LUT. Метаданные копируем только при обновлении шапки.
; Первая строка — имя файла. Вторая — сведения из плагина, без обращения к SD.
DrawTrackInfo
    xor a
    ld (GSChannels),a
    ld (DriverChannels),a
    ld (ModTotal),a
    ld (ModTotal+1),a
    ld (ModTotal+2),a
    ld (HeaderTiles+1),a
    ld hl,TrackAt
    call ClearField
    ld hl,InfoAt
    call ClearField
    ld de,TrackAt
    ld hl,SongLabel
    ld c,AttrTrackLabel
    call PutStr
    ld de,InfoAt
    ld hl,InfoLabel
    ld c,AttrTrackLabel
    call PutStr
    ld de,SongValueAt
    ld b,InfoWidth
    ld c,AttrTrackValue
    call Spaces
    ld de,InfoValueAt
    ld b,InfoWidth
    ld c,AttrTrackValue
    call Spaces
    ld a,(PlayState)
    or a
    jr z,.state
    cp PS_LOADING
    jr z,.state
    ld hl,Title
    ld de,SongValueAt
    ld b,SongWidth
    ld c,AttrTrackValue
    call ShortStr
    call Pulse_Track
    or a
    jr z,.ayView
    ld a,(Format)
    cp FMT_SNDH
    jp z,SndInfoView
    jp GSInfo
.ayView
    ; IX — имя из модуля, BC — автор, если есть отдельное поле.
    push bc
    push ix
    pop hl
    ld de,InfoBuffer
    call InfoAppend
    pop hl
    call InfoSkip
    jr z,.ready
    push hl
    ld hl,InfoBuffer
    or a
    sbc hl,de
    jr z,.author
    ld hl,InfoBy
    ld bc,4
    ldir
.author
    pop hl
    call InfoAppend
.ready
    xor a
    ld (de),a
    ld hl,InfoBuffer
    ld de,InfoValueAt
    ld b,InfoWidth
    ld c,AttrTrackValue
    jp ShortStr
.state
    call StateName
    ld c,AttrState
    ld de,SongValueAt
    jp PutStr

; Удаляем поля заполнения трекера. Внутренние пробелы сохраняем.
InfoSkip
    ld a,(hl)
    or a
    ret z
    cp ' '
    ret nz
    inc hl
    jr InfoSkip
InfoAppend
    call InfoSkip
    ret z
    push de
    pop bc
.copy
    ld a,(hl)
    or a
    jr z,.done
    inc hl
    cp ' '
    jr c,.copy
    ld (de),a
    inc de
    jr z,.copy
    ld b,d
    ld c,e
    jr .copy
.done
    ld d,b
    ld e,c
    ret

InfoBy db " by "
InfoBuffer ds 63+4+32+1,0
