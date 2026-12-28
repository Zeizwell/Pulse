; Sound Tracker (.STC) — AY API v3. Один или два независимых потока (02TS).
; Код #4000, за End — исходный файл, без перемещения его указателей.
; Оба экземпляра синтезатора имеют свои каналы, период и состояние R13.
; Входы вызываются через AYCall. TICK работает только в IM1, не делает EI.
    module STC
    AY_ENTRY AY_CHECK,Check
    AY_ENTRY AY_PLAY,Play
    AY_ENTRY AY_TICK,Tick
    AY_ENTRY AY_STOP,AYSilence
    AY_ENTRY AY_QUERY,ReadAY
    AY_ENTRY AY_RESUME,Success
    AY_ENTRY AY_INIT,Init
    AY_ENTRY AY_GET_ROW,CopyRow
    AY_ENTRY AY_PREPARE,Success

; Длина в заголовке компилятора не обязательна. Границы берём из Length32
; либо из двух полей длины перед 02TS. Проверять оба модуля до PLAY.
Check
    ld a,LoadSTC
    ld (LoadStage),a
    ld hl,(Length32)
    ld (First.Size),hl
    ld de,27
    or a
    sbc hl,de
    jp c,Invalid
    ld hl,End
    ld (First.Base),hl
    ld de,(Length32)
    add hl,de
    ld de,-16
    add hl,de
    push hl
    pop ix
    ld a,(ix+12)
    cp '0'
    jr nz,.one
    ld a,(ix+13)
    cp '2'
    jr nz,.one
    ld a,(ix+14)
    cp 'T'
    jr nz,.one
    ld a,(ix+15)
    cp 'S'
    jr nz,.one
    call Tag
    jp nz,Invalid
    ld l,(ix+4)
    ld h,(ix+5)
    ld (First.Size),hl
    ld de,End
    add hl,de
    jp c,Invalid
    ld (Second.Base),hl
    ld de,6
    add ix,de
    call Tag
    jp nz,Invalid
    ld e,(ix+4)
    ld d,(ix+5)
    ld (Second.Size),de
    ld hl,(First.Size)
    add hl,de
    jp c,Invalid
    ld de,16
    add hl,de
    jp c,Invalid
    ld de,(Length32)
    or a
    sbc hl,de
    jp nz,Invalid
    ld a,2
    jr .require
.one
    ld a,1
.require
    ld (Chips),a
    ld b,0
    call Pulse_RequireAY
    ret nz
    call First.Validate
    ret nz
    ld a,(Chips)
    dec a
    jp nz,Second.Validate
Success
    xor a
    ret
Tag
    ld a,(ix)
    cp 'S'
    ret nz
    ld a,(ix+1)
    cp 'T'
    ret nz
    ld a,(ix+2)
    cp 'C'
    ret nz
    ld a,(ix+3)
    cp '!'
    ret
Invalid
    ld a,ERR_FORMAT
    or a
    ret
Chips db 1
Scanning db 0
SavedSP dw 0
Changed db 0
Primed db 0

; CHECK и INIT могут выйти из вложенной проверки. При ошибке вернуть
; стек вызывающей стороны. В IM1 исполняются уже проверенные потоки.
Reject
    ld sp,(SavedSP)
    jp Invalid

Init
    ld a,LoadSTC
    ld (LoadStage),a
    ld (SavedSP),sp
    ld hl,TrackData
    ld de,TrackData+1
    ld bc,T_LIST+255-1
    ld (hl),0
    ldir
    ld a,(Chips)
    ld b,a
    add a,a
    add a,b
    ld (TrackData+T_CHANNELS),a
    ld a,(First.Total)
    ld (TrackData+T_ORDERS),a
    ld b,a
    ld de,TrackData+T_LIST
    ld hl,(First.Orders)
    ld ix,ScanSeen
    xor a
    dup 32,n
    ld (ix+n),a
    edup
.list
    ld a,(hl)
    ld (de),a
    inc de
    inc hl
    inc hl
    push hl
    ld l,a
    ld h,0
    push de
    ld de,ScanSeen
    add hl,de
    pop de
    bit 0,(hl)
    jr nz,.known
    inc (hl)
    ld hl,TrackData+T_PATTERNS
    inc (hl)
