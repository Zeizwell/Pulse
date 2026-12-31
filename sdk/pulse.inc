; =========================================================================
; PULSE SDK v3. Подключить этот файл из плагина вида.
; =========================================================================
; Окно 0 занимает ядро. С #3000 общий блок sdk/shared.inc, с #3800 таблица
; JP. Вид живёт в окне 1 с #4000. Tracker и Scope используют одну страницу.
; При вызове плеера ядро временно подставляет его страницы в окна 1..3.
; После возврата отображение прежнее. Не менять страницы вручную без
; обновления SV_PAGES, прерывание восстанавливает их по этой таблице.
;
;       call Pulse_Check        ; A состояние, B формат, C возможности
;       cp PS_PLAYING
;       ret nz
;       call Pulse_AY           ; HL копия AyData, B размер
;       ret nz                  ; при GS можно использовать Pulse_Query
;
; Входы вызывать из основного цикла, не из IM1. Буфер Reply общий для
; Pulse_Query, Pulse_AY и Pulse_Pattern. Перед новым вызовом сохранить
; нужные поля. У Pulse_GetRow своя копия, пример и формат в sdk/row.inc.
; AF, BC, DE, HL, IX, IY могут меняться. Если не указано иное, A=0 успех, иначе ошибка.
    include "sdk/shared.inc"
PULSE_VERSION equ 3
PULSE_API     equ #3800
    include "sdk/row.inc"
