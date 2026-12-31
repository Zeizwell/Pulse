; Setup replaces the deck. Only selection and star change on hover.
; All strings, colours and key codes are local to the view or come from the API.
DrawSetup
    ld a,(MenuDirty)
    or a
    ret z
    dec a
    call nz,SetupStatic
    xor a
    ld (MenuDirty),a
    ld hl,0
    ld (WaveCache),hl
    ld a,#ff
    call Pulse_Theme
    ld d,high TextBase+ThemeY
    ld e,a
    xor a
.item
    push af
    ld l,ThemeX
    ld h,d
    cp e
    ld (hl),' '
    jr nz,.cursor
    ld (hl),'*'
.cursor
    ld hl,MenuIndex
    cp (hl)
    ld a,PanelPaper+InkFile
    jr nz,.paint
    ld a,AttrMenuCursor
.paint
    ld h,d
    ld l,ThemeX+TextAttr
    dup ThemeWidth
    ld (hl),a
    inc l
    edup
    inc d
    pop af
    inc a
    djnz .item
    ret

SetupStatic
    xor a
    call ScopeEdges
    ld a,192
    call DriverTiles
    ld d,high TextBase+7
.clear
    ld e,0
    ld bc,PanelW*256+AttrPanel
    call Spaces
    inc d
    ld a,d
    cp high TextBase+TextRows
    jr c,.clear
    ld de,TextBase+8*TextStride+ThemeX
    ld hl,SetupTitle
    ld c,AttrPanel
    call PutStr
    ld e,PanelW-ThemeX-SetupAuthorWidth
    ld hl,SetupAuthor
    call PutStr
    ld de,TextBase+(ThemeY-1)*TextStride+ThemeX
    ld hl,SetupThemes
    ld c,PanelPaper+InkFolder
    call PutStr
    ld a,#ff
    call Pulse_Theme
.theme
    inc d
    ld e,ThemeX+2
    ld c,PanelPaper+InkFile
    push hl
    push bc
    ld b,ThemeWidth-2
    call ShortStr
    pop bc
    pop hl
    push de
    ld de,ThemeNameSize
    add hl,de
    pop de
    djnz .theme
    call SetupAY
    ld de,TextBase+KeysY*TextStride+KeysX
    ld hl,SetupKeys
    ld c,PanelPaper+InkFolder
    call PutStr
    inc hl
.key
    inc d
    ld e,KeysX
    ld c,PanelPaper+InkFolder
    call PutStr
    inc hl
    ld e,KeysX+7
    ld c,AttrPanel
    call PutStr
    inc hl
    ld a,(hl)
    or a
    jr nz,.key
    ret

; The final FF value must still be AA for independent AY chips.
SetupAY
    ld de,TextBase+(ThemeY+ThemeMax+1)*TextStride+ThemeX
    ld c,PanelPaper+InkFolder
    ld hl,.labels
    call PutStr
    ld c,AttrPanel
    ld e,ThemeX+3
    ld a,(AYReadback)
    call HexPair
    ld a,(AYReadback+1)
    call HexPair
    ld e,ThemeX+11
    ld a,(AYReadback+2)
    call HexPair
    ld a,(AYReadback+3)
    call HexPair
    ld e,ThemeX+19
    ld a,(AYReadback+4)
    jp HexPair
.labels db "FF:     FE:     FF:",0

; Resolve the actual binding at assembly time. No key lookup in the frame loop.
    macro KeyLabel binding,description
    if binding == KEY_UP
    db "Up",0
    elseif binding == KEY_DOWN
    db "Down",0
    elseif binding == KEY_LEFT
    db "Left",0
    elseif binding == KEY_RIGHT
    db "Right",0
    elseif binding == KEY_ENTER
    db "Enter",0
    elseif binding == KEY_SPACE
    db "Space",0
    elseif binding == KEY_ESC
    db "Esc",0
    elseif binding == KEY_HOME
    db "Home",0
    elseif binding == KEY_BACK
    db "Back",0
    elseif binding == #23
    db "D",0
    elseif binding == #2b
    db "F",0
    elseif binding == #32
    db "B",0
    elseif binding == KEY_T
    db "T",0
    elseif binding == #1b
    db "S",0
    elseif binding == #44
    db "O",0
    else
    db "#",48+(binding>>4)+7*((binding>>4)>9),48+(binding&15)+7*((binding&15)>9),0
    endif
    db description,0
    endm
SetupTitle db "PULSE Setup",0
SetupAuthor db "Orion / Digital Reality ",#7f," 2026",0
SetupAuthorWidth equ $-SetupAuthor-1
    assert PanelW-ThemeX-SetupAuthorWidth >= ThemeX+SetupAuthor-SetupTitle
SetupThemes db "Themes        * active",0
SetupKeys db "Hotkeys",0
    KeyLabel HK_UP,"Move up"
    KeyLabel HK_DOWN,"Move down"
    KeyLabel HK_PREVIOUS,"Previous track"
    KeyLabel HK_NEXT,"Next track"
    KeyLabel HK_ACCEPT,"Open / apply"
    KeyLabel HK_PAUSE,"Pause / resume"
    KeyLabel HK_CANCEL,"Stop / close"
    KeyLabel HK_ROOT,"Root"
    KeyLabel HK_PARENT,"Parent"
    KeyLabel HK_DRIVE,"Drive"
    KeyLabel HK_FILTER,"File filter"
    KeyLabel HK_TRACKER,"Tracker"
    KeyLabel HK_SCOPE,"Scope"
    KeyLabel HK_PROFILE,"CPU border"
    KeyLabel HK_SETUP,"Setup / close"
    db 0
    assert KeysY+15 < TextRows-1