.known
    pop hl
    djnz .list
    ld a,(End)
    ld (TrackData+T_SPEED),a
    ld a,50
    ld (TrackData+T_HZ),a
    ld a,1
    ld (Scanning),a
    call First.Scan
    ld a,(Chips)
    dec a
    call nz,Second.Scan
    xor a
    ld (Scanning),a
    ld a,TRACK_ESTIMATE
    ld (TrackData+T_FLAGS),a
    ld hl,(First.Duration)
    ld (TrackData+T_TICKS),hl
    ld hl,(First.Duration+2)
    ld (TrackData+T_TICKS+2),hl
Metadata
    ld a,(Chips)
    ld (AyChips),a
    ld a,(End)
    ld (AySpeed),a
    ld a,(First.Total)
    ld (AyLength),a
    ld a,#3f
    ld (AyFlags),a
    ; Поле +7 содержит служебную подпись компилятора, название берёт Q_NAME из файла.
    jp Success

Play
    call ResetAY
    call Metadata
    call ResetRows
    CoreCopyWords RowData,RowFront,RowSize
    xor a
    ld (AyFxActive),a
    ld (EndCount),a
    ld (EndCount+1),a
    ld (Changed),a
    ld (Primed),a
    call First.Reset
    ld a,(Chips)
    dec a
    call nz,Second.Reset
    jp Success

; Выход регистров предшествует всем копированиям и расчёту. На первом
; прерывании посылаем нулевой буфер. Зацикленный пакет уже не выводим.
Tick
    ld a,(First.Finished)
    or a
    jp nz,AYFinish
    call First.Output
    ld a,(Chips)
    dec a
    jr z,.published
    call Second.Output
    ld bc,#fffd
    ld a,#ff
    out (c),a
.published
    ld a,(Primed)
    or a
    jp z,.prepare
    call First.Publish
    ld a,(Chips)
    dec a
    call nz,Second.Publish
    ld a,(First.OrderIndex)
    ld (AyOrder),a
    ld a,(First.Pattern)
    ld (AyPattern),a
    ld a,(First.Row)
    ld (AyRow),a
    ld a,(Changed)
    ld (RowData+R_UPDATED),a
    or a
    jr z,.same
    ld hl,(RowSerial)
    inc hl
    ld (RowSerial),hl
    ld (RowData+R_SERIAL),hl
    CoreCopyWords AYEventsNext,AyEvents,6*AyEventSize
.same
    call AYLevels
    CoreCopyWords RowData,RowFront,RowSize
    ld hl,(RowData+R_TIME)
    ld (AyTicks),hl
    ld hl,(RowData+R_TIME+2)
    ld (AyTicks+2),hl
.prepare
    ld a,1
    ld (Primed),a
    xor a
    ld (Changed),a
    call First.Calculate
    ld a,(Chips)
    dec a
    ret z
    jp Second.Calculate

; Один экземпляр на чип. Вызовы не делят переменные и указатели команд.
    macro ST_ENGINE part, slot, selectByte, changeBits
    module part
Base dw 0
Size dw 0
Speed db 0
Total db 0
Orders dw 0
Samples ds 32
Ornaments ds 32
Patterns ds 64
Duration ds 4

; Состояние от State до StateEnd очищается при каждом PLAY.
State
StreamA dw 0
StreamB dw 0
StreamC dw 0
TickCounter db 0
OrderIndex db 0
Row db 0
Pattern db 0
Finished db 0
Regs ds 14
; IX+0 курсор сэмпла, +1 нота, +2 счётчик пропусков, +3 сэмпл,
; +5 орнамент, +7 остаток сэмпла. Перед ними режим ENV и шаг пропуска.
    db 0,0
ChannelA ds 8
    db 0,0
ChannelB ds 8
    db 0,0
ChannelC ds 8
StateEnd
SampleA equ ChannelA+3
SampleB equ ChannelB+3
SampleC equ ChannelC+3
NoSample db #ff

; HL — относительный адрес, DE — требуемая длина. Возврат HL абсолютный.
Range
    push hl
    add hl,de
    jp c,@STC.Reject
    ld de,(Size)
    ex de,hl
    or a
    sbc hl,de
    jp c,@STC.Reject
    pop hl
    ld de,(Base)
    add hl,de
    ret
HeaderPtr
    ld l,(ix)
    ld h,(ix+1)
    inc ix
    inc ix
    ret
