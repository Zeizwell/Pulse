; Preserve transport and elapsed time without polling the hidden visualizers.
DriverTimer
    ld a,(PlayState)
    ld (DeckState),a
    cp PS_PLAYING
    jr c,.idle
    call Pulse_Track
    or a
    jr nz,.digital
    push hl
    pop iy
    ld ix,(LiveRow)
    ld a,(TimelineDirty)
    or a
    jp z,TickTime
    xor a
    ld (TimelineDirty),a
    jp TimelineClock
.idle
    ld a,(TimelineDirty)
    or a
    ret z
    xor a
    ld (TimelineDirty),a
    ld de,TimeAt
    ld c,AttrTrackValue
    ld hl,IdleClock
    call PutStr
    xor a
    jp Progress.paint
.digital
    ld a,(Format)
    cp FMT_SNDH
    jr z,.snd
    call GSClock
    ld a,(TimelineDirty)
    or a
    jr z,.position
    xor a
    ld (TimelineDirty),a
    dec a
    ld (GSFill),a
    call GSClockDraw
.position
    call ModPosition
    or a
    ret nz
    ld (GSLastPosition),bc
    jp GSBar
.snd
    ld a,Q_SNDH_STATUS
    call Pulse_Query
    or a
    ret nz
    push hl
    pop ix
    ld a,(TimelineDirty)
    or a
    jp z,SndProgress.timeline
    xor a
    ld (TimelineDirty),a
    ld (SndClockValid),a
    jp SndProgress.timeline
