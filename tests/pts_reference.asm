; Плеер Бульбы без патчей. Оригинал задаёт ORG #C000.
    device ZXSPECTRUM128
    include "../FT2/players/PTSPlay.asm"
    assert START == #c000
    savebin "build/pts_reference.bin",START,$-START
RefTiming
    dw PLAY_,ROUT
    savebin "build/pts_timing.bin",RefTiming,4