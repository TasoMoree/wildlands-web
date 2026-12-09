# Wildlands 0.6.2 — QA report

## Scope změn

- 20sekundová ochrana po prvním vstupu do světa po načtení hry.
- Trvalá bezpečná oblast kolem tábora (poloměr 270 herních jednotek).
- Vlci se při startu přesunou mimo bezprostřední okolí uložené pozice a v bezpečné zóně od tábora ustupují.
- Vlci ani bossové nemohou poškodit hráče během spawn ochrany nebo v bezpečné zóně.
- Souboje zůstávají aktivní mimo chráněné oblasti.
- Safari/Web: uzamčení posouvání celé stránky a gest při tažení herního joysticku.
- Přednačítací dosah krajiny, zdrojů a zvěře je zvětšen, aby objekty nevyskakovaly těsně u okraje obrazovky.
- Bossův panel se zobrazuje pouze při skutečném přiblížení k bossovi a nekoliduje s horními herními ovladači.
- Kamera používá časově nezávislé vyhlazení.

## Automatické testy

`tests/qa_smoke.gd` ověřuje:

1. Zachování 5 biomů, 5 bossů a 6 zbraní.
2. Generování zdrojů a 55 zvířat.
3. Vlky mimo bezpečný okruh tábora.
4. Aktivaci 20sekundové ochrany.
5. Blokování poškození vlky u tábora i během ochranného odpočtu mimo tábor.
6. Zachování poškození při běžném souboji mimo chráněnou oblast.
7. Zrušení útoku bosse v bezpečné zóně.

## Limity ověření

Automatické testy neprokazují subjektivní kvalitu animací ani fyzické chování Safari na každém zařízení. Po nasazení je nutný ruční test na iPhonu: přetažení joysticku ve všech směrech, otočení zařízení, přechod do batohu a zpět do světa, obnovení stránky a několik minut souvislého pohybu.