Pulse_Check   equ PULSE_API       ; A состояние, B формат, C возможности
Pulse_Play    equ PULSE_API+3     ; запуск загруженного с начала
Pulse_Stop    equ PULSE_API+6
Pulse_Pause   equ PULSE_API+9
Pulse_Resume  equ PULSE_API+12
Pulse_Load    equ PULSE_API+15    ; A индекс файла в каталоге
Pulse_Mount   equ PULSE_API+18    ; A диск 0/1 Евы, 2 Trinity SD при CAP_TRIN_SD, корень
Pulse_Enter   equ PULSE_API+21    ; A индекс папки
Pulse_Entry   equ PULSE_API+24    ; A индекс -> HL запись в ядре [флаг, имя, 0], CF если нет
Pulse_Count   equ PULSE_API+27    ; A число записей
Pulse_Key     equ PULSE_API+30    ; Z пусто, иначе A код, C модификаторы
Pulse_Mouse   equ PULSE_API+33    ; A кнопка, HL 4 байта снимка -> A события
Pulse_Version equ PULSE_API+36
Pulse_Copy equ PULSE_API+63 ; DMA экран -> скрытая страница, вызывать в основном цикле
Pulse_Fields equ PULSE_API+66 ; HL список полей
Pulse_Events equ PULSE_API+69
Pulse_Sync equ PULSE_API+72
Pulse_MasterRead equ PULSE_API+75 ; A результат, B громкость в процентах
Pulse_MasterWrite equ PULSE_API+78 ; A 0..100, только в RAM
; IX при успехе — текущая строка AY, только до следующего IM1.
; Для долгих операций использовать стабильную копию Pulse_GetRow.
Pulse_AY equ PULSE_API+87 ; HL снимок, B размер, E/D формы R13 первого/второго AY
Pulse_AYBytes equ PULSE_API+96 ; HL=file offset, B=1..64 -> HL=buffer, B=size
Pulse_Pattern equ PULSE_API+93 ; A=0..5, HL=last decoded events, B=64
Pulse_View equ PULSE_API+90 ; A=VIEW_FILES, другие значения возвращают ERR_DEVICE
Pulse_Rect equ PULSE_API+81
Pulse_Fill equ PULSE_API+84
Pulse_Present equ PULSE_API+60 ; A = готовая страница текста, показать в следующем IM1
Pulse_Query equ PULSE_API+57 ; A операция, E D C B аргументы -> HL ответ, B длина
Q_INFO equ 1
Q_NAME equ 2
Q_ROW equ 3
Q_GS_ROW equ #40 ; Q_ROW arguments/header, cells: note (C-1=0, FE off, FF empty), instrument, volume, FX, parameter
Q_TRACKER_STATUS equ #41 ; Trinity XM/S3M: status, ended, order, row, speed, BPM, total frames LE24 (50 Hz)
Q_S3M_STATUS equ Q_TRACKER_STATUS
; E=0 appends 24 band levels (0..24, notes 36..83 in pairs). E=1: header only.
TRACKER_BANDS equ 24
Q_LEVELS equ 4
; MOD: one standard GS operation per query. Reply[0]=status, then 4 or 1 bytes.
; Q_LEVELS reads the last complete channel samples without touching the ports.
Q_MOD_NOTES   equ #63
Q_MOD_VOLUMES equ #64
Q_MOD_SPEED   equ #67
Q_MOD_TEMPO   equ #68
Q_MUTE equ 5
Q_SOLO equ 6
Q_SEEK equ 7
Pulse_Begin equ PULSE_API+51
Pulse_Poll equ PULSE_API+54
PS_LOADING equ 4
PS_EMPTY      equ 0
PS_READY      equ 1
PS_PLAYING    equ 2
PS_PAUSED     equ 3
FMT_NONE      equ 0
FMT_PT3       equ 1
FMT_MOD       equ 2
FMT_XM        equ 3
FMT_S3M       equ 4
FMT_PT2       equ 5
FMT_FTC       equ 6
FMT_STC       equ 7
FMT_ASC equ 8
FMT_STP equ 9
FMT_SQT equ 10
FMT_AS0 equ 11
FMT_PT1 equ 12
FMT_PSC equ 13
FMT_PSM equ 14
FMT_FXM equ 15
FMT_VTX equ 16
FMT_YM equ 17
FMT_PSG equ 18
FMT_SNDH equ 19
Q_SNDH_STATUS equ #80 ; Pulse_Query: 32 bytes Atari STAT + 7 bytes JOB_STATUS + optional YM registers and tag
Q_SNDH_INFO   equ #81 ; NUL-terminated author/title from the current job, up to 64 bytes
Q_SNDH_STEP   equ #83 ; E = +1/-1, ignore steps outside song list
Q_SNDH_SONG   equ #82 ; E = 1..songs, restart selected song, returns no data
SND_FRAME equ 0
SND_LENGTH equ 4
SND_SONG equ 8
SND_COUNT equ 9
SND_LOAD equ 12
SND_PEAK equ 14
SND_REGS equ 39 ; R0..R13, valid when followed by "YM"
FMT_LAST equ FMT_SNDH
FILTER_ALL equ #80
FILTER_PSG equ #81
FILTER_DIGI equ #82
CAP_GS        equ 1
CAP_TRIN_GS   equ 2
CAP_TRIN_SD   equ 4
CAP_PLAYER    equ 8
CAP_AY        equ 16
CAP_TS        equ 32
CAP_TRIN_AY   equ 64
GS_CLASSIC    equ 1
GS_NEO_COMPAT equ 2
GS_TRINITY    equ 3
; Pulse_Cards -> HL=Cards. Число доступных PSG задают CAP_AY и CAP_TS.
; Байт HL+7 (AY_Profile) описывает поведение портов, маркировка не гарантирована.
; Для #FF взять AND #0F, для #FE сначала четыре RRCA, затем AND #0F.
; CAP_TRIN_AY означает ответ TRIN хотя бы по одному адресу.
; Перед отправкой FX проверить бит AY_FX_Mask и версию AY_FX_Ver+номер чипа.
; Это данные последнего Probe. INFO подтверждает протокол, не звучание эффекта.
PSG_UNKNOWN equ 0
PSG_8910    equ 1   ; R1 хранит младшие 4 бита
PSG_2149    equ 2   ; R1 возвращает все 8 бит
PSG_2203    equ 3   ; похож на TS-FM по чтению статуса
PSG_TRINITY equ 4   ; отвечает TRIN, чтение тени не выдаёт модель
Pulse_Cards   equ PULSE_API+45 ; HL -> Cards, см. sdk/shared.inc
Pulse_Probe   equ PULSE_API+48 ; повторный детект только из PS_EMPTY
ERR_STATE     equ 1
ERR_DISK      equ 2
ERR_FORMAT    equ 3
ERR_SIZE      equ 4
ERR_DEVICE    equ 5
ERR_TIMEOUT   equ 6
ERR_BUSY      equ 7
ERR_FULL      equ 8
ERR_TS        equ 9
ERR_AY_FX     equ 10
; Pulse_RequireAY. A=число чипов (1/2), B=обязательные аппаратные FX.
; Бит 0 для #FF, бит 1 для #FE. Обычный PT3 использует B=0 даже со слайдами.
; A=0/Z успех. ERR_DEVICE нет AY, ERR_TS нужен второй, ERR_AY_FX нет FX
; на нужном адресе, ERR_FORMAT неверные требования. Ничего не пишет в порты.
Pulse_RequireAY equ PULSE_API+111
; Снимок без обращения к портам. A=0/Z при наличии GS, иначе ERR_DEVICE.
; B=GS_Kind, C=GS_LastPage (сырой #23), HL=GS_Total, DE=GS_Free,
; IX=GS_Ver (протокол, прошивка LE16 для Trinity). Проверить GS_MemFlags
; перед чтением каждого LE24. При отсутствии ответа число не определено.
Pulse_GSInfo equ PULSE_API+114
; Старый вход Y8 оставлен как «нет данных». Новый вид вызывает Pulse_Fonts
; перед Present. Вход A=FontTracker3..FontScope6 или 0. Выход A=готовый вид
; либо 0. На выходе 0 показывать обычный экран. Из регистров гарантирован только A.
Pulse_Scope equ PULSE_API+120
Pulse_Fonts equ PULSE_API+123
; A=index to apply on frame IRQ, #ff=query. A=current, B=count,
; HL=zero-terminated names at ThemeNameSize stride in resident memory.
Pulse_Theme equ PULSE_API+126
; Directory API for large volumes. Zero-based HL, including filtered views.
; Count returns HL = full count and A = count saturated at 255 for older views.
Pulse_Entry16 equ PULSE_API+129 ; HL -> HL [type,name,0] in core, CF if invalid
Pulse_Enter16 equ PULSE_API+132 ; HL directory -> A status
Pulse_Begin16 equ PULSE_API+135 ; HL file -> A status
Pulse_Type16  equ PULSE_API+138 ; HL -> A format or zero
Pulse_Filter16 equ PULSE_API+144 ; A filter, HL visible count. Rebuild after mounting or entering.
Pulse_Index16 equ PULSE_API+147 ; HL visible index -> HL raw index, CF invalid
; Trinity control only. A operation, HL -> tag[4] for GET/SET, DE signed
; 16-bit setting or preset number. A=0: HL -> result until next driver call.
Pulse_Driver equ PULSE_API+150
DRV_GET equ 0
DRV_SET equ 1
DRV_PRESET equ 2
DRV_STATS equ 3
DRV_RESET equ 4
DRV_INFO equ 5
DRV_SAVE equ 6
Pulse_Kind16  equ PULSE_API+141 ; HL -> A format, #FF directory, CF invalid
ThemeNameSize equ 32
ThemeMax equ 7
Pulse_Border equ PULSE_API+117 ; A индекс цвета 0..15 из ThemeText
; Вызов на границе участков. Сохраняет все регистры, в том числе флаги.
    macro FRAME_MARK shade
    push af
    ld a,shade
    call Pulse_Border
    pop af
    endm
Pulse_Position equ PULSE_API+42 ; A=0, B=позиция, C=строка, D=скорость, E=BPM (MOD: последние Q_MOD_SPEED/TEMPO)
; XM/S3M: HL=24 уровня до следующего запроса, либо 0 при старой прошивке.
Pulse_Type equ PULSE_API+39 ; A индекс -> A формат или 0
