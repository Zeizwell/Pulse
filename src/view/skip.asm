; BC = +1 или -1. Поиск по видимому списку без повторного чтения SD.
PreviousTrack
    ld bc,-1
    jr FindTrack
NextTrack
    ld bc,1
FindTrack
    ld hl,(CurrentItem)
FindFrom
    bit 7,b
    jr nz,Sequential
    ld a,(Shuffle)
    or a
    jr z,Sequential
    push hl
    ld a,8                  ; bounded retries for folders and non-music
.retry
    push af
    ld hl,(ShuffleSeed)
    ld b,h
    ld c,l
    add hl,hl
    add hl,hl
    add hl,bc
    inc hl
    ld (ShuffleSeed),hl
    ld b,h
    ld c,l
    ld de,(Visible)
    ld hl,0
    ld a,16                 ; high word of unsigned seed * Visible
.scale
    srl b
    rr c
    jr nc,.shift
    add hl,de
.shift
    rr h
    rr l
    dec a
    jr nz,.scale
    pop af
    pop de
    push de
    push af
    or a
    sbc hl,de
    add hl,de
    jr z,.miss
    push hl
    call Pulse_Index16
    jr c,.invalid
    call Pulse_Type16
    or a
    pop hl
    jr nz,.found
    jr .miss
.invalid
    pop hl
.miss
    pop af
    dec a
    jr nz,.retry
    pop hl
    ld bc,1
    jr Sequential
.found
    pop af
    pop de
    jp PlaySelected
Shuffle db 0
ShuffleSeed dw 1
OnShuffle
    ld hl,ToggleShuffle
    jp Enqueue
ToggleShuffle
    ld a,(Shuffle)
    xor 1
    ld (Shuffle),a
    ld a,r
    ld (ShuffleSeed+1),a
    jp ControlsChanged
Sequential
    ; Проверяем не больше Visible записей, включая исходную последней.
    ; Единственный трек повторится, каталог без музыки не зациклит поиск.
    ld de,(Visible)
.next
    ld a,d
    or e
    ret z
    dec de
    push de
    add hl,bc
    call InList
    jr c,.check
    ld hl,0
    bit 7,b
    jr z,.check
    ld hl,(Visible)
    dec hl
.check
    push bc
    push hl
    call Pulse_Index16
    jr c,PlaySelected.none
    call Pulse_Type16
    or a
    pop hl
    pop bc
    pop de
    jr z,.next
PlaySelected
    call SelectItem
    ld a,1
    ld (HeaderDirty),a
    jp Open
.none
    pop hl
    pop bc
    pop de
    xor a
    ret
