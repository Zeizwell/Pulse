 ; Текст 90x36. Слева 62 колонки, справа 22 и полоса прокрутки.
FileX equ 65
FileY equ 8
FileWidth equ 22
FileRows equ 24
; Текст TS-Conf: 256 байт на строку, коды с 0, атрибуты с 128.
; Адрес = TextBase + Y*TextStride + X.
TextBase equ #c000
TextStride equ 256
TextAttr equ 128
TitleLine equ TextBase
; Три строки над путём. Отступ текста общий с именем диска.
PathTextX equ FileX+1
GsInfoAt equ TitleLine+PathTextX
RamInfoAt equ GsInfoAt+TextStride
ChipInfoAt equ RamInfoAt+TextStride
TrackLine equ TextBase+4*TextStride
TrackAt equ TrackLine+3
StateAt equ TrackLine+61
SongWidth equ StateAt-TrackAt-6-1
ParamsAt equ TextBase+6*TextStride+3
TimeAt equ ParamsAt+46
LongTimeAt equ ParamsAt+40
ProgressAt equ TextBase+8*TextStride+3
ErrorAt equ TextBase+12*TextStride+2
TabY equ 10
TrackerX equ 46
TrackerW equ 9
ScopeX equ TrackerX+TrackerW
ScopeW equ 7
TrackerTabAt equ TextBase+TabY*TextStride+TrackerX

; Паттерн. Перемещаем только символы истории, цвета задаются в TrackerInit.
PatternX equ 1
DeckY equ 13
DeckAt equ TextBase+DeckY*TextStride+PatternX
ChannelAt equ DeckAt+3         ; после номера строки, под AY начинается нота
PatternY equ DeckY+2
ScopeSecondAt equ DeckAt+9*TextStride
ScopeFirstMeterY equ DeckY+7
ScopeFlagOffset equ ScopeFirstMeterY-DeckY
PatternRows equ 8
PatternWidth equ 62
PatternAt equ TextBase+PatternY*TextStride+PatternX
HistoryRows equ PatternRows-1
CurrentY equ PatternY+HistoryRows
CurrentAt equ PatternAt+HistoryRows*TextStride
FirstNoteAt equ CurrentAt+4
ChannelStep equ 10
WideStep equ ChannelStep*2
MeterX equ PatternX+1
MeterY equ 27
FlagsY equ 29
MeterAt equ TextBase+MeterY*TextStride+MeterX
ScopeMeterAt equ TextBase+FlagsY*TextStride+MeterX
ShiftWords equ (PatternX+PatternWidth+1)/2
    assert ShiftWords*2 <= FileX
    assert FirstNoteAt+5*ChannelStep+8 == CurrentAt+PatternWidth
ScrollX equ FileX+FileWidth
DriveX equ FileX
DriveWidth equ 9
FilterX equ DriveX+DriveWidth+1
FilterWidth equ FileX+24-FilterX
MenuY equ FileY-1
MenuWidth equ 14
FilterMenuX equ 89-MenuWidth
PanelWidth equ 59
RangeY equ 33
    assert FileRows >= FMT_LAST+1
    assert FileY+FileRows <= RangeY
    assert ScrollX < 90
    assert FileX > PanelWidth+3
; В обоих макетах панель каналов занимает строки 13..30 включительно.
; Нижний анализатор из макета начинается на y=496/16. Справа остаётся каталог.
ChannelEndY equ 30
BandX equ 2
BandCount equ 60
BandY equ 31
BandStart equ (#c0+BandY)*256+BandX
    assert BandCount+44 == BandInputSize
    assert BandY > ChannelEndY
    assert BandY+4 <= 36
    assert BandX+BandCount <= FileX

WaveTrackerY equ (CurrentY+1)*8+4