Validate
    ld (@STC.SavedSP),sp
    ld hl,0
    ld de,27
    call Range
    ld a,(hl)
    or a
    jp z,@STC.Reject
    ld (Speed),a
    inc hl
    push hl
    pop ix
    call HeaderPtr
    push hl
    ld de,1
    call Range
    ld a,(hl)
    inc a
    jp z,@STC.Reject
    ld (Total),a
    inc hl
    ld (Orders),hl
    ld l,a
    ld h,0
    add hl,hl
    inc hl
    ex de,hl
    pop hl
    push hl
    call Range
    call HeaderPtr
    push hl
    ld de,33
    call Range
    call HeaderPtr
    ld (PatternOffset),hl
    ld de,7
    call Range
    ; На старых дисках таблица орнаментов иногда предшествует позициям.
    pop de
    pop hl
    or a
    sbc hl,de
    add hl,de
    jr c,.orderFirst
    ld (OrnLimit),hl
    ld h,d
    ld l,e
    jr .index
.orderFirst
    push hl
    ld hl,(PatternOffset)
    ld (OrnLimit),hl
    pop hl
.index
    ld (SampleLimit),hl
    ld (OrnOffset),de
    ld hl,Samples
    ld de,Samples+1
    ld bc,127
    ld (hl),0
    ldir
    ld hl,27
    ld de,(SampleLimit)
    ld ix,Samples
    ld bc,99
    call IndexItems
    ld hl,(OrnOffset)
    ld de,(OrnLimit)
    ld ix,Ornaments
    ld bc,33
    call IndexItems
    ld hl,(Ornaments)
    ld a,h
    or l
    jp z,@STC.Reject
    ld hl,(PatternOffset)
    ld b,32
.pattern
    ld de,7
    call Range
    ld a,(hl)
    cp 32
    jr nc,.end
    add a,a
    ld e,a
    ld d,0
    push hl
    ld hl,Patterns
    add hl,de
    ex de,hl
    pop hl
    inc hl
    ld a,(de)
    inc de
    ex de,hl
    or (hl)
    jr nz,.end
    ld (hl),d
    dec hl
    ld (hl),e
    ex de,hl
    ld de,6
    add hl,de
    ld de,(Base)
    or a
    sbc hl,de
    djnz .pattern
.end
    ld hl,(Orders)
    ld a,(Total)
    ld b,a
.check
    ld a,(hl)
    cp 32
    jp nc,@STC.Reject
    inc hl
    inc hl
    djnz .check
    xor a
    ret
SampleLimit dw 0
OrnOffset dw 0
OrnLimit dw 0
PatternOffset dw 0

; Составляем таблицу адресов по номерам. Деления и линейного поиска в IM1 нет.
IndexItems
    ld (Limit),de
.next
    push hl
    add hl,bc
    jp c,@STC.Reject
    ld de,(Limit)
    ex de,hl
    or a
    sbc hl,de
    pop hl
    ret c
    push hl
    push bc
    ld d,b
    ld e,c
    call Range
    ld a,(hl)
    cp 16
    jr nc,.itemskip
    inc hl
    add a,a
    ld e,a
    ld d,0
    push ix
    pop bc
    ex de,hl
    add hl,bc
    ld (hl),e
    inc hl
    ld (hl),d
.itemskip
    pop bc
    pop hl
    add hl,bc
    jr .next
Limit dw 0

Reset
    xor a
    ld hl,State
    ld de,State+1
    ld bc,StateEnd-State-1
    ld (hl),a
    ldir
    ld hl,NoSample
    ld (StreamA),hl
    ld hl,@STC.SilentSample
    ld (SampleA),hl
    ld (SampleB),hl
    ld (SampleC),hl
    ld hl,(Ornaments)
    ld (ChannelA+5),hl
    ld (ChannelB+5),hl
    ld (ChannelC+5),hl
    dec a
    ld (ChannelA+7),a
    ld (ChannelB+7),a
    ld (ChannelC+7),a
    ld (OrderIndex),a
    ld a,1
    ld (TickCounter),a
    ret

; При INIT повторяем только чтение строк. Синтез и порты не вызываются.
Scan
    call Reset
    ld hl,0
    ld (Duration),hl
    ld (Duration+2),hl
    ld (Budget),hl
