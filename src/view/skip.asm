; BC = +1 или -1. Поиск по видимому списку без повторного чтения SD.
PreviousTrack
    ld bc,-1
    jr FindTrack
NextTrack
    ld bc,1
FindTrack
    ld hl,(CurrentItem)
FindFrom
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
    jr c,.none
    call Pulse_Type16
    or a
    pop hl
    pop bc
    pop de
    jr z,.next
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
