; Коды PS/2 из src/ts/input.inc. Старший бит у расширенных клавиш.
; Верх и низ повторяются при удержании. Остальные действия — по нажатию.
HK_UP       equ KEY_UP
HK_DOWN     equ KEY_DOWN
HK_ACCEPT   equ KEY_ENTER
HK_PAUSE    equ KEY_SPACE
HK_CANCEL   equ KEY_ESC
HK_ROOT     equ KEY_HOME
HK_PARENT   equ KEY_BACK
HK_DRIVE    equ #23         ; D
HK_FILTER   equ #2b         ; F
HK_RESCAN   equ #2d         ; R, отладочная диагностика
HK_PROFILE  equ #32         ; B — цветовая разметка кадра на бордюре
HK_GS_LOG   equ #34         ; G — консоль GS
HK_TRACKER  equ KEY_T
HK_SCOPE    equ #1b         ; S
HK_PREVIOUS equ KEY_LEFT
HK_NEXT     equ KEY_RIGHT
HK_SETUP    equ #44         ; O - setup