.row
    ld hl,(Budget)
    dec hl
    ld (Budget),hl
    ld a,h
    or l
    jp z,@STC.Reject
    call DecodeRow
    ld a,(Finished)
    or a
    ret nz
    ld a,(Speed)
    ld e,a
    ld d,0
    ld hl,(Duration)
    add hl,de
    ld (Duration),hl
    jr nc,.row
    ld hl,Duration+2
    inc (hl)
    jr .row
Budget dw 0

; Не читать за пределом файла ни при поиске #FF, ни на параметре ENV.
; Декодер повторно использует проверенные неизменяемые потоки.
Guard
    push hl
    ld de,(Base)
    or a
    sbc hl,de
    ld de,(Size)
    or a
    sbc hl,de
    jp nc,@STC.Reject
    pop hl
    ret
LoadStream
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    push hl
    ld hl,(Base)
    add hl,de
    jp c,@STC.Reject
    call Guard
    ex de,hl
    pop hl
    ret
Advance
    ld a,(OrderIndex)
    inc a
    ld hl,Total
    cp (hl)
    jr c,.load
    ld a,1
    ld (Finished),a
    ret
.load
    ld (OrderIndex),a
    ld l,a
    ld h,0
    add hl,hl
    ld de,(Orders)
    add hl,de
    ld a,(hl)
    ld (Pattern),a
    inc hl
    ld c,(hl)
    ld a,c
    ld (Transpose),a
    ld a,(Pattern)
    add a,a
    ld e,a
    ld d,0
    ld hl,Patterns
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)
    ld a,d
    or e
    jp z,@STC.Reject
    ex de,hl
    call LoadStream
    ld (StreamA),de
    call LoadStream
    ld (StreamB),de
    call LoadStream
    ld (StreamC),de
    xor a
    ld (Row),a
    ret

Calculate
    ld a,(Finished)
    or a
    ret nz
    ld hl,TickCounter
    dec (hl)
    jp nz,Synthesize
    ld a,(Speed)
    ld (hl),a
    ld a,(@STC.Changed)
    or changeBits
    ld (@STC.Changed),a
    call DecodeRow
    ld a,(Finished)
    or a
    ret nz
    jp Synthesize

DecodeRow
    ld hl,Row
    inc (hl)
    ld a,(ChannelA+2)
    or a
    jr nz,.ready
    ld hl,(StreamA)
    ld a,(OrderIndex)
    inc a
    jr z,.first
    call Guard
.first
    ld a,(hl)
    inc a
    jr nz,.ready
    call Advance
    ld a,(Finished)
    or a
    ret nz
.ready
    ld ix,ChannelA
    ld iy,RowData+R_CELLS+slot*3*CELL_SIZE
    ld hl,(StreamA)
    call Channel
    ld (StreamA),hl
    ld ix,ChannelB
    ld iy,RowData+R_CELLS+(slot*3+1)*CELL_SIZE
    ld hl,(StreamB)
    call Channel
    ld (StreamB),hl
    ld ix,ChannelC
    ld iy,RowData+R_CELLS+(slot*3+2)*CELL_SIZE
    ld hl,(StreamC)
    call Channel
    ld (StreamC),hl
    ret

Channel
    ld a,(@STC.Scanning)
    or a
    jr nz,.step
    ld a,(OrderIndex)
    ld (iy+C_ORDER),a
    ld a,(Pattern)
    ld (iy+C_PATTERN),a
    ld a,(Row)
    ld (iy+C_ROW),a
    ld a,(Speed)
    ld (iy+C_SPEED),a
    ld (iy+C_NOTE),NO_FIELD
    ld (iy+C_INSTR),NO_FIELD
    ld (iy+C_ORN),NO_FIELD
    ld (iy+C_VOLUME),NO_FIELD
    ld (iy+C_ENV),NO_FIELD
    ld (iy+C_FLAGS),0
    ld (iy+C_FXCOUNT),0
    call @STC.BeginLog
.step
    dec (ix+2)
    ret p
    ld a,(ix-1)
    ld (ix+2),a
    ld b,64
.decode
    ld a,(@STC.Scanning)
    or a
    jr z,.log
    call Guard
    jr .byte
.log
    call @STC.Log
