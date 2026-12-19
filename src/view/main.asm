; Сменная страница #04. Входы и имена ядра только из sdk/pulse.inc.
    device ZXSPECTRUM128
    include "sdk/pulse.inc"
    include "src/themes/active.inc"
    include "src/ts/input.inc"
    include "src/view/hotkeys.inc"
    include "src/ts/ui.inc"
    include "src/ts/paging.inc"
    include "src/memory.inc"
    org #4000
    include "src/view/defs.inc"
    include "src/view/deck.asm"
ViewBegin
    jp Init
    jp Tick
    jp Tr_Leave
Init
    call Pulse_Version
    cp PULSE_VERSION
    ret nz
    if DebugInit
    jp DiagOpen
    endif
OpenPlayer
    call UiInit
    call Tr_Init
    call MountDrive
    ld a,1
    ld (ViewDirty),a
    jp Render
Tick
    if DebugInit
    ld a,(DiagActive)
    or a
    jp nz,DiagTick
    endif
    ld a,(PlayState)
    ld hl,DeckState
    cp (hl)
    jr z,.menu
    ld a,1
    ld (HeaderDirty),a
    ld (ControlsDirty),a
.menu
    ld a,(MenuKind)
    or a
    jp nz,MenuTick
    ld a,(Selection)
    ld (OldSelection),a
    call Pulse_Check
    cp PS_LOADING
    jr nz,.input
    call Pulse_Sync
    call ViewKey
    jr z,.poll
    cp HK_CANCEL
    jr z,.cancel
.poll
    call Pulse_Poll
    or a
    jr nz,.update
    call Pulse_Check
    cp PS_LOADING
    ret z
    call StartTitle
    jr .update
.cancel
    call Pulse_Stop
    jr .update
.input
    call UiEvents
    ld hl,(Action)
    ld a,h
    or l
    jr z,.key
    call .run
    jr .update
.run jp (hl)
.key
    call ViewKey
    jr nz,.keyboard
    ld a,(ControlsDirty)
    or a
    jr nz,.updateScreen
    call TimelineDue
    ret z
.updateScreen
    jp Render
.keyboard
    bit 7,c
    jr z,.accept
    cp HK_UP
    jr z,.accept
    cp HK_DOWN
    ret nz
.accept
    call Key
.update
    ld hl,Error
    cp (hl)
    ld (hl),a
    jr nz,.header
    ld a,(MenuKind)
    or a
    jp nz,Render
    ld hl,Selection
    ld a,(OldSelection)
    cp (hl)
    jp nz,Render
.header
    ld a,1
    ld (HeaderDirty),a
    jp Render

; Переключатель доступен в каталоге, меню и при загрузке. Повторы игнорируем.
ViewKey
    call Pulse_Key
    ret z
    cp HK_PROFILE
    ret nz
    bit 7,c
    jr nz,.eat
    FRAME_MARK ProfIdle
    ld a,(ProfileEnabled)
    xor 1
    ld (ProfileEnabled),a
.eat
    xor a
    ret
Key
    cp HK_TRACKER
    jp z,SelectTracker
    cp HK_SCOPE
    jp z,SelectScope
    cp HK_PREVIOUS
    jp z,PreviousTrack
    cp HK_NEXT
    jp z,NextTrack
    cp HK_UP
    jp z,Previous
    cp HK_DOWN
    jp z,Next
    cp HK_ACCEPT
    jp z,Open
    cp HK_PAUSE
    jp z,Toggle
    cp HK_CANCEL
    jp z,Pulse_Stop
    cp HK_ROOT
    jp z,MountDrive
    cp HK_DRIVE                        ; D
    jp z,Drive
    cp HK_FILTER                        ; F
    jp z,FilterMenu
    cp HK_PARENT
    jp z,Parent
    xor a
    ret
PickRow
    ld a,(SV_MOUSE_ROW)
    sub FileY
    ld hl,Top
    add a,(hl)
    ld hl,Visible
    cp (hl)
    jr nc,.none
    ld hl,Selection
    cp (hl)
    jp z,Open
    ld (hl),a
.none
    xor a
    ret


Toggle
    call Pulse_Check
    cp PS_PLAYING
    jp z,Pulse_Pause
    cp PS_PAUSED
    jp z,Pulse_Resume
    jp Pulse_Play
