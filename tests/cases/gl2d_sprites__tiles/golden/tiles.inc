
{%REGION tiles}

//======================================================================
//
//	tiles, 256x256@8, 
//	+ palette 256 entries, not compressed
//	+ bitmap not compressed
//	Total size: 512 + 65536 = 66048
//
//	Time-stamp: 2026-11-29, 16:38:19
//	Exported by Cearn's GBA Image Transmogrifier, v0.9.2
//	( http://www.coranac.com/projects/#grit )
//
//======================================================================

{$IFNDEF GRIT_TILES_INC}
{$DEFINE GRIT_TILES_INC}

const tilesBitmapLen = 65536;
      tilesBitmapMax = 16384;
var tilesBitmap: array [0..16383] of LongWord; cvar; external;

const tilesPalLen = 512;
      tilesPalMax = 256;
var tilesPal: array [0..255] of Word; cvar; external;

{$ENDIF GRIT_TILES_INC}

{%ENDREGION tiles}
