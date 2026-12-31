 ; Текст 90x36. Слева 62 колонки, справа 22 и полоса прокрутки.
FileX equ 65
FileY equ DriveY+2
FileWidth equ 22
FileRows equ 24
; Текст TS-Conf: 256 байт на строку, коды с 0, атрибуты с 128.
; Адрес = TextBase + Y*TextStride + X.
FileStartH equ high (TextBase+FileY*TextStride)
FileLimitH equ FileStartH+FileRows
FilePanelX equ FileX-1
FilePanelW equ TextCols-FilePanelX
FilePairCells equ FilePanelW*WavePairRows
FileAttrX equ TextAttr+FilePanelX
PanelX equ 0                       ; панель от края, номера остаются в PatternX
PanelY equ 4
PanelW equ FilePanelX-PanelX
PanelH equ 8
; Three hardware rows and the visible logo share one vertical centre.
TitleY equ 1
TitleRows equ 3
TitleLine equ TextBase+TitleY*TextStride
PanelGapX equ 2
PanelGapY equ PanelGapX
HeaderPad equ CellHeight/2-1
HeaderTop equ TitleY*CellHeight-HeaderPad
HeaderEnd equ (TitleY+TitleRows)*CellHeight+HeaderPad
LogoBlankTop equ 3
LOGO_X equ PanelX*4
LOGO_Y equ (HeaderTop+HeaderEnd-LogoHeight-LogoBlankTop)/2
PathY equ TitleY+TitleRows+1
DriveY equ PathY+2
; Три строки над путём. Отступ текста общий с именем диска.
PathWidth equ TextCols-FileX-1
PathTextX equ FileX+1
PathAt equ TextBase+PathY*TextStride+FileX
PathTextAt equ PathAt+PathTextX-FileX
PathRight equ FileX+PathWidth-1
GsInfoAt equ TitleLine+PathTextX
RamInfoAt equ GsInfoAt+TextStride
ChipInfoAt equ RamInfoAt+TextStride
TrackLine equ TextBase+PanelY*TextStride
PanelPad equ 1
PanelWidth equ PanelW-2*PanelPad
TrackAt equ TrackLine+TextStride+PanelPad
StateAt equ TrackAt+PanelWidth-1
SongValueAt equ TrackAt+6
SongWidth equ StateAt-SongValueAt
InfoAt equ TrackAt+TextStride
InfoValueAt equ InfoAt+(SongValueAt-TrackAt)
InfoWidth equ SongWidth+1
ParamsAt equ InfoAt+2*TextStride
HexWidth equ 2
OrderWidth equ HexWidth*2+1
ClockWidth equ 5               ; ММ:СС
TimeWidth equ ClockWidth*2+1
ParamPad equ 9
GSLenAt equ ParamsAt+16
GSLenValueAt equ GSLenAt+5
OrderValueAt equ ParamsAt+ParamPad
PatternLabelAt equ ParamsAt+TextStride
PatternValueAt equ PatternLabelAt+ParamPad
SpeedLabelAt equ PatternLabelAt+TextStride
SpeedValueAt equ SpeedLabelAt+ParamPad
ChannelsLabelAt equ SpeedLabelAt+TextStride
ChannelsValueAt equ ChannelsLabelAt+ParamPad
TimeAt equ TitleLine+2*TextStride+PanelW-PanelPad-TimeWidth
    assert LOGO_X+2*(LogoPadLeft+LogoWordBytes) <= TR_X
ProgressAt equ TitleLine+TR_COL
ProgressWidth equ PanelW-PanelPad-(low ProgressAt)
    assert high TrackAt > high TrackLine
    assert high ProgressAt < high (TextBase+TR_ROW*TextStride)
    assert low (SpeedValueAt+HexWidth) < TR_COL
    assert low TimeAt >= TR_COL+(TR_COUNT-1)*TR_STEP/4+4
    assert low (TimeAt+TimeWidth) == PanelW-PanelPad
ErrorAt equ TextBase+18*TextStride+4
DeckHitHeight equ FlagsY-DeckY+1

