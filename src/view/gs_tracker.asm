; MOD names are queried once when the viewport is initialized.
GSHistory db 0
GSHistoryPos dw 0
GSStride db 5
TrackerPageWidth equ (PatternWidth-2)/3
TrackerNoteCount db 0
TrackerGap db 0
GSTracker
    ld a,(GSHistory)
    or a
    jr z,.init
    ld hl,(GSHistoryPos)
    ld de,(GSLastPosition)
    sbc hl,de
    ret z
    jp .begin
.init
    xor a
    ld (TrackerNoteCount),a
    ld (TrackerGap),a
    ld a,(GSChannels)
    cp 13
    jr c,.normal
    ld hl,TrackerPage
    sub (hl)
    cp TrackerPageWidth+1
    jr c,.count
    ld a,TrackerPageWidth
.count
    ld (TrackerNoteCount),a
    cp (PatternWidth-2)/4+1
    jr nc,.notesPaint
    ld a,1
    ld (TrackerGap),a
.notesPaint
    ld hl,TrackerNoteColors
    call TrackerPaint
    call ChannelSurface
    ld de,DeckAt+2
    ld a,(TrackerPage)
    ld b,a
.notesHeader
    inc b
    ld a,b
    ld c,InkChannelName
    call TwoDigits
    inc e
    ld a,(TrackerGap)
    add a,e
    ld e,a
    ld a,(TrackerNoteCount)
    ld hl,TrackerPage
    add a,(hl)
    cp b
    jr nz,.notesHeader
    jp .begin
.normal
    ld a,(GSChannels)
    cp 4
    ld hl,GSFourColors
    jr z,.paint
    cp 7
    ld hl,GSWideColors
    jr c,.paint
    cp (PatternWidth-2)/6+1
    ld hl,GSCompactColors
    jr nc,.paint
    ld a,1
    ld (TrackerGap),a
    ld hl,GSSpacedColors
.paint
    call TrackerPaint
    ld a,(Format)
    cp FMT_MOD
    call z,ModNames
    call ChannelSurface
    ld a,(GSChannels)
    ld de,DeckAt+8
    ld l,15
    cp 4
    jr z,.layout
    ld e,low DeckAt+5
    ld l,10
    cp 7
    jr c,.layout
    ld e,low DeckAt+3
    ld a,(TrackerGap)
    add a,5
    ld l,a
.layout
    ld b,0
.header
    inc b
    push hl
    ld a,b
    ld c,InkChannelName
    call TwoDigits
    pop hl
    ld a,(GSChannels)
    cp b
    jr z,.begin
    ld a,e
    sub 2
    add a,l
    ld e,a
    ld a,b
    cp 12
    jr c,.header
.begin
    ld a,(TrackerNoteCount)
    or a
    jr z,.buffer
    ld a,(TrackerPage)
    ld (GSFirst),a
.buffer
    ld hl,GSBuffer
    ld (GSNext),hl
.fetch
    ld hl,(GSLastPosition)
    ld e,h
    ld d,l
    ld a,(GSFirst)
    ld c,a
    ld a,(GSChannels)
    cp 7
    ld b,5
    jr c,.request
    ld b,2
.request
    ld a,Q_GS_ROW
    call Pulse_Query
    or a
    jr nz,.retry
    ld a,b
    cp 24
    jr z,.full
    cp 64
    jr z,.full
    cp 28
    jr nz,.retry
    ld a,2
    jr .stride
.retry
    xor a
    ld (GSValid),a
    ret
.full
    ld a,5
.stride
    ld (GSStride),a
    ld a,(GSChannels)
    cp 13
    jr c,.single
    ; Gather all groups before modifying the visible history.
    ld (GSReply),hl
    ld de,(GSNext)
    ld c,b
    ld b,0
    inc hl
    inc hl
    inc hl
    inc hl
    dec c
    dec c
    dec c
    dec c
    ldir
    ld (GSNext),de
    ld a,(GSFirst)
    add a,12
    ld (GSFirst),a
    ; Each packet covers 12 channels. Fetch a second only on a wide first page.
    ld hl,TrackerPage
    sub (hl)
    ld hl,TrackerNoteCount
    cp (hl)
    jr c,.fetch
.gathered
    xor a
    ld (GSFirst),a
    ld ix,(GSReply)
    call GSReadRows
    ld ix,GSBuffer
    jr .shift
.single
    push hl
    pop ix
    call GSReadRows
    ld de,4
    add ix,de
