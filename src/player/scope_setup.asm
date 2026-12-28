; Новый режим выбирается только после чтения предыдущего ответа.
; До следующей смены вида размер кадра и число страниц постоянны.
ScopeConfigure
    ld a,(ScopeWanted)
    ld (ScopeSent),a
    ld de,TrackerBands*ScopeStride
    ld b,TrackerBands
    cp FontScope3
    jr c,.size
    ld de,ScopeBands*ScopeStride
    ld b,ScopeBands
.size
    ld (ScopeFrameBytes),de
    ld hl,ScopePageCount
    ld (hl),b
    dec a
    ld hl,ScopeModes
    ld bc,AYFX_FONT_CFG_N
    or a
    jr z,.mode
.skip
    add hl,bc
    dec a
    jr nz,.skip
.mode
    push hl
    ld bc,AYFX_FONT_MASK_OFS
    add hl,bc
    ld a,(ScopeSent)
    rrca                        ; Нечётные режимы — один AY, чётные — два.
    ld a,(AY_FX_Mask)
    jr nc,.dual
    and 1
.dual
    and 3
    ld (hl),a
    pop hl
    jr z,.missing
    and 1
    xor 1
    ld (ScopeEndpoint),a
    push hl
    ld hl,AY_FX_Ver
    or a
    jr z,.version
    inc hl
.version
    ld a,(hl)
    pop hl
    cp AYFX_SCOPE_MIN_INFO
    jr c,.missing
    ld a,(ScopeEndpoint)
    call Ayfx_FontConfig
    ld a,ScopeAwaitConfig
    jp ScopePending
.missing
    ; В смешанной TS одиночный модуль может не видеть RP на #FF.
    ; Повторяем выбор только при смене раскладки или после детекта.
    ld a,ScopeUnavailable
    ld (ScopePhase),a
    ret

ScopeSetup
    cp ScopeDisabled
    ret z
    cp ScopeIdle
    jp z,ScopeConfigure
    cp ScopeUnavailable
    jr nz,.ack
    ld a,(ScopeWanted)
    ld hl,ScopeSent
    cp (hl)
    ret z
    jp ScopeConfigure
.ack
    ld a,(ScopeEndpoint)
    call Ayfx_FontAck
    cp AYFX_SCOPE_WAIT
    jp z,ScopeWait
    cp AYFX_SCOPE_OK
    jp nz,ScopeDisable
    ld a,(ScopeWanted)
    ld hl,ScopeSent
    cp (hl)
    jp nz,ScopeConfigure
    jp ScopeRequest
