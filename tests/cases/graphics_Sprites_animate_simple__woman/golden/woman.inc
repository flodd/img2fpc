
{%REGION woman}

//======================================================================
//
//	woman, 96x128@8, 
//	+ palette 256 entries, not compressed
//	+ 192 tiles Metatiled by 4x4 not compressed
//	Total size: 512 + 12288 = 12800
//
//	Time-stamp: 2026-11-29, 16:38:21
//	Exported by Cearn's GBA Image Transmogrifier, v0.9.2
//	( http://www.coranac.com/projects/#grit )
//
//======================================================================

{$IFNDEF GRIT_WOMAN_INC}
{$DEFINE GRIT_WOMAN_INC}

const womanTilesLen = 12288;
      womanTilesMax = 3072;
var womanTiles: array [0..3071] of LongWord; cvar; external;

const womanPalLen = 512;
      womanPalMax = 256;
var womanPal: array [0..255] of Word; cvar; external;

{$ENDIF GRIT_WOMAN_INC}

{%ENDREGION woman}
