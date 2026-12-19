; Состояние главного вида. При скрытии страницы сохраняется, ядро его не читает.

; view/main
LastTop db 0
LastSelection db 0
HeaderDirty db 1
ListDirty db 1
OldSelection db 0
FieldRect db 0,0,PanelWidth,1
Pending ds 63,0
Error db 0
Scan db 0
Total db 0
Visible db 0
Line db 0
Index ds 248,0

; view/diagnostic
DiagActive db 0

; view/timeline
TimelineVisible db 1
TimelineDirty db 1
LiveRow dw 0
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
MenuKind db 0                   ; 1 диск, 2 фильтр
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
MeterChips db 0
MeterStep db 0
PathText ds 256,0
PathPart ds 64,0
DeckState db #ff
PanelRect db 1,#c4,63,8
DeckRect db PatternX,high DeckAt,PatternWidth+1,ChannelEndY-DeckY+1
HistoryColors
    db AttrRowNumber,AttrRowNumber
    dup 6
    db InkHistory,InkHistory,AttrNote,AttrNote,AttrNote,InkHistory,AttrChannelData,AttrChannelData,AttrChannelData,AttrChannelData
    edup
GSPollFrame db 0
GSLastPosition ds 4,0
ClockHours db 0
; 2 защитных столбца слева и 42 справа для краёв гармонического ряда.
    align 256
BandInput ds BandInputSize,0
    assert low BandInput == 0
    align 256
BandLevel ds 256,0
BandPeak ds 256,0
BandAge ds BandX+BandCount,0
BandColors db InkBandPeak,InkBandHigh,InkBandMid,InkBandLow
BandTick db 0
BandPhase db 0
BandShapes dw 0
MixBits db 0
WavePage db PAGE_WAVE_B
WaveNarrow db 0
WaveMask db 0
WaveShown db 0
WaveSrc dw 0
