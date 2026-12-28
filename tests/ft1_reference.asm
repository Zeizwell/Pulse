; Исходный плеер из FT2. Только для покадровой проверки через тестовый Z80.
    device ZXSPECTRUM128
    module cmpview
CM_MOD equ #5000
    endmodule
    org #4000
    jp InitModule
    jp PlayModule
    dw Looped
    include "../FT2/srs/ftplay.asm"
    assert $ <= #5000
    savebin "build/ft1ref.bin",#4000,$-#4000
