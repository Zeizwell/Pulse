; Форматы AY
IsAY
    cp FMT_PT3
    ret z
    cp FMT_PT2
    ret c
    cp FMT_PSG+1
    jr nc,.no
    cp a
    ret
.no
    cp FMT_PT3
    ret

AYCall
    SETPAGE1 PAGE_AY
    SETPAGE2 PAGE_AY+1
    SETPAGE3 PAGE_AY+2
    call .run
    ld e,a
    RESTPAGE3
    RESTPAGE2
    RESTPAGE1
    ld a,e
    or a
    ret
.run jp (hl)

; Таблица плагинов. Страница, адрес образа в окне 2, длина вместе с рабочими данными.
AYSelect
    ld a,(NewFormat)
    cp FMT_PT3
    jp z,.pt
    cp FMT_PT2
    jr z,.pt
    cp FMT_FTC
    jr z,.ft1
    cp FMT_STC
    jr z,.stc
    cp FMT_PSG
    jr z,.vtx
    cp FMT_YM
    jr z,.vtx
    cp FMT_VTX
    jr z,.vtx
    cp FMT_FXM
    jr z,.fxm
    cp FMT_PSM
    jr z,.psm
    cp FMT_PSC
    jr z,.psc
    cp FMT_PT1
    jr z,.pt1
    cp FMT_AS0
    jr z,.asc
    cp FMT_ASC
    jr z,.asc
    cp FMT_STP
    jr z,.stp
    cp FMT_SQT
    jr z,.sqt
    ld a,ERR_FORMAT
    or a
    ret
.vtx
    ld a,PAGE_VTX
    ld hl,VTX.End-#4000
    jr .select
.fxm
    ld a,PAGE_FXM
    ld hl,FXM.End-#4000
    jr .select
.psm
    ld a,PAGE_PSM
    ld hl,PSM.End-#4000
    jr .select
.psc
    ld a,PAGE_PSC
    ld hl,PSC.End-#4000
    jr .select
.pt1
    ld a,PAGE_PT1
    ld hl,PT1.End-#4000
    jr .select
.stp
    ld a,PAGE_STP
    ld hl,STP.End-#4000
    jr .select
.sqt
    ld a,PAGE_SQT
    ld hl,SQT.End-#4000
    jr .select
.asc
    ld a,PAGE_ASC
    ld hl,ASC.End-#4000
    jr .select
.stc
    ld a,PAGE_STC
    ld hl,STC.End-#4000
    jr .select
.ft1
    ld a,PAGE_FT1
    ld hl,FT1.End-#4000
    jr .select
.pt ld a,PAGE_PT
    ld hl,PT.End-#4000
.select
    ld (ImageSize),hl
    ld (ImagePage),a
    ld hl,#8000
    ld (ImageStart),hl
    xor a
    ret
AYPrepare
    call AYSelect
    ret nz
    ld a,(NewFormat)
    cp FMT_PSG
    jr nz,.normal
    ld hl,(Length32+2)
    ld a,h
    or l
    jr nz,.size
    ld hl,(Length32)
    ld de,17
    or a
    sbc hl,de
    jr nc,.size
    ld a,ERR_FORMAT
    or a
    ret
