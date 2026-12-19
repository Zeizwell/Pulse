; Рабочие данные страницы backend. Не видны при переключении на AY.

; player/detect
ProbePacket ds 5,0

; player/main
GS_Handle db 0

; player/scope. Конфигурация задаётся один раз после опроса карт.
ScopeWaitInfo equ 1
ScopeWaitData equ 2
ScopeDisabled equ #ff
ScopeMaxWait equ 8
ScopeConfig db ScopeWidth,ScopeHeight,2,ScopeWidth
    dw 48
    assert $-ScopeConfig == AYFX_SCOPE_CFG_N
ScopeInfo ds AYFX_SCOPE_INFO_N,0
ScopePhase db 0
ScopeTimeout db 0
ScopeEndpoint db 0
ScopeRequested db 0
ScopeBytes dw 0