.byte
    ld a,(hl)
    inc hl
    cp #60
    jr c,.note
    cp #70
    jr c,.sample
    cp #80
    jr c,.orn
    jr z,.rest
    cp #81
    ret z
    cp #82
    jr z,.off
    cp #8f
    jr c,.env
    sub #a1
    ld (ix+2),a
    ld (ix-1),a
    ld c,a
    ld a,FX_SKIP
    call @STC.Effect
.more
    djnz .decode
    jp @STC.Reject
.note
    ld (ix+1),a
    ld (ix+0),0
    ld (ix+7),32
    ld c,a
    ld a,(Transpose)
    add a,c
    cp 96
    jr c,.valid
    ld a,NO_FIELD
.valid
    ld (iy+C_NOTE),a
    call @STC.LogNote
    ret
.rest
    ld (ix+7),#ff
    ld (iy+C_NOTE),NOTE_RELEASE
    ret
.sample
    and 15
    ld (iy+C_INSTR),a
    push hl
    ld hl,Samples
    call Item
    ld (ix+3),e
    ld (ix+4),d
    pop hl
    jr .more
.off
    ld (iy+C_ENV),15
    ld c,0
    ld a,FX_ENV_OFF
    call @STC.Effect
    xor a
.orn
    and 15
    ld (iy+C_ORN),a
    ld (ix-2),0
    call SelectOrn
    jr .more
.env
    sub #80
    ld (Regs+13),a
    ld (iy+C_ENV),a
    ld c,a
    call Guard
    ld a,(hl)
    ld (Regs+11),a
    inc hl
    ld a,FX_ENVELOPE
    call @STC.Effect
    ld (ix-2),1
    xor a
    call SelectOrn
    jp .more
SelectOrn
    push hl
    ld hl,Ornaments
    call Item
    ld (ix+5),e
    ld (ix+6),d
    pop hl
    ret
Item
    add a,a
    ld e,a
    ld d,0
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)
    ld a,d
    or e
    jp z,@STC.Reject
    ret

; Вывод исходного STC: при ненулевом R13 пишутся 13..0, иначе 10..0.
; Решение принимает генератор огибающей, совпадение двух форм не отменяет OUT.
Output
    ld bc,#fffd
    ld a,selectByte
    out (c),a
    ld a,(Regs+13)
    or a
    ld hl,Regs+13
    ld a,13
    jr nz,.send
    ld hl,Regs+10
    ld a,10
.send
    ld b,#ff
    out (c),a
    ld b,#bf
    outd
    dec a
    jp p,.send
    ret
Publish
    ld hl,Regs
    ld de,AyRegs+slot*14
    dup 13
    ldi
    edup
    ld a,(hl)
    or a
    jr z,.skip
    ld (AyShapes+slot),a
    jr .shape
.skip
    dec a
.shape
    ld (de),a
    dup 3,n
    ld a,(Regs+8+n)
    ld (AyNotes+slot*6+n*2+1),a
    or a
    ld a,NO_FIELD
    jr z,$+9
    ld a,(Transpose)
    ld hl,ChannelA+10*n+1
    add a,(hl)
    ld (AyNotes+slot*6+n*2),a
    edup
    ret
; Шаг сэмпла STC: громкость и старшие биты сдвига, маски, младший байт.
ReadSample:
    ld d,#00
    ld e,a
    add a,a
    add a,e
    ld e,a
    add ix,de
    ld a,(ix+1)
    bit 7,a
    ld c,#10
    jp nz,NoiseMask
    ld c,d
NoiseMask:
    bit 6,a
    ld b,#02
    jp nz,ToneMask
    ld b,d
ToneMask:
    and #1f
    ld h,a
    ld e,(ix+2)
    ld a,(ix+0)
    push af
    and #f0
    rrca
    rrca
    rrca
    rrca
    ld d,a
    pop af
    and #0f
    ld l,a
    bit 5,(ix+1)
    ret z
    set 4,d
    ret
; IX — состояние канала. C — номер шага до увеличения счётчика.
; В конце сэмпла перейти на цикл либо заглушить канал.
StopSample:
    ld (ix+7),#ff
    ret
