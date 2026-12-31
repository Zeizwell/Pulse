; PAGE_VIEW_LUT. Query replies are shared, copy before the next request.
SndInfoView
    ld a,Q_SNDH_INFO
    call Pulse_Query
    or a
    ret nz
    ld de,InfoValueAt
    ld b,InfoWidth
    ld c,AttrTrackValue
    jp ShortStr
GSInfo
    cp FMT_MOD
    ret c
    cp FMT_S3M+1
    ret nc
    ld de,0
    ld bc,0
    ld a,1
    call Pulse_Query
    or a
    ret nz
    ld a,b
    cp 36
    ret nz
    inc hl
    ld a,(Format)
    cp (hl)
    ret nz
    inc hl
    ld a,(hl)
    dec a
    cp 32
    ret nc
    inc a
    ld (GSChannels),a
    ld (DriverChannels),a
    ld a,PanelW
    ld (HeaderTiles+1),a
    inc hl
    ld de,GSOrders
    ld bc,2
    ldir
    inc hl
    inc hl
    ld de,InfoBuffer
    ld bc,28
    ldir
    xor a
    ld (de),a
    ld a,(Format)
    cp FMT_XM
    jr z,.tracker
    cp FMT_S3M
    jr z,.tracker
    cp FMT_MOD
    jr nz,.title
    ld hl,InfoBuffer+25
    jr .frames
.tracker
    ld bc,0
    ld de,1
    ld a,Q_TRACKER_STATUS
    call Pulse_Query
    or a
    jr nz,.title
    ld a,b
    cp 9
    jr nz,.title
    ld de,6
    add hl,de
.frames
    ld de,ModTotal
    ld bc,3
    ldir
.title
    ld hl,InfoBuffer
    call InfoSkip
    ld de,InfoValueAt
    ld b,28
    ld c,AttrTrackValue
    jp ShortStr

GSOrderCount
    ld a,(GSChannels)
    or a
    jr z,.empty
    ld hl,(GSOrders)
    ld a,h
    or l
    jr z,.empty
GSCount
    ld a,h
    or a
    jr z,.low
    push hl
    call HexPair
    pop hl
.low
    ld a,l
    jp HexPair
GSOrderCount.empty
    ld hl,IdleHex
    jp PutStr

GSDetails
    ld a,(GSChannels)
    or a
    ret z
    xor a
    ld (GSFirst),a

    ld a,(DeckMode)
    or a
    jp nz,GSTracker
    ld hl,(GSLastPosition)
    ld e,h
    ld d,l
    ld a,(GSFirst)
    ld c,a
    ld b,0
    ld a,Q_GS_ROW
    call Pulse_Query
    or a
    ret nz
    ld a,b
    cp 4
    ret c
    push hl
    pop ix
GSReadRows
    ld l,(ix+2)
    ld h,(ix+3)
    ld (GSRows),hl
    ret
GSChannels db 0
GSOrders dw 0

GSFirst db 0

GSValid db 0
GSClock
    ld a,(SV_FRAMES)
    ld hl,GSTicks+3
    ld b,a
    sub (hl)
    ld (hl),b
    ld b,a
    ld a,(TimelineDirty)
    or a
    ret nz
    ld a,(PlayState)
    cp PS_PLAYING
    ret nz
    ld e,b
    ld d,0
    ld hl,(GSTicks)
    add hl,de
    ld (GSTicks),hl
    jr nc,.second
    ld hl,GSTicks+2
    inc (hl)
.second
    ld a,(ClockLeft)
    add a,b
    ld (ClockLeft),a
    cp 50
    ret c
    jp ClockAdvance
GSClockDraw
    ld de,TimeAt
    ld c,AttrTrackValue
    ld hl,(GSTicks)
    ld a,(GSTicks+2)
    call Clock
    ld a,(ClockRemainder)
    ld (ClockLeft),a
    ld a,'/'
    call PutCh
    ld hl,(ModTotal)
    ld a,(ModTotal+2)
    ld b,a
    or h
    or l
    ld a,b
    jp nz,Clock
