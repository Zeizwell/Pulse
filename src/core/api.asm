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
Position
    ld a,(PlayState)
    cp PS_PLAYING
    ld a,ERR_STATE
    ret c
    ld a,(Format)
    cp FMT_PT3
    jr z,.unsupported
    ld a,(Caps)
    and CAP_TRIN_GS
    jr z,.unsupported
    ld hl,GS_Position
    call Backend_Call
    ld bc,(RowOrder)
    ld de,(TempoSpeed)
    ret
.unsupported
    ld a,ERR_DEVICE
    ret
RowOrder dw 0
TempoSpeed dw 0
TypeOf
    call GetEntry
    jr c,.none
    ld a,(hl)
    or a
    jp nz,DetectFormat
.none xor a
    ret
