    device ZXSPECTRUM128
    include "src/ts/tsconfig.asm"
    include "src/memory.inc"
    include "src/ts/input.inc"
    include "src/ts/paging.inc"
    include "sdk/pulse.inc"
    include "src/start.asm"
    include "src/ts/video.asm"
    savebin "build/start.bin",Start,$-Start

    org 0
    include "src/core/main.asm"
    assert $ <= PULSE_API
    ds PULSE_API-$,0
    include "src/core/api.asm"
    assert $ < SYS_VARS
    savebin "build/core.bin",0,$

    include "src/ts/disk.asm"
    savebin "build/disk.bin",disk_start,disk_end-disk_start
    org #C000
fatwork
    ds FAT_LOW_CODE,0
    incbin "drivers/fat32/build/fat32-low.bin"
    assert $ <= fatwork+FAT_LOW_END
    ds fatwork+FAT_PORT_TABLE-$,0
    incbin "drivers/fat32/build/port_sdzc.bin"
    assert $ <= fatwork+#4000
    ds fatwork+#4000-$,0
    savebin "build/fatwork.bin",fatwork,#4000

    org #4000
    include "src/player/main.asm"
    assert $ <= #8000
    savebin "build/player.bin",#4000,$-#4000