.size
    ; PSG starts on a fresh page and ends before the waveform buffers.
    ld hl,(Length32+2)
    ld de,((PAGE_WAVE_A-PAGE_MUSIC)*#4000)>>16
    or a
    sbc hl,de
    jr c,.ok
    jr nz,.bad
    ld hl,(Length32)
    ld de,((PAGE_WAVE_A-PAGE_MUSIC)*#4000) & #ffff
    or a
    sbc hl,de
    jr c,.ok
    jr z,.ok
    jr .bad
.normal
    ; В сумме <= 48 КиБ. Не округлять модуль до сектора.
    ld hl,(Length32+2)
    ld a,h
    or l
    jr nz,.bad
    ld hl,(Length32)
    ld a,h
    or l
    jr z,.bad
    ld de,(ImageSize)
    add hl,de
    jr c,.bad
    ld de,#c000
    or a
    sbc hl,de
    jr c,.ok
    jr z,.ok
.bad ld a,ERR_SIZE
    or a
    ret
.ok call ResetAY
    xor a
    ld (TrackData+T_CHANNELS),a
    ld hl,(ImageSize)
    ld (AySize),hl
    ld de,#4000
    add hl,de
    ld (AyModule),hl
    SETPAGE1 PAGE_AY
    ld a,(ImagePage)
    SETPAGE2 a
    ld hl,(ImageStart)
    ld de,#4000
    ld bc,(ImageSize)
    ldir
    RESTPAGE2
    RESTPAGE1
    xor a
    ret

AYLoad
    ld a,LoadPTSize
    ld (LoadStage),a
    ld hl,AY_CHECK
    call AYCall
    jr nz,.fail
    ld a,LoadInit
    ld (LoadStage),a
    ld hl,AY_INIT
    call AYCall
    jr nz,.fail
    xor a
    ld (LoadStage),a
    ret
.fail
    cp ERR_FORMAT
    jr z,.probe
    or a
    ret
.probe
    ; Snapshot only on failure. No dependency on the current view bank.
    ld hl,(Length32)
    ld a,h
    ld (LoadProbe),a
    ld a,l
    ld (LoadProbe+1),a
    SETPAGE1 PAGE_AY
    ld hl,(AyModule)
    ld de,LoadProbe+2
    ld bc,4
    ldir
    ld bc,96
    add hl,bc
    ld bc,5
    ldir
    RESTPAGE1
    ld a,ERR_FORMAT
    or a
    ret

; FAT32 пишет сектора сразу за плагином. Образ кратен 512.
AYRead
    xor a
    ld (PlayState),a
    ld (Format),a
    call AYPrepare
    ret nz
    ld hl,(Length32+1)
    ld a,(Length32)
    or a
    jr nz,.round
    bit 0,l
    jr z,.even
.round
    inc hl
    inc hl
.even
    srl h
    rr l
    ld (Sectors),hl
    ld a,(NewFormat)
    cp FMT_PSG
    jr nz,.normal
    ld hl,#8000
    ld (AyModule),hl
    ld hl,#c000
    ld a,PAGE_MUSIC
    ld (ReadPage),a
    jr .loop
.normal
    ld a,PAGE_AY
    ld (ReadPage),a
    ld hl,(ImageSize)
    set 7,h
    set 6,h
.loop
    ld a,(ReadPage)
    SETPAGE3 a
    ld a,h
    neg
    srl a
    ld b,a
    ld a,(Sectors+1)
    or a
    jr nz,.fit
    ld a,(Sectors)
    cp b
    jr nc,.fit
    ld b,a
.fit
    push hl
    ld hl,(Sectors)
    ld e,b
    ld d,0
    or a
    sbc hl,de
    ld (Sectors),hl
    pop hl
    call Disk_Read
    ld d,a
    sbc a,a
    ld e,a
    RESTPAGE3
    ld a,e
    or a
    jp nz,DiskError
    ld hl,(Sectors)
    ld a,h
    or l
    jr z,.done
    ld a,d
    or a
    jp nz,DiskError
    ld hl,ReadPage
    inc (hl)
    ld hl,#c000
    jr .loop
.done
    call AYLoad
    ret nz
    ld a,(NewFormat)
    ld (Format),a
    ld a,PS_READY
    ld (PlayState),a
    xor a
    ret

; Сервисы для плагинов AY. Вызов с DI, из резидента в окне 0.
; Один раз на границе цикла вместо первого тика повторной позиции.
AYFinish
    ld hl,(EndCount)
    inc hl
    ld (EndCount),hl
    ld a,PS_READY
    ld (PlayState),a
AYSilence
    ; Пауза сохраняет готовый кадр. Заглушить второй чип первым, оставить выбранным #FF.
    ld a,(AyChips)
    cp 2
    jr nz,.first
    ld bc,#fffd
    ld a,#fe
    out (c),a
    call AYMuteSelected
.first
    ld bc,#fffd
    ld a,#ff
    out (c),a
    jp AYMuteSelected
; Выбранный чип: R10..R8=0. Не трогать R13 и подготовленный пакет.
AYMuteSelected
    ld d,10
.loop
    ld bc,#fffd
    out (c),d
    ld b,#bf
    xor a
    out (c),a
    dec d
    ld a,d
    cp 8
    jr nc,.loop
    xor a
    ret

; Перед публикацией кадра обновить время, уровни и флаг огибающей из AyNotes.
AYLevels
    ld hl,RowData+R_TIME
    ld b,4
.inc
    inc (hl)
    jr nz,.channels
    inc hl
    djnz .inc
.channels
    ld ix,RowData+R_CELLS
    ld hl,AyNotes+1
    ld a,(RowData+R_CHANNELS)
    ld b,a
    ld de,CELL_SIZE
.loop
    res 1,(ix+C_FLAGS)
    ld a,(hl)
    bit 4,a
    jr z,.fixed
    set 1,(ix+C_FLAGS)
.fixed
    and 15
    add a,a
    add a,a
    cp 60
    jr nz,.level
    ld a,64
.level
    ld (ix+C_LEVEL),a
    inc hl
    inc hl
    add ix,de
    djnz .loop
    ret

