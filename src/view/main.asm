; Сменная страница #04. Входы и имена ядра только из sdk/pulse.inc.
    device ZXSPECTRUM128
    include "src/ts/tsconfig.asm"
    include "sdk/pulse.inc"
    include "src/themes/active.inc"
    include "src/ts/input.inc"
    include "src/view/hotkeys.inc"
    include "src/ts/ui.inc"
    include "src/ts/paging.inc"
    include "src/layout.inc"
    include "src/memory.inc"
    org ViewBase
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
    ld hl,(CurrentItem)
    ld (OldSelection),hl
    call Pulse_Check
    cp PS_READY
    jr nz,.loading
    ld a,(AdvanceArmed)
    or a
    jr z,.input
    ; CommitEnd enters READY, as does explicit Stop. Only the former
    ; increments the plugin counter. Consume the event once per play.
    xor a
    ld (AdvanceArmed),a
    ld de,0
    call Pulse_CheckEnd
    jr nz,.input
    ld a,b
    and TRACK_END
    jr z,.input
    ld hl,(PlayingItem)
    ld bc,1
    call FindFrom
    jp .update
.loading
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
    ld hl,(CurrentItem)
    ld de,(OldSelection)
    or a
    sbc hl,de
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
    cp HK_SETUP
    jp z,SetupOpen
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
    cp #54                      ; [
    jr z,.prevSong
    cp #5b                      ; ]
    jr nz,.done
    ld e,1
    jr .song
.prevSong
    ld e,-1
.song
    ld a,(Format)
    cp FMT_SNDH
    jr nz,.done
    ld a,1
    ld (HeaderDirty),a
    ld a,Q_SNDH_STEP
    jp Pulse_Query
.done
    xor a
    ret
PickRow
    ld a,(SV_MOUSE_ROW)
    sub FileY
    ld e,a
    ld d,0
    ld hl,(ListTop)
    add hl,de
    call InList
    jr nc,.none
    ld de,(CurrentItem)
    or a
    sbc hl,de
    jr nz,.select
    ex de,hl
    ; The first row is selected on entry. Do not let the second click
    ; land in the newly opened parent and launch its first item.
    call Pulse_Index16
    call Pulse_Entry16
    jr c,.none
    ld a,(hl)
    or a
    jp nz,Open
    inc hl
    ld a,(hl)
    cp '.'
    jp nz,Open
    inc hl
    ld a,(hl)
    cp '.'
    jp nz,Open
    inc hl
    ld a,(hl)
    or a
    jp nz,Open
    ld a,(ParentDouble)
    or a
    jp nz,Parent
    ret
.select
    add hl,de
    ld (CurrentItem),hl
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
    ld hl,(CurrentItem)
    dec hl
    jr SelectItem
Next
    ld hl,(CurrentItem)
    inc hl
SelectItem
    call InList
    jr nc,.ok
    ld (CurrentItem),hl
    ld de,(ListTop)
    or a
    sbc hl,de
    jr c,.first
    ld de,FileRows
    sbc hl,de
    jr c,.ok
    ld hl,(CurrentItem)
    ld de,FileRows-1
    or a
    sbc hl,de
    jr .scroll
.first
    ld hl,(CurrentItem)
.scroll
    ld (ListTop),hl
.ok xor a
    ret
; Carry if HL is a valid row. Keep the original index.
InList
    push hl
    ld de,(Visible)
    or a
    sbc hl,de
    pop hl
    ret

; Above 255 rows the thumb is one cell. Scale the 16-bit position
; by accumulating the remainder once per cell, never per file.
DirectoryScroll
    ld hl,(Visible)
    ld a,h
    or a
    jr nz,.large
    ld a,l
    ld (Vsb_Total),a
    ld a,(ListTop)
    ld (Vsb_First),a
    jp Vsb_Draw
.large
    ld de,FileRows
    or a
    sbc hl,de
    ex de,hl
    ld a,(Vsb_H)
    sub 2
    ld (Vsb_T),a
    dec a
    ld b,a
    ld hl,0
    ld c,0
.loop
    push bc
    ld bc,(ListTop)
    add hl,bc
    pop bc
    or a
    sbc hl,de
    jr nc,.step
    add hl,de
    jr .next
.step
    inc c
.next
    djnz .loop
    ld a,c
    ld (Vsb_Pos),a
    ld a,1
    ld (Vsb_Len),a
    jp Vsb_Paint

SelectDrive
    ld b,a
    ld a,(DriveNo)
    push af
    ld a,b
    ld (DriveNo),a
    call Pulse_Mount
    cp ERR_BUSY
    jr z,.restore
    cp ERR_DISK
    jr z,.failed
    pop bc
    jr ResetPath
