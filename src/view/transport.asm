; Транспорт TS-Conf. Только графика и SFILE, без вызовов звукового движка.
; Таблица полей мыши в fields.inc повторяет порядок кадров из макета.
Tr_Init
    ld a,(Tr_Built)
    or a
    jr nz,.show
    SETPAGE3 PAGE_SPRITE
    ld hl,Tr_Logo
    ld de,#c000
    ld a,24
.logo
    ld bc,64                 ; 128 пикселей, два спрайта по 64
    ldir
    ld e,0
    inc d
    dec a
    jr nz,.logo
    ld hl,Tr_Frames
    ld de,#c000+TR_TILE*4
    ld a,TR_COUNT*2
.frame
    push af
    push de
    ld a,16
.row
    push de
    ld bc,8
    ldir
    pop de
    inc d                   ; шаг строки TS-Conf равен 256 байтам
    dec a
    jr nz,.row
    pop de
    ld a,e
    add a,8
    ld e,a
    pop af
    dec a
    jr nz,.frame
    call BuildEdges
    RESTPAGE3
    ld hl,Tr_ColorsDMA
    call set_ports
    ld a,1
    ld (Tr_Built),a
.show
    ld a,#24                ; ACT и высота логотипа 24 пикселя
    ld (Tr_LogoSAT+1),a
    ld (Tr_LogoSAT+7),a
    ld a,#22
    ld (Tr_PathSAT+1),a
    ld (Tr_PathSAT+7),a
    ld (Tr_DriveSAT+1),a
    ld (Tr_FilterSAT+1),a
Tr_Update
    ld ix,Fields
    ld iy,Tr_SAT
    ld b,TR_COUNT
    ld c,TR_TILE
.loop
    push bc
    call Bn_State
    pop bc
    cp 2
    jr z,.active
    ld a,(PlayState)
    cp PS_PLAYING
    jr nz,.paused
    ld a,b
    cp TR_COUNT-TR_PLAY
    jr z,.active
    jr .normal
.paused
    cp PS_PAUSED
    jr nz,.normal
    ld a,b
    cp TR_COUNT-TR_PAUSE
    jr nz,.normal
.active
    ld a,TR_COUNT*2
    jr .tile
.normal
    xor a
.tile
    add a,c
    ld (iy+4),a
    ld (iy+1),#22
    ld de,6
    add iy,de
    ld de,FLD_SIZE
    add ix,de
    inc c
    inc c
    djnz .loop
    jp Tr_Send

; Перед переключением страницы отключить спрайты вида. Курсор принадлежит ядру.
Tr_Leave
    call WaveHide
    ld hl,Tr_SAT+1
    ld de,6
    ld b,TR_COUNT+6
.hide
    res 5,(hl)
    add hl,de
    djnz .hide
    call Tr_Send
    jp Pulse_Sync
Tr_Send
    ld a,(MenuKind)
    ld b,DriveTile
    ld c,FilterTile
    dec a
    jr nz,.filter
    ld b,DriveTile+PressedOffset
.filter
    dec a
    jr nz,.save
    ld c,FilterTile+PressedOffset
.save
    ld a,b
    ld (Tr_DriveSAT+4),a
    ld a,c
    ld (Tr_FilterSAT+4),a
    ld hl,Tr_Dma
    jp set_ports
    include "src/view/edges.asm"
    include "src/ts/dma.asm"
    include "src/view/sprites.inc"