; Паттерн. Перемещаем только символы истории, цвета задаются в TrackerInit.
DeckAt equ TextBase+DeckY*TextStride+PatternX
PatternAt equ TextBase+PatternY*TextStride+PatternX
HistoryRows equ PatternRows-1
CurrentAt equ PatternAt+HistoryRows*TextStride
FirstNoteAt equ CurrentAt+3
; VU и T E N привязаны к началу волны, а не к номеру строки паттерна.
NarrowMeterW equ 8
WideMeterW equ 15
FlagW equ 4
NarrowNameX equ TrackerWaveX+1
WideNamePad equ 3
NarrowMeterX equ TrackerWaveX+(ChannelStep-NarrowMeterW)/2
WideMeterX equ TrackerWaveX+(WideStep-WideMeterW)/2
ScopeMeterX equ ScopeWaveX+(WideStep-WideMeterW)/2
NarrowFlagPad equ NarrowMeterW-FlagW
WideFlagPad equ WideMeterW-FlagW
ScopeFlagX equ ScopeMeterX+WideFlagPad
ScopeFlagPad equ ScopeFlagX-ScopeMeterX
ScopeFlagOffset equ ScopeFirstMeterY-DeckY
NarrowMeterAt equ TextBase+TrackerMeterY*TextStride+NarrowMeterX
WideMeterAt equ TextBase+TrackerMeterY*TextStride+WideMeterX
SingleMeterAt equ TextBase+MeterY*TextStride+ScopeMeterX
UpperMeterAt equ TextBase+ScopeFirstMeterY*TextStride+ScopeMeterX
LowerMeterAt equ TextBase+ScopeLastMeterY*TextStride+ScopeMeterX
FlagRowH equ high (TextBase+TrackerHeaderY*TextStride)
    assert ScopeLastMeterY-ScopeSecondY == ScopeFlagOffset
    assert NarrowMeterX+5*ChannelStep+NarrowMeterW <= FilePanelX
    assert TrackerWaveX+WaveColumns <= FilePanelX
    assert ScopeWaveX+WaveColumns <= FilePanelX
ShiftWords equ (PatternX+PatternWidth+1)/2
    assert ShiftWords*2 <= FileX
    assert FirstNoteAt+5*ChannelStep+8+1 == CurrentAt+PatternWidth
ScrollX equ FileX+FileWidth
ScrollW equ 2
DriveX equ FileX
DriveWidth equ 9
FilterX equ DriveX+DriveWidth+1
FilterWidth equ FileX+PathWidth-FilterX
MenuY equ FileY
MenuWidth equ 14
FilterMenuX equ ScrollX-MenuWidth
    assert MenuY > DriveY+1 && FilterMenuX+MenuWidth <= ScrollX
RangeY equ FileY+FileRows+1
SetupW equ 7
SetupX equ FileX+FileWidth-SetupW
SetupAt equ TextBase+RangeY*TextStride+SetupX
RangeWidth equ SetupX-PathTextX
SetupKind equ 3
ThemeX equ 3
ThemeY equ 13
ThemeWidth equ 28
KeysX equ 35
KeysY equ ThemeY-1
RangeAt equ TextBase+RangeY*TextStride+PathTextX
MenuAt equ TextBase+MenuY*TextStride+FileX
    assert FileRows >= FMT_LAST+1
    assert FileY+FileRows <= RangeY
    assert ScrollX+ScrollW < TextCols
    assert PanelPad+PanelWidth <= FilePanelX
; В обоих макетах панель каналов занимает строки 13..30 включительно.
; Нижний анализатор из макета начинается на y=496/16. Справа остаётся каталог.
ChannelEndY equ FlagsY+1
BandX equ 2
BandCount equ WaveColumns
BandY equ ChannelEndY+1
BandWellStart equ TextBase+BandY*TextStride+PatternX
    assert BandX-PatternX == 1 && PatternWidth == BandCount+2
BandStart equ TextBase+BandY*TextStride+BandX
    assert BandX+BandCount+2 <= BandInputSize
    assert BandY > ChannelEndY
    assert BandY+4 <= TextRows
    assert BandX+BandCount <= FileX

; Диагностика. Одна координата Y для подписи и значения каждой строки.
DiagLabelX equ 18
DiagValueX equ 42
DiagFxX equ DiagValueX+12
DiagLogoAt equ TextBase+2*TextStride+3
DiagTitleAt equ TextBase+2*TextStride+DiagLabelX
DiagGSAt equ TextBase+6*TextStride+DiagValueX
DiagTotalAt equ TextBase+8*TextStride+DiagValueX
DiagFreeAt equ TextBase+9*TextStride+DiagValueX
DiagPageAt equ TextBase+10*TextStride+DiagValueX
DiagApiAt equ TextBase+12*TextStride+DiagValueX
DiagSDAt equ TextBase+13*TextStride+DiagValueX
DiagPlayerAt equ TextBase+14*TextStride+DiagValueX
DiagConfigAt equ TextBase+18*TextStride+DiagValueX
DiagFirstAt equ TextBase+20*TextStride+DiagValueX
DiagSecondAt equ TextBase+21*TextStride+DiagValueX
DiagNoteAt equ TextBase+26*TextStride+DiagLabelX
DiagKeysAt equ TextBase+30*TextStride+DiagLabelX
