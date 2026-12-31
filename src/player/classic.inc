; Classic GS: ROM #60..#64, #67, #68. Keep the MOD prefix in otherwise
; idle AY memory. Page #22 remains the single disk / GS stream buffer.
ClassicBase equ PAGE_MUSIC+2
    assert ClassicBase+9 <= PAGE_WAVE_A
ClassicPage db 0
ClassicLimit db 0

ClassicInit
    xor a
    ld (ClassicPage),a
    call GSHeader.check
    or a
    jr nz,.skip
    ld a,ClassicBase
    ld (ClassicPage),a
    ; Count complete 1 KiB patterns that fit in the file, capped at 128.
    ld hl,(Length32)
    ld de,1084
    or a
    sbc hl,de
    ld a,(Length32+2)
    sbc a,0
    cp 2
    jr nc,.full
    rrca
    rr h
    srl h
    ld a,h
    jr .save
.full
    ld a,128
.save
    ld (ClassicLimit),a
.skip
    xor a                       ; legacy MOD playback without metadata
    ret

ClassicCache
    ld a,(ClassicPage)
    or a
    ret z
    cp ClassicBase+9
    ret nc
    SETPAGE3 a
    inc a
    ld (ClassicPage),a
    ld hl,#8000
    ld de,#c000
    ld bc,(BlockSize)
    ld a,(ClassicPage)
    cp ClassicBase+9
    jr nz,.copy
    ld a,b
    cp 5
    jr c,.copy
    ld bc,1084                  ; end of pattern 127 in the last bank
.copy
    ldir
    RESTPAGE3
    ret

ClassicQuery
    xor a
    ld (ReplyLen),a
    ld hl,Reply
    ld de,Reply+1
    ld bc,35
    ld (hl),a
    ldir
    ld a,(Request)
    cp 4
    jp z,ClassicVoices
    cp Q_MOD_NOTES
    jp z,GS_CheckNotes
    cp Q_MOD_VOLUMES
    jp z,GS_CheckVolumes
    cp Q_MOD_SPEED
    jp z,ClassicSpeed
    cp Q_MOD_TEMPO
    jp z,ClassicTempo
    ld a,(ClassicPage)
    or a
    jr z,.unsupported
    SETPAGE2 ClassicBase
    call .query
    ld e,a
    RESTPAGE2
    ld a,e
    or a
    ret
.query
    ld a,(Request)
    cp 1
    jr z,.info
    cp 2
    jr z,.name
    cp 3
    jp z,ClassicRow
.unsupported
    ld a,ERR_DEVICE
    or a
    ret
.info
    ld hl,4*256+FMT_MOD
    ld (Reply+1),hl
    ld a,(#8000+950)
    ld (Reply+3),a
    ld a,31
    ld (Reply+5),a
    ld hl,#8000
    ld de,Reply+7
    ld bc,20
    ldir
    ; MOD title ends at +26. Keep the NUL and use the spare tail for 50 Hz ticks.
    ld hl,ModFrames
    ld de,Reply+32
    ld bc,3
    ldir
    ld a,36
    jr ClassicDone
.name
    ld a,(Request+1)
    dec a
    cp 31
    jr nc,ClassicInvalid
    ld hl,#8000+20
    ld de,30
    or a
    jr z,.copy
.advance
    add hl,de
    dec a
    jr nz,.advance
.copy
    ld a,1
    ld (Reply+1),a
    ld de,Reply+2
    ld bc,22
    ldir
    ld a,31
ClassicDone
    ld (ReplyLen),a
    xor a
    ret
ClassicInvalid
    ld a,ERR_FORMAT
    or a
    ret

ClassicRow
    ld a,(Request+2)
    cp 64
    jr nc,ClassicInvalid
    ld a,(Request+1)
    ld hl,#8000+950
    cp (hl)
    jr nc,ClassicInvalid
    ld e,a
    ld d,0
    inc hl
    inc hl
    add hl,de
    ld a,(ClassicLimit)
    cp (hl)
    jr c,ClassicInvalid
    jr z,ClassicInvalid
    ld a,(hl)
    ld (Reply+1),a
    ld a,64
    ld (Reply+2),a
    ld a,(Request+2)
    ld l,a
    ld h,0
    dup 4
    add hl,hl
    edup
    ld de,#8000+1084
    add hl,de
    ld a,(Reply+1)
    and 15
    add a,a
    add a,a
    add a,h
    ld h,a
    ld a,(Reply+1)
    dup 4
    rrca
    edup
    and 7
    add a,ClassicBase
    SWAPPAGE 2,a
    inc a
    SETPAGE3 a
    ld de,Reply+4
    ld bc,16
    ldir
    RESTPAGE3
    ld a,20
    jp ClassicDone

ClassicVoices
    ld a,(Request+1)
    or a
    jp nz,ClassicInvalid
    ld a,(PlayState)
    cp PS_PLAYING
    jr z,.playing
    ld a,30
    jp ClassicDone
.playing
    ld a,1
    ld (Reply+1),a
    ld hl,(RowOrder)
    ld a,h
    ld (Reply+2),a
    ld a,l
    ld (Reply+3),a
    ld hl,(TempoSpeed)
    ld a,h
    ld (Reply+4),a
    ld a,l
    ld (Reply+5),a
    ld hl,GSChannelsCache
    ld de,Reply+6
    ld bc,8
    ldir
    ld a,30
    jp ClassicDone

ClassicSpeed
    call GS_CheckSpeed
    jr ClassicTimingReply
ClassicTempo
    call GS_CheckTempo
ClassicTimingReply
    jp c,GS_Command.timeout
    or a
    jp z,ClassicInvalid
    ld (Reply+1),a
    ld a,2
    jp ClassicDone

GSChannelsCache ds 8,0
GS_CheckNotes
    ld hl,GSChannelsCache
    ld a,#63
    jr GS_ReadChannels
GS_CheckVolumes
    ld hl,GSChannelsCache+1
    ld a,#64
GS_ReadChannels
    push hl
    ld hl,Reply+1
    call GS_First
    jr nc,.timeout
    ld d,4
    jr .store
.next
    call GSLogNext
    jr c,.store
    ld a,d
    ld (GSDeferred),a
    jr .timeout
.store
    and #7f                     ; bit 7 marks an unchanged channel
    ld (hl),a
    inc hl
    dec d
    jr nz,.next
    ; Publish only complete samples. A missing byte leaves the other query intact.
    pop de
    ld hl,Reply+1
    ld b,4
.copy
    ld a,(hl)
    ld (de),a
    inc hl
    inc de
    inc de
    djnz .copy
    ld a,5
    jp ClassicDone
.timeout
    pop hl
    jp GS_Command.timeout
