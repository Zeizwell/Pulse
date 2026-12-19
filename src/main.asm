    device ZXSPECTRUM128
    include "src/ts/tsconfig.asm"
    include "src/memory.inc"
    include "src/ts/input.inc"
    include "src/ts/ui.inc"
    include "src/ts/paging.inc"
    include "sdk/pulse.inc"
    include "src/themes/active.inc"
    include "sdk/ay_plugin.inc"
    include "src/start.asm"
    include "src/ts/video.asm"
    savebin "build/start.bin",Start,$-Start

    org 0
    include "src/core/defs.inc"
    include "src/core/main.asm"
    include "src/core/vars.inc"
    assert $ <= SHARED
    ds SHARED-$,0
    ds SharedEnd-SHARED,0
TrackData ds T_LIST+255,0
RowSize equ R_CELLS+6*CELL_SIZE
RowData ds RowSize,0
RowCopy ds RowSize,0
    assert $ <= ScopeValid
    assert ScopeEnd <= PULSE_API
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
    include "src/player/vars.inc"
    assert $ <= #8000
    savebin "build/player.bin",#4000,$-#4000
    org #4000
    include "src/player/pt_player.asm"
    assert PT.End <= #5800
    savebin "build/pt.bin",#4000,$-#4000
    include "src/ts/font.asm"
