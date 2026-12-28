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
    include "src/player/sndh.inc"
Backend_Load
    ld a,(NewFormat)
    cp FMT_SNDH
    jp z,SndFinish
    call IsAY
    jp nz,GS_End
    jp AYLoad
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
    ld a,(GS_Handle)
    out (#b3),a
    ld a,#31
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
    jr Playing
StateError
    ld a,ERR_STATE
    ret
StateSet
    ld (PlayState),a
    xor a
    ret

; Тайм-ауты обязательны и при отсутствии карты, и при её зависании.
GS_Command
    out (#bb),a
    ld bc,0
.wait
    in a,(#bb)
    rrca
    jr nc,.ok
    dec bc
    ld a,b
    or c
    jr nz,.wait
    ld a,ERR_TIMEOUT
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
    ld a,ERR_TIMEOUT
    ret

; Check the first EVA block before allocating a Trinity GS handle.
GSHeader
    ld a,(Caps)
    and CAP_TRIN_GS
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
    ld a,#30
    call GS_Command
    ret c
    in a,(#b3)
    ld (GS_Handle),a
    ld a,1
    ld (StreamOpen),a
    ld a,#d1
    call GS_Command
    ret c
.send
    ld a,(GS_Kind)
    cp GS_CLASSIC
    call z,ClassicCache
    ld hl,#8000
    ld de,(BlockSize)
.byte
    ld bc,0
.wait
    in a,(#bb)
    bit 7,a
    jr z,.put
    dec bc
    ld a,b
    or c
    jr nz,.wait
    ld a,ERR_TIMEOUT
    ret
.put
    ld a,(hl)
    out (#b3),a
    inc hl
    dec de
    ld a,d
    or e
    jr nz,.byte
    xor a
    ret
GS_End
    xor a
    ld (StreamOpen),a
    ld a,#d2
    jp GS_Command
 ; Опрос только из основного цикла. При переходе между позициями не выдаём
 ; строку от старого паттерна вместе с новой позицией.
GS_Position
    ld a,#60
    call .get
    jr nc,.fail
    ld (RowOrder+1),a
    ld a,#61
    call .get
    jr nc,.fail
    ld (RowOrder),a
    ld a,#60
    call .get
    jr nc,.fail
    ld hl,RowOrder+1
    cp (hl)
    ld a,ERR_BUSY
    ret nz
    ld a,#67
    call .get
    jr nc,.fail
    ld (TempoSpeed+1),a
    ld a,#68
    call .get
    jr nc,.fail
    ld (TempoSpeed),a
    xor a
    ret
.get
    call GS_Command
    jp nc,Gsc_Get
    or a
    ret
.fail
    ld a,ERR_TIMEOUT
    ret

    include "src/player/classic.inc"
    include "sdk/trinity_gs.asm"