.unknown
    ld hl,UnknownTime
    jp PutStr
ModTotal defs 3
GSRows dw 64
GSFill db 255
GSBar
    ld a,(GSLastPosition)
    call .scale
    ld de,(GSRows)
    call .divide
    push af
    ld a,(GSLastPosition+1)
    call .scale
    pop af
    ld e,a
    ld d,0
    add hl,de
    ld de,(GSOrders)
    call .divide
    ld hl,GSFill
    cp (hl)
    ret z
    ld (hl),a
    ld hl,ProgressAt
    ld b,ProgressWidth
.draw
    ld (hl),GLYPH_PROGRESS
    set 7,l
    ld (hl),InkRemaining
    or a
    jr z,.empty
    dec a
    ld (hl),InkProgress
.empty
    res 7,l
    inc l
    djnz .draw
    ret
.scale
    ld l,a
    ld h,high TickAdvance
    ld a,(hl)
    inc h
    ld h,(hl)
    ld l,a
    ret
.divide
    ld a,d
    or e
    ret z
    xor a
.loop
    sbc hl,de
    ret c
    inc a
    cp ProgressWidth
    ret z
    or a
    jr .loop

; Каждое чтение Pulse_Position идёт через API, без обращений вида к портам.
GSParamsRect db low ParamsAt,high ParamsAt,(low ModMeter)-(low ParamsAt),1+(high ChannelsLabelAt)-(high ParamsAt)
GSProgress
    call ModCheckNotes
    call GSClock
    ld a,(TimelineDirty)
    or a
    jr z,.query
    xor a
    ld (GSValid),a
    ld (TimelineDirty),a
    dec a
    ld (GSFill),a
    xor a
    ld hl,GSParamsRect
    call ClearPanelRect
    call GSClockDraw
.query
    ld a,(Caps)
    and CAP_GS
    ret z
    call TrackerLevels
    ld a,(GSRetry)
    or a
    jr z,.poll
    ; One missed MOD reply must not hide row zero for a full second.
    bit 1,a
    jr z,.backoff
    ld a,1
    ld (GSRetry),a
    jr .poll
.backoff
    ld a,(SV_FRAMES)
    ld hl,GSPollFrame
    sub (hl)
    cp 50
    ret c
.poll
    ld a,(SV_FRAMES)
    ld (GSPollFrame),a
    call ModPosition
    or a
    jr z,.positionOK
    cp ERR_TIMEOUT
    ret nz
    ld hl,GSRetry
    bit 0,(hl)
    ret nz
    set 0,(hl)
    ld a,(Format)
    cp FMT_MOD
    jr nz,.notice
    set 1,(hl)
.notice
    ld a,ERR_TIMEOUT
    ld (Error),a
    ld a,2                      ; recoverable position timeout
    ld (NoticeVisible),a
    ld a,(MenuKind)
    or a
    ret nz
    jp DrawNotice
.positionOK
    call ModCheckSpeed
    xor a
    ld (GSRetry),a
    ld a,(GSValid)
    or a
    jr z,.changed
    ld hl,(GSLastPosition)
    sbc hl,bc
    jr nz,.moved
    ld hl,(GSLastPosition+2)
    sbc hl,de
    ret z
    jr .changed
.moved
    ld a,(GSLastPosition+1)
    cp b
    jr nz,.changed
    ld hl,(GSLastPosition+2)
    sbc hl,de
    jr nz,.changed
    ld (GSLastPosition),bc
    call GSDetails
    jp GSBar
