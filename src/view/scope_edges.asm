; Все каналы лежат на общей плитке. У разделителей нет блика и тени.
FrameTile equ (LogoWidth+TR_COUNT*2*16)/8
FrameBase equ ViewWindow3+FrameTile*4
PatternLeft equ PatternX*4
PatternRight equ (PatternX+PatternWidth)*4-1
    assert PatternRight-PatternLeft+1 <= 4*64
    assert FrameTile < 60
    assert TrackerWaveX+WaveColumns == PatternX+PatternWidth
    assert FlagsY+1-PatternY == 16

; One 8x64 sprite repeated across the deck. Two opaque pixels per byte.
BuildScopeEdges
    ld hl,FrameBase
    ld b,64
    xor a
.clear
    ld (hl),ChannelDivider
    inc l
    ld (hl),a
    inc l
    ld (hl),a
    inc l
    ld (hl),a
    ld l,low FrameBase
    inc h
    djnz .clear
    ret

; One T1 map row replaces four 64x8 sprites. Only the bottom scanline
; of the row above the waves changes. No sprites over the file pane.
EdgeRow equ TrackerWaveY-1
EdgeBytes equ FilePanelX
    assert EdgeRow > MenuTileY+2 && EdgeBytes*2 <= 128
EdgeRowDMA
    db #1a,0,#1b,16,#1c,PAGE_PANELS
    db #1d,128,#1e,EdgeRow,#1f,PAGE_PANELS
    db #26,EdgeBytes/2-1,#28,0,#27,#01,#ff

; A = раскладка каналов при инициализации деки, 0 скрывает рамки.
; SFILE один на оба экрана. Передача только при смене режима.
ScopeEdges
    ld hl,FrameMode
    cp (hl)
    ret z
    ld (hl),a
    push af
    dec a
    cp FontTracker6
    ld a,0
    jr nc,.plain
    ld a,EdgeBytes
.plain
    ld (EdgeRowDMA+1),a
    ld a,(Format)
    sub FMT_MOD
    cp FMT_S3M-FMT_MOD+1
    ld hl,EdgeRowDMA
    call nc,set_ports
    pop af
    push af
    add a,a
    ld e,a
    ld d,0
    ld hl,FrameTable
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)
    ld a,e
    ld (FrameDMA+1),a
    ld a,d
    ld (FrameDMA+3),a
    ld hl,FrameDMA
    call set_ports
    pop af
    ret
FrameMode db 0
FrameTable
    dw FrameOff-ViewBase,FrameTracker3-ViewBase,FrameTracker6-ViewBase
    dw FrameScope3-ViewBase,FrameScope6-ViewBase
    assert FontTracker3 == 1 && FontTracker6 == 2 && FontScope3 == 3 && FontScope6 == 4
FrameSlot equ Tr_EndSAT-Tr_SAT
FrameSize equ 12*6
    assert FrameSlot+FrameSize <= 82*6
FrameDMA
    db #1a,0,#1b,0,#1c,PAGE_VIEW
    db #1d,low FrameSlot,#1e,high FrameSlot,#1f,0
    db #26,FrameSize/2-1,#28,0,#27,#85,#ff

DividerTop equ PatternY*CellHeight+1
DividerEnd equ (FlagsY+1)*CellHeight-2
    assert DividerEnd-DividerTop <= 128
    macro DividerPair xpos
    dup 2,k
    db DividerTop+k*(DividerEnd-64-DividerTop),#2e,(xpos),0
    dw (TR_PALETTE<<12)+FrameTile
    edup
    endm

    macro TrackerFrame count,spacing
    DividerPair TrackerWaveX*4
    dup count-1,j
    DividerPair (TrackerWaveX+(j+1)*spacing)*4-1
    edup
    endm
    align 2
FrameOff ds FrameSize,0
FrameTracker3
    TrackerFrame 3,WideStep
    ds FrameSize-($-FrameTracker3),0
FrameTracker6
    TrackerFrame 6,ChannelStep
    assert $-FrameTracker6 == FrameSize
FrameScope3
FrameScope6
    DividerPair (ScopeWaveX+WideStep)*4-1
    DividerPair (ScopeWaveX+2*WideStep)*4-1
    ds FrameSize-($-FrameScope6),0
