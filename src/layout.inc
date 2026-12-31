; Общая геометрия TS-Conf. Размеры и координаты в знакоместах от нуля.
; Эти EQU используют вид, растровый IM1 и конфигурация RP-AY.
ViewBase        equ #4000
ViewLutBase     equ #8000
ViewWindow3     equ #c000
TextBase        equ ViewWindow3
TextStride      equ 256
TextAttr        equ TextStride/2
TextCols        equ 90
TextRows        equ 36
TextBytes       equ TextRows*TextStride
CellHeight      equ 8
GlyphBytes      equ 8

PatternX        equ 1
DeckY           equ 13
PatternY        equ DeckY+1
PatternRows     equ 10
PatternWidth    equ 62
CurrentY        equ PatternY+PatternRows-1
TrackerWaveX    equ PatternX+2
ScopeWaveX      equ PatternX+1
WaveColumns     equ 60
WideStep        equ WaveColumns/3
ChannelStep     equ WaveColumns/6
WavePairRows    equ 2
WaveBlockBytes  equ WaveColumns*WavePairRows*GlyphBytes
TrackerHeaderY  equ DeckY
TrackerWaveY    equ CurrentY+1
TrackerWaveH    equ 4
TrackerMeterY   equ TrackerWaveY+TrackerWaveH
FlagsY          equ TrackerMeterY+1
ScopeSingleY    equ DeckY+2
ScopeSingleH    equ 2*ScopeDualH
MeterY          equ ScopeSingleY+ScopeSingleH
ScopeUpperY     equ DeckY+1
ScopeDualH      equ 6
ScopeFirstMeterY equ ScopeUpperY+ScopeDualH
ScopeSecondY    equ ScopeFirstMeterY+2
ScopeLowerY     equ ScopeSecondY+1
ScopeLastMeterY equ ScopeLowerY+ScopeDualH
TrackerBands    equ TrackerWaveH/WavePairRows
ScopeHalfBands  equ ScopeDualH/WavePairRows
ScopeBands      equ ScopeSingleH/WavePairRows
LocalSingleY    equ ScopeSingleY+(ScopeSingleH-TrackerWaveH)/2
LocalUpperY     equ ScopeUpperY+(ScopeDualH-TrackerWaveH)/2
LocalLowerY     equ ScopeLowerY+(ScopeDualH-TrackerWaveH)/2
WavePageStep    equ 2  ; текст и его шрифт
    assert WaveColumns == ChannelStep*6 && WideStep == ChannelStep*2
    assert WavePairRows == 2 && WaveBlockBytes == 960
    assert TrackerBands*WavePairRows == TrackerWaveH
    assert ScopeHalfBands*WavePairRows == ScopeDualH
    assert ScopeSingleH == 2*ScopeDualH && ScopeBands == 2*ScopeHalfBands
    assert ScopeLastMeterY < TextRows && FlagsY < TextRows
TR_PALETTE equ 13
LOGO_PALETTE equ TR_PALETTE
