
{%REGION enemies}

//======================================================================
//
//	enemies, 256x256@8, 
//	+ palette 256 entries, not compressed
//	+ bitmap not compressed
//	Total size: 512 + 65536 = 66048
//
//	Time-stamp: 2026-11-29, 16:38:17
//	Exported by Cearn's GBA Image Transmogrifier, v0.9.2
//	( http://www.coranac.com/projects/#grit )
//
//======================================================================

{$IFNDEF GRIT_ENEMIES_INC}
{$DEFINE GRIT_ENEMIES_INC}

const enemiesBitmapLen = 65536;
      enemiesBitmapMax = 16384;
var enemiesBitmap: array [0..16383] of LongWord; cvar; external;

const enemiesPalLen = 512;
      enemiesPalMax = 256;
var enemiesPal: array [0..255] of Word; cvar; external;

{$ENDIF GRIT_ENEMIES_INC}

{%ENDREGION enemies}
