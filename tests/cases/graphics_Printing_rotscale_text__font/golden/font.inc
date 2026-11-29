
{%REGION font}

//======================================================================
//
//	font, 8x768@8, 
//	+ palette 256 entries, not compressed
//	+ 96 tiles not compressed
//	Total size: 512 + 6144 = 6656
//
//	Time-stamp: 2026-11-29, 16:38:21
//	Exported by Cearn's GBA Image Transmogrifier, v0.9.2
//	( http://www.coranac.com/projects/#grit )
//
//======================================================================

{$IFNDEF GRIT_FONT_INC}
{$DEFINE GRIT_FONT_INC}

const fontTilesLen = 6144;
      fontTilesMax = 1536;
var fontTiles: array [0..1535] of LongWord; cvar; external;

const fontPalLen = 512;
      fontPalMax = 256;
var fontPal: array [0..255] of Word; cvar; external;

{$ENDIF GRIT_FONT_INC}

{%ENDREGION font}
