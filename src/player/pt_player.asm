; PT2 / PT3. Один исходник, две области размещения.
; 1. Плагин в окне 1 (#4000) — входы SDK и синтезатор.
; 2. PT_RESIDENT в окне 0 — очередь IM1, публикация строк и анализ длительности.
; Резидент доступен при любом подключённом банке. Порядок и размер образа
; плагина сохраняем, музыка начинается с PT.End.
    ifndef PT_RESIDENT
; =========================================================================
; Pulse / AY API v3. Эталонный адаптер PT3, включая AlCo и пару 02TS.
; PT2 использует тот же синтезатор, но без строк и фонового расчёта.
;
; Ядро подключает рабочие страницы в #4000..#FFFF. Код допускает самомодификацию.
; End = начало файла. AYPrepare проверил, что весь файл помещается за кодом.
; Метки AY_* и макрос AY_ENTRY определены в sdk/ay_plugin.inc.
; Входы вызываются без аргументов в регистрах. SP восстановить, остальные
; регистры свободны. Для команд со статусом вернуть A=0 или код ERR_*.
;
; Загрузка   AYLoad -> CHECK -> INIT. Звук ещё не запущен.
; Старт      Backend_Play -> PLAY. После успеха ядро разрешает тики.
; Кадр       IM1 -> TICK, затем PlayerPump -> PREPARE в основном цикле.
; Пауза      STOP -> RESUME. Для повтора с начала вместо RESUME вызвать PLAY.
;
; Вид работает через sdk/pulse.inc. Прямой CALL #4000 попадёт в код вида!
; Pulse_Track    -> TrackData от INIT. Длительность и список позиций.
; Pulse_GetRow   -> RowCopy от GET_ROW. Ноты и эффекты прозвучавшей строки.
; Pulse_AY       -> снимок регистров и уровней. Обновляется даже между строками.
; Pulse_CheckEnd -> счётчик возвратов в цикл. Длительность для него не нужна.
; Форматы полей и пример чтения см. sdk/row.inc и sdk/shared.inc.
; =========================================================================
    module PT

; #4000 CHECK. NewFormat, Length32 и файл по End -> PTMode, адрес второй
; половины для 02TS. При ошибке ERR_FORMAT или ERR_TS запуск отменяется.
    AY_ENTRY AY_CHECK, CheckFile

; #4003 PLAY. DI. Режим от CHECK -> сброс позиции и счётчиков, инициализация
; PTSPlay. Для PT3 вывести тишину и подготовить первый тик. A=0.
    AY_ENTRY AY_PLAY, PlayFile

; #4006 TICK. Только IM1. Без статуса. Вывести готовый тик один раз,
; затем открыть его данные виду. При опоздании оставить AY без записей.
    AY_ENTRY AY_TICK, TickFile

; #4009 STOP. DI. Заглушить каналы. Ядро само выбирает PAUSED либо READY.
; Для PT3 сохранить подготовленный тик и позицию. Результат не используется.
    AY_ENTRY AY_STOP, StopFile

; #400C QUERY. Основной цикл. ReadAY копирует AyData в Reply при DI,
; возвращает A=0, HL=Reply, B=AyDataSize или ERR_DEVICE. На выходе EI
; при успехе. AYQuery заново задаёт HL и B после восстановления страниц.
    AY_ENTRY AY_QUERY, Info

; #400F RESUME. Возврат A=0 без новой инициализации. Следующий IM1
; продолжит с сохранённого кадра. Третий байт дополняет слот до 3 байт.
    assert $ == AY_RESUME
ResumeFile
    xor a
    ret
    nop

; #4012 INIT. NewFormat ещё активен. Заполнить AyTitle и TrackData.
; Неизвестная длительность (T_TICKS=0) не мешает запуску. A=0.
    AY_ENTRY AY_INIT, PTInit

; #4015 GET_ROW. Только PT3. Скопировать RowFront в RowCopy, вернуть A=0.
; Сравнение R_SERIAL с DE вызывающего вида выполняет ядро в GetRow.
    AY_ENTRY AY_GET_ROW, CopyRow

; #4018 PREPARE. Только PT3, основной цикл, PT3Ready=0. Рассчитать звук
; и события в закрытом буфере. Последней записью выставить PT3Ready=1.
; До следующего TICK буфер принадлежит IM1. A=0.
    AY_ENTRY AY_PREPARE, PT3Prepare
    assert $ == AY_PREPARE+3

; INIT вызывается после CHECK. Имя и позицию цикла взять из заголовка.
; Сканер считает время только PT3. Для PT2 остаётся обычный снимок AY.
PTInit
    call Metadata
    jp PT3Analyze
; CHECK. Сначала проверить Length32, только затем читать поля модуля.
; PTMode повторяет SETUP у PTSPlay. Бит 1 — PT2, 4 — два модуля,
; 5 — автоопределение AlCo. Не путать число модулей и число чипов.
CheckFile
    ld hl,(Length32)
    ld de,132
    or a
    sbc hl,de
    jp c,InvalidModule
    ld a,(NewFormat)
    cp FMT_PT2
    jr nz,.pt3
    ld a,(End)
    or a
    jp z,InvalidModule
    ld a,(End+1)
    or a
    jp z,InvalidModule
    ld hl,(Length32)
    ld de,131
    or a
    sbc hl,de
    ld b,h
    ld c,l
    ld hl,End+131
    ld a,#ff
    cpir
    jp nz,InvalidModule
    ld a,2
    ld (PTMode),a
    xor a
    ret
.pt3
    ld de,71
    or a
    sbc hl,de
    jp c,InvalidModule
    ; Как Pt_TS в FT2. 02TS хранит два полных модуля и 16 байт описания.
    ld de,(Length32)
    ld ix,End-16
    add ix,de
    ld a,(ix+12)
    cp '0'
    jr nz,.single
    ld a,(ix+13)
    cp '2'
    jr nz,.single
    ld a,(ix+14)
    cp 'T'
    jr nz,.single
    ld a,(ix+15)
    cp 'S'
    jr nz,.single
    call PTTag
    ret nz
    ld l,(ix+4)
    ld h,(ix+5)
    ld (PTFirstSize),hl
    ld bc,6
    add ix,bc
    call PTTag
    ret nz
    ld c,(ix+4)
    ld b,(ix+5)
    ld (PTSecondSize),bc
    ld hl,(PTFirstSize)
    add hl,bc
    jp c,InvalidModule
    ld bc,16
    add hl,bc
    jp c,InvalidModule
    or a
    sbc hl,de
    jp nz,InvalidModule
    ld de,(PTFirstSize)
    ld ix,End
    call PTHeader
    ret nz
    add ix,de
    ld (PTSecond),ix
    ld de,(PTSecondSize)
    call PTHeader
    ret nz
    ld a,16
    ld (PTMode),a
    jr .requireTS
.single
    ld ix,End
    call PTHeader
    ret nz
    ld a,32
    ld (PTMode),a
    ld a,(End+13)
    cp '7'
    jr c,.ok
    cp '9'+1
    jr nc,.ok
    ld a,(End+98)
    cp #20
    jr z,.ok
.requireTS
    ld a,2
    jr .require
.ok ld a,1
.require
    ld (AyChips),a
    ld b,0                  ; эффекты PT3 рассчитывает сам PTSPlay
    jp Pulse_RequireAY

; IX — запись половины 02TS. Метка PT3! и размер LE16 занимают 6 байт.
; На выходе Z при успехе, DE остаётся длиной всего файла.
PTTag
    ld a,(ix+0)
    cp 'P'
    jp nz,InvalidModule
    ld a,(ix+1)
    cp 'T'
    jp nz,InvalidModule
    ld a,(ix+2)
    cp '3'
    jp nz,InvalidModule
    ld a,(ix+3)
    cp '!'
    jp nz,InvalidModule
    xor a
    ret

; Быстрая проверка PT3 без запуска декодера. Имя редактора в первых
; байтах можно менять. Опознаём модуль по связям между его таблицами.
; IX база, DE размер одной половины, сохранить оба для вызова из 02TS.
; Выход A=0/Z или ERR_FORMAT/NZ. Изменяются AF, BC, HL.
PTHeader
    ld hl,202
    or a
    sbc hl,de
    jp nc,InvalidModule
    ld a,(ix+100)           ; тиков в строке
    or a
    jp z,InvalidModule
    ld a,(ix+101)           ; N позиций, цикл должен указывать внутрь
    cp (ix+102)
    jp c,InvalidModule
    jp z,InvalidModule      ; также исключает N=0
    ld c,a
    ld b,0
    ld hl,202               ; 201 байт заголовка, N позиций и маркер #FF
    add hl,bc
    ld b,h
    ld c,l
    or a
    sbc hl,de
    jp nc,InvalidModule
    ld l,(ix+103)
    ld h,(ix+104)
    or a
    sbc hl,bc               ; таблица не должна перекрывать список
    jp c,InvalidModule

    push ix
    pop hl
    ld bc,201
    add hl,bc
    ld b,(ix+101)
    ld c,0                  ; наибольший индекс для проверки границы
.orders
    ld a,(hl)               ; PT3 хранит номер паттерна, умноженный на 3
    cp #ff
    jp z,InvalidModule
.mod3
    sub 3
    jr nc,.mod3
    cp #fd                  ; 0 - 3, остаток был нулевым
    jp nz,InvalidModule
    ld a,(hl)
    cp c
    jr c,.next
    ld c,a
.next
    inc hl
    djnz .orders
    ld a,(hl)
    inc a
    jp nz,InvalidModule

    ; BC = первое допустимое смещение потока после последней тройки
    ; указателей. Не прибавлять базу IX до проверки смещений в файле.
    ld l,(ix+103)
    ld h,(ix+104)
    add hl,bc               ; B=0 после DJNZ, C=max(индекс)
    jr c,InvalidModule
    add hl,bc
    jr c,InvalidModule
    ld bc,6
    add hl,bc
    jr c,InvalidModule
    ld b,h
    ld c,l
    or a
    sbc hl,de
    jr nc,InvalidModule

    ; Для распознавания достаточно первой позиции. В ней может стоять
    ; любой паттерн. Для каждого канала проверить BC <= смещение < DE.
    push bc
    push ix
    pop hl
    ld bc,201
    add hl,bc
    ld c,(hl)               ; B=0, C=индекс первой позиции
    ld l,(ix+103)
    ld h,(ix+104)
    add hl,bc
    add hl,bc
    push ix
    pop bc
    add hl,bc
    pop bc
    ld a,3
.channel
    push af
    ld a,(hl)
    inc hl
    push hl
    ld h,(hl)
    ld l,a
    or a
    sbc hl,bc
    jr c,.badPointer
    add hl,bc
    or a
    sbc hl,de
    jr nc,.badPointer
    pop hl
    inc hl
    pop af
    dec a
    jr nz,.channel
    xor a
    ret
.badPointer
    pop hl
    pop af
InvalidModule
    ld a,ERR_FORMAT
    or a
    ret

; PLAY, прерывания запрещены. INIT переписывает команды самого плеера,
; в том числе обработчики семплов. После него is_ts = 0 или 1.
; Подготовить первый кадр до перехода ядра в PS_PLAYING.
PlayFile
    call ResetAY
    xor a
    ld (PT3EndPending),a
    ld hl,0
    ld (EndCount),hl
    call ResetRows
    call Metadata
    ld bc,#fffd
    ld a,#ff
    out (c),a
    ld a,(PTMode)
    ld (SETUP),a          ; поле режима внутреннего PTSPlay
    ld de,(PTSecond)
    ld hl,End
    call INIT             ; HL первый модуль, DE второй только при PTMode=16
    ld a,(is_ts)
    inc a
    ld (AyChips),a
    ld a,(PTMode)
    cp 2
    jp nz,PT3Prime
    xor a
    ret
; TICK из IM1. В PT2 оставлен штатный вывод. В PT3 вывод отдельно
; от расчёта, иначе повторная запись R13 перезапустит огибающую.
TickFile
    ld a,(PTMode)
    cp 2
    jp nz,PT3Output
    call PLAY             ; PT2 вызывает ROUT, если ещё есть данные
    ld a,(PT3EndPending)
    or a
    jp nz,CommitEnd
    jp Snapshot
StopFile
    ld a,(PTMode)
    cp 2
    jp nz,PT3Silence
    jp MUTE               ; штатный MUTE для PT2
Info
    jp ReadAY
; Один снимок на тик. Из IM1 нет вызовов экрана и доступа к FAT.
Snapshot
    ld hl,AyTicks
    ld b,4
.count
    inc (hl)
    jr nz,.done
    inc hl
    djnz .count
.done
    ld a,(VARS1+VRS.CurPos)
    ld (AyOrder),a
    ld a,(VARS1+VRS.Delay)
    ld (AySpeed),a
    ld a,(VARS1+VRS.CurRow)
    ld (AyRow),a
    ld hl,(VARS1+VRS.CrPsPtr)
    ld a,(hl)
    ld b,a
    ld a,(PTMode)
    cp 2
    ld a,b
    jr z,.pattern
    ld b,-1
.div inc b
    sub 3
    jr nc,.div
    ld a,b
.pattern
    ld (AyPattern),a
    ld hl,VARS1+VRS.AYREGS
    ld de,AyRegs
    ld bc,14
    ldir
    ld hl,VARS2+VRS.AYREGS
    ld bc,14
    ldir
    ; R13 с битом 7 — пропуск записи. Храним форму отдельно, даже если вид
    ; пропустил тик. Сам буфер и признак ретриггера не меняются.
    ld a,(AyRegs+13)
    bit 7,a
    jr nz,.second
    ld (AyShapes),a
.second
    ld a,(AyRegs+14+13)
    bit 7,a
    jr nz,.notes
    ld (AyShapes+1),a
.notes
    ld ix,VARS1+VRS.ChanA
    ld hl,AyRegs+8
    ld de,AyNotes
    call Three
    ld a,(is_ts)
    or a
    ret z
    ld ix,VARS2+VRS.ChanA
    ld hl,AyRegs+14+8
Three
    ld b,3
.ch
    ld a,(hl)
    and 31
    ld a,#ff
    jr z,.off
    ld a,(ix+CHP.Note)
.off
    ld (de),a
    inc de
    ld a,(hl)
    and 31
    ld (de),a
    inc de
    inc hl
    push bc
    ld bc,CHP
    add ix,bc
    pop bc
    djnz .ch
    ret

Metadata
    ld a,(AyChips)
    or a
    jr nz,.known
    inc a
    ld (AyChips),a
.known
    ld a,63
    ld (AyFlags),a
    ld a,(PTMode)
    cp 2
    jr nz,.pt3
    ld a,(End+1)
    ld (AyLength),a
    ld a,(End+2)
    ld (AyLoop),a
    ld hl,End+101
    ld bc,30
    jr .copy
.pt3
    ld a,(End+101)
    ld (AyLength),a
    ld a,(End+102)
    ld (AyLoop),a
    ld hl,End+30
    ld bc,32
.copy
    ld de,AyTitle
    ldir
    xor a
    ld (de),a
    ret
; Pulse. Это внутренний синтезатор. Таблица API плагина и правила вызова
; находятся в src/player/pt_player.asm. Вид вызывает только Pulse_* из sdk/pulse.inc.
;
; Путь данных PT3
;   PT3PrepareLocked -> PLAY -> PLAY_ для каждого чипа -> VARS1/2.AYREGS.
;   PD_LP2 считывает код из (BC) и запоминает смещение.
;   PL1D -> PT3MarkRow отмечает группу каналов. PT3Publish разбирает
;   их после расчёта обоих AY. Только PT3Output в IM1 публикует RowFront.
;   CHL1 -> PT3MarkEnd откладывает событие цикла первого модуля до вывода.
;   PT3Pack переносит признак записи R13 из старшего бита EnvTp.
;   Подмена SP допустима только под DI. После восстановления SP вызывать
;   PT3RestoreInt, чтобы не разрешить прерывания при старте и внутри IM1.

;Universal PT2'n'PT3 Turbo Sound player for ZX Spectrum
;(c)2004-2007 S.V.Bulba <vorobey@mail.khstu.ru>
;Specially for AlCo
;http://bulba.untergrund.net/ (http://bulba.at.kz/)

; Сборка синтезатора PT, смещения регистров, команды для патчей в RAM.
;Release number
Release EQU "0"

;Conditional assembly
;1) Current position counters at (Vars1+0) and (Vars2+0)
CurPosCounter=1
;2) Allow channels allocation bits at (SETUP)
ACBBAC=0
;3) Allow loop checking and disabling
LoopChecker=1
;4) Insert official identificator
Id=1
;5) Set IY for correct return to ZX Basic
Basic=0
TonA	EQU 0
TonB	EQU 2
TonC	EQU 4
Noise	EQU 6
Mixer	EQU 7
AmplA	EQU 8
AmplB	EQU 9
AmplC	EQU 10
Env	EQU 11
EnvTp	EQU 13
; Самомодификация при INIT. Константы ниже кодируют инструкции Z80.
; LD (метка),HL пишет сначала L, затем H. Смена формата восстанавливает
; все эти команды до первого PLAY. В ПЗУ такой декодер работать не будет.
OP_ADD_A_A      equ #87
OP_ADD_A_AT_HL  equ #86
OP_ADD_A_B      equ #80
OP_CP_D         equ #BA
OP_CP_E         equ #BB
OP_LD_A_D       equ #7A
OP_LD_A_E       equ #7B
PATCH_PT2_INDEX equ OP_ADD_A_A + 256*OP_ADD_A_AT_HL
PATCH_PT3_INDEX equ 0                  ; NOP / NOP
PATCH_PT2_SAMPLE equ #CB + 256*#51     ; BIT 2,C
PATCH_PT3_SAMPLE equ #18 + 256*(e_-SamCnv-2) ; JR e_ мимо конвертера PT2

