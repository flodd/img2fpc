
{%REGION fontbubble}

//======================================================================
//
//	fontbubble, 8x512@4, 
//	+ palette 256 entries, not compressed
//	+ 64 tiles not compressed
//	Total size: 512 + 2048 = 2560
//
//	Time-stamp: 2026-11-29, 16:38:19
//	Exported by Cearn's GBA Image Transmogrifier, v0.9.2
//	( http://www.coranac.com/projects/#grit )
//
//======================================================================

{$IFNDEF GRIT_FONTBUBBLE_INC}
{$DEFINE GRIT_FONTBUBBLE_INC}

const fontbubbleTilesLen = 2048;
      fontbubbleTilesMax = 512;
var fontbubbleTiles: array [0..511] of LongWord; cvar; external;

const fontbubblePalLen = 512;
      fontbubblePalMax = 256;
var fontbubblePal: array [0..255] of Word; cvar; external;

{$ENDIF GRIT_FONTBUBBLE_INC}

{%ENDREGION fontbubble}
