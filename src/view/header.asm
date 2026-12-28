; Статические поля не зависят от тиков плеера.
DrawHeader
    call CardHeader
    SETPAGE2 PAGE_VIEW_LUT
    call DrawTrackInfo
    RESTPAGE2
.status
    ld de,StateAt
    ld c,AttrTransport
    ld a,(PlayState)
    cp PS_READY
    jr nz,.pause
    ld a,#fe
    call PutCh
    jr .ready
.pause
    cp PS_PAUSED
    jr nz,.ready
    ld a,PauseGlyph
    call PutCh
.ready
    ld de,ErrorAt-2
    ld b,PanelW
    ld c,InsetPaper
    call Spaces
    ld a,(Error)
    or a
    jr z,.path
    cp ERR_DISK
    jr nz,.format
    ld a,(Source)
    cp 2
    jr nc,.generic
    ld a,(DiskStage)
    dec a
    cp 5
    jr nc,.generic
    add a,a
    ld e,a
    ld d,0
    ld hl,DiskMessages
    add hl,de
    call IndirectHL
    ld de,ErrorAt
    ld c,InkError
    call PutStr
    SETPAGE2 PAGE_VIEW_LUT
    ld a,(DiskCode)
    call HexPair
    RESTPAGE2
    jr .path
.generic
    ld a,ERR_DISK
    jr .message
.format
    cp ERR_FORMAT
    jr nz,.message
    SETPAGE2 PAGE_VIEW_LUT
    call FormatMessage
    RESTPAGE2
    jr .path
.message
    add a,a
    ld e,a
    ld d,0
    ld hl,Messages
    add hl,de
    call IndirectHL
    ld de,ErrorAt
    ld c,InkError
    call PutStr
.path
    call DrawPath

    ld a,1
    ld (TimelineVisible),a
    ld (TimelineDirty),a
    jp Controls

StateName
    add a,a
    ld e,a
    ld d,0
    ld hl,States
    add hl,de
IndirectHL
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    ret
Spaces
    ld a,' '
    call PutCh
    djnz Spaces
    ret

; Имя берём до Pulse_Enter, после перехода EntryBuf уже другой.
RememberPart
    ld hl,(Scan)
    call Pulse_Entry16
    ret c
    inc hl
    ld de,PathPart
    ld bc,63
    ldir
    ret
UpdatePath
    ld hl,PathText
    ld bc,256
    xor a
    cpir
    dec hl
    ld a,(PathPart)
    cp '.'
    jr nz,.append
    ld a,(PathPart+1)
    or a
    ret z
    cp '.'
    jr nz,.append
    ld a,(PathPart+2)
    or a
    jr nz,.append
    ld de,PathText
    or a
    sbc hl,de
    ret z
    dec hl
    add hl,de
.back
    ld (hl),0
    or a
    sbc hl,de
    ret z
    add hl,de
    dec hl
    ld a,(hl)
    cp '/'
    jr nz,.back
    ret
.append
    ; Оставляем место под нуль даже на длинном пути.
    ld a,c
    cp 64
    jr nc,.fits
    ld hl,PathText
    ld (hl),'~'
    inc hl
    ld (hl),'/'
    inc hl
    ld bc,253
.fits
    ld de,PathPart
.loop
    ld a,b
    or c
    ret z
    ld a,(de)
    or a
    jr z,.slash
    ld (hl),a
    inc hl
    inc de
    dec bc
    jr .loop
.slash
    ld (hl),'/'
    inc hl
    ld (hl),0
    ret

DrawPath
    ld de,PathAt
    ld c,AttrPath
    ld b,PathWidth
    call Spaces
    ld a,(DriveNo)
    add a,a
    ld e,a
    ld d,0
    ld hl,PathNames
    add hl,de
    call IndirectHL
    ld de,PathTextAt
    call PutStr
    ld a,PathRight           ; отступ перед правой гранью
    sub e
    ld b,a
    ld hl,PathText
    push bc
    push de
    ld bc,256
    xor a
    cpir
    dec hl
    pop de
    pop bc
    push de
    ld e,b
    ld d,0
    or a
    sbc hl,de
    ld de,PathText
    or a
    sbc hl,de
    jr nc,.tail
    ld hl,0
.tail
    add hl,de
    pop de
    jp ShortStr

SetupLabel db " Setup ",0
DrawRange
    ld hl,SetupLabel
    ld de,SetupAt
    ld c,AttrActive
    call PutStr
    ld de,RangeAt
    ld c,InkFileCount
    ld b,RangeWidth
    call Spaces
    ld de,RangeAt
    ld hl,(Visible)
    ld a,h
    or a
    jr nz,.large
    ld a,l
    or a
    jr z,.first
    ld a,(ListTop)
    inc a
.first
    call Decimal
    ld a,'-'
    call PutCh
    ld hl,(ListTop)
    ld a,l
    add a,FileRows
    jr c,.limit
    ld hl,Visible
    cp (hl)
    jr c,.last
.limit
    ld a,(Visible)
.last
    call Decimal
    ld a,'/'
    call PutCh
    ld a,(Visible)
    jp Decimal
.large
    ; Keep room for Setup. Display current row / total for long lists.
    ld hl,(CurrentItem)
    inc hl
    call DirectoryNumber
    ld a,'/'
    call PutCh
    ld hl,(Visible)
DirectoryNumber
    push bc
    ld bc,-10000
    add hl,bc
    jr nc,.short
    ld a,'1'
    call PutCh
    jr .digits
.short
    or a
    sbc hl,bc
.digits
    ld bc,-1000
    call .digit
    ld bc,-100
    call .digit
    pop bc
    ld a,l
    jp TwoDigits
.digit
    ld a,'0'-1
.sub
    inc a
    add hl,bc
    jr c,.sub
    or a
    sbc hl,bc
    push bc
    ld c,InkFileCount
    call PutCh
    pop bc
    ret

; Статус из снимка детектора. Маска FX принадлежит AY, даже при другом GS.
CardHeader
    ; GS_Ver используется в диагностике. Номер обновления не форматируем как релиз.
    ld de,GsInfoAt
    ld c,InkTitleLabel
    ld hl,GsCaption
    call PutStr
    ld hl,ClassicName
    ld a,(GS_Kind)
    or a
    jr nz,.present
    ld hl,NoGsLabel
.present
    cp GS_CLASSIC
    jr nz,.trinity
    ld a,(GS_RomText)
    or a
    jr z,.name
    ld hl,GS_RomText
    jr .name
.trinity
    cp GS_TRINITY
    jr nz,.name
    ld hl,TrinityName
.name
    ld c,InkTitleInfo
    call PutStr
    ld de,ChipInfoAt
    ld c,InkTitleLabel
    ld hl,ChipCaption
    call PutStr
    ld c,InkTitleInfo
    ld a,(Caps)
    bit 4,a
    ld hl,ChipAbsent
    jr z,.mode
    ld hl,ChipSingle
    bit 5,a
    jr z,.mode
    ld hl,ChipDual
.mode
    call PutStr
    ld a,(AY_FX_Mask)
    and 3
    ld c,InkTitleInfo
    add a,a
    ld l,a
    ld h,0
    push de
    ld de,FXNames
    add hl,de
    pop de
    call IndirectHL
    call PutStr
    ld a,(GS_Kind)
    or a
    ret z
    ld de,RamInfoAt
    ld c,InkTitleLabel
    ld hl,RamLabel
    call PutStr
    ld hl,GS_Total
    ld a,(GS_MemFlags)
    bit 0,a
    ld c,InkTitleInfo
    jp MemoryText