.failed
    ; BIND replaced the FAT context. Reopen the previous root so the
    ; file list, drive label and active sector callbacks agree.
    pop bc
    ld a,(DriveNo)
    cp b
    ld a,ERR_DISK
    jr z,ResetPath
    ld hl,(DiskStage)
    push hl
    ld a,b
    ld (DriveNo),a
    call Pulse_Mount
    pop hl
    ld (DiskStage),hl
    xor a
    ld (PathText),a
    ld a,ERR_DISK
    jr Refresh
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
    ; Visible positions are valid only in the list that started playback.
    xor a
    ld (AdvanceArmed),a
    ld a,1
    ld (ListDirty),a
    ld (HeaderDirty),a
    ld hl,0
    ld (CurrentItem),hl
    ld (ListTop),hl
    ld a,(Filter)
    call Pulse_Filter16
    ld (Visible),hl
    ret
Parent
    ld a,(PathText)
    or a
    jp z,MountDrive
    ld hl,0
.loop
    ld (Scan),hl
    call Pulse_Entry16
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
    ld hl,(Scan)
    inc hl
    jr .loop
.root
    jp MountDrive
ChangeDir
    call RememberPart
    ld hl,(Scan)
    call Pulse_Enter16
    or a
    push af
    call z,UpdatePath
    pop af
    jp Refresh
Open
    ld hl,(CurrentItem)
    call Pulse_Index16
    jr c,.empty
    ld (Scan),hl
    call Pulse_Entry16
    jr c,.empty
    ld a,(hl)
    or a
    jr z,ChangeDir
    inc hl
    ld de,Pending
    ld bc,62
    ldir
    xor a
    ld (AdvanceArmed),a
    ld hl,(Scan)
    call Pulse_Begin16
    or a
    ret nz
    call Pulse_Check
    cp PS_LOADING
    jr nz,StartTitle
.empty
    xor a
    ret
StartTitle
    ld a,1
    ld (DeckDirty),a
    ld hl,Pending
    ld de,Title
    ld bc,63
    ldir
    call Pulse_Play
    or a
    ret nz
    ld hl,(CurrentItem)
    ld (PlayingItem),hl
    ld a,1
    ld (AdvanceArmed),a
    xor a
    ret

; Рисуем только при изменении. Вызов Pulse_Entry восстанавливает окно 3.
Render
    ; Low-byte mirrors retained for ABI v3.
    ld a,(CurrentItem)
    ld (Selection),a
    ld a,(ListTop)
    ld (Top),a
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
    ld hl,TextBase
    ld de,TextBase+1
    ld bc,TextBytes-1
    ld (hl),a
    ldir
    ld hl,LogoRect
    call Pulse_Rect
    ld c,AttrPanel
    ld a,32
    call Pulse_Fill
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
    ld hl,(ListTop)
    ld de,(LastTop)
    or a
    sbc hl,de
    jr nz,.all
    ld hl,(CurrentItem)
    ld de,(LastSelection)
    sbc hl,de
    jp z,.end
    ld a,(Visible+1)
    or a
    call nz,DrawRange
    ld a,(LastSelection)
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
    ld hl,0
    ld (WaveCache),hl
    call DrawRange
    call DirectoryScroll
    ld hl,(ListTop)
    ld (Scan),hl
    ld a,FileStartH
    ld (Line),a
.row
    ld hl,(Scan)
    call Pulse_Index16
    jr c,.blank
    call Pulse_Entry16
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
    ld hl,(Scan)
    call InList
    jr nc,.empty
    ld de,(CurrentItem)
    or a
    sbc hl,de
    ld a,(Line)
    ld h,a
    ld l,RowColor
    ld a,(hl)
    jr nz,.paint
    ld a,AttrSelection
    jr .paint
.empty
    ld a,(Line)
    ld h,a
    ld a,InsetPaper
.paint
    call PaintAttr
    ld hl,(Scan)
    inc hl
    ld (Scan),hl
    ld hl,Line
    inc (hl)
    ld a,(hl)
    cp FileLimitH
    jr c,.row
.end
    ld hl,(ListTop)
    ld (LastTop),hl
    ld hl,(CurrentItem)
    ld (LastSelection),hl
    SETPAGE2 PAGE_VIEW_LUT
    call DrawDeck
    call DrawLevels
    FRAME_MARK ProfPattern
    call DrawTimeline
    ld a,(MenuKind)
    cp SetupKind
    call z,DrawSetup
    RESTPAGE2
    FRAME_MARK ProfMenu
    call DrawMenu
    call DrawScopes
    RESTPAGE3
    ld a,(BackPage)
    jp Pulse_Present

RowAddress
    ld hl,Top
    sub (hl)
    add a,FileStartH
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
    jr ClearPanelRect
ClearParams
    ld hl,ParamsRect
ClearPanelRect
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
    include "src/view/panel_edges.asm"
    include "src/view/vars.inc"
    include "src/view/scope_edges.asm"
    assert $ <= ViewLutBase
    savebin "build/view.bin",ViewBase,$-ViewBase
    org ViewLutBase
    include "src/view/tables.inc"
    include "src/view/settings.asm"
    include "src/view/load_error.asm"
    include "src/view/track_info.asm"
    include "src/view/gs_info.asm"
    assert $ <= ViewWindow3
    savebin "build/view_lut.bin",ViewLutBase,$-ViewLutBase

    org ViewLutBase
    include "src/view/spectrum_pitch.inc"
    assert $ == ViewWindow3
    savebin "build/spectrum.bin",ViewLutBase,$-ViewLutBase
