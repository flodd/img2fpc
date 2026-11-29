
{%REGION man}

//======================================================================
//
//	man, 96x128@8, 
//	+ palette 256 entries, not compressed
//	+ 192 tiles Metatiled by 4x4 not compressed
//	Total size: 512 + 12288 = 12800
//
//	Time-stamp: 2026-11-29, 16:38:21
//	Exported by Cearn's GBA Image Transmogrifier, v0.9.2
//	( http://www.coranac.com/projects/#grit )
//
//======================================================================

{$IFNDEF GRIT_MAN_INC}
{$DEFINE GRIT_MAN_INC}

const manTilesLen = 12288;
      manTilesMax = 3072;
var manTiles: array [0..3071] of LongWord; cvar; external;

const manPalLen = 512;
      manPalMax = 256;
var manPal: array [0..255] of Word; cvar; external;

{$ENDIF GRIT_MAN_INC}

{%ENDREGION man}
