# GS в Pulse

Снимок от 28.12.2026. Пути источников указаны от корня Pulse.

- General Sound — [руководство](gs_prog.pdf), [команды](FULGSCOM.TXT), [порты](GS_PORTS.TXT), [расширения](GS_EXTEN.TXT). Источники `../ref-neogs/neogs/docs/gs_prog` и `_old_gs`.
- NeoGS — [руководство программиста](ngspgm_01a.pdf) из `../ref-neogs/neogs/docs/NGS_prm`.
- Trinity — [API, раздел 7](trinity-api.md) из `../Trinity/doc`. Вызовы Z80 в [SDK Pulse](../../sdk/trinity_gs.asm).
- PICARD — [эмуляция GS](gs.md) из `../PICARD-MUSICA-main/docs`.

## CARD Info в Trinity

| Поле | Как получить |
|---|---|
| RAM / FREE | #20 / #21, байты памяти GS и свободного места в ней |
| PAGES | #23 возвращает индекс последней страницы. Для количества прибавить 1 в 16 битах. Страница 32 КиБ |
| LOAD / CLK | Gsc_Stat (#D4), средняя нагрузка аудио за 0,5 с в десятых долях процента и частота в кГц |
| Версия прошивки | Gsc_Version (#D7) |

Ответы Trinity на пробы Z-Player для CPU и CLK имитируют классическую GS. Формулы PAGES и LOAD самого Z-Player не подтверждены.
