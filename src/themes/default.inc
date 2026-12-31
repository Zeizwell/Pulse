; Текст TS-Conf: #BF, B — фон, F — символ, индексы из ThemeText.
; Меняйте атрибут группы здесь. Совпадение цветов не связывает группы.

; Информация о железе
; Paper 1 also fills the spaces between widgets.
PanelPaper      equ #10
InsetPaper      equ #00
AttrPanel       equ PanelPaper + #03    ; заливка
    assert PanelPaper == #10
InkTitleLabel   equ AttrPanel    ; GS:, RAM:, Chip:
InkTitleInfo    equ PanelPaper + #0f    ; карта, объём с KB, чипы вместе с FX

; Панель трека
AttrTrackValue  equ InsetPaper + #0f    ; название, время и все значения параметров
AttrState       equ InsetPaper + #07    ; ожидание и загрузка
AttrTransport   equ #0c                 ; пауза и остановка в поле Song
AttrTrackLabel  equ AttrPanel    ; подписи параметров
InkProgress     equ PanelPaper + #0b
InkRemaining    equ PanelPaper + #02
InkError        equ InsetPaper + #0e

; Каталог и выпадающие списки
AttrPath        equ InsetPaper + #03
InkFile         equ InsetPaper + #08 ; bright text, including extension
InkFolder       equ InsetPaper + #0f
InkFileCount    equ AttrPanel
AttrSelection   equ #c0
AttrMenuItem    equ #43
AttrMenuCursor  equ #c0
AttrScrollTrack equ #45
AttrScrollThumb equ #50

; Кнопки диска и фильтра, вкладки вида
AttrButton      equ AttrPanel
AttrHover       equ PanelPaper + #07
AttrPressed     equ #c0
AttrTab         equ AttrPanel
AttrActive      equ PanelPaper + #0b

; Паттерн и подписи каналов
AttrRowNumber   equ InsetPaper + #06
InkHistory      equ InsetPaper + #05
AttrNote        equ InsetPaper + #07
AttrChannelData equ InsetPaper + #0f    ; сэмпл, огибающая, орнамент и громкость

; Уровни AY, флаги каналов и анализатор
InkChannelName  equ PanelPaper + #0f
InkMeterOn      equ InsetPaper + #0b
InkMeterHigh    equ InsetPaper + #0d
InkMeterPeak    equ InsetPaper + #0e
InkMeterOff     equ InsetPaper + #02
InkFlagOn       equ PanelPaper + #0b
InkFlagOff      equ PanelPaper + #02
InkBandLow      equ InsetPaper + #0f
InkBandMid      equ InsetPaper + #0a
InkBandHigh     equ InsetPaper + #0b
InkBandPeak     equ InsetPaper + #0d

; Диагностика
InkDiagLabel    equ #15
InkDiagText     equ #13
InkDiagValue    equ #17
InkDiagAccent   equ #1f

; Профилировщик. Младшая тетрада — цвет из ThemeText.
ProfIdle        equ #1
ProfAY          equ #e
ProfInput       equ #d
ProfPump        equ #b
ProfEvents      equ #7
ProfCopy        equ #5
ProfFiles       equ #c
ProfSpectrum    equ #f
ProfLevels      equ #a
ProfPattern     equ #3
ProfMenu        equ #6

; RGB555 TS-Conf. Без ШИМ: по каждому каналу только 0, 8, 16, 24. Нулевой пиксель спрайта прозрачен.
; Shared pairs. T9 is opaque black on T1.
ChannelDivider equ #11
PanelGapInk equ #44
PanelLight equ #22
PanelShadow equ #99
PanelInset equ #22
    macro ThemeButtons
    dw #0000,#2108,#0000,#0008,#2108,#6318,#6318,#4210
    dw #6318,#6318,#0100,#0108,#0208,#0210,#2308,#4310
    endm
    macro ThemeLogo
    dw #0000,#0008,#0108,#0110,#0208,#0210,#0308,#2310
    dw #2318,#4318,#6318,#2300,#6000,#6300,#0300,#0318
    endm
ThemeWell equ #0000
ThemePanel equ #2108
    macro ThemeText
    dw ThemeWell,ThemePanel,#4210,#6318,#0008,#4218,#2110,#4318
    dw #6310,#0000,#0208,#2308,#6208,#6300,#6000,#2318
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

AttrWave equ InsetPaper + #08 ; осциллограммы на фоне деки
