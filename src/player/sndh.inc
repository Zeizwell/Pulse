; Trinity RP-AY service 1. The common disk reader maps each block at #8000.
SndFits
    ld a,(AY_FX_Mask)
    and 1
    ld a,ERR_DEVICE
    ret z
    ld hl,(Length32+2)
    ld a,h
    or a
    jr nz,.bad
    ld a,l
    cp 2
    jr nc,.bad
    ld hl,(Length32)
    or a
    jr z,.small
    ld de,#e001
    sbc hl,de
    jr nc,.bad
    xor a
    ret
.small
    ld de,17
    sbc hl,de
    jr c,.bad
    xor a
    ret
.bad ld a,ERR_SIZE
    ret

SndHeader
    ld a,(#8000)
    cp #60
    jr nz,.ice
    ld hl,#800c
    ld de,SndNew+3
    ld b,4
.cmp
    ld a,(de)
    cp (hl)
    jr nz,.bad
    inc hl
    inc de
    djnz .cmp
    xor a
    ret
.ice
    cp 'I'
    jr nz,.bad
    ld a,(#8001)
    and #df
    cp 'C'
    jr nz,.bad
    ld a,(#8002)
    and #df
    cp 'E'
    jr nz,.bad
    ld a,(#8003)
    cp '!'
    jr nz,.bad
    xor a
    ret
.bad ld a,ERR_FORMAT
    ret

SndPush
    ld a,(StreamOpen)
    or a
    jr nz,.block
    call SndHeader
    ret nz
    ld hl,Length32
    ld de,SndNew+7
    ld bc,4
    ldir
    ld hl,SndNew
    call SndAllocate
    ret nz
    ld a,(SndAnswer)
    ld (SndIn),a
    ld (SndWrite+3),a
    ld (StreamOpen),a
    ld hl,SndStat
    call SndAllocate
    ret nz
    ld a,(SndAnswer)
    ld (SndOut),a
    ld hl,0
    ld (SndOffset),hl
    ld (SndOffset+2),hl
.block
    ld hl,#8000
.loop
    ld bc,(BlockSize)
    ld a,b
    cp 2
    jr c,.tail
    ld bc,512
.tail
    push bc
    ld de,SndWrite+8
    ldir
    ex (sp),hl
    push hl
    ld de,5
    add hl,de
    ld (SndWrite+1),hl
    inc hl
    inc hl
    inc hl
    ex de,hl
    ld hl,SndWrite
    xor a
    call SndSend
    pop de
    pop hl
    ret nz
    push hl
    ld hl,(SndOffset)
    add hl,de
    ld (SndOffset),hl
    jr nc,.low
    ld hl,SndOffset+2
    inc (hl)
.low
    ld hl,(BlockSize)
    or a
    sbc hl,de
    ld (BlockSize),hl
    ld a,h
    or l
    pop hl
    jr nz,.loop
    ret
SndFinish
    xor a
    ld (StreamOpen),a
    ret

SndAllocate
    ld de,12
    ld a,1
    call SndSend
    ret nz
    ld a,(SndAnswer)
    or a
    jr nz,.allocated
    ld a,ERR_FULL
    or a
    ret
.allocated
    xor a
    ret

StreamAbort
    ld a,(NewFormat)
    cp FMT_SNDH
    jp nz,GS_End
    call SndFinish
SndRelease
    ld hl,SndOut
    call SndFreeSlot
    ret nz
    ld hl,SndIn
    ld a,(hl)
    or a
    ret z
    call SndFreeSlot
    ret nz
    xor a
    ld (Format),a
    ld (PlayState),a
    ret
SndFreeSlot
    ld a,(hl)
    or a
    ret z
    ld (SndFree+3),a
    push hl
    ld hl,SndFree
    ld de,4
    xor a
    call SndSend
    pop hl
    ret nz
    ld (hl),0
    ret

SndPlay
    ld a,ATARI_PLAY
    ld e,0
    call SndCommand
    ret nz
    ld hl,SndJob
    ld de,3
    ld a,7
    call SndSend
    jr nz,.failed
    ld a,(SndAnswer)
    cp SVC_JOB_RUN
    jp z,Playing
    ld a,ERR_FORMAT
.failed
    push af
    call SndStop
    pop af
    ret
SndPause
    ld e,1
    ld a,ATARI_PAUSE
    call SndCommand
    ret nz
    ld a,PS_PAUSED
    jp StateSet
SndResume
    ld e,0
    ld a,ATARI_PAUSE
    call SndCommand
    ret nz
    jp Playing
SndStop
    xor a
    ld (ScopePhase),a
    ld (ScopeValid),a
    ld a,ATARI_STOP
    ld e,0
    call SndCommand
    ; MODE AY also cancels the player and restores the Spectrum clock.
    ld hl,SndMode
    ld de,4
    jr SndResult
SndCommand
    ld (SndCall+4),a
    ld a,e
    ld (SndCall+7),a
    ld hl,SndCall
    ld de,11
SndResult
    ld a,1
    call SndSend
    ret nz
    ld a,(SndAnswer)
    or a
    ret z
    cp 1
    jr nz,.device
    ld a,ERR_BUSY
    or a
    ret
.device
    ld a,ERR_DEVICE
    ret

; HL packet, DE length, A expected reply length. Never trust a port length.
SndSend
    ld (SndExpected),a
    di
    ld bc,AYFX_PORT_REG
    ld a,#ff
    out (c),a
    call Ayfx_SvcSend
    ei
    ld hl,0
.wait
    di
    ld bc,AYFX_PORT_REG
    ld a,#ff
    out (c),a
    call Ayfx_SvcState
    cp AYFX_SVC_BUSY
    jr nz,.ready
    ei
    dec hl
    ld a,h
    or l
    jr nz,.wait
    jr .bad
.ready
    cp AYFX_SVC_REPLY
    jr z,.reply
    or a
    jr nz,.bad
    ld a,(SndExpected)
    or a
    jr nz,.bad
    jr .ok
.reply
    ld a,AYFX_STREAM
    out (c),a
    in e,(c)
    in d,(c)
    ld a,d
    or a
    jr nz,.bad
    ld a,(SndExpected)
    or a
    jr z,.bad
    cp e
    jr nz,.bad
    ld hl,SndAnswer
.read
    in a,(c)
    ld (hl),a
    inc hl
    dec e
    jr nz,.read
.ok xor a
    ei
    ret
.bad
    ld a,ERR_TIMEOUT
    or a
    ei
    ret

SndStatus
    xor a
    ld (ReplyLen),a
    ld a,(SndOut)
    or a
    ld a,ERR_STATE
    ret z
    ld hl,SndJob
    ld de,3
    ld a,7
    call SndSend
    ret nz
    ld hl,SndAnswer
    ld de,Reply+ATARI_ST_SIZE
    ld bc,7
    ldir
    ld a,(SndOut)
    ld (SndRead+3),a
    ld hl,SndRead
    ld de,10
    ld a,ATARI_ST_SIZE
    call SndSend
    ret nz
    ld hl,SndAnswer
    ld de,Reply
    ld bc,ATARI_ST_SIZE
    ldir
    ld a,ATARI_ST_SIZE+7
    ld (ReplyLen),a
    xor a
    ret
SndRead db AYFX_P_SLOT_READ,7,0,0,0,0,0,0,ATARI_ST_SIZE,0
SndNew db AYFX_P_SLOT_NEW,9,0,"SNDH",0,0,0,0,0
SndStat db AYFX_P_SLOT_NEW,9,0,"STAT",ATARI_ST_SIZE,0,0,0,0
SndFree db AYFX_P_SLOT_FREE,1,0,0
SndJob db AYFX_P_JOB_STATUS,0,0
SndMode db AYFX_P_MODE,1,0,AYFX_MODE_AY
SndCall db AYFX_P_SVC_CALL,8,0,ATARI_SVC,0
SndIn db 0
SndOut db 0
    db 0,0,0,0
SndExpected db 0
SndAnswer ds ATARI_ST_SIZE
SndWrite db AYFX_P_SLOT_WRITE,0,0,0
SndOffset dd 0
    ds 512
