; Страница backend. Один запрос в полёте, один опрос за FrameWork.
; Только результаты, явно описанные в trinity_ay.asm, переживают вызов.
; Между вызовами все параметры заново из памяти. IM1 может писать R0..R13.
Backend_Scope
    ld a,(ScopePhase)
    cp ScopeDisabled
    ret z
    or a
    jr z,.config
    cp ScopeWaitInfo
    jr z,.info
    ld hl,ScopeSamples
    ld de,(ScopeBytes)
    call ScopeReceive
    ret nz
    ld a,(ScopeRequested)
    ld (ScopeValid),a
    jr .request
.config
    ld a,(AY_FX_Mask)
    and 1
    xor 1
    ld (ScopeEndpoint),a
    ld hl,AY_FX_Ver
    add a,l
    ld l,a
    jr nc,.version
    inc h
.version
    ld a,(hl)
    cp 3
    jp c,ScopeDisable
    ld a,(ScopeEndpoint)
    ld hl,ScopeConfig
    di
    call Ayfx_ScopeConfig
    ei
    ld a,ScopeWaitInfo
    jr .sent
.info
    ld hl,ScopeInfo
    ld de,AYFX_SCOPE_INFO_N
    call ScopeReceive
    ret nz
    ld a,(ScopeInfo)
    cp AYFX_SCOPE_VER
    jp nz,ScopeDisable
.request
    ; Отдельная карта на #FE имеет один локальный чип (маска 1).
    ld a,(AY_FX_Mask)
    ld b,a
    ld a,(AyChips)
    cp 2
    ld a,b
    jr z,.mask
    and 1
.mask
    ld b,a
    ld a,(ScopeEndpoint)
    or a
    ld a,b
    jr z,.local
    srl a
.local
    ld hl,ScopeInfo+1
    and (hl)
    jp z,ScopeDisable
    ld e,a
    ld hl,ScopeWidth*3
    cp 3
    jr nz,.size
    add hl,hl
.size
    ld (ScopeBytes),hl
    ld a,(ScopeEndpoint)
    or a
    ld a,e
    jr z,.save
    add a,a
.save
    ld (ScopeRequested),a
    ld a,(ScopeEndpoint)
    di
    call Ayfx_ScopeFrame
    ei
    ld a,ScopeWaitData
.sent
    ld (ScopePhase),a
    ld a,ScopeMaxWait
    ld (ScopeTimeout),a
    ret

; Вход HL=приёмник, DE=длина. Z только после получения целого ответа.
ScopeReceive
    ld a,(ScopeEndpoint)
    di
    call Ayfx_ScopeRead
    ei
    cp AYFX_SCOPE_OK
    ret z
    cp AYFX_SCOPE_WAIT
    jr nz,ScopeDisable
    ld hl,ScopeTimeout
    dec (hl)
    ret nz
ScopeDisable
    xor a
    ld (ScopeValid),a
    ld a,ScopeDisabled
    ld (ScopePhase),a
    or a
    ret