.changed
    ld (GSLastPosition),bc
    ld (GSLastPosition+2),de
    ld a,1
    ld (TimelineVisible),a
    ld (GSValid),a
    call GSDetails
    call GSBar
    ld de,ParamsAt
    ld hl,GSSizeLabel
    ld c,AttrTrackLabel
    call PutStr
    call GSSize
    ld de,PatternLabelAt
    ld hl,GSPositionLabel
    ld c,AttrTrackLabel
    call PutStr
    ld de,PatternValueAt
    ld a,(GSLastPosition+1)
    inc a
    ld c,AttrTrackValue
    call HexPair
    ld de,GSLenAt
    ld hl,GSLenLabel
    ld c,AttrTrackLabel
    call PutStr
    ld de,GSLenValueAt
    ld c,AttrTrackValue
    call GSOrderCount
    ld de,SpeedLabelAt
    ld hl,SpeedLabel
    ld c,AttrTrackLabel
    call PutStr
    ld de,SpeedValueAt
    ld a,(GSLastPosition+3)
    ld c,AttrTrackValue
    call HexPair
    ld de,ChannelsLabelAt
    ld hl,GSChannelsLabel
    ld c,AttrTrackLabel
    call PutStr
    ld de,ChannelsValueAt
    ld a,(GSChannels)
    ld c,AttrTrackValue
    jp TwoDigits

SndProgress
    ld a,Q_SNDH_STATUS
    call Pulse_Query
    or a
    ret nz
    push hl
    ld a,(TimelineDirty)
    or a
    jr z,.values
    xor a
    ld (TimelineDirty),a
    ld (SndClockValid),a
    call ClearParams
    ld a,1
    ld (TimelineVisible),a
    ld de,ParamsAt
    ld hl,.song
    ld c,AttrTrackLabel
    call PutStr
.values
    pop ix
    ld a,(ix+SND_REGS+14)
    cp 'Y'
    jr nz,.songInfo
    ld a,(ix+SND_REGS+15)
    cp 'M'
    jr nz,.songInfo
    push ix
    push ix
    pop hl
    ld de,SND_REGS
    add hl,de
    ld de,SndAY+AyRegs-AyData
    ld bc,14
    ldir
    ld a,(ix+SND_FRAME)
    ld (SndAY+AyTicks-AyData),a
    ld e,(ix+SND_REGS+13)
    ld d,0
    ld hl,SndAY
    ld (hl),1
    call DrawAYSnapshot
    pop ix
.songInfo
    ld de,OrderValueAt
    ld c,AttrTrackValue
    ld a,(ix+SND_SONG)
    call TwoOrThree
    ld a,'/'
    call PutCh
    ld a,(ix+SND_COUNT)
    call TwoOrThree
    ld de,PatternLabelAt
    ld hl,.load
    ld c,AttrTrackLabel
    call PutStr
    ld de,PatternValueAt
    ld l,(ix+SND_LOAD)
    ld h,(ix+SND_LOAD+1)
    call .percent
    ld de,SpeedLabelAt
    ld hl,.peak
    ld c,AttrTrackLabel
    call PutStr
    ld de,SpeedValueAt
    ld l,(ix+SND_PEAK)
    ld h,(ix+SND_PEAK+1)
    call .percent
.timeline
    ; Align the two 50 Hz counters with the shared clock renderer.
    push ix
    pop iy
    ld de,SND_LENGTH-T_TICKS
    add iy,de
    ld de,SND_FRAME-R_TIME
    add ix,de
    ld a,(SndClockValid)
    or a
    jr z,.sync
    ld l,(ix+R_TIME)
    ld h,(ix+R_TIME+1)
    ld de,(LastTime)
    or a
    sbc hl,de
    ld a,h
    or a
    jr nz,.sync
    ld a,l
    cp 50
    jp c,TickTime
.sync
    ld a,1
    ld (SndClockValid),a
    jp TimelineClock
.song db "Song",0
.load db "Load",0
.peak db "Peak",0
.percent
    ; 200 us is 1% of the 20 ms frame budget.
    ld bc,-200
    ld a,-1
.next
    inc a
    add hl,bc
    jr nc,.print
    cp 255
    jr nz,.next
.print
    ld c,AttrTrackValue
    call TwoOrThree
    ld a,'%'
    jp PutCh

SndClockValid db 0

    include "src/view/gs_tracker.asm"
