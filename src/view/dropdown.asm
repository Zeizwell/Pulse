; Выпадающий список. Пока открыт, получает все события мыши вместо файлов.
; Значение меняется только при выборе. Esc и щелчок снаружи закрывают окно.
Drive
    ld a,1
    ld (MenuKind),a
    call MenuEdges
    ld a,DriveX
    ld (MenuX),a
    ld a,(Caps)
    and CAP_TRIN_SD
    ld a,2
    jr z,.two
    inc a
.two
    ld (MenuCount),a
    ld a,(DriveNo)
    jr MenuOpen
FilterMenu
    ld a,2
    ld (MenuKind),a
    call MenuEdges
    ld a,FilterMenuX
    ld (MenuX),a
    ld a,FMT_LAST+1
    ld (MenuCount),a
    ld a,(Filter)
    jr MenuOpen
SetupOpen
    ld a,SetupKind
    ld (MenuKind),a
    ld a,FileX
    ld (MenuX),a
    ld a,#ff
    call Pulse_Theme
    ld (MenuIndex),a
    ld a,b
    ld (MenuCount),a
    xor a
    ld (MenuCopy),a
    ld a,2
    jr MenuReady
MenuOpen
    ld (MenuIndex),a
    ld a,1
    ld (MenuCopy),a
MenuReady
    ld (MenuDirty),a
    ld hl,(SV_MOUSE_COL)
    ld (MenuWas),hl
    ld hl,MenuFields
    call Pulse_Fields
    xor a
    ret
MenuEvent
    ld hl,MenuCancel
    cp EV_RCLICK
    jp z,Enqueue
    cp EV_WHEEL
    jr nz,.click
    bit 7,c
    ld hl,MenuDown
    jp nz,Enqueue
    ld hl,MenuUp
    jp Enqueue
.click
    cp EV_CLICK
    ret nz
    ld hl,MenuClick
    jp Enqueue

MenuTick
    call UiEvents
    ld hl,(Action)
    ld a,h
    or l
    jr z,.key
    jp (hl)
.key
    call ViewKey
    jr z,.mouse
    cp HK_UP
    jp z,MenuUp
    cp HK_DOWN
    jp z,MenuDown
    bit 7,c
    ret nz
    cp HK_SETUP
    jp z,MenuCancel
    cp HK_CANCEL
    jp z,MenuCancel
    cp HK_ACCEPT
    jp z,MenuPick
    cp HK_DRIVE
    jp z,MenuDrive
    cp HK_FILTER
    jp z,MenuFilter
    ret
.mouse
    ld hl,(SV_MOUSE_COL)
    ld de,(MenuWas)
    ld (MenuWas),hl
    or a
    sbc hl,de
    jr z,.time
    call MenuHit
    jr nc,.time
    ld hl,MenuIndex
    cp (hl)
    jp nz,MenuMove
.time
    call TimelineDue
    ret z
    jp Render
; CF и A = номер пункта при попадании в раскрытую область.
MenuHit
    ld bc,MenuWidth*256+MenuY
    ld a,(MenuKind)
    cp SetupKind
    jr nz,.hit
    ld bc,FileWidth*256+ThemeY
.hit
    ld a,(SV_MOUSE_COL)
    ld hl,MenuX
    sub (hl)
    cp b
    jr nc,.miss
    ld a,(SV_MOUSE_ROW)
    sub c
    ld hl,MenuCount
    cp (hl)
    ret
.miss or a
    ret
MenuUp
    ld a,(MenuIndex)
    or a
    ret z
    dec a
    jr MenuMove
MenuDown
    ld a,(MenuIndex)
    inc a
    ld hl,MenuCount
    cp (hl)
    ret nc
MenuMove
    ld (MenuIndex),a
    ld a,1
    ld (MenuDirty),a
    jp Render
MenuClick
    call MenuHit
    jr c,.pick
    ld a,(SV_MOUSE_ROW)
    cp DriveY
    jr nz,MenuCancel
    ld a,(SV_MOUSE_COL)
    sub DriveX
    cp DriveWidth
    jp c,MenuDrive
    sub FilterX-DriveX
    cp FilterWidth
    jp c,MenuFilter
    jr MenuCancel
.pick
    ld (MenuIndex),a
