; Статические поля перерисовываются только при смене трека, меню или устройства.
DrawHeader
    call ClearMenuRow
    call CardHeader
    ld hl,TrackAt
    call ClearField
    ld de,TrackAt
    ld a,(PlayState)
    or a
    jr z,.state
    cp PS_LOADING
    jr z,.state
    ld c,AttrTrackLabel
    ld hl,SongLabel
    call PutStr
    ld c,AttrTrackValue
    ld hl,Title
    ld b,SongWidth
    call ShortStr
    jr .status
.state
    ld c,AttrState
    call StateName
    ld de,TrackAt
    call PutStr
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
    ld de,ErrorAt
    ld b,60
    ld c,0
    call Spaces
    ld a,(Error)
    or a
    jr z,.path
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
    call DrawTabs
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
    ld a,(Scan)
    call Pulse_Entry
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
    ld de,TrackLine+FileX
    ld c,AttrPath
    ld b,24
    call Spaces
    ld a,(DriveNo)
    add a,a
    ld e,a
    ld d,0
    ld hl,PathNames
    add hl,de
    call IndirectHL
    ld de,TrackLine+PathTextX
    call PutStr
    ld a,FileX+24-1           ; отступ перед правой гранью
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

DrawRange
    ld de,(#c0+RangeY)*256+FileX+1
    ld c,InkFileCount
    ld b,21
    call Spaces
    ld de,(#c0+RangeY)*256+FileX+1
    ld a,(Visible)
    or a
    jr z,.first
    ld a,(Top)
    inc a
.first
    call Decimal
    ld a,'-'
    call PutCh
    ld a,(Top)
    add a,FileRows
    ld hl,Visible
    cp (hl)
    jr c,.last
    ld a,(hl)
.last
    call Decimal
    ld a,'/'
    call PutCh
    ld a,(Visible)
    jp Decimal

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
    cp GS_NEO_COMPAT
    jr nz,.trinity
    ld hl,NeoName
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