Previous
    ld a,(Selection)
    or a
    ret z
    dec a
    ld (Selection),a
    ld hl,Top
    cp (hl)
    jr nc,.ok
    dec (hl)
.ok xor a
    ret
Next
    ld a,(Selection)
    inc a
    ld hl,Visible
    cp (hl)
    jr nc,.ok
    ld (Selection),a
    ld hl,Top
    sub (hl)
    cp FileRows
    jr c,.ok
    inc (hl)
.ok xor a
    ret

SelectDrive
    ld b,a
    ld a,(DriveNo)
    push af
    ld a,b
    ld (DriveNo),a
    call Pulse_Mount
    cp ERR_BUSY
    jr z,.restore
    pop bc
    jr ResetPath
.restore
    pop af
    ld (DriveNo),a
    ld a,ERR_BUSY
    ret
MountDrive
    ld a,(DriveNo)
    call Pulse_Mount
ResetPath
    or a
    jr nz,Refresh
    ld (PathText),a
Refresh
    ld (Error),a
    push af
    call Reindex
    pop af
    ret
Reindex
    ld a,1
    ld (ListDirty),a
    ld (HeaderDirty),a
    xor a
    ld (Selection),a
    ld (Top),a
    ld (Visible),a
    ld (Scan),a
    call Pulse_Count
    ld (Total),a
.loop
    ld a,(Total)
    ld hl,Scan
    cp (hl)
    ret z
    ld a,(hl)
    call Pulse_Entry
    ret c
    ld a,(hl)
    or a
    jr z,.take
    ld a,(Filter)
    or a
    jr z,.take
    ld a,(Scan)
    call Pulse_Type
    ld hl,Filter
    cp (hl)
    jr nz,.skip
.take
    ld hl,Visible
    ld e,(hl)
    inc (hl)
    ld d,0
    ld hl,Index
    add hl,de
    ld a,(Scan)
    ld (hl),a
.skip
    ld hl,Scan
    inc (hl)
    jr .loop
Parent
    xor a
.loop
    ld (Scan),a
    call Pulse_Entry
    jr c,.root
    ld a,(hl)
    inc hl
    or a
    jr nz,.skip
    ld a,(hl)
    inc hl
    cp '.'
    jr nz,.skip
    ld a,(hl)
    inc hl
    cp '.'
    jr nz,.skip
    ld a,(hl)
    or a
    jr z,ChangeDir
.skip
    ld a,(Scan)
    inc a
    jr .loop
.root
    jp MountDrive
ChangeDir
    call RememberPart
    ld a,(Scan)
    call Pulse_Enter
    or a
    push af
    call z,UpdatePath
    pop af
    jp Refresh
IndexAt
    ld e,a
    ld d,0
    ld hl,Index
    add hl,de
    ld a,(hl)
    ret
Open
    ld a,(Visible)
    or a
    ret z
    ld a,(Selection)
    call IndexAt
    ld (Scan),a
    call Pulse_Entry
    ld a,(hl)
    or a
    jr z,ChangeDir
    inc hl
    ld de,Pending
    ld bc,63
    ldir
    ld a,(Scan)
    call Pulse_Begin
    or a
    ret nz
    call Pulse_Check
    cp PS_LOADING
    jr nz,StartTitle
    xor a
    ret
StartTitle
    ld a,1
    ld (DeckDirty),a
    ld hl,Pending
    ld de,Title
    ld bc,63
    ldir
    jp Pulse_Play

; Рисуем только при изменении. Вызов Pulse_Entry восстанавливает окно 3.
Render
    FRAME_MARK ProfCopy
    call Pulse_Copy
    FRAME_MARK ProfFiles
    ld a,(BackPage)
    SETPAGE3 a
    ld a,(ViewDirty)
    or a
    jr z,.noClear
    xor a
    ld (ViewDirty),a
    inc a
    ld (DeckDirty),a
    xor a
    ld hl,#c000
    ld de,#c001
    ld bc,36*256-1
    ld (hl),a
    ldir
    ld hl,PanelRect
    call Pulse_Rect
    ld c,AttrPanel
    ld a,' '
    call Pulse_Fill
.noClear
    ld a,(HeaderDirty)
    or a
    jr nz,.header
    ld a,(ControlsDirty)
    or a
    call nz,Controls
    jp .rows
.header
    dec a
    ld (HeaderDirty),a
    call DrawHeader