;Features
;--------
;-Can be compiled at any address (i.e. no need rounding ORG
; address).
;-Variables (VARS) can be located at any address (not only after
; code block).
;-INIT subprogram checks PT3-module version and rightly
; generates both note and volume tables outside of code block
; (in VARS).
;-Two portamento (spc. command 3xxx) algorithms (depending of
; PT3 module version).
;-New 1.XX and 2.XX special command behaviour (only for PT v3.7
; and higher).
;-Any Tempo value are accepted (including Tempo=1 and Tempo=2).
;-TS modes: 2xPT3, 2xPT2 and PT v3.7 TS standard.
;-Fully compatible with Ay_Emul PT3 and PT2 players codes.
;-See also notes at the end of this source code.

;Limitations
;-----------
;-Can run in RAM only (self-modified code is used).
;-PT2 position list must be end by #FF marker only.

; Внутренние вызовы адаптера. Все используют рабочие страницы AY.
; INIT  — DI, HL начало файла (PT.End), DE второй модуль только для 02TS.
;         SETUP задан адаптером. Перестраивает таблицы и меняет код в RAM.
; PLAY  — один тик обоих чипов. PT3 оставляет результат в AYREGS,
;         PT2 сам передаёт его через ROUT. До INIT вызывать нельзя.
; MUTE  — глушение PT2. Пауза PT3 использует PT3Silence, чтобы сохранить
;         подготовленные значения громкости до возобновления.
; Здесь нет собственного HALT или цикла опроса клавиш. Ими управляет ядро.

;Identifier
	IF Id
	DB "=UniPT2/PT3/TS-Player r.",Release,"="
	ENDIF

	IF LoopChecker
CHECKLP	LD HL,SETUP
	BIT 0,(IY-100+VRS.ModNum)
	JR Z,CHL1
	SET 6,(HL)
	JR CHL2
CHL1	SET 7,(HL)
    push hl
    push bc
    push de
    call PT3MarkEnd
    pop de
    pop bc
    pop hl
CHL2	BIT 0,(HL)
	RET Z
	POP HL
	INC (IY-100+VRS.DelyCnt)
	INC (IY-100+VRS.ChanA+CHP.NtSkCn)
	XOR A
	LD (IY-100+VRS.AYREGS+AmplA),A
	LD (IY-100+VRS.AYREGS+AmplB),A
	LD (IY-100+VRS.AYREGS+AmplC),A
	RET
	ENDIF

MUTE	XOR A
	LD H,A
	LD L,A
	LD (VARS1+VRS.AYREGS+AmplA),A
	LD (VARS1+VRS.AYREGS+AmplB),HL
	LD (VARS2+VRS.AYREGS+AmplA),A
	LD (VARS2+VRS.AYREGS+AmplB),HL
	JP ROUT


INIT
;HL - AddressOfModule
;DE - AddresOf2ndModule
	PUSH DE
	PUSH HL
	LD HL,VARS
	LD (HL),0
	LD DE,VARS+1
	LD BC,VAR0END-VARS-1
	LDIR
	INC HL
	LD (VARS1+VRS.AdInPtA),HL ;ptr to zero
	LD (VARS2+VRS.AdInPtA),HL

	POP HL
	LD IY,VARS1+100
	LD A,(SETUP)
	AND 2
	JP NZ,I_PT2

	CALL INITPT3
	LD HL,PATCH_PT3_SAMPLE
	LD (SamCnv),HL
	LD A,OP_CP_D
	LD (OrnCP),A
	LD (SamCP),A
	LD A,OP_LD_A_E
	LD (OrnLD),A
	LD (SamLD),A
	LD A,OP_ADD_A_A
	LD (SamClc2),A
	POP HL
	;Use version and ton table of 1st module
	LD A,(IX+13-100) ;EXTRACT VERSION NUMBER
	SUB #30
	JR C,L20
	CP 10
	JR C,L21
L20	LD A,6
L21	LD (Version),A
	PUSH AF ;VolTable version
	CP 4
	LD A,(IX+99-100) ;TONE TABLE NUMBER
	RLA
	AND 7
	PUSH AF ;NoteTable number

	LD IY,VARS2+100
	LD A,(SETUP)
	AND 48
	JR Z,SelectPT3Decoder
	CP 16
	JR Z,TwoPT3s
	LD A,(Version)
	CP 7
	JR C,SelectPT3Decoder
	LD A,(IX+98-100) ;ALCO TS MARKER
	CP #20
	JR Z,SelectPT3Decoder
	LD HL,VARS1
	LD DE,VARS2
	LD BC,VRS
	LDIR
	SET 1,(IY-100+VRS.ModNum)
	LD C,A
	ADD A,A
	ADD A,C
	SUB 2
	LD (TSSub),A
	JR AlCoTS_
