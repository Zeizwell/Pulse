    assert $ == Pulse_Check
    jp Check
    jp Play
    jp Stop
    jp Pause
    jp Resume
    assert $ == Pulse_Load
    jp LoadFile
    jp Mount
    jp EnterDir
    jp GetEntry
    jp Count
    jp Key_Get
    jp Mouse_Btn
    assert $ == Pulse_Version
    jp Version
    assert $ == Pulse_Type
    jp TypeOf
    assert $ == Pulse_Position
    jp Position
    jp GetCards
    jp Probe
    jp BeginLoad
    jp PollLoad
    jp Query
    jp Present
    jp Scr_Copy
    jp Fld_Init
    jp Fld_Update
    jp Fld_Sync
    jp MasterRead
    jp MasterWrite
    jp Pr_Rect
    jp Pr_Fill
    jp ReadAY
    jp SwitchView
    assert $ == Pulse_Pattern
    jp ReadPattern
    assert $ == Pulse_AYBytes
    jp ReadAYBytes
    assert $ == Pulse_GetRow
    jp GetRow
    jp GetTrack
    jp CheckEnd
    jp PlayerPump
    assert $ == Pulse_RequireAY
    jp RequireAY
    assert $ == Pulse_GSInfo
    jp GSInfo
    assert $ == Pulse_Border
    jp BorderMark
    assert $ == Pulse_Scope
    jp ReadScope
ReadScope
    ld a,(PlayState)
    cp PS_PLAYING
    jr nz,.empty
    ld a,(Format)
    call IsAY
    jr nz,.empty
    ld a,(ScopeValid)
    ld hl,ScopeSamples
    ld bc,ScopeWidth*256+ScopeHeight
    ret
.empty
    xor a
    ret
GSInfo
    ld a,(GS_Kind)
    or a
    jr z,.absent
    ld b,a
    ld a,(GS_LastPage)
    ld c,a
    ld hl,GS_Total
    ld de,GS_Free
    ld ix,GS_Ver
    xor a
    ret
.absent
    ld a,ERR_DEVICE
    or a
    ret

; До INIT плагин знает требования модуля. Проверяем их по последнему
; детекту, без повторной записи в AY. Два чипа и FX независимы.
RequireAY
    dec a
    cp 2
    jr nc,.bad
    ld c,a
    ld a,b
    cp 4
    jr nc,.bad
    ld a,(Caps)
    bit 4,a
    jr z,.none
    bit 1,b
    jr nz,.ts
    dec c
    jr nz,.fx
.ts bit 5,a
    jr z,.single
.fx ld a,(AY_FX_Mask)
    and b
    xor b
    ret z
    ld a,ERR_AY_FX
    or a
    ret
.single
    ld a,ERR_TS
    or a
    ret
.none
    ld a,ERR_DEVICE
    or a
    ret
.bad
    ld a,ERR_FORMAT
    or a
    ret
MasterRead
    ld hl,Backend_MasterRead
    jr MasterCall
MasterWrite
    cp 101
    jr nc,.bad
    ld (MasterValue),a
    ld hl,Backend_MasterWrite
    jr MasterCall
.bad ld a,ERR_SIZE
    ret
MasterCall
    ld a,(Caps)
    and CAP_TRIN_GS
    ld a,ERR_DEVICE
    ret z
    ld a,(PlayState)
    cp PS_LOADING
    ld a,ERR_BUSY
    ret z
    call Backend_Call
    ld hl,MasterValue
    ld b,(hl)
    ret

Query
    ld (Request),a
    ld (Request+1),de
    ld (Request+3),bc
    ld a,(Format)
    call IsAY
    jp z,AYQuery
    ld a,(Caps)
    and CAP_PLAYER
    ld a,ERR_DEVICE
    ret z
    ld a,(Format)
    cp FMT_MOD
    ld a,ERR_STATE
    ret c
    ld a,(Request)
    cp 7
    jr nz,.send
    ld a,(PlayState)
    cp PS_PLAYING
    ld a,ERR_STATE
    ret nz
.send
    ld hl,Backend_Query
    call Backend_Call
    ld hl,ReplyLen
    ld b,(hl)
    ld hl,Reply
    ret
Position
    ld a,(PlayState)
    cp PS_LOADING
    jr z,.busy
    cp PS_PLAYING
    ld a,ERR_STATE
    ret c
    ld a,(Format)
    call IsAY
    jp z,AYPosition
    ld a,(Caps)
    and CAP_TRIN_GS
    jr z,.unsupported
    ld hl,GS_Position
    call Backend_Call
    ld bc,(RowOrder)
    ld de,(TempoSpeed)
    ret
.busy
    ld a,ERR_BUSY
    ret
.unsupported
    ld a,ERR_DEVICE
    ret
TypeOf
    call GetEntry
    jr c,.none
    ld a,(hl)
    or a
    jp nz,DetectFormat
.none xor a
    ret