.rows
    ld a,(ListDirty)
    or a
    jr z,.checkTop
    dec a
    ld (ListDirty),a
    jr .all
.checkTop
    ld a,(Top)
    ld hl,LastTop
    cp (hl)
    jr nz,.all
    ; DMA перенёс предыдущий кадр. Меняются только две полосы атрибутов.
    ld a,(Selection)
    ld hl,LastSelection
    cp (hl)
    jp z,.end
    ld a,(hl)
    call RowAddress
    ld l,RowColor
    ld a,(hl)
    call PaintAttr
    ld a,(Selection)
    call RowAddress
    ld a,AttrSelection
    call PaintAttr
    jp .end
.all
    call DrawRange
    ld a,(Visible)
    ld (Vsb_Total),a
    ld a,(Top)
    ld (Vsb_First),a
    call Vsb_Draw
    ld a,(Top)
    ld (Scan),a
    ld a,#c0+FileY
    ld (Line),a
.row
    ld a,(Scan)
    ld hl,Visible
    cp (hl)
    jr nc,.blank
    call IndexAt
    call Pulse_Entry
    jr c,.blank
    ld a,(Line)
    ld d,a
    ld e,RowColor
    ld a,(hl)
    inc hl
    or a
    push af
    ld a,InkFile
    jr nz,.color
    ld a,InkFolder
.color
    ld (de),a
    pop af
    call DrawFilename
    jr .attr
.blank
    ld a,(Line)
    ld d,a
    ld e,FileX
    ld b,FileWidth
    ld a,32
.space
    ld (de),a
    inc e
    djnz .space
.attr
    ld h,d
    ld l,RowColor
    ld a,(Scan)
    ld de,Visible
    ex de,hl
    cp (hl)
    ex de,hl
    jr nc,.empty
    ld de,Selection
    ex de,hl
    cp (hl)
    ex de,hl
    ld a,(hl)
    jr nz,.paint
    ld a,AttrSelection
    jr .paint
.empty
    xor a
.paint
    call PaintAttr
    ld hl,Scan
    inc (hl)
    ld hl,Line
    inc (hl)
    ld a,(hl)
    cp #c0+FileY+FileRows
    jr c,.row
.end
    ld a,(Top)
    ld (LastTop),a
    ld a,(Selection)
    ld (LastSelection),a
    SETPAGE2 PAGE_VIEW_LUT
    call DrawDeck
    call DrawLevels
    call DrawScopes
    FRAME_MARK ProfPattern
    call DrawTimeline
    RESTPAGE2
    FRAME_MARK ProfMenu
    call DrawMenu
    RESTPAGE3
    ld a,(BackPage)
    jp Pulse_Present

RowAddress
    ld hl,Top
    sub (hl)
    add a,#c0+FileY
    ld h,a
    ret
PaintAttr
    ld l,FileX
    ld (hl),' '
    cp AttrSelection
    jr nz,.normal
    ld (hl),'>'
.normal
    ld l,FileX+128
    dup FileWidth
    ld (hl),a
    inc l
    edup
    ret

ClearField
    ld (FieldRect),hl
    ld hl,FieldRect
    call Pulse_Rect
    ld a,' '
    ld c,AttrPanel
    jp Pulse_Fill
ShortStr
    ld a,(hl)
    or a
    ret z
    call PutCh
    inc hl
    djnz ShortStr
    ret
    include "src/view/diagnostic.asm"
    include "src/ts/text.asm"
    include "src/view/header.asm"
    include "src/view/filename.asm"
    include "src/view/panel.asm"
    include "src/view/levels.asm"
    include "src/view/scope.asm"
    include "src/view/spectrum.asm"
    include "src/view/timeline.asm"
    include "src/view/transport.asm"
    include "src/view/widgets.asm"
    include "src/view/skip.asm"
    include "src/view/dropdown.asm"
; Не больше 13 символов для пары. Порядок #FF / #FE.
PutPSG
    and #0f
    add a,a
    ld l,a
    ld h,0
    push de
    ld de,PSGNames
    add hl,de
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    pop de
    jp PutStr
    include "src/view/strings.inc"
    include "src/view/vars.inc"
    assert $ <= #8000
    savebin "build/view.bin",#4000,$-#4000
    org #8000
    include "src/view/tables.inc"
    assert $ <= #c000
    savebin "build/view_lut.bin",#8000,$-#8000