StepSample:
    ld a,(ix+7)
    inc a
    ret z
    dec a
    dec a
    ld (ix+7),a
    push af
    ld a,(ix+0)
    ld c,a
    inc a
    and #1f
    ld (ix+0),a
    pop af
    ret nz
    ld e,(ix+3)
    ld d,(ix+4)
    ld hl,#0060
    add hl,de
    ld a,(hl)
    dec a
    jp m,StopSample
    ld c,a
    inc a
    and #1f
    ld (ix+0),a
    inc hl
    ld a,(hl)
    inc a
    ld (ix+7),a
    ret
SetNoise:
    ld a,c
    or a
    ret nz
    ld a,h
    ld (Regs+6),a
    ret
; ENV=1 запускает форму один раз, 2 оставляет текущую огибающую.
SetEnvelope:
    ld a,(ix+7)
    inc a
    ret z
    ld a,(ix-2)
    or a
    ret z
    cp #02
    jp z,HoldShape
    ld (ix-2),#02
    jp EnableEnvelope
HoldShape:
    xor a
    ld (Regs+13),a
EnableEnvelope:
    set 4,(hl)
    ret
; Сведение микшера, шума и огибающей повторяет порядок A, B, C
; из исходного STC. Старшие биты периода не маскируем до вывода.
Synthesize:
    ld ix,ChannelA
    call StepSample
    ; При выключенном A не читать случайный индекс из C.
    ld a,(ix+7)
    inc a
    jr nz,.active
    ld (Regs+7),a
    jp VolumeA
.active
    ld a,c
    ld (SampleStep),a
    ld ix,(SampleA)
    call ReadSample
    ld a,c
    or b
    rrca
    ld (Regs+7),a
    ld ix,ChannelA
    ld a,(ix+7)
    inc a
    jp z,VolumeA
    call SetNoise
    call Tone
    ld (Regs+0),hl
VolumeA:
    ld hl,Regs+8
    ld (hl),a
    call SetEnvelope
    ld ix,ChannelB
    call StepSample
    ld a,(ix+7)
    inc a
    jp z,VolumeB
    ld a,c
    ld (SampleStep),a
    ld ix,(SampleB)
    call ReadSample
    ld a,(Regs+7)
    or c
    or b
    ld (Regs+7),a
    call SetNoise
    ld ix,ChannelB
    call Tone
    ld (Regs+2),hl
VolumeB:
    ld hl,Regs+9
    ld (hl),a
    call SetEnvelope
    ld ix,ChannelC
    call StepSample
    ld a,(ix+7)
    inc a
    jp z,VolumeC
    ld a,c
    ld (SampleStep),a
    ld ix,(SampleC)
    call ReadSample
    ld a,(Regs+7)
    rlc c
    rlc b
    or b
    or c
    ld (Regs+7),a
    call SetNoise
    ld ix,ChannelC
    call Tone
    ld (Regs+4),hl
VolumeC:
    ld hl,Regs+10
    ld (hl),a
    call SetEnvelope
    ret
Tone:
    ld a,l
    push af
    push de
    ld l,(ix+5)
    ld h,(ix+6)
SampleStep equ $+1
    ld de,0
    add hl,de
    ld a,(ix+1)
    add a,(hl)
Transpose equ $+1
    add a,#00
    add a,a
    ld e,a
    ld d,#00
    ; STC удваивает ноту в 8 битах. Отрицательный орнамент на C-1
    ; попадает за таблицу. Там в исходном плеере 29 байтов и начало
    ; файла. Не зависеть от соседних команд в сборке Pulse.
    ld hl,@STC.Periods
    cp 220
    jr z,.edge
    jr c,.period
    ld hl,(Base)
    push de
    ld de,-221
    add hl,de
    pop de
    jr .period
.edge
    ld hl,(Base)
    ld d,(hl)
    ld e,#c9
    jr .pair
.period
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)
.pair
    ex de,hl
    pop de
    pop af
    bit 4,d
    jr z,Subtract
    res 4,d
    add hl,de
    ret
Subtract:
    and a
    sbc hl,de
    ret

    endmodule
    endm
    ST_ENGINE First,0,#ff,7
    ST_ENGINE Second,1,#fe,56