TwoPT3s	CALL INITPT3
AlCoTS_	LD A,1
	LD (is_ts),A
	SET 0,(IY-100+VRS.ModNum)

SelectPT3Decoder
	LD BC,PT3PD
	LD HL,PATCH_PT3_INDEX
	LD DE,PT3EMPTYORN
	JR INITCOMMON

I_PT2	CALL INITPT2
	LD HL,PATCH_PT2_SAMPLE
	LD (SamCnv),HL
	LD A,OP_CP_E
	LD (OrnCP),A
	LD (SamCP),A
	LD A,OP_LD_A_D
	LD (OrnLD),A
	LD (SamLD),A
	LD A,OP_ADD_A_B
	LD (SamClc2),A
	POP HL
	LD A,5
	LD (Version),A
	PUSH AF
	LD A,2
	PUSH AF

	LD A,(SETUP)
	AND 48
	JR Z,SelectPT2Decoder

	LD IY,VARS2+100
	LD A,1
	LD (is_ts),A
	SET 0,(IY-100+VRS.ModNum)
	CALL INITPT2

; Обе ветви PT2 сходятся здесь. В позиции хранится номер паттерна N.
; При PLAY код PsCalc получит A=N и HL на позиции. Две команды дают
; A=2*N+(HL)=3*N. Общий ADD A,A далее даёт смещение 6*N в таблице
; указателей каналов A, B, C. В PT3 позиция уже содержит 3*N.
SelectPT2Decoder
    LD BC,PT2PD             ; адрес обработчика для JP в PTDECOD
    LD HL,PATCH_PT2_INDEX   ; два байта кода для PsCalc
    LD DE,PT2EMPTYORN       ; начальный орнамент до команды выбора

INITCOMMON

	IF Basic
	LD IY,#5C3A
	ENDIF

	LD (PTDEC),BC      ; заменить операнд JP адресом PT2PD или PT3PD
	LD (PsCalc),HL     ; заменить обе инструкции целиком
	PUSH DE

;note table data depacker
;(c) Ivan Roshin
	LD DE,T_PACK
	LD BC,T1_+(2*49)-1
TP_0	LD A,(DE)
	INC DE
	CP 15*2
	JR NC,TP_1
	LD H,A
	LD A,(DE)
	LD L,A
	INC DE
	JR TP_2
TP_1	PUSH DE
	LD D,0
	LD E,A
	ADD HL,DE
	ADD HL,DE
	POP DE
