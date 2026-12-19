; Текст TS-Conf: #BF, B — фон, F — символ, индексы из ThemeText.
; Меняйте атрибут группы здесь. Совпадение цветов не связывает группы.

; Информация о железе
InkTitleLabel   equ #06    ; GS:, RAM:, Chip:
InkTitleInfo    equ #0f    ; карта, объём с KB, чипы вместе с FX

; Панель трека
AttrPanel       equ #16    ; заливка
AttrTrackValue  equ #1f    ; название, время и все значения параметров
AttrState       equ #17    ; ожидание и загрузка
AttrTransport   equ #1c    ; пауза и остановка
AttrTrackLabel  equ #16    ; подписи параметров
InkProgress     equ #1b
InkRemaining    equ #13
InkError        equ #0e

; Каталог и выпадающие списки
AttrPath        equ #16
InkFile         equ #05
InkFolder       equ #0f
InkFileCount    equ #06
AttrSelection   equ #c0
AttrMenuItem    equ #26
AttrMenuCursor  equ #c0
AttrScrollTrack equ #13
AttrScrollThumb equ #53

; Кнопки диска и фильтра, вкладки вида
AttrButton      equ #26
AttrHover       equ #27
AttrPressed     equ #c0
AttrTab         equ #26
AttrActive      equ #1b

; Паттерн и подписи каналов
AttrRowNumber   equ #04
InkHistory      equ #05
AttrNote        equ #07
AttrChannelData equ #0f    ; сэмпл, огибающая, орнамент и громкость
InkCurrentNumber equ #0f   ; только номер текущей строки
AttrChannel     equ #26

; Уровни AY, флаги каналов и анализатор
InkMeterOn      equ #0b
InkMeterOff     equ #03
InkFlagOn       equ #0b
InkFlagOff      equ #04
InkOctave       equ #05
InkBandLow      equ #0a
InkBandMid      equ #0b
InkBandHigh     equ #0d
InkBandPeak     equ #0e

; Диагностика
InkDiagLabel    equ #05
InkDiagText     equ #06
InkDiagValue    equ #07
InkDiagAccent   equ #0f

; Профилировщик. Младшая тетрада — цвет из ThemeText.
ProfIdle        equ #0
ProfAY          equ #e
ProfInput       equ #d
ProfPump        equ #b
ProfEvents      equ #7
ProfCopy        equ #5
ProfFiles       equ #c
ProfSpectrum    equ #f
ProfLevels      equ #a
ProfPattern     equ #6
ProfMenu        equ #4

; RGB555 TS-Conf. Нулевой пиксель спрайта прозрачен.
; Индексы в ThemeButtons, продублированные для двух пикселей 4bpp.
EdgeLight equ #66
EdgeShade equ #11
EdgeInset equ #55
    macro ThemeButtons
    dw #0000,#0422,#0865,#10A8,#14E9,#214C,#2DAF,#4253
    dw #52B6,#6318,#0483,#04E5,#0968,#0E0A,#2B0D,#4313
    endm
    macro ThemeLogo
    dw #0422,#0868,#0509,#016A,#022E,#02CE,#230F,#3B12
    dw #4718,#5718,#6318,#3700,#6062,#62C0,#0300,#0318
    endm
    macro ThemeText
    dw #0442,#0864,#14C8,#212B,#31CF,#4A73,#56D5,#6315
    dw #0442,#10E6,#1629,#2B0D,#6227,#62AA,#6107,#2E75
    endm
    macro ThemePointer
        dw 0                        ; #0 прозрачный
        dw 0                        ; #1 чёрный          0,0,0
        dw 8<<10 | 8<<5 | 8         ; #2 тёмно-серый     8,8,8
        dw 8<<10 | 8<<5 | 16        ; #3 серо-голубой    8,8,16
        dw 16<<10 | 16<<5 | 16      ; #4 серый           16,16,16
        dw 16<<10 | 16<<5 | 24      ; #5 серо-голубой    16,16,24
        dw 24<<10 | 24<<5 | 24      ; #6 белый           24,24,24
        dw 8<<10 | 24<<5 | 8        ; #7 зелёный         8,24,8
        dw 16<<10 | 24<<5 | 16      ; #8 светло-зелёный  16,24,16
        dw 0<<10 | 16<<5 | 0        ; #9 тёмно-зелёный   0,16,0
        dw 24<<10 | 16<<5 | 8       ; #A янтарь          24,16,8
        dw 24<<10 | 0<<5 | 0        ; #B красный         24,0,0
        dw 8<<10 | 24<<5 | 24       ; #C голубой         8,24,24
        dw 0, 0, 0                  ; #D..#F свободны
    endm

WaveInk equ 15 ; зелёный из ThemeButtons
