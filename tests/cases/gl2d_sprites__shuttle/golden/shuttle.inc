
{%REGION shuttle}

//======================================================================
//
//	shuttle, 64x64@4, 
//	+ palette 256 entries, not compressed
//	+ bitmap not compressed
//	Total size: 512 + 2048 = 2560
//
//	Time-stamp: 2026-11-29, 16:38:19
//	Exported by Cearn's GBA Image Transmogrifier, v0.9.2
//	( http://www.coranac.com/projects/#grit )
//
//======================================================================

{$IFNDEF GRIT_SHUTTLE_INC}
{$DEFINE GRIT_SHUTTLE_INC}

const shuttleBitmapLen = 2048;
      shuttleBitmapMax = 512;
var shuttleBitmap: array [0..511] of LongWord; cvar; external;

const shuttlePalLen = 512;
      shuttlePalMax = 256;
var shuttlePal: array [0..255] of Word; cvar; external;

{$ENDIF GRIT_SHUTTLE_INC}

{%ENDREGION shuttle}
