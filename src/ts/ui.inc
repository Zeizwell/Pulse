SV_FIELDS       equ SYS_VARS+#2C    ; 2  список полей верхнего уровня (его ставит редактор), 0 - нет
SV_HOVER        equ SYS_VARS+#2E    ; 2  поле под мышью, 0 - нет
SV_FOCUS        equ SYS_VARS+#30    ; 2  поле в фокусе (туда идёт клавиатура), 0 - нет
SV_PRESSED      equ SYS_VARS+#32    ; 2  поле, на котором нажали левую кнопку (до отпускания)
FLD_X           equ 0               ; 1  колонка (знакоместа)
FLD_Y           equ 1               ; 1  строка
FLD_W           equ 2               ; 1  ширина
FLD_H           equ 3               ; 1  высота
FLD_FLAGS       equ 4               ; 1  FF_*
FLD_PAGE        equ 5               ; 1  страница обработчика (окно 1), 0 - коре
FLD_HANDLER     equ 6               ; 2  адрес обработчика
FLD_KIDS        equ 8               ; 2  список дочерних полей, 0 - нет
FLD_PARAM       equ 10              ; 2  что угодно для обработчика
FLD_SIZE        equ 12
FLD_END         equ #FF             ; конец списка (вместо FLD_X)
FF_FOCUS        equ %00000001       ; поле берёт фокус по нажатию (клавиатура - ему)
FF_HAND         equ %00000010       ; над полем курсор - лапка (кликабельное)
FF_BTN          equ %01000000       ; кнопка (srs/button.asm): её рисует Bn_DrawList
FF_SPIN         equ %10000000       ; поле числа nn[+][-] (srs/spin.asm): его кнопки рисует Sp_DrawList
EV_HOVER_IN     equ 1               ; мышь вошла в поле
EV_HOVER_OUT    equ 2               ; вышла
EV_PRESS        equ 3               ; левая нажата над полем
EV_RELEASE      equ 4               ; левая отпущена (полю, где нажимали)
EV_CLICK        equ 5               ; отпущена над тем же полем, где нажали
EV_DOUBLE       equ 6               ; двойной клик
EV_REPEAT       equ 7               ; левая держится: автоповтор (полю, где нажимали)
EV_RCLICK       equ 8               ; правая нажата над полем
EV_WHEEL        equ 9               ; колесо над полем
EV_KEY          equ 10              ; клавиша (полю в фокусе)
EV_FOCUS_IN     equ 11              ; поле получило фокус
EV_FOCUS_OUT    equ 12              ; потеряло
EV_OUTSIDE      equ 13              ; левая нажата мимо поля в фокусе (ему): строка ввода - закончить
GLYPH_BTN_PLUS  equ #02             ; [+] раскрыть         (#02-#03, нажатая #12-#13)
GLYPH_BTN_MINUS equ #04             ; [-] свернуть         (#04-#05, нажатая #14-#15)
BTN_PRESSED     equ #10             ; код нажатой кнопки = код + BTN_PRESSED
GLYPH_SCR_UP    equ #18             ; ▲ скролл вверх (пользователь нарисовал 2026-10-18, был →)
GLYPH_SCR_DOWN  equ #1A             ; ▼ скролл вниз (был ←)
THEME_ATTR      equ SYS_VARS+#80    ; 128 ролей по байту
THEME_ROLES_MAX equ 128
CLR_CURSOR      equ 10              ; курсор
CLR_BUTTON      equ 21              ; кнопки (N + - и т.п.)
CLR_SB_TRACK    equ 27              ; скроллбар: дорожка
CLR_SB_THUMB    equ 28              ; скроллбар: ползунок
CLR_HOVER       equ 29              ; поле под мышью (надпись, значение, кнопка)
; 4 знака на месте служебных кодов. Обе страницы получают одинаковый шрифт.
GLYPH_TONE equ #d4
GLYPH_ENV equ GLYPH_TONE+1
GLYPH_NOISE equ GLYPH_TONE+2
GLYPH_FX equ GLYPH_NOISE+1
GLYPH_PROGRESS equ #1c
GLYPH_LEVEL equ #1d
GLYPH_RAIL equ #1e
GLYPH_RAIL_RIGHT equ #1f
