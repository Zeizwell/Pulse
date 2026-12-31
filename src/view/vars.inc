; Состояние главного вида. При скрытии страницы сохраняется, ядро его не читает.

; view/main
LastTop dw 0
LastSelection dw 0
HeaderDirty db 1
ListDirty db 1
OldSelection dw 0
ParentDouble db 0
FieldRect db 0,0,PanelWidth,1
ParamsRect db low ParamsAt,high ParamsAt,PanelWidth,1+(high ChannelsLabelAt)-(high ParamsAt)
Error db 0
Scan dw 0
ListTop dw 0
CurrentItem dw 0
PlayingItem dw 0
AdvanceArmed db 0
Visible dw 0
Line db 0

; view/diagnostic
DiagActive db 0

; view/timeline
TimelineVisible db 1
TimelineDirty db 1
LiveRow dw 0
SndAY ds AyRegs-AyData+14,0
LastTime dw 0
ClockLeft db 0
ProgressLeft ds 3,0
ProgressX db 0
LastOrder db 0
LastPattern db 0
LastSpeed db 0
LastSerial dw 0

; view/dropdown
MenuDirty db 0
MenuKind db 0                   ; 1 диск, 2 фильтр, 3 настройки
MenuX db 0
MenuCount db 0
MenuIndex db 0
MenuWas dw 0

; view/widgets
Action dw 0
ControlsDirty db 1
PrevHover dw 0
PrevPressed dw 0

; view/transport
Tr_Built db 0
; Локальное состояние панели. Число колонок не меняет маршрутизацию AY.
DeckMode db 1
DeckChannels db 0
DeckDirty db 1
DeckSerial dw 0
MeterCache ds 6,#ff
MeterFxCache ds 6,#ff       ; IY+6 в начале каждой тройки
MeterChips db 0
MeterStep db 0
MeterFlagDelta dw 0
PathText ds 256,0
; Слева и справа оставляем место для краёв четырёхполосной выборки.
    align 256
BandInput ds BandInputSize,0
    assert low BandInput == 0
    align 256
BandPeak ds BandInputSize,0
    align 256
BandState ds BandInputSize,0
    align 256
BandDelay ds BandInputSize,0
    assert BandPeak == BandInput+256 && BandState == BandPeak+256
    assert BandDelay == BandState+256
BandColors db InkBandPeak,InkBandHigh,InkBandMid,InkBandLow
BandTick db 0
BandShapes dw 0

; Два независимых набора VPAGE. Кэш сбрасывается при смене каталога.
WaveCache dw 0
WaveSelection dw 0
WavePage db 0
WaveCount db 0
WaveRow db 0
WaveRebuild db 0
    align 2
WaveCodes ds FilePairCells
Pending ds 63,0
PathPart ds 64,0
DeckState db #ff
LogoRect db PanelX,high TitleLine,TextCols,TitleRows
PanelRect db PanelX,high TrackLine,PanelW,PanelH
HeaderRect db PatternX,high DeckAt,PatternWidth,1
DeckRect db PatternX,high PatternAt,PatternWidth,BandY-PatternY
HistoryColors
    db AttrRowNumber,AttrRowNumber
    dup 6
    db InkHistory,AttrNote,AttrNote,AttrNote,InkHistory,AttrChannelData,AttrChannelData,AttrChannelData,AttrChannelData,InkHistory
    edup
GSTicks ds 4,0
GSPollFrame db 0
GSLastPosition ds 4,0