.shift
    ld b,1
    ld c,HistoryRows
    ld a,(Format)
    cp FMT_MOD
    jr nz,.scroll
    ld c,11
.scroll
    ld a,b
    push ix
    push bc
    call ShiftCount
    pop bc
    pop ix
    ld a,high PatternAt+1
    add a,c
    sub b
    ld d,a
    ld e,low CurrentAt
    ld a,(GSLastPosition)
    call .hex
    ld a,(GSChannels)
    cp 4
    jr nz,.line
    inc e
.line
    ld a,(TrackerNoteCount)
    or a
    jr z,.cell
    ld b,a
.note
    ld l,(ix+0)
    ld h,high Note_T
    dup 3
    ld a,(hl)
    ld (de),a
    inc e
    inc h
    edup
    ld a,(TrackerGap)
    add a,e
    ld e,a
    ld a,(GSStride)
    push de
    ld e,a
    ld d,0
    add ix,de
    pop de
    djnz .note
    jp .done
.cell
    ld l,(ix+0)
    ld h,high Note_T

    dup 3
    ld a,(hl)
    ld (de),a
    inc e
    inc h
    edup

    ld a,(GSChannels)
    cp 4
    jr nz,.instrument
    inc e
.instrument
    ld a,(ix+1)
    or a
    jr z,.blank
    call .hex
    jr .effect
.blank
    ld a,'.'
    ld (de),a
    inc e
    ld (de),a
    inc e
.effect
    ld a,(GSChannels)
    cp 7
    jr nc,.advance
    cp 4
    jr nz,.fx
    inc e
.fx
    ld a,(Format)
    cp FMT_MOD
    jr nz,.wideFx
    ld l,(ix+3)
    ld h,high Hex_T+1
    call .lowDigit
    ld a,(ix+4)
    call .hex
    ld a,32
    ld (de),a
    inc e
    jr .fxDone
.wideFx
    ld a,(ix+3)
    call .hex
    ld a,(ix+4)
    call .hex
.fxDone
    inc e
.advance
    ld a,(GSStride)
    ld l,a
    ld h,0
    push de
    ex de,hl
    add ix,de
    pop de
    ld hl,GSFirst
    inc (hl)
    ld a,(GSChannels)
    cp (hl)
    jr z,.done
    cp 4
    jr nz,.nextCell
    inc e
    inc e
    inc e
.nextCell
    ld a,(TrackerGap)
    add a,e
    ld e,a
    jp .cell
.done
    ; A partial last group must not inherit cells from the preceding group.
    ld a,low CurrentAt+PatternWidth
    sub e
    jr z,.save
    ld b,a
    ; TrackerPaint already set the attributes. Clear glyphs only.
    ld a,32
.clearTail
    ld (de),a
    inc e
    djnz .clearTail
.save
    ld hl,(GSLastPosition)
    ld (GSHistoryPos),hl
    ld a,1
    ld (GSHistory),a
    ld a,(Format)
    cp FMT_MOD
    ret nz
    jp ModHighlight

.hex
    ld l,a
    ld h,high Hex_T
    ld a,(hl)
    ld (de),a
    inc e
    inc h
.lowDigit
    ld a,(hl)
    ld (de),a
    inc e
    ret
GSFourColors
    db AttrRowNumber,AttrRowNumber,InkHistory
    dup 4
    db AttrNote,AttrNote,AttrNote,InkHistory,AttrChannelData,AttrChannelData,InkHistory
    db InkHistory,InkHistory,InkHistory,InkHistory
    db InkHistory,InkHistory,InkHistory,InkHistory
    edup
    assert $-GSFourColors == PatternWidth+1
GSWideColors
    db AttrRowNumber,AttrRowNumber
    dup 6
    db AttrNote,AttrNote,AttrNote,AttrChannelData,AttrChannelData,InkHistory,InkHistory,InkHistory,InkHistory,InkHistory
    edup
GSCompactColors
    db AttrRowNumber,AttrRowNumber
    dup 12
    db AttrNote,AttrNote,AttrNote,AttrChannelData,AttrChannelData
    edup
GSSpacedColors
    db AttrRowNumber,AttrRowNumber
    dup 10
    db AttrNote,AttrNote,AttrNote,AttrChannelData,AttrChannelData,InkHistory
    edup
TrackerNoteColors
    db AttrRowNumber,AttrRowNumber
    defs PatternWidth-2,AttrNote
GSNext dw 0
GSReply dw 0
GSBuffer ds 2*12*5
    include "src/view/mod_names.asm"
