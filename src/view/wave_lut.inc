; Пара строк TS-Conf. Справа 52 локальных знака для списка, включая
; кириллицу. Растр самих волн в #80..#F7 напрямую из SDK.
    macro WavePair x,w,n
    dup 2,r
    ds x,0
    dup n,ch
    dup w,col
    db FontFirst+(ch*2+r)*w+col
    edup
    edup
    ds FilePanelX-x-w*n,0
    dup FilePanelW,f
    db r*FilePanelW+f
    edup
    ds TextAttr-TextCols,0
    ds PatternX,0
    ds PatternWidth,AttrWave
    ds TextAttr-PatternX-PatternWidth,0
    edup
    endm
WaveWide
    WavePair TrackerWaveX,WideStep,3
WaveNarrow
    WavePair TrackerWaveX,ChannelStep,6
WaveFull
    WavePair ScopeWaveX,WideStep,3
