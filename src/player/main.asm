; Окно 1, только через Backend_Call либо из IM1. Без адресов интерфейса.
    include "src/player/detect.asm"
    define AYFX_USE_SCOPE
    include "sdk/trinity_ay.asm"
    undefine AYFX_USE_SCOPE
    include "src/player/scope_defs.inc"
    include "src/player/native.asm"
    include "src/player/scope_setup.asm"
    include "src/player/scope.asm"
Backend_MasterRead
    call Gsc_Detect
    jr nc,MasterFail
    ld hl,MasterTag
    ld de,Reply
    call Gsc_Cfg_Get
    jr nc,MasterFail
    ld a,(Reply)
    cp 101
    jr nc,MasterFail
    ld (MasterValue),a
    jr MasterDone
Backend_MasterWrite
    call Gsc_Detect
    jr nc,MasterFail
    ld hl,MasterTag
    ; MAST — LE32. За однобайтным MasterValue лежат версии и маска FX.
    ; Не передавать эти три байта вместе с громкостью.
    ld a,(MasterValue)
    ld (Reply),a
    xor a
    ld (Reply+1),a
    ld (Reply+2),a
    ld (Reply+3),a
    ld de,Reply
    call Gsc_Cfg_Set
    jr nc,MasterFail
MasterDone
    call Gsc_Close
    xor a
    ret
MasterFail
    call Gsc_Close
    ld a,ERR_TIMEOUT
    ret
MasterTag db "MAST"
; The player bank owns the ports. Do not use the track's Reply buffer.
Backend_Driver
    call Gsc_Detect
    jr nc,MasterFail
    call .command
    jr nc,MasterFail
    jr MasterDone
.command
    ld hl,DriverTag
    ld de,DriverReply
    ld a,(DriverOp)
    or a
    jp z,Gsc_Cfg_Get
    dec a
    jr z,.set
    dec a
    jr z,.preset
    dec a
    jp z,Gsc_Stat
    dec a
    jp z,Gsc_Stat_Reset
    dec a
    jp z,Gsc_Update_Info
    jp Gsc_Save
.preset
    ld a,(DriverValue)
    jp Gsc_Preset
.set
    ld a,(DriverValue+1)
    add a,a
    sbc a,a
    ld (DriverValue+2),a
    ld (DriverValue+3),a
    ld de,DriverValue
    jp Gsc_Cfg_Set
    include "src/player/sndh.inc"
Backend_Load
    xor a
    ld (GSRawOnly),a
    ld (TrackerLegacy),a
    ld a,(NewFormat)
    cp FMT_SNDH
    jp z,SndFinish
    call IsAY
    jp z,AYLoad
    call GS_End
    ret c
    ld a,(NewFormat)
    cp FMT_MOD
    jr nz,GSLoadDone
    ei
