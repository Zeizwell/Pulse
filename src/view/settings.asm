; Right pane replaces the file list. Only selection and star change on hover.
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
    ld d,FileStartH+1
    ld e,a
    xor a
.item
    push af
    ld l,FileX
    ld h,d
    cp e
    ld (hl),' '
    jr nz,.cursor
    ld (hl),'*'
.cursor
    ld hl,MenuIndex
    cp (hl)
    ld a,InkFile
    jr nz,.paint
    ld a,AttrMenuCursor
.paint
    ld h,d
    ld l,FileX+TextAttr
    dup FileWidth
    ld (hl),a
    inc l
    edup
    inc d
    pop af
    inc a
    djnz .item
    ret

SetupStatic
    ld h,FileStartH
    ld b,FileRows
.clear
    ld l,FileX
    ld a,' '
    dup FileWidth+1
    ld (hl),a
    inc l
    edup
    ld l,FileX+TextAttr
    ld a,InkFile
    dup FileWidth+1
    ld (hl),a
    inc l
    edup
    inc h
    djnz .clear
    ld de,TextBase+FileY*TextStride+FileX
    ld hl,SetupThemes
    ld c,InkFolder
    call PutStr
    ld a,#ff
    call Pulse_Theme
.theme
    inc d
    ld e,FileX+2
    ld c,InkFile
    push hl
    push bc
    ld b,FileWidth-2
    call ShortStr
    pop bc
    pop hl
    push de
    ld de,ThemeNameSize
    add hl,de
    pop de
    djnz .theme
    ; Last free row above the hotkeys. Do not cover a seventh theme.
    ld a,d
    cp FileStartH+ThemeMax
    call c,SetupAY
    ld de,TextBase+KeysY*TextStride+FileX
    ld hl,SetupKeys
    ld c,InkFolder
    call PutStr
    inc hl
.key
    inc d
    ld e,FileX
    ld c,InkFolder
    call PutStr
    inc hl
    ld e,FileX+7
    ld c,InkFile
    call PutStr
    inc hl
    ld a,(hl)
    or a
    jr nz,.key
    ret

; The final FF value must still be AA for independent AY chips.
SetupAY
    ld de,TextBase+(KeysY-1)*TextStride+FileX
    ld c,InkFolder
    ld hl,.labels
    call PutStr
    ld c,InkFile
    ld e,FileX+3
    ld a,(AYReadback)
    call HexPair
    ld a,(AYReadback+1)
    call HexPair
    ld e,FileX+11
    ld a,(AYReadback+2)
    call HexPair
    ld a,(AYReadback+3)
    call HexPair
    ld e,FileX+19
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
    assert KeysY+15 == FileY+FileRows-1