; IY = текущая ячейка. Колонки имеют шаг 32, журналы шаг 64.
; Писать только в очередь следующего тика, не в видимый AyEvents.
BeginLog
    push hl
    push iy
    pop hl
    ld de,-(RowData+R_CELLS)
    add hl,de
    add hl,hl
    ld de,AYEventsNext
    add hl,de
    ld (LogPtr),hl
    ex de,hl
    ld hl,AyTicks
    dup 4
    ldi
    edup
    xor a
    ld (de),a
    inc de
    dec a
    ld (de),a
    pop hl
    ret
LogPtr dw 0
LogNote
    ld c,a
    ld a,(Scanning)
    or a
    ret nz
    push hl
    ld hl,(LogPtr)
    ld a,EventNote
    add a,l
    ld l,a
    ld (hl),c
    pop hl
    ret
Log
    push hl
    push bc
    ex de,hl
    ld hl,(LogPtr)
    ld a,l
    add a,EventCount
    ld l,a
    ld a,(hl)
    cp 19
    jr nc,.full
    inc (hl)
    ld b,a
    add a,l
    add a,EventCodes-EventCount
    ld l,a
    ld a,(de)
    ld (hl),a
    ld a,b
    add a,l
    add a,EventOffsets-EventCodes
    ld l,a
    ld (hl),e
    inc l
    ld a,d
    sub high End
    ld (hl),a
    jr .done
.full
    set 7,(hl)
.done
    pop bc
    pop hl
    ret

; A = FX_*, C = параметр. Для ENV значение — период из байта перед HL.
Effect
    ld e,a
    ld a,(Scanning)
    or a
    ret nz
    ld a,(iy+C_FXCOUNT)
    cp FX_COUNT
    jr nc,.overflow
    inc (iy+C_FXCOUNT)
    push hl
    push bc
    ld d,0
    ld b,e
    ld a,e
    cp FX_ENVELOPE
    ld e,0
    jr nz,.put
    dec hl
    ld e,(hl)
.put
    push iy
    pop hl
    ld a,(iy+C_FXCOUNT)
    dec a
    add a,a
    add a,a
    add a,C_FX
    add a,l
    ld l,a
    jr nc,.fits
    inc h
.fits
    ld (hl),b
    inc hl
    ld (hl),c
    inc hl
    ld (hl),e
    inc hl
    ld (hl),d
    pop bc
    pop hl
    ret
.overflow
    set 0,(iy+C_FLAGS)
    ret
SilentSample ds 98,0
; Периоды оригинального Sound Tracker, C-1 ... B-8.
Periods:
    db #f8,#0e,#10,#0e,#60,#0d,#80,#0c,#d8,#0b,#28,#0b
    db #88,#0a,#f0,#09,#60,#09,#e0,#08,#58,#08,#e0,#07
    db #7c,#07,#08,#07,#b0,#06,#40,#06,#ec,#05,#94,#05
    db #44,#05,#f8,#04,#b0,#04,#70,#04,#2c,#04,#f0,#03
    db #be,#03,#84,#03,#58,#03,#20,#03,#f6,#02,#ca,#02
    db #a2,#02,#7c,#02,#58,#02,#38,#02,#16,#02,#f8,#01
    db #df,#01,#c2,#01,#ac,#01,#90,#01,#7b,#01,#65,#01
    db #51,#01,#3e,#01,#2c,#01,#1c,#01,#0b,#01,#fc,#00
    db #ef,#00,#e1,#00,#d6,#00,#c8,#00,#bd,#00,#b2,#00
    db #a8,#00,#9f,#00,#96,#00,#8e,#00,#85,#00,#7e,#00
    db #77,#00,#70,#00,#6b,#00,#64,#00,#5e,#00,#59,#00
    db #54,#00,#4f,#00,#4b,#00,#47,#00,#42,#00,#3f,#00
    db #3b,#00,#38,#00,#35,#00,#32,#00,#2f,#00,#2c,#00
    db #2a,#00,#27,#00,#25,#00,#23,#00,#21,#00,#1f,#00
    db #1d,#00,#1c,#00,#1a,#00,#19,#00,#17,#00,#16,#00
    db #15,#00,#13,#00,#12,#00,#11,#00,#10,#00,#0f,#00

; Хвост таблицы для нештатных индексов 96..109. Только данные.
    dw #ae21,#afc0,#3eb6,#200d,#d605,#2b03,#2b2b,#fd0e,#ff06,#79ed,#bf06,#abed,#f23d,#c42f
    align 512,0
End
    assert End <= #5800
    endmodule
