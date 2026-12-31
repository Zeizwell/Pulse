; MOD names: two columns of eight per page.
ModNameAt
    dec a
    ld e,4
    bit 3,a
    jr z,.left
    ld e,35
.left
    and 7
    add a,high PatternAt+13
    ld d,a
    ret

ModMeter equ TextBase+8*TextStride+PanelW-PanelPad-TRACKER_BANDS
    assert low ModMeter+TRACKER_BANDS <= BandInputSize
TrackerMeterInit
    ld de,ModMeter
    ld hl,BandColors
    dup 4
    ld b,TRACKER_BANDS
    ld c,(hl)
    call Spaces
    inc hl
    inc d
    ld e,low ModMeter
    edup
    ret
ModNames
    ld hl,PatternAt+11*TextStride
    ld de,PatternAt+11*TextStride+1
    ld bc,PatternWidth-1
    ld (hl),32
    ldir
    xor a
    ld hl,ModActive
    ld b,4
.zero
    ld (hl),a
    inc hl
    djnz .zero
    ld (ModPage),a
ModPageDraw
    xor a
    ld (ModPageDirty),a
    ld a,(ModPage)
    inc a
.next
    ld (ModIndex),a
    push af
    call ModNameAt
    ld b,25
    ld c,AttrWave
    call Spaces
    pop af
    cp 32
    jr z,.tint
    push af
    call ModNameAt
    pop af
    push af
    ld c,AttrWave
    call HexPair
    inc e
    push de
    ld a,(ModIndex)
    ld e,a
    ld d,0
    ld bc,0
    ld a,2
    call Pulse_Query
    pop de
    or a
    jr nz,.skip
    ld a,b
    cp 31
    jr nz,.skip
    inc hl
    inc hl
    ld b,22
    ld c,AttrWave
.char
    ld a,(hl)
    or a
    jr z,.pad
    cp 33
    jr nc,.print
    ld a,46
.print
    call PutCh
    inc hl
    djnz .char
    jr .skip
.pad
    ld a,46
    call PutCh
    djnz .pad
.skip
    pop af
    cp 16
    jr z,.tint
    inc a
    jr .next
.tint
    ld hl,ModActive
    ld b,4
.active
    ld a,(hl)
    ld c,InkMeterOn
    call ModTint
    inc hl
    djnz .active
    ret
ModIndex db 0

; Highlight instrument events on the current row. IX points past its cells.
ModHighlight
    ld hl,ModActive
    ld b,4
.old
    ld a,(hl)
    ld c,AttrWave
    call ModTint
    inc hl
    djnz .old
    ld hl,ModActive
    ld b,4
.new
    ld a,(ix-19)
    ld (hl),a
    ld c,InkMeterOn
    call ModTint
    ld de,5
    add ix,de
    inc hl
    djnz .new
    ret
ModTint
    or a
    ret z
    cp 32
    ret nc
    ld d,a
    ld a,(ModPage)
    ld e,a
    ld a,d
    sub e
    dec a
    cp 16
    ret nc
    ld a,d
    call ModNameAt
    set 7,e
    push bc
    ld b,25
    ld a,c
.loop
    ld (de),a
    inc e
    djnz .loop
    pop bc
    ret
ModActive ds 4

ModPosition
    ld a,(ModSampleValid)
    or a
    jp z,Pulse_Position
    xor a
    ld (ModSampleValid),a
    ld bc,(ModSampleRow)
    ld de,(ModSampleSpeed)
    ld a,(ModSampleError)
    ret

; MOD speed changes on row boundaries. The driver and menus only need #61.
ModCheckSpeed
    ld a,(Format)
    cp FMT_MOD
    ret nz
    ld a,(PlayState)
    cp PS_PLAYING
    ret nz
    ld a,d
    or a
    jr z,.read
    ld hl,(GSLastPosition)
    sbc hl,bc
    ret z
.read
    push bc
    push de
    ld a,Q_MOD_SPEED
    call Pulse_Query
    pop de
    pop bc
    ret nz
    inc hl
    ld d,(hl)
    ret

ModCheckNotes
    ld a,(Format)
    cp FMT_MOD
    ret nz
    ld a,(DeckMode)
    or a
    ret z
    ld a,(PlayState)
    cp PS_PLAYING
    ret nz
    ld a,Q_MOD_NOTES
    jp Pulse_Query

TrackerLevels
    ld a,(DeckMode)
    or a
    ret z
    ld a,(PlayState)
    cp PS_PLAYING
    ret nz
    ld a,(Format)
    cp FMT_MOD
    jr z,ModLevels
    ld a,(TrackerLevelsBufReady)
    or a
    jr z,TrackerMeterDraw
    xor a
    ld (TrackerLevelsBufReady),a
    ld hl,TrackerLevelsBuf
    ld de,BandInput+low ModMeter
    ld bc,TRACKER_BANDS
    ldir
    jr TrackerMeterDraw
ModLevels
    ld a,Q_MOD_VOLUMES
    call Pulse_Query
    ; Both checks own their errors. Read the last complete samples locally.
    ld de,0
    ld bc,0
    ld a,Q_LEVELS
    call Pulse_Query
    or a
    ret nz
    ld a,b
    cp 30
    ret nz
    ld de,6
    add hl,de
    ld b,4
    jp ModBands

; Two semitones per band. Keep the loudest voice, scale 0..64 to 0..24.
ModBands
.next
    ld a,(hl)
    inc hl
    sub 36
    cp 48
    jr nc,.skip
    srl a
    add a,low ModMeter
    ld e,a
    ld d,high BandInput
    ld a,(hl)
    cp 65
    jr nc,.skip
    ld c,a
    add a,a
    add a,c
    add a,7
    srl a
    srl a
    srl a
    ld c,a
    ld a,(de)
    cp c
    jr nc,.skip
    ld a,c
    ld (de),a
.skip
    inc hl
    djnz .next
TrackerMeterDraw
    ld de,ModMeter+3*TextStride
    ld a,low ModMeter+TRACKER_BANDS
    jp SpectrumWidth
