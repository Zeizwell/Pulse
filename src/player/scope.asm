; Один ответ RP-AY содержит весь кадр. Между Begin и последним
; блоком IM1 может переключать VPAGE, но не обращаться к AY.
Backend_Scope
    ld a,(ScopePhase)
    cp ScopeAwaitFrame
    jp nz,ScopeSetup
    ld de,(ScopeFrameBytes)
    ld a,(ScopeEndpoint)
    call Ayfx_FontBegin
    cp AYFX_SCOPE_WAIT
    jr z,ScopeWait
    cp AYFX_SCOPE_OK
    jr nz,ScopeDisable
    call ScopeReadFonts
    ; Старый пакет дочитан. Показываем его только для своего режима.
    ld a,(ScopeSent)
    ld hl,ScopeWanted
    cp (hl)
    jp nz,ScopeConfigure
    ld (ScopeValid),a
ScopeRequest
    ld a,(ScopeEndpoint)
    call Ayfx_FontRequest
    ld a,ScopeAwaitFrame
ScopePending
    ld (ScopePhase),a
    ld a,ScopeTimeoutTicks
    ld (ScopeTimeout),a
    ret

; D — сколько шрифтов осталось, E — страница. SDK может испортить всё.
ScopeReadFonts
    ld a,(ScopePageCount)
    ld d,a
    ld a,(ScopeBase)
    inc a
    SETPAGE2 a
.block
    ld e,a
    push de
    ld hl,ScopeGlyphAt
    ld d,ScopeGroups
    call Ayfx_FontBlock          ; 960 байт сразу в 120 знаков
    pop de
    dec d
    jr z,.done
    ld a,e
    add a,WavePageStep
    SWAPPAGE2 a
    jr .block
.done
    RESTPAGE2
    ret

ScopeWait
    ld hl,ScopeTimeout
    dec (hl)
    ret nz
ScopeDisable
    ld a,ScopeDisabled
    ld (ScopePhase),a
    ret
