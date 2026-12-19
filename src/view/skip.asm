; Ищем поддерживаемый формат в отфильтрованном списке. Не заходим в папки.
; У края списка остаёмся на прежнем треке. Направление хранится в D.
PreviousTrack
    ld d,-1
    jr FindTrack
NextTrack
    ld d,1
FindTrack
    ld a,(Selection)
.next
    add a,d
    ld hl,Visible
    cp (hl)
    jr nc,.none
    push de
    push af
    call IndexAt
    call Pulse_Type
    or a
    jr nz,.found
    pop af
    pop de
    jr .next
.found
    pop af
    pop de
    ld (Selection),a
    ld hl,Top
    cp (hl)
    jr c,.scroll
    sub (hl)
    cp FileRows
    jr c,.open
    ld a,(Selection)
    sub FileRows-1
.scroll
    ld (hl),a
.open
    ld a,1
    ld (HeaderDirty),a
    jp Open
.none
    xor a
    ret