TP_2	LD A,H
	LD (BC),A
	DEC BC
	LD A,L
	LD (BC),A
	DEC BC
	SUB low (#F8*2)
	JR NZ,TP_0

	INC A
	LD (VARS1+VRS.DelyCnt),A
	LD (VARS2+VRS.DelyCnt),A
	LD HL,#F001 ;H - CHP.Volume, L - CHP.NtSkCn
	LD (VARS1+VRS.ChanA+CHP.NtSkCn),HL
	LD (VARS1+VRS.ChanB+CHP.NtSkCn),HL
	LD (VARS1+VRS.ChanC+CHP.NtSkCn),HL
	LD (VARS2+VRS.ChanA+CHP.NtSkCn),HL
	LD (VARS2+VRS.ChanB+CHP.NtSkCn),HL
	LD (VARS2+VRS.ChanC+CHP.NtSkCn),HL
	POP HL
	LD (VARS1+VRS.ChanA+CHP.OrnPtr),HL
	LD (VARS1+VRS.ChanB+CHP.OrnPtr),HL
	LD (VARS1+VRS.ChanC+CHP.OrnPtr),HL
	LD (VARS2+VRS.ChanA+CHP.OrnPtr),HL
	LD (VARS2+VRS.ChanB+CHP.OrnPtr),HL
	LD (VARS2+VRS.ChanC+CHP.OrnPtr),HL

	POP AF

;NoteTableCreator (c) Ivan Roshin
;A - NoteTableNumber*2+VersionForNoteTable
;(xx1b - 3.xx..3.4r, xx0b - 3.4x..3.6x..VTII1.0)

	LD HL,NT_DATA
	LD D,0
	ADD A,A
	LD E,A
	ADD HL,DE
	LD E,(HL)
	INC HL
	SRL E
	SBC A,A
	AND #A7 ;#00 (NOP) or #A7 (AND A)
	LD (L3),A
	EX DE,HL
	LD BC,T1_
	ADD HL,BC

	LD A,(DE)
	ADD A,low T_
	LD C,A
	ADC A,T_/256
	SUB C
	LD B,A
	PUSH BC
	LD DE,NT_
	PUSH DE

	LD B,12
L1	PUSH BC
	LD C,(HL)
	INC HL
	PUSH HL
	LD B,(HL)

	PUSH DE
	EX DE,HL
	LD DE,23
	LD IXH,8

L2	SRL B
	RR C
L3	DB #19	;AND A or NOP
	LD A,C
	ADC A,D	;=ADC 0
	LD (HL),A
	INC HL
	LD A,B
	ADC A,D
	LD (HL),A
	ADD HL,DE
	DEC IXH
	JR NZ,L2

	POP DE
	INC DE
	INC DE
	POP HL
	INC HL
	POP BC
	DJNZ L1

	POP HL
	POP DE

	LD A,E
	CP low TCOLD_1
	JR NZ,CORR_1
	LD A,#FD
	LD (NT_+#2E),A

CORR_1	LD A,(DE)
	AND A
	JR Z,TC_EXIT
	RRA
	PUSH AF
	ADD A,A
	LD C,A
	ADD HL,BC
	POP AF
	JR NC,CORR_2
	DEC (HL)
	DEC (HL)
CORR_2	INC (HL)
	AND A
	SBC HL,BC
	INC DE
	JR CORR_1

TC_EXIT

	POP AF

;VolTableCreator (c) Ivan Roshin
;A - VersionForVolumeTable (0..4 - 3.xx..3.4x;
			   ;5.. - 2.x,3.5x..3.6x..VTII1.0)

	CP 5
	LD HL,#11
	LD D,H
	LD E,H
	LD A,#17
	JR NC,M1
	DEC L
	LD E,L
	XOR A
M1      LD (M2),A

	LD IX,VT_+16

	LD C,#F
INITV2  PUSH HL

	ADD HL,DE
	EX DE,HL
	SBC HL,HL

	LD B,#10
INITV1  LD A,L
M2      DB #7D
	LD A,H
	ADC A,0
	LD (IX),A
	INC IX
	ADD HL,DE
	DJNZ INITV1

	POP HL
	LD A,E
	CP #77
	JR NZ,M3
	INC E
M3      DEC C
	JR NZ,INITV2

	LD A,(PTMode)
	CP 2
	RET NZ
	JP ROUT

INITPT3	CALL SETMDAD
	PUSH HL
	LD DE,100
	ADD HL,DE
	LD A,(HL)
	LD (IY-100+VRS.Delay),A
	PUSH HL
	POP IX
	ADD HL,DE
	CALL SETCPPT
	LD E,(IX+102-100)
	INC HL

	IF CurPosCounter
	LD (IY-100+VRS.PosSub),L
	ENDIF

	ADD HL,DE
	CALL SETLPPT
	POP DE
	LD L,(IX+103-100)
	LD H,(IX+104-100)
	ADD HL,DE
	CALL SETPTPT
	LD HL,169
	ADD HL,DE
	CALL SETORPT
	LD HL,105
	ADD HL,DE

SETSMPT LD (IY-100+VRS.SamPtrs),L
	LD (IY-100+VRS.SamPtrs+1),H
	RET

INITPT2	LD A,(HL)
	LD (IY-100+VRS.Delay),A
	PUSH HL
	PUSH HL
	PUSH HL
	INC HL
	INC HL
	LD A,(HL)
	INC HL
	CALL SETSMPT
	LD E,(HL)
	INC HL
	LD D,(HL)
	POP HL
	AND A
	SBC HL,DE
	CALL SETMDAD
	POP HL
	LD DE,67
	ADD HL,DE
	CALL SETORPT
	LD E,32
	ADD HL,DE
	LD C,(HL)
	INC HL
	LD B,(HL)
	LD E,30
	ADD HL,DE
	CALL SETCPPT
	LD E,A
	INC HL

	IF CurPosCounter
	LD (IY-100+VRS.PosSub),L
	ENDIF

	ADD HL,DE
	CALL SETLPPT
	POP HL
	ADD HL,BC

SETPTPT	LD (IY-100+VRS.PatsPtr),L
	LD (IY-100+VRS.PatsPtr+1),H
	RET

SETMDAD	LD (IY-100+VRS.MODADDR),L
	LD (IY-100+VRS.MODADDR+1),H
	RET

SETORPT	LD (IY-100+VRS.OrnPtrs),L
	LD (IY-100+VRS.OrnPtrs+1),H
	RET

SETCPPT	LD (IY-100+VRS.CrPsPtr),L
	LD (IY-100+VRS.CrPsPtr+1),H
	RET

SETLPPT	LD (IY-100+VRS.LPosPtr),L
	LD (IY-100+VRS.LPosPtr+1),H
	RET

SETENBS	LD (IY-100+VRS.EnvBase),L
	LD (IY-100+VRS.EnvBase+1),H
	RET

SETESLD	LD (IY-100+VRS.CurESld),L
	LD (IY-100+VRS.CurESld+1),H
	RET

GETIX	PUSH IY
	POP IX
	ADD IX,DE
	RET

PTDECOD CALL GETIX
PTDEC	EQU $+1
	JP #C3C3           ; заглушка, адрес устанавливает INITCOMMON

;PT2 pattern decoder
PD2_SAM	CALL SETSAM
	JR PD2_LOOP

PD2_EOff LD (IX-12+CHP.Env_En),A
	JR PD2_LOOP

PD2_ENV	LD (IX-12+CHP.Env_En),16
	LD (IY-100+VRS.AYREGS+EnvTp),A
	LD A,(BC)
	INC BC
	LD L,A
	LD A,(BC)
	INC BC
	LD H,A
	CALL SETENBS
	JR PD2_LOOP

PD2_ORN	CALL SETORN
	JR PD2_LOOP

PD2_SKIP INC A
	LD (IX-12+CHP.NNtSkp),A
	JR PD2_LOOP

PD2_VOL	RRCA
	RRCA
	RRCA
	RRCA
	LD (IX-12+CHP.Volume),A
	JR PD2_LOOP

PD2_DEL	CALL C_DELAY
	JR PD2_LOOP

PD2_GLIS SET 2,(IX-12+CHP.Flags)
	INC A
	LD (IX-12+CHP.TnSlDl),A
	LD (IX-12+CHP.TSlCnt),A
	LD A,(BC)
	INC BC
        LD (IX-12+CHP.TSlStp),A
	ADD A,A
	SBC A,A
        LD (IX-12+CHP.TSlStp+1),A
	SCF
	JR PD2_LP2

PT2PD	AND A

PD2_LP2	EX AF,AF'

PD2_LOOP CALL CapturePT
	INC BC
	ADD A,#20
	JR Z,PD2_REL
	JR C,PD2_SAM
	ADD A,96
	JR C,PD2_NOTE
	INC A
	JR Z,PD2_EOff
	ADD A,15
	JP Z,PD_FIN
	JR C,PD2_ENV
	ADD A,#10
	JR C,PD2_ORN
	ADD A,#40
	JR C,PD2_SKIP
	ADD A,#10
	JR C,PD2_VOL
	INC A
	JR Z,PD2_DEL
	INC A
	JR Z,PD2_GLIS
	INC A
	JR Z,PD2_PORT
	INC A
	JR Z,PD2_STOP
	LD A,(BC)
	INC BC
	LD (IX-12+CHP.CrNsSl),A
	JR PD2_LOOP

PD2_PORT RES 2,(IX-12+CHP.Flags)
	LD A,(BC)
	INC BC
	INC BC ;ignoring precalc delta to right sound
	INC BC
	SCF
	JR PD2_LP2

PD2_STOP LD (IX-12+CHP.TSlCnt),A
	JR PD2_LOOP

PD2_REL	LD (IX-12+CHP.Flags),A
	JR PD2_EXIT

PD2_NOTE LD L,A
	LD A,(IX-12+CHP.Note)
	LD (PrNote+1),A
	LD (IX-12+CHP.Note),L
	XOR A
	LD (IX-12+CHP.TSlCnt),A
	SET 0,(IX-12+CHP.Flags)
	EX AF,AF'
	JR NC,NOGLIS2
	BIT 2,(IX-12+CHP.Flags)
	JR NZ,NOPORT2
	LD (LoStep),A
	ADD A,A
	SBC A,A
	EX AF,AF'
	LD H,A
	LD L,A
	INC A
	CALL SETPORT
NOPORT2	LD (IX-12+CHP.TSlCnt),1
NOGLIS2	XOR A


PD2_EXIT LD (IX-12+CHP.PsInSm),A
	LD (IX-12+CHP.PsInOr),A
	LD (IX-12+CHP.CrTnSl),A
	LD (IX-12+CHP.CrTnSl+1),A
	JP PD_FIN

;PT3 pattern decoder
PD_OrSm	LD (IX-12+CHP.Env_En),0
	CALL SETORN
PD_SAM_	LD A,(BC)
	INC BC
	RRCA

PD_SAM	CALL SETSAM
	JR PD_LOOP

PD_VOL	RRCA
	RRCA
	RRCA
	RRCA
	LD (IX-12+CHP.Volume),A
	JR PD_LP2

PD_EOff	LD (IX-12+CHP.Env_En),A
	LD (IX-12+CHP.PsInOr),A
	JR PD_LP2

PD_SorE	DEC A
	JR NZ,PD_ENV
	LD A,(BC)
	INC BC
	LD (IX-12+CHP.NNtSkp),A
	JR PD_LP2

PD_ENV	CALL SETENV
	JR PD_LP2

PD_ORN	CALL SETORN
	JR PD_LOOP

PD_ESAM	LD (IX-12+CHP.Env_En),A
	LD (IX-12+CHP.PsInOr),A
	CALL NZ,SETENV
	JR PD_SAM_

PT3PD   CALL BeginPT3Channel
    LD A,(IX-12+CHP.Note)
	LD (PrNote+1),A
	LD L,(IX-12+CHP.CrTnSl)
	LD H,(IX-12+CHP.CrTnSl+1)
	LD (PrSlide+1),HL

PD_LOOP	LD DE,#2010
; BC = адрес команды, DE = константы декодера. HL здесь свободен.
; Пишем код и относительный адрес напрямую, без вызова на каждый байт.
; End выровнен на страницу. Отсечь служебные потоки вне файла.
    assert low End == 0
PD_LP2
    ld hl,(Length32)
    ld a,b
    sub high End
    jr c,PD_Read
    cp h
    jr c,PD_Log
    jr nz,PD_Read
    ld a,c
    cp l
    jr nc,PD_Read
PD_Log
    exx
    ld a,b
    cp 19
    jr c,PD_Save
    set 7,b
    exx
    jr PD_Read
PD_Save
    exx
    ld a,(bc)
    exx
    ld (hl),a
    inc l
    exx
    ld a,c
    exx
    ld (de),a
    inc e
    exx
    ld a,b
    sub high End
    exx
    ld (de),a
    inc e
    inc b
    exx
PD_Read
    ld a,(bc)
    INC BC
	ADD A,E
	JP C,PD_OrSm
	ADD A,D
	JR Z,PD3_End
	JP C,PD_SAM
	ADD A,E
	JR Z,PD_REL
	JP C,PD_VOL
	ADD A,E
	JP Z,PD_EOff
	JP C,PD_SorE
	ADD A,96
	JR C,PD_NOTE
	ADD A,E
	JR C,PD_ORN
	ADD A,D
	JR C,PD_NOIS
	ADD A,E
	JR C,PD_ESAM
	ADD A,A
	LD E,A
	LD HL,0+(SPCCOMS+#FF20-#2000) & #FFFF
	ADD HL,DE
	LD E,(HL)
	INC HL
	LD D,(HL)
	PUSH DE
	JR PD_LOOP

PD_NOIS	LD (IY-100+VRS.Ns_Base),A
	JR PD_LP2

PD_REL	RES 0,(IX-12+CHP.Flags)
	JR PD_RES

PD_NOTE exx
    ld e,c
    inc e
    ld (de),a
    exx
    LD (IX-12+CHP.Note),A
	SET 0,(IX-12+CHP.Flags)
	XOR A

PD_RES	LD (PDSP_+1),SP
	DI
	LD SP,IX
	LD H,A
	LD L,A
	PUSH HL
	PUSH HL
	PUSH HL
	PUSH HL
	PUSH HL
	PUSH HL
PDSP_	LD SP,#3131         ; операнд заменён сохранённым SP перед подменой стека
	CALL PT3RestoreInt

PD3_End exx
    ld l,c
    ld (hl),b
    exx
PD_FIN	LD A,(IX-12+CHP.NNtSkp)
	LD (IX-12+CHP.NtSkCn),A
	RET

C_PORTM LD A,(BC)
	INC BC
;SKIP PRECALCULATED TONE DELTA (BECAUSE
;CANNOT BE RIGHT AFTER PT3 COMPILATION)
	INC BC
	INC BC
	EX AF,AF'
	LD A,(BC) ;SIGNED TONE STEP
	INC BC
	LD (LoStep),A
	LD A,(BC)
	INC BC
	AND A
	EX AF,AF'
	LD L,(IX-12+CHP.CrTnSl)
	LD H,(IX-12+CHP.CrTnSl+1)

;Set portamento variables
;A - Delay; A' - Hi(Step); ZF' - (A'=0); HL - CrTnSl

SETPORT	RES 2,(IX-12+CHP.Flags)
	LD (IX-12+CHP.TnSlDl),A
	LD (IX-12+CHP.TSlCnt),A
	PUSH HL
	LD DE,NT_
	LD A,(IX-12+CHP.Note)
	LD (IX-12+CHP.SlToNt),A
	ADD A,A
	LD L,A
	LD H,0
	ADD HL,DE
	LD A,(HL)
	INC HL
	LD H,(HL)
	LD L,A
	PUSH HL
PrNote	LD A,#3E
	LD (IX-12+CHP.Note),A
	ADD A,A
	LD L,A
	LD H,0
	ADD HL,DE
	LD E,(HL)
	INC HL
	LD D,(HL)
	POP HL
	SBC HL,DE
	LD (IX-12+CHP.TnDelt),L
	LD (IX-12+CHP.TnDelt+1),H
	POP DE
Version EQU $+1
	LD A,#3E
	CP 6
	JR C,OLDPRTM ;Old 3xxx for PT v3.5-
PrSlide	LD DE,#1111        ; PT3PD подставляет предыдущий сдвиг тона
	LD (IX-12+CHP.CrTnSl),E
	LD (IX-12+CHP.CrTnSl+1),D
LoStep	EQU $+1
OLDPRTM	LD A,#3E
	EX AF,AF'
	JR Z,NOSIG
	EX DE,HL
NOSIG	SBC HL,DE
	JP P,SET_STP
	CPL
	EX AF,AF'
	NEG
	EX AF,AF'
SET_STP	LD (IX-12+CHP.TSlStp+1),A
	EX AF,AF'
	LD (IX-12+CHP.TSlStp),A
	LD (IX-12+CHP.COnOff),0
	RET

C_GLISS	SET 2,(IX-12+CHP.Flags)
	LD A,(BC)
	INC BC
	LD (IX-12+CHP.TnSlDl),A
	AND A
	JR NZ,GL36
	LD A,(Version) ;AlCo PT3.7+
	CP 7
	SBC A,A
	INC A
GL36	LD (IX-12+CHP.TSlCnt),A
	LD A,(BC)
	INC BC
	EX AF,AF'
	LD A,(BC)
	INC BC
	JR SET_STP

C_SMPOS	LD A,(BC)
	INC BC
	LD (IX-12+CHP.PsInSm),A
	RET

C_ORPOS	LD A,(BC)
	INC BC
	LD (IX-12+CHP.PsInOr),A
	RET

C_VIBRT	LD A,(BC)
	INC BC
	LD (IX-12+CHP.OnOffD),A
	LD (IX-12+CHP.COnOff),A
	LD A,(BC)
	INC BC
	LD (IX-12+CHP.OffOnD),A
	XOR A
	LD (IX-12+CHP.TSlCnt),A
	LD (IX-12+CHP.CrTnSl),A
	LD (IX-12+CHP.CrTnSl+1),A
	RET

C_ENGLS	LD A,(BC)
	INC BC
	LD (IY-100+VRS.Env_Del),A
	LD (IY-100+VRS.CurEDel),A
	LD A,(BC)
	INC BC
	LD L,A
	LD A,(BC)
	INC BC
	LD H,A
	LD (IY-100+VRS.ESldAdd),L
	LD (IY-100+VRS.ESldAdd+1),H
	RET

C_DELAY	LD A,(BC)
	INC BC
	LD (IY-100+VRS.Delay),A
	LD HL,VARS2+VRS.ModNum ;if AlCo_TS
	BIT 1,(HL)
	RET Z
	LD (VARS1+VRS.Delay),A
	LD (VARS1+VRS.DelyCnt),A
	LD (VARS2+VRS.Delay),A
	RET

SETENV	LD (IX-12+CHP.Env_En),E
	LD (IY-100+VRS.AYREGS+EnvTp),A
	LD A,(BC)
	INC BC
	LD H,A
	LD A,(BC)
	INC BC
	LD L,A
	CALL SETENBS
	XOR A
	LD (IX-12+CHP.PsInOr),A
	LD (IY-100+VRS.CurEDel),A
	LD H,A
	LD L,A
	JP SETESLD

SETORN	ADD A,A
	LD E,A
	LD D,0
	LD (IX-12+CHP.PsInOr),D
	LD L,(IY-100+VRS.OrnPtrs)
	LD H,(IY-100+VRS.OrnPtrs+1)
	ADD HL,DE
	LD E,(HL)
	INC HL
	LD D,(HL)
	LD L,(IY-100+VRS.MODADDR)
	LD H,(IY-100+VRS.MODADDR+1)
	ADD HL,DE
	LD (IX-12+CHP.OrnPtr),L
	LD (IX-12+CHP.OrnPtr+1),H
C_NOP	RET

SETSAM	ADD A,A
	LD E,A
	LD D,0
	LD L,(IY-100+VRS.SamPtrs);
	LD H,(IY-100+VRS.SamPtrs+1);
	ADD HL,DE
	LD E,(HL)
	INC HL
	LD D,(HL)
	LD L,(IY-100+VRS.MODADDR)
	LD H,(IY-100+VRS.MODADDR+1)
	ADD HL,DE
	LD (IX-12+CHP.SamPtr),L
	LD (IX-12+CHP.SamPtr+1),H
	RET

;ALL 16 ADDRESSES TO PROTECT FROM BROKEN PT3 MODULES
SPCCOMS DW C_NOP
	DW C_GLISS
	DW C_PORTM
	DW C_SMPOS
	DW C_ORPOS
	DW C_VIBRT
	DW C_NOP
	DW C_NOP
	DW C_ENGLS
	DW C_DELAY
	DW C_NOP
	DW C_NOP
	DW C_NOP
	DW C_NOP
	DW C_NOP
	DW C_NOP

CHREGS	CALL GETIX
	XOR A
	LD (Ampl),A
	BIT 0,(IX+CHP.Flags)
	PUSH HL
	JP Z,CH_EXIT
	LD (CSP_+1),SP
	LD L,(IX+CHP.OrnPtr)
	LD H,(IX+CHP.OrnPtr+1)
	DI
	LD SP,HL
	POP DE
	LD H,A
	LD A,(IX+CHP.PsInOr)
	LD L,A
	ADD HL,SP
	INC A
		;PT2	PT3
OrnCP	INC A	;CP E	CP D
	JR C,CH_ORPS
OrnLD	DB 1	;LD A,D	LD A,E
CH_ORPS	LD (IX+CHP.PsInOr),A
	LD A,(IX+CHP.Note)
	ADD A,(HL)
	JP P,CH_NTP
	XOR A
CH_NTP	CP 96
	JR C,CH_NOK
	LD A,95
CH_NOK	ADD A,A
	EX AF,AF'
	LD L,(IX+CHP.SamPtr)
	LD H,(IX+CHP.SamPtr+1)
	DI
	LD SP,HL
	POP DE
	LD H,0
	LD A,(IX+CHP.PsInSm)
	LD B,A
	ADD A,A
SamClc2	ADD A,A ;or ADD A,B for PT2
	LD L,A
	ADD HL,SP
	DI
	LD SP,HL
	LD A,B
	INC A
		;PT2	PT3
SamCP	INC A	;CP E	CP D
	JR C,CH_SMPS
SamLD	DB 1	;LD A,D	LD A,E
CH_SMPS	LD (IX+CHP.PsInSm),A
	POP BC
	POP HL

;Convert PT2 sample to PT3
		;PT2		PT3
SamCnv	POP HL  ;BIT 2,C	JR e_
	POP HL
	LD H,B
	JR NZ,$+8
	EX DE,HL
	AND A
	SBC HL,HL
	SBC HL,DE
	LD D,C
	RR C
	SBC A,A
	CPL
	AND #3E
	RR C
	RR B
	AND C
	LD C,A
	LD A,B
	RRA
	RRA
	RR D
	RRA
	AND #9F
	LD B,A

e_	LD E,(IX+CHP.TnAcc)
	LD D,(IX+CHP.TnAcc+1)
	ADD HL,DE
	BIT 6,B
	JR Z,CH_NOAC
	LD (IX+CHP.TnAcc),L
	LD (IX+CHP.TnAcc+1),H
CH_NOAC EX DE,HL
	EX AF,AF'
	ADD A,low NT_
	LD L,A
	ADC A,NT_/256
	SUB L
	LD H,A
	DI
	LD SP,HL
	POP HL
	ADD HL,DE
	LD E,(IX+CHP.CrTnSl)
	LD D,(IX+CHP.CrTnSl+1)
	ADD HL,DE
CSP_	LD SP,#3131         ; операнд заменён сохранённым SP перед подменой стека
	CALL PT3RestoreInt
	EX (SP),HL
	XOR A
	OR (IX+CHP.TSlCnt)
	JR Z,CH_AMP
	DEC (IX+CHP.TSlCnt)
	JR NZ,CH_AMP
	LD A,(IX+CHP.TnSlDl)
	LD (IX+CHP.TSlCnt),A
	LD L,(IX+CHP.TSlStp)
	LD H,(IX+CHP.TSlStp+1)
	LD A,H
	ADD HL,DE
	LD (IX+CHP.CrTnSl),L
	LD (IX+CHP.CrTnSl+1),H
	BIT 2,(IX+CHP.Flags)
	JR NZ,CH_AMP
	LD E,(IX+CHP.TnDelt)
	LD D,(IX+CHP.TnDelt+1)
	AND A
	JR Z,CH_STPP
	EX DE,HL
CH_STPP SBC HL,DE
	JP M,CH_AMP
	LD A,(IX+CHP.SlToNt)
	LD (IX+CHP.Note),A
	XOR A
	LD (IX+CHP.TSlCnt),A
	LD (IX+CHP.CrTnSl),A
	LD (IX+CHP.CrTnSl+1),A
CH_AMP	LD A,(IX+CHP.CrAmSl)
	BIT 7,C
	JR Z,CH_NOAM
	BIT 6,C
	JR Z,CH_AMIN
	CP 15
	JR Z,CH_NOAM
	INC A
	JR CH_SVAM
CH_AMIN	CP -15
	JR Z,CH_NOAM
	DEC A
CH_SVAM	LD (IX+CHP.CrAmSl),A
CH_NOAM	LD L,A
	LD A,B
	AND 15
	ADD A,L
	JP P,CH_APOS
	XOR A
CH_APOS	CP 16
	JR C,CH_VOL
	LD A,15
CH_VOL	OR (IX+CHP.Volume)
	ADD A,low VT_
	LD L,A
	ADC A,VT_/256
	SUB L
	LD H,A
	LD A,(HL)
CH_ENV	BIT 0,C
	JR NZ,CH_NOEN
	OR (IX+CHP.Env_En)
CH_NOEN	LD (Ampl),A
	BIT 7,B
	LD A,C
	JR Z,NO_ENSL
	RLA
	RLA
	SRA A
	SRA A
	SRA A
	ADD A,(IX+CHP.CrEnSl) ;SEE COMMENT BELOW
	BIT 5,B
	JR Z,NO_ENAC
	LD (IX+CHP.CrEnSl),A
NO_ENAC	ADD A,(IY-100+VRS.AddToEn) ;BUG IN PT3 - NEED WORD HERE
	LD (IY-100+VRS.AddToEn),A
	JR CH_MIX
NO_ENSL RRA
	ADD A,(IX+CHP.CrNsSl)
	LD (IY-100+VRS.AddToNs),A
	BIT 5,B
	JR Z,CH_MIX
	LD (IX+CHP.CrNsSl),A
CH_MIX	LD A,B
	RRA
	AND #48
CH_EXIT	OR (IY-100+VRS.AYREGS+Mixer)
	RRCA
	LD (IY-100+VRS.AYREGS+Mixer),A
	POP HL
	XOR A
	OR (IX+CHP.COnOff)
	RET Z
	DEC (IX+CHP.COnOff)
	RET NZ
	XOR (IX+CHP.Flags)
	LD (IX+CHP.Flags),A
	RRA
	LD A,(IX+CHP.OnOffD)
	JR C,CH_ONDL
	LD A,(IX+CHP.OffOnD)
CH_ONDL	LD (IX+CHP.COnOff),A
	RET

PLAY_	XOR A
	LD (IY-100+VRS.AddToEn),A
	LD (IY-100+VRS.AYREGS+Mixer),A
	DEC A
	LD (IY-100+VRS.AYREGS+EnvTp),A
	DEC (IY-100+VRS.DelyCnt)
	JP NZ,PL2
	DEC (IY-100+VRS.ChanA+CHP.NtSkCn)
	JR NZ,PL1B
	LD C,(IY-100+VRS.AdInPtA)
	LD B,(IY-100+VRS.AdInPtA+1)
	LD A,(BC)
	AND A
	JR NZ,PL1A
	LD D,A
	LD (IY-100+VRS.Ns_Base),A
	LD L,(IY-100+VRS.CrPsPtr)
	LD H,(IY-100+VRS.CrPsPtr+1)
	INC HL
	LD A,(HL)
	INC A
	JR NZ,PLNLP

	IF LoopChecker
	CALL CHECKLP
	ENDIF

	LD L,(IY-100+VRS.LPosPtr)
	LD H,(IY-100+VRS.LPosPtr+1)
	LD A,(HL)
	INC A
PLNLP	CALL SETCPPT
    ld (iy-100+VRS.CurRow),#ff
	DEC A
	BIT 1,(IY-100+VRS.ModNum)
	JR Z,NoAlCo
TSSub	EQU $+1
	SUB #D6
	CPL
NoAlCo
		;PT2		PT3
; Два байта ниже заменяются в INITCOMMON до первого тика.
PsCalc	DEC A	;ADD A,A	NOP
	DEC A	;ADD A,(HL)	NOP
	ADD A,A
	LD E,A
	RL D

	IF CurPosCounter
	LD A,L
	SUB (IY-100+VRS.PosSub)
	LD (IY-100+VRS.CurPos),A
	ENDIF

	LD L,(IY-100+VRS.PatsPtr)
	LD H,(IY-100+VRS.PatsPtr+1)
	ADD HL,DE
	LD E,(IY-100+VRS.MODADDR)
	LD D,(IY-100+VRS.MODADDR+1)
	LD (PSP_+1),SP
	DI
	LD SP,HL
	POP HL
	ADD HL,DE
	LD B,H
	LD C,L
	POP HL
	ADD HL,DE
	LD (IY-100+VRS.AdInPtB),L
	LD (IY-100+VRS.AdInPtB+1),H
	POP HL
	ADD HL,DE
	LD (IY-100+VRS.AdInPtC),L
	LD (IY-100+VRS.AdInPtC+1),H
PSP_	LD SP,#3131         ; операнд заменён сохранённым SP перед подменой стека
	CALL PT3RestoreInt
PL1A	LD DE,VRS.ChanA+12-100
	CALL PTDECOD
	LD (IY-100+VRS.AdInPtA),C
	LD (IY-100+VRS.AdInPtA+1),B

PL1B	DEC (IY-100+VRS.ChanB+CHP.NtSkCn)
	JR NZ,PL1C
	LD DE,VRS.ChanB+12-100
	LD C,(IY-100+VRS.AdInPtB)
	LD B,(IY-100+VRS.AdInPtB+1)
	CALL PTDECOD
	LD (IY-100+VRS.AdInPtB),C
	LD (IY-100+VRS.AdInPtB+1),B

PL1C	DEC (IY-100+VRS.ChanC+CHP.NtSkCn)
	JR NZ,PL1D
	LD DE,VRS.ChanC+12-100
	LD C,(IY-100+VRS.AdInPtC)
	LD B,(IY-100+VRS.AdInPtC+1)
	CALL PTDECOD
	LD (IY-100+VRS.AdInPtC),C
	LD (IY-100+VRS.AdInPtC+1),B

; Все три потока чипа разобраны. В 02TS второй чип может ещё ждать строку.
PL1D    inc (iy-100+VRS.CurRow)
    call PT3MarkRow
    LD A,(IY-100+VRS.Delay)
	LD (IY-100+VRS.DelyCnt),A

PL2	LD DE,VRS.ChanA-100
	LD L,(IY-100+VRS.AYREGS+TonA)
	LD H,(IY-100+VRS.AYREGS+TonA+1)
	CALL CHREGS
	LD (IY-100+VRS.AYREGS+TonA),L
	LD (IY-100+VRS.AYREGS+TonA+1),H
Ampl	EQU $+1
	LD A,#3E
	LD (IY-100+VRS.AYREGS+AmplA),A
	LD DE,VRS.ChanB-100
	LD L,(IY-100+VRS.AYREGS+TonB)
	LD H,(IY-100+VRS.AYREGS+TonB+1)
	CALL CHREGS
	LD (IY-100+VRS.AYREGS+TonB),L
	LD (IY-100+VRS.AYREGS+TonB+1),H
	LD A,(Ampl)
	LD (IY-100+VRS.AYREGS+AmplB),A
	LD DE,VRS.ChanC-100
	LD L,(IY-100+VRS.AYREGS+TonC)
	LD H,(IY-100+VRS.AYREGS+TonC+1)
	CALL CHREGS
	LD (IY-100+VRS.AYREGS+TonC),L
	LD (IY-100+VRS.AYREGS+TonC+1),H
	LD A,(Ampl)
	LD (IY-100+VRS.AYREGS+AmplC),A

	LD A,(IY-100+VRS.Ns_Base)
	ADD (IY-100+VRS.AddToNs)
	LD (IY-100+VRS.AYREGS+Noise),A

	LD A,(IY-100+VRS.AddToEn)
	LD E,A
	ADD A,A
	SBC A,A
	LD D,A
	LD L,(IY-100+VRS.EnvBase)
	LD H,(IY-100+VRS.EnvBase+1)
	ADD HL,DE
	LD E,(IY-100+VRS.CurESld)
	LD D,(IY-100+VRS.CurESld+1)
	ADD HL,DE
	LD (IY-100+VRS.AYREGS+Env),L
	LD (IY-100+VRS.AYREGS+Env+1),H

	XOR A
	OR (IY-100+VRS.CurEDel)
	RET Z
	DEC (IY-100+VRS.CurEDel)
	RET NZ
	LD A,(IY-100+VRS.Env_Del)
	LD (IY-100+VRS.CurEDel),A
	LD L,(IY-100+VRS.ESldAdd)
	LD H,(IY-100+VRS.ESldAdd+1)
	ADD HL,DE
	JP SETESLD

PLAY    LD IY,VARS1+100
	CALL PLAY_
	LD A,(is_ts)
	AND A
	JR Z,PL_nts
    ld a,(PT3EndPending)
    or a
    ret nz             ; начало повторного круга не выводим
; PT3 возвращает управление упаковщику без OUT. Только PT2 идёт в ROUT.
	LD IY,VARS2+100
	CALL PLAY_
PL_nts
    ld a,(PT3EndPending)
    or a
    ret nz             ; начало повторного круга не выводим
; PT3 возвращает управление упаковщику без OUT. Только PT2 идёт в ROUT.
	LD A,(PTMode)
	CP 2
	RET NZ
	IF Basic
	LD IY,#5C3A
	ENDIF

ROUT	LD BC,#FFFD
	LD A,(is_ts)
	AND A
	JR Z,r_nts ;keep old standard
	OUT (C),B
r_nts	EX AF,AF'

	IF ACBBAC
	LD IX,VARS1+VRS.AYREGS
	ELSE
	LD HL,VARS1+VRS.AYREGS
	ENDIF

	CALL ROUT_
	EX AF,AF'
	RET Z
	LD B,D
	CPL
	OUT (C),A

	IF ACBBAC
	LD IX,VARS2+VRS.AYREGS
	ELSE
	LD HL,VARS2+VRS.AYREGS
	ENDIF

ROUT_
	IF ACBBAC
	LD A,(SETUP)
	AND 12
	JR Z,ABC
	ADD A,CHTABLE
	LD E,A
	ADC A,CHTABLE/256
	SUB E
	LD D,A
	LD B,0
	PUSH IX
	POP HL
	LD A,(DE)
	INC DE
	LD C,A
	ADD HL,BC
	LD A,(IX+TonB)
	LD C,(HL)
	LD (IX+TonB),C
	LD (HL),A
	INC HL
	LD A,(IX+TonB+1)
	LD C,(HL)
	LD (IX+TonB+1),C
	LD (HL),A
	LD A,(DE)
	INC DE
	LD C,A
	ADD HL,BC
	LD A,(IX+AmplB)
	LD C,(HL)
	LD (IX+AmplB),C
	LD (HL),A
	LD A,(DE)
	INC DE
	LD (RxCA1),A
	XOR 8
	LD (RxCA2),A
	LD A,(DE)
	AND (IX+Mixer)
	LD E,A
	LD A,(IX+Mixer)
RxCA1	DB #E6
	AND %010010
	OR E
	LD E,A
	LD A,(IX+Mixer)
	AND %010010
RxCA2	OR E
	OR E
	LD (IX+Mixer),A
ABC
	ENDIF

	XOR A
	LD DE,#FFBF        ; D и E задают старшие байты портов #FFFD и #BFFD

	IF ACBBAC
	LD BC,#FFFD
	PUSH IX
	POP HL
	ENDIF

LOUT	OUT (C),A
	LD B,E
	OUTI
	LD B,D
	INC A
	CP 13
	JR NZ,LOUT
	OUT (C),A
	LD A,(HL)
	AND A
	RET M
	LD B,E
	OUT (C),A
	RET

	IF ACBBAC
CHTABLE	EQU $-4
	DB 4,5,15,%001001,0,7,7,%100100
	ENDIF

NT_DATA	DB (T_NEW_0-T1_)*2
	DB TCNEW_0-T_
	DB (T_OLD_0-T1_)*2+1
	DB TCOLD_0-T_
	DB (T_NEW_1-T1_)*2+1
	DB TCNEW_1-T_
	DB (T_OLD_1-T1_)*2+1
	DB TCOLD_1-T_
	DB (T_NEW_2-T1_)*2
	DB TCNEW_2-T_
	DB (T_OLD_2-T1_)*2
	DB TCOLD_2-T_
	DB (T_NEW_3-T1_)*2
	DB TCNEW_3-T_
	DB (T_OLD_3-T1_)*2
	DB TCOLD_3-T_

T_

TCOLD_0	DB #00+1,#04+1,#08+1,#0A+1,#0C+1,#0E+1,#12+1,#14+1
	DB #18+1,#24+1,#3C+1,0
TCOLD_1	DB #5C+1,0
TCOLD_2	DB #30+1,#36+1,#4C+1,#52+1,#5E+1,#70+1,#82,#8C,#9C
	DB #9E,#A0,#A6,#A8,#AA,#AC,#AE,#AE,0
TCNEW_3	DB #56+1
TCOLD_3	DB #1E+1,#22+1,#24+1,#28+1,#2C+1,#2E+1,#32+1,#BE+1,0
TCNEW_0	DB #1C+1,#20+1,#22+1,#26+1,#2A+1,#2C+1,#30+1,#54+1
	DB #BC+1,#BE+1,0
TCNEW_1 EQU TCOLD_1
TCNEW_2	DB #1A+1,#20+1,#24+1,#28+1,#2A+1,#3A+1,#4C+1,#5E+1
	DB #BA+1,#BC+1,#BE+1,0

PT3EMPTYORN EQU $-1
	DB 1,0

;first 12 values of tone tables (packed)

T_PACK	DB #06EC*2/256,low (#06EC*2)
	DB #0755-#06EC
	DB #07C5-#0755
	DB #083B-#07C5
	DB #08B8-#083B
	DB #093D-#08B8
	DB #09CA-#093D
	DB #0A5F-#09CA
	DB #0AFC-#0A5F
	DB #0BA4-#0AFC
	DB #0C55-#0BA4
	DB #0D10-#0C55
	DB #066D*2/256,low (#066D*2)
	DB #06CF-#066D
	DB #0737-#06CF
	DB #07A4-#0737
	DB #0819-#07A4
	DB #0894-#0819
	DB #0917-#0894
	DB #09A1-#0917
	DB #0A33-#09A1
	DB #0ACF-#0A33
	DB #0B73-#0ACF
	DB #0C22-#0B73
	DB #0CDA-#0C22
	DB #0704*2/256,low (#0704*2)
	DB #076E-#0704
	DB #07E0-#076E
	DB #0858-#07E0
	DB #08D6-#0858
	DB #095C-#08D6
	DB #09EC-#095C
	DB #0A82-#09EC
	DB #0B22-#0A82
	DB #0BCC-#0B22
	DB #0C80-#0BCC
	DB #0D3E-#0C80
	DB #07E0*2/256,low (#07E0*2)
	DB #0858-#07E0
	DB #08E0-#0858
	DB #0960-#08E0
	DB #09F0-#0960
	DB #0A88-#09F0
	DB #0B28-#0A88
	DB #0BD8-#0B28
	DB #0C80-#0BD8
	DB #0D60-#0C80
	DB #0E10-#0D60
	DB #0EF8-#0E10

;vars from here can be stripped
;you can move VARS to any other address
; Режим задаёт CheckFile, перед INIT его копирует PlayFile.
; Бит 0 запрещает цикл (в Pulse сброшен), бит 1 выбирает PT2.
; Биты 2..3 задают перестановку каналов только при ACBBAC=1.
; Биты 4..5 выбирают один модуль (0), пару 02TS (1) или автоопределение AlCo (2).
; Биты 6 и 7 выставляет CHECKLP для второго и первого модуля соответственно.
; Для Pulse_CheckEnd учитывается только первый модуль в момент вывода.
SETUP   DB 0

; Данные обёртки PT. Не очищать вместе с VARS..VARSEND при INIT.

; player/pt
PTMode db 32
PTFirstSize dw 0
PTSecondSize dw 0
PTSecond dw 0

; Рабочая область синтезатора. Порядок полей CHP и VRS важен для индексных обращений.
VARS

is_ts	DB 0

;ChannelsVars
	STRUCT	CHP
;reset group
PsInOr	DB 0
PsInSm	DB 0
CrAmSl	DB 0
CrNsSl	DB 0
CrEnSl	DB 0
TSlCnt	DB 0
CrTnSl	DW 0
TnAcc	DW 0
COnOff	DB 0
;reset group

OnOffD	DB 0

;IX for PTDECOD here (+12)
OffOnD	DB 0
OrnPtr	DW 0
SamPtr	DW 0
NNtSkp	DB 0
Note	DB 0
SlToNt	DB 0
Env_En	DB 0
Flags	DB 0
 ;Enabled - 0, SimpleGliss - 2
TnSlDl	DB 0
TSlStp	DW 0
TnDelt	DW 0
NtSkCn	DB 0
Volume	DB 0
	ENDS

	STRUCT	VRS

;IF not works in STRUCT in SjASM :(
;	IF CurPosCounter
CurPos	DB 0
PosSub	DB 0
;	ENDIF

ModNum	DB 0 ;bit0: ChipNum
	     ;bit1: 1-reversed patterns order (AlCo TS)

ChanA	DS CHP
ChanB	DS CHP
ChanC	DS CHP

;GlobalVars
MODADDR	DW 0
OrnPtrs	DW 0
SamPtrs	DW 0
PatsPtr	DW 0
AdInPtA	DW 0
AdInPtB	DW 0
AdInPtC	DW 0
CrPsPtr	DW 0
LPosPtr	DW 0
Delay	DB 0
DelyCnt	DB 0
ESldAdd	DW 0
CurESld	DW 0
Env_Del	DB 0
CurEDel	DB 0
Ns_Base	DB 0
AddToNs	DB 0
AddToEn	DB 0
EnvBase	DW 0
AYREGS	DS 14
CurRow db 0
	ENDS

VARS1	DS VRS
VARS2	DS VRS

VT_	EQU $-16
	DS 256-16 ;CreatedVolumeTableAddress

T1_	EQU VT_+16 ;Tone tables data depacked here

T_OLD_1	EQU T1_
T_OLD_2	EQU T_OLD_1+24
T_OLD_3	EQU T_OLD_2+24
T_OLD_0	EQU T_OLD_3+2
T_NEW_0	EQU T_OLD_0
T_NEW_1	EQU T_OLD_1
T_NEW_2	EQU T_NEW_0+24
T_NEW_3	EQU T_OLD_3

PT2EMPTYORN EQU VT_+31 ;1,0,0 sequence

NT_	DS 192 ;CreatedNoteTableAddress

VAR0END	EQU VT_+16 ;INIT zeroes from VARS to VAR0END-1

VARSEND EQU $



;Release 0 steps:
;04/21/2007
;Works start (PTxPlay adaptation); first beta.
;04/22/2007
;Job finished; beta-testing.
;04/23/2007
;PT v3.7 TS mode corrected (after AlCo remarks).
;04/29/2007
;Added 1.XX and 2.XX special commands interpretation for PT3
;modules of v3.7+.

;Size (minimal build for ZX Spectrum):
;Code block #908 bytes
;Variables #2BF bytes (can be stripped)
;Total size #908+#2BF=#BC7 (3015) bytes
    align 512,0
End
    endmodule

    else
; =========================================================================
; Буфер PT3 между основным циклом и IM1. Только один производитель.
; =========================================================================
; PT3Ready = 0 — плеер вправе изменять VARS, RowData и PT3EventsNext.
; PT3Ready = 1 — IM1 может вывести кадр и опубликовать его. До конца
; публикации основной цикл не запускает следующий PLAY.
; При опоздании оставляем AY как есть. Повтор тика перезапустил бы R13.
; PT3Late считает пропуски до следующего PLAY, переполнение по модулю 65536.
PlayerPump
    ld a,(PlayState)
    cp PS_PLAYING
    jr nz,.idle
    ld a,(Format)
    cp FMT_PT3
    jr nz,.idle
    ld a,(PT3Ready)
    or a
    jr nz,.idle
    ld hl,AY_PREPARE
    jp AYCall
.idle xor a
    ret

; PLAY с DI. Очистить оба пакета по 15 байт и передать нули без R13.
; Первый музыкальный кадр услышат только в следующем IM1.
PT3Prime
    xor a
    ld (PT3Late),a
    ld (PT3Late+1),a
    ld hl,RowData
    ld de,RowFront
    ld bc,RowSize
    ldir
    ld hl,AyEvents
    ld de,PT3EventsNext
    ld bc,6*AyEventSize
    ldir
    ld hl,PT3Regs
    ld de,PT3Regs+1
    ld bc,29
    ld (hl),0
    ldir
    call PT3Send
    jr PT3PrepareLocked

PT3Prepare
    ; PTSPlay читает таблицы через SP. Перед подменой выполняет DI,
    ; после восстановления SP вызывает PT3RestoreInt. При старте и при
    ; вызове PT2 из IM1 прерывания должны остаться запрещены.
    ld a,1
    ld (PT3CanInterrupt),a
PT3PrepareLocked
    xor a
    ld (PT3Ready),a
    ld (PT3EndPending),a
    ld (PT3Mask),a
    call PT.PLAY
    xor a
    ld (PT3CanInterrupt),a
    call PT3Publish
    ld hl,PT.VARS1+PT.VRS.AYREGS
    ld de,PT3Regs
    call PT3Pack
    ld hl,PT.VARS2+PT.VRS.AYREGS
    ld de,PT3Regs+15
    call PT3Pack
    ld a,1
    ld (PT3Ready),a
    xor a
    ret
PT3RestoreInt
    push af
    ld a,(PT3CanInterrupt)
    or a
    jr z,.locked
    pop af
    ei
    ret
.locked
    pop af
    ret

PT3Output
    ld a,(PT3Ready)
    or a
    jr nz,.ready
    ld hl,(PT3Late)
    inc hl
    ld (PT3Late),hl
    ret
.ready
    ; Не отправлять R13 и ноты начала цикла, сохраняем последнюю строку.
    ld a,(PT3EndPending)
    or a
    jp nz,CommitEnd
    call PT3Send
    call PT.Snapshot
    call PT3Levels
    ld hl,RowData
    ld de,RowFront
    ld bc,RowSize
    ldir
    ld a,(PT3Mask)
    or a
    jr z,.sent
    ld hl,PT3EventsNext
    ld de,AyEvents
    ld bc,6*AyEventSize
    ldir
.sent
    xor a
    ld (PT3Ready),a
    ret
PT3Silence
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
; HL — AYREGS одного чипа, DE — пакет [R0..R12, R13, признак записи].
; Условие из ROUT_ в PTSPlay — бит 7 EnvTp означает пропуск. RLCA переносит
; его в CF, CCF и SBC дают #FF при записи и 0 при пропуске. Значения R13
; соседних тиков не сравнивать. Повтор той же формы может быть командой.
; После OUT признак гасится отдельно у каждого чипа.
PT3Pack
    ld bc,13
    ldir
    ld a,(hl)
    ld (de),a
    inc de
    rlca
    ccf
    sbc a,a
    ld (de),a
    ret
PT3Send
    ld bc,#fffd
    ld a,#ff
    out (c),a
    ld hl,PT3Regs
    call PT3Chip
    ld a,(AyChips)
    cp 2
    ret nz
    ld b,#ff
    ld a,#fe
    out (c),a
    ld hl,PT3Regs+15
PT3Chip
    xor a
    dup 13
    ld b,#ff
    out (c),a
    ld b,#bf
    ld d,(hl)
    out (c),d
    inc hl
    inc a
    edup
    inc hl
    ld d,(hl)
    inc d
    dec d
    ret z
    ld (hl),0
    dec hl
    ld b,#ff
    out (c),a
    ld b,#bf
    ld d,(hl)
    out (c),d
    ret

; На входе чип уже выбран. Обнулить только R10..R8, не трогая форму
; огибающей и буфер PT3Regs. На выходе A=0, изменены BC, D и флаги.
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

; =========================================================================
; Строка PT3 для Pulse_GetRow. PTSPlay уже выполнил синтез. Здесь разбираем
; только команды из журнала PD_LP2, без повторного исполнения.
; =========================================================================
; PL1D после обработки трёх каналов. IY = VARS чипа + 100.
; Биты 0..2 — A/B/C первого, 3..5 — второго. В 02TS темпы независимы.
; GETIX оставляет в E смещение канала. Выбираем журнал один раз
; при входе в декодер, включая строки с несколькими командами.
; BC остаётся указателем потока. На пропущенной строке входа сюда нет.
BeginPT3Channel
    ld hl,PT3EventsNext
    ld a,e
    cp low (PT.VRS.ChanA+12-100)
    jr z,.chip
    ld hl,PT3EventsNext+AyEventSize
    cp low (PT.VRS.ChanB+12-100)
    jr z,.chip
    ld hl,PT3EventsNext+2*AyEventSize
.chip
    assert low PT.VARS1 != low PT.VARS2
    ld a,iyl
    cp low (PT.VARS1+100)
    jr z,.first
    ld de,3*AyEventSize
    add hl,de
.first
    ; Подготовить журнал один раз на поток. IM1 сохраняет оба набора.
    push bc
    ex de,hl
    ld hl,AyTicks
    dup 4
    ldi
    edup
    ex de,hl
    ld c,l                       ; C' = младший байт адреса EventCount
    inc l
    ld (hl),#ff                  ; EventNote
    inc l                        ; HL' -> EventCodes
    ld d,h
    ld a,l
    add a,EventOffsets-EventCodes
    ld e,a                       ; DE' -> EventOffsets
    ld b,0                       ; B' = число кодов, бит 7 = переполнение
    exx
    pop bc
    ret
    assert AyEventSize == 64 && (PT3EventsNext & 63) == 0
    assert EventCodes == 6 && EventOffsets == 25 && EventCount == 4
; Накопить маску до конца PLAY, чтобы вид получил оба чипа одной строкой.
PT3MarkRow
    ld a,(PT.PTMode)
    cp 2
    ret z
    bit 0,(iy-100+PT.VRS.ModNum)
    ld a,7
    jr z,.set
    ld a,56
.set
    ld hl,PT3Mask
    or (hl)
    ld (hl),a
    ret
; Основной модуль дошёл до маркера конца. В PT3 это расчёт следующего
; тика, поэтому остановка только на его границе в IM1. PT2 идёт сразу из IM1.
PT3MarkEnd
    ld a,1
    ld (PT3EndPending),a
    ret
CommitEnd
    ld hl,(EndCount)
    inc hl
    ld (EndCount),hl
    xor a
    ld (PT3Ready),a
    ld (PT3EndPending),a
    ld a,PS_READY
    ld (PlayState),a
    jp PT3Silence

PT3Publish
    ld a,(PT3Mask)
    or a
    ret z
    ld (RowData+R_UPDATED),a
    ld hl,(RowSerial)
    inc hl
    ld (RowSerial),hl
    ld (RowData+R_SERIAL),hl
    ld ix,RowData+R_CELLS
    ld iy,PT3EventsNext
    and 7
    jr z,.second
    ld hl,PT.VARS1
    call PT3Group
.second
    ld a,(PT3Mask)
    and 56
    ret z
    ld ix,RowData+R_CELLS+3*CELL_SIZE
    ld iy,PT3EventsNext+3*AyEventSize
    ld hl,PT.VARS2
; HL — VARS, IX — первая ячейка, IY — события первого канала чипа.
; Номер паттерна в списке PT3 умножен на три (три указателя подряд).
PT3Group
    ld a,(hl)
    ld (GroupOrder),a
    push hl
    ld de,PT.VRS.CurRow
    add hl,de
    ld a,(hl)
    ld (GroupRow),a
    pop hl
    push hl
    ld de,PT.VRS.Delay
    add hl,de
    ld a,(hl)
    ld (GroupSpeed),a
    pop hl
    push hl
    ld de,PT.VRS.CrPsPtr
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)
    ld a,(de)
    ld b,-1
.div
    inc b
    sub 3
    jr nc,.div
    ld a,b
    ld (GroupPattern),a
    pop hl
    ld de,PT.VRS.AdInPtA
    add hl,de
    ld b,3
.channel
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    ld (Tail),de
    push hl
    push bc
    call ClearCell
    ld a,(GroupOrder)
    ld (ix+C_ORDER),a
    ld a,(GroupPattern)
    ld (ix+C_PATTERN),a
    ld a,(GroupRow)
    ld (ix+C_ROW),a
    ld a,(GroupSpeed)
    ld (ix+C_SPEED),a
    call PT3Events
    ld de,CELL_SIZE
    add ix,de
    ld de,AyEventSize
    add iy,de
    pop bc
    pop hl
    djnz .channel
    ret
; IY — журнал одного канала. Если метка тика старая, сохранить пустую
; ячейку. Иначе на пропущенных строках повторялась бы предыдущая нота.
PT3Events
    push iy
    pop hl
    ld de,AyTicks
    ld b,4
.tick
    ld a,(de)
    cp (hl)
    ret nz
    inc hl
    inc de
    djnz .tick
    ld a,(iy+EventCount)
    or a
    ret z
    jp m,CellFull
    ld b,a
    ld c,0
.next
    push bc
    push iy
    pop hl
    ld b,0
    add hl,bc
    push hl
    add hl,bc
    ld de,EventOffsets
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)
    ld hl,(AyModule)
    add hl,de
    ex de,hl
    pop hl
    ld bc,EventCodes
    add hl,bc
    ld a,(hl)
    call PT3Code
    pop bc
    inc c
    djnz .next
    ret

; DE -> opcode. Effects 1..9 are stored in reverse order after the terminator.
PT3Code
    cp #10
    jp c,PT3Deferred
    inc de
    cp #20
    jr nc,.noise
    and 15
    jr z,.disable
    call PT3Envelope
    jr .sample
.disable
    call EnvOff
.sample
    ld a,(de)
    srl a
    ld (ix+C_INSTR),a
    ret
.noise
    cp #40
    jr nc,.orn
    and 31
    ld b,FX_NOISE
    jp SimpleFx
.orn
    cp #50
    jr nc,.note
    and 15
    ld (ix+C_ORN),a
    ret
.note
    cp #b0
    jr nc,.env
    sub #50
    ld (ix+C_NOTE),a
    ret
.env
    jp z,EnvOff
    cp #b1
    jr nz,.shape
    ld a,(de)
    ld b,FX_SKIP
    jp SimpleFx
.shape
    cp #c0
    jr nc,.volume
    sub #b1
    jp PT3Envelope
.volume
    jr nz,.vol
    ld (ix+C_NOTE),NOTE_RELEASE
    ret
.vol
    cp #d0
    ret z
    jr nc,.instrument
    and 15
    ld l,a
    add a,a
    add a,a
    ld h,a
    ld a,l
    srl a
    srl a
    add a,h
    cp 63
    jr nz,.save
    inc a
.save
    ld (ix+C_VOLUME),a
    ret
.instrument
    cp #f0
    jr nc,.both
    sub #d0
    ld (ix+C_INSTR),a
    ret
.both
    and 15
    ld (ix+C_ORN),a
    jp .disable

PT3Envelope
    ld (ix+C_ENV),a
    ld c,a
    ld a,(de)
    ld h,a
    inc de
    ld a,(de)
    ld l,a
    inc de
    ld b,FX_ENVELOPE
    jp AddFx
EnvOff
    ld (ix+C_ENV),15
    ld b,FX_ENV_OFF
    xor a
SimpleFx
    ld c,a
    ld hl,0
    jp AddFx
; Команды 1..9 читаются до ноты, параметры после неё в обратном порядке.
; Tail начинается с конечного AdInPt канала. Отступить на длину параметров
; очередной команды. У портаменто шаг лежит после двух байтов смещения.
PT3Deferred
    ld c,a
    ld b,0
    ld hl,PT3ParamSizes
    add hl,bc
    ld a,(hl)
    or a
    ret z
    ld hl,PT3Fx
    add hl,bc
    ld b,(hl)
    ld e,a
    ld d,0
    ld hl,(Tail)
    or a
    sbc hl,de
    ld (Tail),hl
    ld c,(hl)
    inc hl
    cp 5
    jr nz,.value
    inc hl
    inc hl
.value
    ld d,0
    cp 1
    jr z,.empty
    ld e,(hl)
    inc hl
    cp 2
    jr z,.got
    ld d,(hl)
    jr .got
.empty
    ld e,0
.got
    ex de,hl
AddFx
    ld a,(ix+C_FXCOUNT)
    cp FX_COUNT
    jr nc,CellFull
    ; Combined envelope/sample opcodes continue reading the stream at DE.
    push de
    inc (ix+C_FXCOUNT)
    add a,a
    add a,a
    add a,C_FX
    ld e,a
    ld d,0
    push hl
    push ix
    pop hl
    add hl,de
    pop de
    ld (hl),b
    inc hl
    ld (hl),c
    inc hl
    ld (hl),e
    inc hl
    ld (hl),d
    pop de
    ret
CellFull
    set 0,(ix+C_FLAGS)
    ret
PT3Fx db 0,FX_SLIDE,FX_PORTAMENTO,FX_SAMPLE_POS,FX_ORN_POS,FX_GATE,0,0,FX_ENV_SLIDE,FX_SPEED

PT3Levels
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

; =========================================================================
; Прогноз длительности PT3 при INIT. Идём по первому модулю без синтеза
; и записей в AY. У пары 02TS граница — конец первой половины.
; =========================================================================
; Результат в TrackData. T_TICKS до первого возврата в цикл, T_LOOP_TICKS
; от старта до позиции возврата. Повторы паттернов входят в общее время.
; При выходе за файл или превышении лимита вернуть неизвестное время.
; Настоящий TRACK_END формирует CHECKLP, даже когда оценка недоступна.
PT3Analyze
    ld a,(NewFormat)
    cp FMT_PT3
    jp nz,ScanOK
    xor a
    ld hl,TrackData
    ld de,TrackData+1
    ld (hl),a
    ld bc,T_LIST+255-1
    ldir
    ld hl,ScanSeen
    ld de,ScanSeen+1
    ld (hl),a
    ld bc,255
    ldir
    ld a,(AyChips)
    ld b,a
    add a,a
    add a,b
    ld (TrackData+T_CHANNELS),a
    ld a,(AyLength)
    ld (TrackData+T_ORDERS),a
    ld b,a
    ld a,(AyLoop)
    ld (TrackData+T_LOOP),a
    ld a,(PT.End+100)
    ld (TrackData+T_SPEED),a
    ld (ScanSpeed),a
    ld a,50
    ld (TrackData+T_HZ),a
    ld hl,PT.End+201
    ld de,TrackData+T_LIST
.order
    ld a,(hl)
    inc hl
    ld c,-1
.div
    inc c
    sub 3
    jr nc,.div
    ld a,c
    ld (de),a
    inc de
    push hl
    push bc
    ld b,0
    ld hl,ScanSeen
    add hl,bc
    ld a,(hl)
    inc (hl)
    or a
    jr nz,.seen
    ld hl,TrackData+T_PATTERNS
    inc (hl)
.seen
    pop bc
    pop hl
    djnz .order
    ld hl,(Length32)
    ld a,(PT.PTMode)
    cp 16
    jr nz,.single
    ld hl,(PT.PTFirstSize)
.single
    ld de,PT.End-1
    add hl,de
    ld (ScanLast),hl
    ld hl,(PT.End+103)
    inc de
    add hl,de
    ld (ScanTable),hl
    xor a
    ld (ScanIndex),a
    ld hl,ScanVoices
    ld de,ScanVoices+1
    ld (hl),a
    ld bc,11
    ldir
    inc a
    ld (ScanVoices+2),a
    ld (ScanVoices+6),a
    ld (ScanVoices+10),a
    ld (TrackData+T_FLAGS),a
    ; Ограничить работу на повреждённом модуле. ScanUnknown сбросит SP
    ; на вход в цикл, в том числе из вложенных вызовов ScanRead.
    ld hl,16384
    ld (ScanBudget),hl
    ld (ScanSP),sp
.next
    ld a,(ScanIndex)
    ld c,a
    ld a,(AyLength)
    cp c
    jp z,ScanOK
    ld a,(AyLoop)
    cp c
    jr nz,.pattern
    ld hl,TrackData+T_TICKS
    ld de,TrackData+T_LOOP_TICKS
    push bc
    ld bc,4
    ldir
    pop bc
.pattern
    ld b,0
    ld hl,PT.End+201
    add hl,bc
    ld c,(hl)
    ld hl,(ScanTable)
    add hl,bc
    add hl,bc
    ld ix,ScanVoices
    ld b,3
.ptr
    call ScanRead
    ld e,a
    call ScanRead
    ld d,a
    push hl
    ld hl,PT.End
    add hl,de
    jp c,ScanUnknown
    ld (ix+0),l
    ld (ix+1),h
    pop hl
    ld de,4
    add ix,de
    djnz .ptr
.row
    ld hl,(ScanBudget)
    dec hl
    ld (ScanBudget),hl
    ld a,h
    or l
    jp z,ScanUnknown
    ld ix,ScanVoices
    ld b,3
.voice
    dec (ix+2)
    jr nz,.skip
    ld l,(ix+0)
    ld h,(ix+1)
    ld a,b
    cp 3
    jr nz,.decode
    call ScanRead
    dec hl
    or a
    jr nz,.decode
    ld hl,ScanIndex
    inc (hl)
    ld (ix+2),1
    jp .next
.decode
    push bc
    call ScanChannel
    pop bc
    ld (ix+0),l
    ld (ix+1),h
    ld a,(ix+3)
    ld (ix+2),a
.skip
    ld de,4
    add ix,de
    djnz .voice
    ld a,(ScanSpeed)
    ld e,a
    ld d,0
    or a
    jr nz,.add
    inc d
.add
    ld hl,(TrackData+T_TICKS)
    add hl,de
    ld (TrackData+T_TICKS),hl
    jr nc,.row
    ld hl,TrackData+T_TICKS+2
    inc (hl)
    jr .row
ScanRead
    ld a,h
    cp high PT.End
    jr c,ScanUnknown
    push de
    ld de,(ScanLast)
    ld a,d
    cp h
    jr c,ScanUnknown
    jr nz,.read
    ld a,e
    cp l
    jr c,ScanUnknown
.read
    pop de
    ld a,(hl)
    inc hl
    ret
ScanUnknown
    ld sp,(ScanSP)
    ld hl,0
    ld (TrackData+T_TICKS),hl
    ld (TrackData+T_TICKS+2),hl
    ld (TrackData+T_FLAGS),hl
ScanOK
    xor a
    ret
ScanChannel
    ld b,64
    ld de,ScanEffects
.next
    call ScanRead
    cp #10
    jr nc,.ordinary
    ld (de),a
    inc de
    jr .more
.ordinary
    cp #20
    jr nc,.field
    cp #10
    jr z,.one
    call ScanRead
    call ScanRead
    jr .one
.field
    cp #50
    jr c,.more
    cp #b0
    jr c,.end
    jr z,.more
    cp #b1
    jr nz,.env
    call ScanRead
    ld (ix+3),a
    jr .more
.env
    cp #c0
    jr z,.end
    jr nc,.vol
    call ScanRead
    jr .one
.vol
    cp #d0
    jr z,.end
    cp #f0
    jr c,.more
.one
    call ScanRead
.more
    djnz .next
    jp ScanUnknown
.end
    ld a,e
    cp low ScanEffects
    ret z
    dec de
    ld a,(de)
    cp 9
    jr nz,.skip
    call ScanRead
    ld (ScanSpeed),a
    jr .end
.skip
    push hl
    ld c,a
    ld b,0
    ld hl,PT3ParamSizes
    add hl,bc
    ld c,(hl)
    pop hl
    add hl,bc
    jr .end
PT3ParamSizes db 0,3,5,1,1,2,0,0,3,1,0,0,0,0,0,0

    endif