GSLoadWait
    halt
    halt
    in a,(#b3)                ; FULGSCOM: module handle after Close Stream
    ld (GS_Handle),a
    call ModDuration
GSLoadDone
    xor a
    ret
Backend_Play
    ld a,(PlayState)
    cp PS_LOADING
    jp z,StateError
    or a
    jp z,StateError
    call Backend_Stop
    or a
    ret nz
    ld a,(Format)
    cp FMT_SNDH
    jp z,SndPlay
    call IsAY
    jr nz,.gs
    ld a,(ScopePhase)
    cp ScopeDisabled
    call z,ScopeReset
    di
    ld hl,AY_PLAY
    call AYCall
    ei
    ret nz
    jr Playing
.gs
    ld hl,0
    ld (EndCount),hl
    ld a,l
    ld (GSLocalPos),a
    ld (GSRowGap),a
    ld (GSChannelsCache),hl
    ld (GSChannelsCache+2),hl
    ld (GSChannelsCache+4),hl
    ld (GSChannelsCache+6),hl
    dec hl
    ld (GSPrevious),hl
    call GS_Ready
    ret c
    ld a,(Format)
    cp FMT_MOD
    ld a,(GS_Handle)
    out (#b3),a
    ld a,#31
    jr nz,.extended
    ; FULGSCOM #31: SD, SC, WC. No data reply. Do not overwrite PLAY with #61.
    ld d,12
    call GS_LongCommand
    ret c
    jr Playing
.extended
    call GS_Command
    ret c
    ld a,(Caps)
    and CAP_TRIN_GS
    jr z,Playing
    in a,(#b3)
    or a
    jr nz,Playing
    ld a,ERR_FORMAT
    ret
Playing
    ld a,PS_PLAYING
    jr StateSet

Backend_Stop
    ld a,(PlayState)
    cp PS_PLAYING
    jr c,.ok
    call Silence
    or a
    ret nz
    ld a,PS_READY
    jr StateSet
.ok xor a
    ret
Backend_Pause
    ld a,(PlayState)
    cp PS_PLAYING
    jr nz,StateError
    ld a,(Format)
    cp FMT_SNDH
    jp z,SndPause
    call Silence
    or a
    ret nz
    ld a,PS_PAUSED
    jr StateSet
Silence
    ld a,(Format)
    cp FMT_SNDH
    jp z,SndStop
    call IsAY
    ld a,#32
    jp nz,GS_Command
    di
    ld a,PS_PAUSED
    ld (PlayState),a
    ld hl,AY_STOP
    call AYCall
    ei
    xor a
    ret
Backend_Resume
    ld a,(PlayState)
    cp PS_PAUSED
    jr nz,StateError
    ld a,(Format)
    cp FMT_SNDH
    jp z,SndResume
    call IsAY
    jr nz,.sample
    ld hl,AY_RESUME
    call AYCall
    ret nz
    jp Playing
.sample
    ld a,#33
    call GS_Command
    ret c
    ld hl,(SV_FRAMES)
    ld (GSMovedAt),hl
    jr Playing
StateError
    ld a,ERR_STATE
    ret
StateSet
    ld (PlayState),a
    xor a
    ret

; WC already waited up to the deadline. If the card is still busy, leave
; its command alone. Resume a late GD/WN reply before the next SD or SC.
GS_Ready
    in a,(#bb)
    ld (GSLogBB),a
    rrca
    jr c,.busy
    ld a,(GSDeferred)
    or a
    ret z
    jp m,.wd
    bit 6,a
    jr z,.wn
    in a,(#b3)                  ; first GD after a late WC
    ld a,(GSDeferred)
    and #3f
    jr .count
.wn
    ; Finish a late response with the same bounded WN/GD as a normal read.
    ; A truncated reply must not keep a free interface locked forever.
    call Gsc_Get
    jr c,.received
    in a,(#bb)
    ld (GSLogBB),a
    and #81
    jr nz,.busy
    ld (GSDeferred),a
    ret
.received
    ld a,(GSDeferred)
.count
    dec a
    ld (GSDeferred),a
    jr GS_Ready
.wd
    in a,(#bb)
    ld (GSLogBB),a
    rlca
    jr c,.busy
    xor a
    ld (GSDeferred),a
    ret
.busy
    ld hl,"BS"
    call GSLogFault
    jr GS_Command.timeout
GSDeferred db 0                ; remaining GD count, bit 6 first, bit 7 WD

GS_Send
    push af
    call GS_Ready
    jr c,.busy
    pop af
    ld (GSLastCmd),a
    out (#bb),a
    xor a
    ld (GSLogN),a
    ret
.busy
    pop af
    jr GS_Command.timeout

GS_LongCommand
    ; D windows of 65536 polls. Send once, even when the ROM is still busy.
    call GS_Send
    ret c
.more
    ld bc,0
    call GS_WaitIdle
    ret nc
    dec d
    jr nz,.more
    jr GS_Command.wc

GS_Command
    call GS_Send
    ret c
    ld bc,0
.wait
    call GS_WaitIdle
    ret nc
.wc
    ld hl,"WC"
    call GSLogFault
.timeout
    ld a,(GSLastCmd)
    ld (GSTimeoutCmd),a
    ld a,ERR_TIMEOUT
    scf
    ret
GS_WaitIdle
.poll
    in a,(#bb)
    ld (GSLogBB),a
    rrca
    jr nc,.ok
    dec bc
    ld a,b
    or c
    jr nz,.poll
    scf
    ret
.ok xor a
    ret

; Вместимость GS в байтах, младшим вперёд. Итог распаковки знает сама карта.
GS_Fits
    ld a,(NewFormat)
    cp FMT_SNDH
    jp z,SndFits
    ld a,#20
    call GS_ReadBytes
    jr nc,.timeout
    ld hl,(Length32)
    or a
    ex de,hl
    sbc hl,de
    ld hl,Length32+2
    sbc a,(hl)
    ld a,ERR_SIZE
    ret c
    xor a
    ret
.timeout
    jp GS_Command.timeout

; Check the first EVA block before allocating a Trinity GS handle.
GSHeader
    xor a
    ld (GSLength),a
    ld (TempoSpeed),a
    ld (TempoSpeed+1),a
    ld a,(NewFormat)
    cp FMT_MOD
    jp z,ClassicInit
.check
    ld hl,(BlockSize)
    ld a,(NewFormat)
    cp FMT_XM
    jr z,.xm
    cp FMT_S3M
    jr z,.s3m
    ld de,1084
    or a
    sbc hl,de
    jr c,.bad
    ld a,(#8000+950)
    dec a
    cp 128
    jr nc,.bad
    inc a
    ld (GSLength),a
    ld de,.tags
    ld c,4
.tag
    push de
    ld hl,#8000+1080
    ld b,4
    call .match
    pop de
    ret z
    ld hl,4
    add hl,de
    ex de,hl
    dec c
    jr nz,.tag
.bad
    ld a,ERR_FORMAT
    or a
    ret
.xm
    ld de,80
    or a
    sbc hl,de
    jr c,.bad
    ld hl,(#8000+68)
    dec hl
    ld a,h
    or a
    jr nz,.bad
    ld a,l
    cp 32
    jr nc,.bad
    ld hl,#8000
    ld de,.prefix
    ld b,17
    jr .match
.s3m
    ld de,96
    or a
    sbc hl,de
    jr c,.bad
    ld a,(#8000+29)
    cp 16
    jr nz,.bad
    ld hl,#8000+44
    ld de,.magic
    ld b,4
.match
    ld a,(de)
    cp (hl)
    jr nz,.bad
    inc hl
    inc de
    djnz .match
    xor a
    ret
.tags db "M.K.M!K!FLT44CHN"
.prefix db "Extended Module: "
.magic db "SCRM"

GS_Push
    ld a,(NewFormat)
    cp FMT_SNDH
    jp z,SndPush
    ld a,(StreamOpen)
    or a
    jr nz,.send
    call GSHeader
    ret nz
    ; Z-Player 4.0: warm restart once per MOD.
    ; Use the ROM loader instead of uploading its GS resident.
    ld a,(NewFormat)
    cp FMT_MOD
    jr nz,.allocate
    ld a,#f3
    call GS_Command
    ret c
.allocate
    ld a,#30
    call GS_Command
    ret c
    ld a,(NewFormat)
    cp FMT_MOD
    jr z,.open
    in a,(#b3)
    ld (GS_Handle),a
.open
    ld a,1
    ld (StreamOpen),a
    ld a,#d1
    call GS_Command
    ret c
.send
    ld a,(NewFormat)
    cp FMT_MOD
    call z,ClassicCache
    ld hl,#8000
    ld de,(BlockSize)
.byte
    ld bc,0
.wait
    in a,(#bb)
    bit 7,a
    jr z,.put
    ld (GSLogBB),a
    dec bc
    ld a,b
    or c
    jr nz,.wait
    ld hl,"WD"
    call GSLogFault
    jp GS_Command.timeout
.put
    ; WD also applies to the final byte before #D2.
    ld a,d
    or e
    ret z
    ld a,(hl)
    out (#b3),a
    inc hl
    dec de
    jr .byte
GS_End
    xor a
    ld (StreamOpen),a
    ld a,#d2
    jp GS_Command
 ; Опрос только из основного цикла. При переходе между позициями не выдаём
 ; строку от старого паттерна вместе с новой позицией.
GS_Position
    ld a,(Format)
    cp FMT_XM
    jr z,TrackerPosition
    cp FMT_S3M
    jr z,TrackerPosition
    cp FMT_MOD
    jr nz,.extended
    jp GS_PollEnd
.extended
    ld a,#60
    call GS_First
    jr nc,.fail
    ld (RowOrder+1),a
    ld a,#61
    call GS_First
    jr nc,.fail
    ld (RowOrder),a
    ld a,#60
    call GS_First
    jr nc,.fail
    ld hl,RowOrder+1
    cp (hl)
    ld a,ERR_BUSY
    ret nz
    ; Legacy XM/S3M fallback only.
    call GS_CheckSpeed
    call GS_CheckTempo
    xor a
    ret
.fail
    jp GSPositionTimeout

TrackerLegacy db 0
TrackerPosition
    xor a
    ld (ReplyLen),a
    ld a,(TrackerLegacy)
    or a
    jr nz,GS_Position.extended
    ld hl,Request
    ld (hl),Q_TRACKER_STATUS
    inc hl
    xor a
    dup 4
    ld (hl),a
    inc hl
    edup
    call Backend_Query
    cp ERR_FORMAT
    jr z,.legacy
    or a
    ret nz
    ld a,(ReplyLen)
    cp 9+TRACKER_BANDS
    jr z,.snapshot
    cp 9
    jr nz,.legacy
.snapshot
    ld a,(Reply+1)
    or a
    jp nz,GSFinishTrack
    ld a,(Reply+2)
    ld (RowOrder+1),a
    ld a,(Reply+3)
    ld (RowOrder),a
    ld a,(Reply+4)
    ld (TempoSpeed+1),a
    ld a,(Reply+5)
    ld (TempoSpeed),a
    xor a
    ret
.legacy
    ld a,1
    ld (TrackerLegacy),a
    jp GS_Position.extended

GS_PollEnd
    ld a,#61
    call GS_First
    jr nc,GSPositionTimeout
    ld (RowOrder),a
    ld a,(GSLocalPos)
    ld (RowOrder+1),a
    jp GSCheckWrap

GS_CheckSpeed
    ld a,#67
    call GS_Optional
    ret c
    or a
    jr z,GS_TimingFailed
    cp 32
    jr nc,GS_TimingFailed
    ld (TempoSpeed+1),a
    or a
    ret
GS_CheckTempo
    ld a,#68
    call GS_Optional
    ret c
    cp 32
    jr c,GS_TimingFailed
    ld (TempoSpeed),a
    ret
GS_TimingFailed
    ld hl,"DV"
    call GSLogFault
    xor a
    ret
GSPositionTimeout
    ; A gap in telemetry is not evidence of a loop or a stalled song.
    ld a,(Format)
    cp FMT_MOD
    jr nz,.invalidate
    ld a,1
    ld (GSRowGap),a
    jr .error
.invalidate
    ld hl,#ffff
    ld (GSPrevious),hl
.error
    ld a,ERR_TIMEOUT
    or a
    ret

; SC WC GD WD. A missing speed or tempo must not discard a stable row.
; Use the normal command deadline. Keep the last good value on a missed poll.
GS_Optional
    call GS_First
    jr nc,.missing
    ld b,a
    ld c,0
.wd
    in a,(#bb)
    ld (GSLogBB),a
    rlca
    ld a,b
    ret nc
    dec c
    jr nz,.wd
    ld a,#80
    ld (GSDeferred),a
    ld hl,"WD"
    call GSLogFault
.missing
    xor a
    scf
    ret
GSLength db 0
GSPrevious dw #ffff
GSMovedAt dw 0

GSLocalPos db 0
GSRowGap db 0

GSCheckWrap
    ld a,(Format)
    cp FMT_MOD
    jp nz,.skip
    ld a,(PlayState)
    cp PS_PLAYING
    jr nz,.skip
    ld hl,(RowOrder)
    ld a,l
    cp 64
    jr nc,.skip
    ld a,(GSLength)
    or a
    jr z,.skip
    ld de,(GSPrevious)
    ; WC PLUGGS: count transitions from a nonzero row to zero.
    ld a,(GSRowGap)
    or a
    jr z,.compare
    xor a
    ld (GSRowGap),a
    ld bc,(SV_FRAMES)
    ld (GSMovedAt),bc
.compare
    ld a,l
    cp e
    jr nz,.moved
    ; Four seconds without movement, including frame counter rollover.
    ld hl,(SV_FRAMES)
    ld de,(GSMovedAt)
    or a
    sbc hl,de
    ld de,200
    sbc hl,de
    jr nc,.end
    jr .skip
.moved
    ld bc,(SV_FRAMES)
    ld (GSMovedAt),bc
    ld (GSPrevious),hl
    or a
    jr nz,.skip
    inc e
    jr z,.skip        ; first sample or recovery after timeout
    ld hl,GSLocalPos
    inc (hl)
    ld a,(hl)
    ld (RowOrder+1),a
    ld hl,GSLength
    cp (hl)
    jr nc,.end
.skip
    xor a
    ret
.end
GSFinishTrack
    call Backend_Stop
    or a
    ret nz
    ld hl,1
    ld (EndCount),hl
    xor a
    ret

    include "src/player/classic.inc"
    include "src/player/mod_time.inc"
    include "src/player/gs_row.inc"
    include "sdk/trinity_gs.asm"
