; Окно 1, только через Backend_Call либо из IM1. Без адресов интерфейса.
Backend_Tick
    jp PT.START+5
Backend_Detect
    xor a
    ld (Caps),a
    ; Стандартная команда GS: номер последней страницы.
    ld a,#23
    call GS_Command
    ret c
    ld bc,0
.wait
    in a,(#bb)
    bit 7,a
    jr nz,.read
    dec bc
    ld a,b
    or c
    jr nz,.wait
    ret
.read
    in a,(#b3)
    ld a,CAP_GS
    ld (Caps),a
    call Gsc_Detect
    ret nc
    cp 1
    jr nz,.close
    ld de,GS_Ver
    call Gsc_Version
    jr nc,.close
    ld a,(GS_Ver)
    cp 1
    jr nz,.close
    ld a,CAP_GS+CAP_TRIN_GS
    ld (Caps),a
.close
    jp Gsc_Close

Backend_Load
    ld a,(NewFormat)
    cp FMT_PT3
    jp nz,GS_End
    ; Базовая проверка PT3 до вызова низкоуровневого проигрывателя.
    ld a,(#8000+100)
    or a
    jr z,InvalidModule
    ld a,(#8000+101)
    or a
    jr z,InvalidModule
    ld e,a
    ld d,0
    ld hl,202
    add hl,de
    ld de,(Length32)
    sbc hl,de
    jr nc,InvalidModule
    ld hl,(#8000+103)
    ld a,h
    or a
    jr nz,.range
    ld a,l
    cp 202
    jr c,InvalidModule
.range
    or a
    sbc hl,de
    jr nc,InvalidModule
    xor a
    ret
InvalidModule
    ld a,ERR_FORMAT
    ret

Backend_Play
    ld a,(PlayState)
    or a
    jp z,StateError
    call Backend_Stop
    or a
    ret nz
    ld a,(Format)
    cp FMT_PT3
    jr nz,.gs
    di
    ld a,32
    ld (PT.START+10),a
    ld hl,#8000
    call PT.START+3
    ei
    jr Playing
.gs
    ld a,(GS_Handle)
    out (#b3),a
    ld a,#31
    call GS_Command
    ret c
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
    call Silence
    or a
    ret nz
    ld a,PS_PAUSED
    jr StateSet
Silence
    ld a,(Format)
    cp FMT_PT3
    ld a,#32
    jp nz,GS_Command
    di
    ld a,PS_PAUSED
    ld (PlayState),a
    call PT.START+8
    ei
    xor a
    ret
Backend_Resume
    ld a,(PlayState)
    cp PS_PAUSED
    jr nz,StateError
    ld a,(Format)
    cp FMT_PT3
    jr z,Playing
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
    ld a,#20
    call GS_Command
    ret c
    call Gsc_Get
    jr nc,.timeout
    ld e,a
    call Gsc_Get
    jr nc,.timeout
    ld d,a
    call Gsc_Get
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

GS_Push
    ld a,(StreamOpen)
    or a
    jr nz,.send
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
GS_Handle db 0
GS_Ver ds 3
    include "sdk/trinity_gs.asm"
    module PT
    include "src/player/ptsplay.asm"
    endmodule
