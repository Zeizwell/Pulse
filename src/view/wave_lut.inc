; Окно 2. H — строка предыдущего отсчёта, L — X. Все 6 × 32 точки
; в одной странице с младшим байтом адреса 0, INC E без переноса.
; Переход на нужный хвост развёртки вместо цикла по пикселям фронта.
; Смещения JR в RAM меняются только здесь, IM1 в код вида не входит.
    assert ScopeWidth == 32 && low ScopeSamples == 0 && ScopeWidth*6 <= 256 && ScopeHeight == 24
    macro WavePoint ink,merge
    if ink
    ld c,ink
    endif
    ld a,(de)
    inc e
    or #c0
    sub h
    jp z,.m_straight
    jr c,.m_up
    neg
    add a,ScopeHeight-1
    add a,a
    if merge
    add a,a
    endif
    ld (.m_downJR+1),a
.m_downJR
    jr $+2
    dup ScopeHeight-1
    if merge
    ld a,(hl)
    or c
    ld (hl),a
    else
    ld (hl),c
    endif
    inc h
    edup
    jr .m_straight
.m_up
    add a,ScopeHeight-1
    add a,a
    if merge
    add a,a
    endif
    ld (.m_upJR+1),a
.m_upJR
    jr $+2
    dup ScopeHeight-1
    if merge
    ld a,(hl)
    or c
    ld (hl),a
    else
    ld (hl),c
    endif
    dec h
    edup
.m_straight
    if merge
    ld a,(hl)
    or c
    ld (hl),a
    else
    ld (hl),c
    endif
    endm
WaveThin
    ld b,8
.loop
    dup 2
    WavePoint WaveInk<<4,0
    WavePoint WaveInk,1
    inc l
    edup
    dec b
    jp nz,.loop
    ld a,l
    add a,WavePitch-16
    ld l,a
    ret
WaveWide
    ld c,WaveInk*17
    ld b,8
.loop
    dup 4
    WavePoint 0,0
    inc l
    edup
    dec b
    jp nz,.loop

    ret