MenuPick
    ld a,(MenuKind)
    cp SetupKind
    jr nz,.dropdown
    ld a,(MenuIndex)
    call Pulse_Theme
    ld a,1
    ld (MenuDirty),a
    jp Render
.dropdown
    cp 1
    ld a,(MenuIndex)
    jr nz,.filter
    call SelectDrive
    jr .done
.filter
    ld hl,Filter
    cp (hl)
    jr z,MenuCancel
    ld (hl),a
    call Reindex
    xor a
.done
    ld (Error),a
    ld a,1
    ld (HeaderDirty),a
    ld (ListDirty),a
    xor a
    ld (MenuKind),a
    call MenuEdges
    ld hl,Fields
    call Pulse_Fields
    jp Render
MenuCancel
    ld a,(MenuKind)
    cp SetupKind
    jr nz,.dropdown
    xor a
    ld (MenuKind),a
    ld hl,Fields
    call Pulse_Fields
    ld a,1
    ld (ListDirty),a
    jp Render
.dropdown
    ld a,2
    ld (MenuCopy),a
    xor a
    ld (MenuKind),a
    call MenuEdges
    ld hl,Fields
    call Pulse_Fields
    jp Render
MenuDrive
    ld a,(MenuKind)
    cp 1
    jr z,MenuCancel
    call Drive
    jr MenuRepaint
MenuFilter
    ld a,(MenuKind)
    cp 2
    jr z,MenuCancel
    call FilterMenu
; Список в скрытой странице заново закрывает весь след окна.
MenuRepaint
    ld a,1
    ld (HeaderDirty),a
    ld (ListDirty),a
    jp Render

; Временная подложка двух меню: коды и атрибуты правой части (24 x (FMT_LAST+1)).
; Смена диска или фильтра строит новый каталог, Esc восстанавливает старый.
MenuCopy db 0
MenuLeft equ FileX & #fe
MenuSpan equ (FilterMenuX+MenuWidth+1-MenuLeft)/2
MenuDMA
    db #1a,MenuLeft,#1b,MenuY,#1c,0
    db #1d,MenuLeft,#1e,MenuY,#1f,0
    db #26,MenuSpan-1,#28,FMT_LAST,#27,#31,#ff
MenuShadow
    dec a
    ld a,(BackPage)
    ld b,PAGE_MENU_BACK
    jr z,.copy
    ld b,a
    ld a,PAGE_MENU_BACK
.copy
    ld (MenuDMA+5),a
    ld a,b
    ld (MenuDMA+11),a
    xor a
    ld (MenuCopy),a
    ld a,MenuLeft
    call .plane
    ld a,MenuLeft+TextAttr
.plane
    ld (MenuDMA+1),a
    ld (MenuDMA+7),a
    ld hl,MenuDMA
    call set_ports
    jp dma_wait

DrawMenu
    ld a,(MenuCopy)
    or a
    call nz,MenuShadow
    ld a,(MenuKind)
    or a
    ret z
    cp SetupKind
    ret z
    ld a,(MenuDirty)
    or a
    ret z
    xor a
    ld (MenuDirty),a
    ld d,high MenuAt
.row
    push af
    ld hl,MenuIndex
    cp (hl)
    ld c,AttrMenuItem
    jr nz,.normal
    ld c,AttrMenuCursor
.normal
    ld a,(MenuX)
    ld e,a
    ld l,e
    ld h,d
    ld a,' '
    dup MenuWidth
    ld (hl),a
    inc l
    edup
    ld l,e
    set 7,l
    dup MenuWidth
    ld (hl),c
    inc l
    edup
    pop af
    push af
    ld l,a
    ld a,(MenuKind)
    cp 1
    ld a,l
    jr nz,.filter
    ld hl,DriveNo
    cp (hl)
    push af
    add a,a
    ld hl,DriveItems
    ld b,0
    push bc
    ld c,a
    add hl,bc
    pop bc
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    jr .label
.filter
    ld hl,Filter
    cp (hl)
    push af
    add a,a
    add a,a
    ld hl,Filters
    push bc
    ld b,0
    ld c,a
    add hl,bc
    pop bc
.label
    pop af
    ld a,' '
    jr nz,.text
    ld a,'*'
.text
    call PutCh
    inc e
    call PutStr
    inc d
    pop af
    inc a
    ld hl,MenuCount
    cp (hl)
    jp c,.row
    ret
