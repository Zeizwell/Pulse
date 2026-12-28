    device ZXSPECTRUM128
    include "src/ts/tsconfig.asm"
    include "src/layout.inc"
    include "src/memory.inc"
    include "drivers/fat32/include/layout.inc"
    include "drivers/fat32/include/fat32.inc"
    include "src/ts/input.inc"
    include "src/ts/ui.inc"
    include "src/ts/paging.inc"
    include "sdk/pulse.inc"
    include "src/themes/active.inc"
    include "sdk/ay_plugin.inc"
    include "src/start.asm"
    include "src/ts/video.asm"
    include "src/themes/load.asm"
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
    align 2
RowData ds RowSize,0
RowCopy ds RowSize,0
    assert $ <= AyAuthor
    assert ScopeEnd <= PULSE_API
    ds PULSE_API-$,0
    include "src/core/api.asm"
    assert $ < SYS_VARS
    savebin "build/core.bin",0,$

    org #C000
fatwork
    ds FAT32_LOW_CODE-FAT32_WORK_BASE,0
    incbin "drivers/fat32/build/fat32-low.bin"
    assert $ <= fatwork+FAT32_LOW_END-FAT32_WORK_BASE
    ds fatwork+FAT32_PORT_TABLE-FAT32_WORK_BASE-$,0
    incbin "drivers/fat32/build/port_sdzc.bin"
    assert $ <= fatwork+FAT32_DATA_CACHE-FAT32_WORK_BASE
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
    org #4000
    include "src/player/ft1_player.asm"
    savebin "build/ft1.bin",#4000,$-#4000
    org #4000
    include "src/player/vtx_player.asm"
    savebin "build/vtx.bin",#4000,$-#4000
    org #4000
    include "src/player/fxm_player.asm"
    savebin "build/fxm.bin",#4000,$-#4000
    org #4000
    include "src/player/psm_player.asm"
    savebin "build/psm.bin",#4000,$-#4000
    org #4000
    include "src/player/psc_player.asm"
    savebin "build/psc.bin",#4000,$-#4000
    org #4000
    include "src/player/pt1_player.asm"
    savebin "build/pt1.bin",#4000,$-#4000
    org #4000
    include "src/player/stp_player.asm"
    savebin "build/stp.bin",#4000,$-#4000
    org #4000
    include "src/player/sqt_player.asm"
    savebin "build/sqt.bin",#4000,$-#4000
    org #4000
    include "src/player/asc_player.asm"
    savebin "build/asc.bin",#4000,$-#4000
    org #4000
    include "src/player/stc_player.asm"
    savebin "build/stc.bin",#4000,$-#4000
    include "src/ts/font.asm"
