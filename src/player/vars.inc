; Рабочие данные страницы backend. Не видны при переключении на AY.

; player/detect
ProbePacket ds 5,0

; player/main
GS_Handle db 0

; player/scope — параметры запроса и приёма храним между вызовами SDK.
ScopePhase db ScopeIdle
ScopeTimeout db 0
ScopeEndpoint db 0
ScopeSent db 0
ScopePageCount db 0
ScopeFrameBytes dw 0
    include "src/player/scope_modes.inc"
