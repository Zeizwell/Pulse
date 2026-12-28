; =========================================================================
; Pulse SDK v3. Данные трекера для вида. Подключить sdk/pulse.inc.
; =========================================================================
; Окно 0 постоянно видно. Все указатели ниже ведут в него, данные только читать.
; Вызовы из основного цикла. A=0 и Z — успех. При ERR_DEVICE плеер пока
; не отдаёт строки. Остальные регистры считать свободными, кроме выходов.
;
; Пример. LastRow — слово вида, обнулить при смене песни.
;       ld de,(LastRow)
;       call Pulse_GetRow
;       ret nz
;       ld (LastRow),de
;       bit 0,b
;       ret z                 ; осталась та же строка, уровни могли измениться
;       ld de,R_CELLS+C_NOTE
;       add hl,de
;       ld a,(hl)             ; нота первого канала, NOTE_RELEASE или NO_FIELD
;
; Pulse_GetRow — DE предыдущий номер события. На выходе DE текущий номер,
; B флаги, HL копия строки до следующего GetRow. Номер меняется один раз
; при публикации строки, даже если обновились сразу два AY. Это снимок,
; пропущенные при долгой отрисовке строки не ставятся в очередь.
; Pulse_Track — HL заголовок, DE порядок паттернов, IX имя с нулём на конце.
; Указатели действуют до загрузки следующего модуля. В 02TS общие поля
; относятся к первому чипу, позиция каждого канала есть в его ячейке.
; Pulse_CheckEnd — DE предыдущий счётчик циклов, на выходе DE новый счётчик,
; B бит TRACK_END при изменении. Сравнивать со своим DE, сбросить при PLAY.
; Все многобайтные поля младшим байтом вперёд.
Pulse_GetRow equ PULSE_API+99 ; DE previous serial -> A status, B flags, DE serial, HL row
; IX — имя до 63 знаков, BC — автор до 32. Обе строки оканчиваются нулём.
; Если отдельного поля автора в формате нет, BC указывает на пустую строку.
Pulse_Track equ PULSE_API+102 ; A status, HL track, DE order list, IX title, BC author
ROW_CHANGED equ 1

; Снимок. С R_CELLS идут R_CHANNELS ячеек по CELL_SIZE байт.
R_SERIAL equ 0
R_CHANNELS equ 2
R_UPDATED equ 3 ; bit per channel, includes empty rows
R_TIME equ 4 ; elapsed ticks, 32 bits
R_CELLS equ 8

; Канал. Позиция и строка с нуля. Нота 0..95, C-1 = 0.
CELL_SIZE equ 32
C_ORDER equ 0
C_PATTERN equ 1
C_ROW equ 2
C_SPEED equ 3
C_NOTE equ 4
C_INSTR equ 5 ; номер сэмпла для вывода. Пустая команда = NO_FIELD
C_ORN equ 6   ; номер орнамента. 0 — явная команда, NO_FIELD — пропуск
; В AY-виде оба номера 0..32 отображаются одним знаком 0..W.
; Внутренние смещения (например, номер+1 у FT2) снимает плагин.
C_VOLUME equ 7 ; tracker volume 0..64
C_LEVEL equ 8 ; live level 0..64
C_FXCOUNT equ 9
C_FLAGS equ 10
C_ENV equ 11 ; команда огибающей 1..E, F выключить, NO_FIELD пропуск
CELL_OVERFLOW equ 1
CELL_ENV equ 2
C_FX equ 12 ; five slots, each ID, parameter, value LE16
FX_COUNT equ 5
FX_SIZE equ 4
NO_FIELD equ #ff
NOTE_RELEASE equ #fe

; ID эффектов. Слот [ID, параметр, значение Lo, значение Hi].
; Для огибающей параметр задаёт форму, значение задаёт период.
; Для скорости параметр задаёт тики на строку. Читать только C_FXCOUNT слотов.
FX_SPEED equ 1
FX_SLIDE equ 2
FX_PORTAMENTO equ 3
FX_SAMPLE_POS equ 4
FX_ORN_POS equ 5
FX_GATE equ 6
FX_ENV_SLIDE equ 7
FX_ENVELOPE equ 8
FX_ENV_OFF equ 9
FX_NOISE equ 10
FX_SKIP equ 11
FX_RETRIGGER equ 12 ; FT1 #EF #FE, повтор огибающей со сбросом тона

; Заголовок трека. Длительность в секундах = T_TICKS / T_HZ.
; T_LOOP_TICKS — время от начала до точки возврата, не длина цикла.
T_CHANNELS equ 0
T_ORDERS equ 1
T_PATTERNS equ 2 ; distinct references
T_SPEED equ 3
T_LOOP equ 4
T_HZ equ 5
T_TICKS equ 6 ; LE32, 0 = unknown
T_LOOP_TICKS equ 10
T_FLAGS equ 14
TRACK_ESTIMATE equ 1
T_LIST equ 16 ; pattern numbers, indexed by order
Pulse_CheckEnd equ PULSE_API+105 ; DE previous count -> A status, B TRACK_END, DE count
TRACK_END equ 1
Pulse_Pump equ PULSE_API+108 ; core main loop only, never call from IM1
