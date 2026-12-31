; Элементы FT2 вызывают экран через обработчики. Действие выполняем после Fld_Update.
    include "src/ts/button.asm"
    include "src/ts/scroll.asm"

    include "src/view/fields.inc"

UiInit
    ld a,AttrButton
    ld (THEME_ATTR+CLR_BUTTON),a
    ld a,AttrHover
    ld (THEME_ATTR+CLR_HOVER),a
    ld a,AttrPressed
    ld (THEME_ATTR+CLR_CURSOR),a
    ld a,AttrScrollTrack
    ld (THEME_ATTR+CLR_SB_TRACK),a
    ld a,AttrScrollThumb
    ld (THEME_ATTR+CLR_SB_THUMB),a
    ld a,ScrollX
    ld (Vsb_Col),a
    ld a,FileStartH
    ld (Vsb_Top),a
    ld a,FileRows
    ld (Vsb_H),a
    ld (Vsb_Vis),a

    ld hl,Fields
    jp Pulse_Fields
UiEvents
    ld hl,0
    ld (Action),hl
    ld a,(GSLogVisible)
    or a
    ret nz
    call Pulse_Events
    ld a,(MenuKind)
    or a
    ret nz
    ld hl,(SV_HOVER)
    call ControlField
    ld de,(PrevHover)
    ld (PrevHover),hl
    or a
    sbc hl,de
    call nz,ControlsChanged
    ld hl,(SV_PRESSED)
    call ControlField
    ld de,(PrevPressed)
    ld (PrevPressed),hl
    or a
    sbc hl,de
    ret z
ControlsChanged
    ld a,1
    ld (ControlsDirty),a
    ret
; Поле паттерна не подсвечивается. Для отрисовки кнопок это пустой фон.
ControlField
    ld de,DeckField
    or a
    sbc hl,de
    ret z
    add hl,de
    ret
OnDeck
    ld hl,ToggleDeck
    jr Enqueue
OnPrevious
    ld hl,PreviousTrack
    jr Enqueue
OnNext
    ld hl,NextTrack
    jr Enqueue
OnPlay
    ld hl,Open
    jr Enqueue
OnPause
    ld hl,Toggle
    jr Enqueue
OnStop
    ld hl,Pulse_Stop
    jr Enqueue
OnSetup
    ld hl,SetupOpen
    jr Enqueue
OnDriver
    ld hl,DriverToggle
    jr Enqueue
OnDrive
    ld hl,Drive
    jr Enqueue
OnFilter
    ld hl,FilterMenu
    jr Enqueue
OnParent
    ld hl,Parent
Enqueue
    ld (Action),hl
    ret
ListEvent
    cp EV_PRESS
    jr z,.press
    cp EV_DOUBLE
    jr z,.double
    cp EV_WHEEL
    jr z,Wheel
    cp EV_CLICK
    ret nz
    ld hl,PickRow
    jr Enqueue
.press
    xor a
    ld (ParentDouble),a
    ret
.double
    ld a,1
    ld (ParentDouble),a
    ret
BarEvent
    cp EV_WHEEL
    jr z,Wheel
    cp EV_PRESS
    jr z,.hit
    cp EV_REPEAT
    ret nz
.hit
    ld a,(SV_MOUSE_ROW)
    call Vsb_Hit
    or a
    jr z,MoveUp
    cp 4
    jr z,MoveDown
    cp 2
    ret z
    ld hl,PageUp
    jr c,Enqueue
    ld hl,PageDown
    jr Enqueue
Wheel
    bit 7,c
    jr nz,MoveDown
MoveUp
    ld hl,Previous
    jr Enqueue
MoveDown
    ld hl,Next
    jr Enqueue
PageUp
    ld b,FileRows
.loop
    push bc
    call Previous
    pop bc
    djnz .loop
    ret
PageDown
    ld b,FileRows
.loop
    push bc
    call Next
    pop bc
    djnz .loop
    ret

Controls
    xor a
    ld (ControlsDirty),a
    ld a,(DriveNo)
    ld hl,Drive0
    or a
    jr z,.drive
    ld hl,Drive1
    dec a
    jr z,.drive
    ld hl,Drive2
.drive
    ld (DriveDesc+BD_TEXT),hl
    ld a,(Filter)
    add a,a
    add a,a
    ld e,a
    ld d,0
    ld hl,Filters
    add hl,de
    ld de,FilterExt
    ld bc,4
    ldir
    call Tr_Update
    ld ix,Fields
    ld a,TL_SCR_H
    jp Bn_DrawList
