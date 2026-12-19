; TS-Conf, окно 2 = PAGE_VIEW_LUT. Пишем только в невидимый банк спрайтов.
; Pulse_Scope даёт каналы подряд. На смешанной TS отсутствующий чип
; оставляем прозрачным. SFILE 11..16, курсор 84 не трогаем.
DrawScopes
    call Pulse_Scope
    or a
    jp z,WaveHide
    ld (WaveMask),a
    ld (WaveSrc),hl
    ld a,(WavePage)
    xor PAGE_WAVE_A ^ PAGE_WAVE_B
    ld (WavePage),a
    ld (WaveDstPage),a
    ld hl,WaveClearDMA
    call set_ports
    ld a,(WavePage)
    SETPAGE3 a
    call dma_wait
    ld a,(DeckMode)
    ld b,a
    ld a,(DeckChannels)
    cp 6
    jr z,.mode
    ld b,0
.mode
    ld a,b
    ld (WaveNarrow),a
    ld de,(WaveSrc)
    ld l,0
    ld a,(WaveMask)
    bit 0,a
    call nz,WaveThree
    ld a,(WaveMask)
    bit 1,a
    jr z,.publish
    ld l,3*WavePitch
    call WaveThree
.publish
    RESTPAGE3
    ld hl,WaveSat
    ld a,(WaveNarrow)
    or a
    jr nz,.narrow
    ld a,(DeckMode)
    or a
    jr z,.layout
    ld hl,WaveSatWide
    jr .layout
.narrow
    ld hl,WaveSatNarrow
.layout
    ld a,(WavePage)
    sub PAGE_SPRITE
    add a,a
    or TR_PALETTE<<4
    ld de,WaveActive
    ld b,6
.copy
    push bc
    dup 5
    ldi
    edup
    ld (de),a
    inc de
    pop bc
    djnz .copy
    ld hl,WaveActive
    jr WaveSend
WaveHide
    ld a,(WaveShown)
    or a
    ret z
    xor a
    ld (WaveMask),a
    ld hl,WaveEmpty
WaveSend
    ld a,(WaveMask)
    ld (WaveShown),a
    ld de,-#4000
    add hl,de
    ld a,l
    ld (WaveAddrLo),a
    ld a,h
    ld (WaveAddrHi),a
    ld hl,WaveDMA
    jp set_ports

; Каждому каналу отведено 32 байта строки. В Tracker на шести каналах
; соседние X делят байт, в широком виде одна точка занимает два пикселя.
WaveThree
    call WaveChannel
    call WaveChannel
WaveChannel
    ld a,(de)
    or #c0
    ld h,a
    ld a,(WaveNarrow)
    or a
    jp nz,WaveThin
    jp WaveWide

    align 2
WaveZero dw 0
WaveClearDMA
    db #1a,low (WaveZero-#4000),#1b,high (WaveZero-#4000),#1c,PAGE_VIEW
    db #1d,0,#1e,0,#1f
WaveDstPage db 0
    db #26,WavePitch*6/2-1,#28,ScopeHeight-1,#27,#14,#ff
WaveDMA
    db #1a
WaveAddrLo db 0
    db #1b
WaveAddrHi db 0
    db #1c,PAGE_VIEW,#1d,WaveSlot*6,#1e,0,#1f,0
    db #26,6*3-1,#28,0,#27,#85,#ff
    align 2
WaveActive ds 36,0
WaveEmpty ds 36,0
WaveSat
    dup 6,i
    db (DeckY+1+(i/3)*9)*8+12,#24,MeterX*4+(i%3)*WideStep*4,14,i*8
    edup
WaveSatWide
    dup 6,i
    db WaveTrackerY,#24,MeterX*4+(i%3)*WideStep*4,14,i*8
    edup
WaveSatNarrow
    dup 6,i
    db WaveTrackerY,#24,MeterX*4+i*ChannelStep*4,6,i*8
    edup
